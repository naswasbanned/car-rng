# 06 — Data Persistence, Atomic Concurrency & Security

---

## 1. ProfileStore Persistence Architecture

### Package Sourcing
1. On M0 setup, check the Wally registry for `ProfileStore` (e.g., `madstudioroblox/profilestore` or equivalent official Wally package).
2. If no official Wally package exists, vendor `ProfileStore` directly under `Packages/ProfileStore/` and document the source commit/version in `README.md`.

### Session Lifecycle (`DataService`)
1. **Store Initialization:** `ProfileStore.New("BuildACar_V1", DefaultTemplate)` (using mock fallback automatically in Studio when API Services are disabled only if needed—prefer Studio API access enabled, and log clearly if mock mode activates).
2. **`PlayerAdded`:**
   - Call `Store:StartSessionAsync("Player_" .. player.UserId, { Cancel = function() return player.Parent ~= Players end })`.
   - If session is `nil` (player disconnected or lock failed), kick safely with a friendly retry message.
   - Run `profile:AddUserId(player.UserId)` (GDPR compliance), `profile:Reconcile()`, and `MigrateSchema(profile.Data)` + `SanitizeProfile(profile.Data)`.
   - Bind `profile.OnSessionEnd:Connect(...)` to abort any active run, clean up car instances, and kick if still in `Players` (prevents duplicate-session data overwrite).
   - Send `ProfileSnapshot` to the client.
3. **Autosave & Leave Flush:**
   - `ProfileStore` handles periodic background autosaves (`~300s`) and dirty-data flushing automatically.
   - On `PlayerRemoving`: **synchronously** notify `DistanceTestService`, `RaceService`, and `VehicleService` to abort runs and destroy vehicles **before** calling `profile:EndSession()`.
   - `game:BindToClose` waits for all active sessions to finish `EndSession()` cleanly.

---

## 2. Data Schema (`SchemaVersion = 1`)

```lua
--!strict
export type Slot = "Body" | "Engine" | "Wheels" | "Suspension" | "Booster"

export type OwnedPartRecord = {
    Id: string,
    Level: number,   -- integer in [1, 10]
    Copies: number,  -- integer >= 0 (0 when Level == 10)
}

export type EquippedLoadout = {
    Body: string,
    Engine: string,
    Wheels: string,
    Suspension: string,
    Booster: string,
}

export type PlayerProfileData = {
    SchemaVersion: number, -- 1
    Coins: number,
    LuckPoints: number,
    BestDistance: number,
    OwnedParts: { [string]: OwnedPartRecord },
    Equipped: EquippedLoadout,
}
```

### Default Starter Template
- `SchemaVersion = 1`
- `Coins = 0`
- `LuckPoints = 0`
- `BestDistance = 0`
- `OwnedParts`: contains all 5 Common starter parts (`body_common`, `engine_common`, `wheels_common`, `suspension_common`, `booster_common`) at `{ Level = 1, Copies = 0 }`.
- `Equipped`: points each slot to its corresponding `*_common` starter part.

### Load-Time Invariant Sanitizer & Migrations
- **Migrations Table:** `Migrations[1] = function(raw)` runs sequentially whenever `data.SchemaVersion < CURRENT_SCHEMA_VERSION`.
- **Sanitizer (`SanitizeProfile`):**
  - Ensures `Coins`, `LuckPoints`, and `BestDistance` are finite non-negative integers (`math.max(0, math.floor(v))`).
  - Removes any `OwnedParts` key not found in `PartCatalog` and clamps `Level` to `[1, LevelConfig.MaxLevel]` (`Copies = 0` if maxed).
  - Guarantees all 5 Common starter parts exist in `OwnedParts`.
  - Verifies every `Equipped[slot]` exists in `PartCatalog`, matches `slot`, and exists in `OwnedParts`; resets invalid entries to the slot's Common starter part.

---

## 3. Atomic Special Belt Purchase Design

Two or more players can interact with the exact same Special Belt item within milliseconds of each other. Because Roblox Luau executes server script callbacks cooperatively (one thread runs until it yields), **zero-yield critical sections** guarantee strict atomicity with zero mutex overhead.

```mermaid
sequenceDiagram
    participant PA as "Player A"
    participant PB as "Player B"
    participant BS as "BeltService (Server)"
    participant DS as "DataService"

    Note over PA,PB: Both click "Buy" on Item_42 (Divine, 50,000 Coins)
    PA->>BS: "RequestBuyBeltItem({ ItemId = 'Item_42' })"
    BS->>BS: "1. Check activeItems['Item_42'] != nil (OK)"
    BS->>DS: "2. Check Player A Coins >= 50,000 (OK)"
    BS->>BS: "3. Delete activeItems['Item_42'] (NO YIELD)"
    BS->>DS: "4. Deduct 50,000 Coins & Grant Part (NO YIELD)"
    BS-->>PA: "PurchaseResult { Ok = true }"
    BS-->>PB: "BeltItemRemoved { ItemId = 'Item_42', Reason = 'Purchased' }"

    PB->>BS: "RequestBuyBeltItem({ ItemId = 'Item_42' })"
    BS->>BS: "1. Check activeItems['Item_42'] != nil (NIL!)"
    BS-->>PB: "PurchaseResult { Ok = false, Reason = 'ITEM_UNAVAILABLE' }"
```

### Critical Section Invariant
Inside `BeltService.HandleBuyRequest(player, itemId)`:
1. Validate payload type, rate limit, player run state (`Hub`), and proximity (`<= BeltConfig.BuyPromptDistance + 4`).
2. Look up `item = activeItems[itemId]`; if `nil`, reject with `"ITEM_UNAVAILABLE"`.
3. Look up `price = BeltConfig.Prices[part.Rarity]`; check `DataService:GetCoins(player) >= price`. If insufficient, reject with `"INSUFFICIENT_COINS"` and **mutate nothing**.
4. **Atomic Commit Block (ZERO yielding calls allowed here — no `DataStore` calls, no `task.wait`, no `RemoteFunction:InvokeClient`):**
   - `activeItems[itemId] = nil`
   - `DataService:AddCoins(player, -price)`
   - `InventoryService:GrantPart(player, item.PartId)`
5. Broadcast `BeltItemRemoved` to all clients and send `PurchaseResult` + `ProfileDelta` to the buyer.

Result: Exactly **one** buyer ever wins an item, and coins are deducted **at most once**.

---

## 4. Server-Side Anti-Exploit (Client-Owned Driving Physics)

Because `Chassis:SetNetworkOwner(player)` delegates car physics to the driver's client for smooth mobile/console handling, the server **never trusts client-reported speed, distance, fuel, or finish times**.

### Threat Model & Mitigations
| Exploit Vector | Mitigation |
| :--- | :--- |
| **Speed hacking / CFrame flying** | Server polls `Chassis.Position` every `0.25s`; rejects step distance exceeding theoretical max speed envelope. |
| **Teleporting straight to finish line** | Single `0.25s` position delta `> AntiExploitConfig.MaxSingleStepJumpStuds` (`140` studs) flags a hard teleport violation. |
| **Infinite Fuel / Infinite Boost** | Server computes `TheoreticalMaxFuelSeconds(stats)` and tracks boost cooldown timestamps independently. Distance Test stops accepting forward progress after `MaxFuelSeconds * 1.20 + CoastGraceSeconds`. |
| **Fake `NotifyRunStopped` / remote spoofing** | Server ignores client-submitted distance numbers; distance is always measured from `Chassis.Position.Z - StartZ`. |
| **Remote spam / malformed arguments** | Every Remote handler checks `typeof(...)`, table schemas, ownership, state, and per-player token/timestamp throttling. |

### Server Validation Algorithm (`AntiExploitService`)
Every `0.25s` (`AntiExploitConfig.PositionSampleInterval`) for each active driver:
1. Compute `currentZ = math.clamp(chassis.Position.Z - trackStartZ, 0, trackLength)` and `lateralOffset = math.abs(chassis.Position.X - trackCenterX)`.
2. Check corridor bounds (`lateralOffset <= trackHalfWidth + 8` and `chassis.Position.Y >= -15`).
3. Determine active theoretical speed limit:
   - `maxSpeed = ComputedCruiseSpeed(stats) + (serverBoostActive and ComputedBoostBonus(stats) or 0)`
   - `maxStepDist = maxSpeed * dt * AntiExploitConfig.SpeedToleranceMultiplier (1.25) + AntiExploitConfig.LatencySlackStuds (18)`
4. Check `stepDist = currentZ - tracker.LastValidZ`:
   - If `stepDist > AntiExploitConfig.MaxSingleStepJumpStuds (140)` or `stepDist > maxStepDist`:
     - Increment `tracker.Strikes += 1` (do **not** advance `LastValidZ`).
     - If `tracker.Strikes >= AntiExploitConfig.ViolationsBeforeAbort (3)`: abort run safely, return player to Hub with toast `"Run cancelled: unstable connection or invalid movement"`, award `0` rewards.
   - Else:
     - Reset `tracker.Strikes = math.max(0, tracker.Strikes - 1)` and update `tracker.LastValidZ = currentZ`.
5. **Distance Test Time Cap:** If `elapsed > MaxFuelSeconds * 1.20 + CoastGraceSeconds`, freeze `MaxValidatedDistance` and force-end the test cleanly.
6. **Versus Race Finish Gate:** When `Chassis` crosses `Z >= TrackLengthStuds`, also require `elapsedRaceTime >= TrackLengthStuds / (MaxPossibleSpeed * 1.15)` before accepting finish placement.

### Remote Input Validation & Throttling Pattern
- Maintain `lastRequestAt: { [Player]: { [string]: number } }` cleared on `PlayerRemoving`.
- Reject non-table payloads, non-string IDs, unknown enum strings, NaN/Inf numbers, and unowned part IDs before touching state.
