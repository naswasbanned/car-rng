# 04 — Vehicle Physics, Driving & Mode State Machines

---

## 1. Chosen Physics Approach & Justification

### Chosen Architecture: **Hybrid Raycast Spring Chassis + `LinearVelocity` / `AlignOrientation` Arcade Model**
During an active Distance Test or Versus Race, the server spawns the car `Model`, assigns `Chassis:SetNetworkOwner(player)` to the driver's client for zero-latency steering, and runs a deterministic arcade driving controller.

#### Why This Approach Beats Alternatives
| Rejected Approach | Why It Fails Vertical Slice Requirements |
| :--- | :--- |
| `VehicleSeat` + physical `HingeConstraint` wheels | Wheels snag on track seams/bump strips, jitter at `200+ studs/s`, flip cars upside-down easily, and behave inconsistently at `30 FPS` on mobile. |
| Pure anchored `CFrame` movement | Ignores sloped/curved roadbed naturally, skips guardrail collision sliding, and feels floaty/disconnected from Roblox physics. |
| **Hybrid Raycast + `LinearVelocity` / `AlignOrientation`** | **Stays rock-solid up to `335 studs/s` (boosted Divine), glides over bump strips via spring damping, never flips (`±14°` pitch/roll clamp), slides cleanly off guardrails, and runs smoothly at `30 FPS` on low-end mobile.** |

### Vehicle Rig Instances
- `Chassis` (`BasePart`): `Size = Vector3.new(6, 1.5, 11)`, `CanCollide = true`, `CollisionGroup = "Cars"`, `CustomPhysicalProperties` with near-zero friction (`0.02`) so guardrails slide smoothly without snagging.
- `RootAttachment` (`Attachment` at `Chassis` center):
  - `LinearVelocity` (`VelocityConstraintMode = Vector`, `RelativeTo = World`, `ForceLimitMode = PerAxis`): controls `X` and `Z` horizontal velocity; `MaxAxesForce = Vector3.new(1e5, 0, 1e5)` leaves `Y` free for gravity & spring hover!
  - `AlignOrientation` (`Mode = OneAttachment`, `Responsiveness = 35`, `MaxTorque = 1e6`): locks `Chassis` yaw to the player's steered heading while keeping pitch/roll upright (`±14°` max tilt on bumps).
  - `VectorForce` (optional vertical hover lift) or direct `Chassis.AssemblyLinearVelocity` vertical spring impulse from 4 corner downward `Workspace:Raycast` checks on `RunService.Heartbeat`.
- **Visual Wheels (4×):** Non-colliding `Cylinder` primitives positioned with `WeldConstraint` / `Motor6D` C0 rotation updated on `RenderStepped` for forward spin & front-wheel steer angle.

---

## 2. Stat-to-Physics Mapping Formulas

All constants come from `DrivingConfig.luau` ([02-parts-catalog-and-config.md](02-parts-catalog-and-config.md)).

### 2.1 Speed & Acceleration (`TopSpeed`, `Acceleration`)
- **Target Cruise Speed:**
  $$\text{CruiseSpeed} = \min\left(\text{HardMaxSpeed},\; \text{BaseTopSpeed} + \text{TopSpeedStat} \times \text{TopSpeedStatScale}\right)$$
  - Lv 1 All-Common (`TopSpeed = 65`): `45 + 65 * 0.78 = 95.7 studs/s`.
  - Lv 1 All-Legendary (`TopSpeed = 165`): `45 + 165 * 0.78 = 173.7 studs/s`.
  - Lv 10 All-Divine (`TopSpeed = 447`): capped cleanly at `HardMaxSpeed = 260 studs/s`.
- **Acceleration (`studs/s²`):**
  $$\text{Accel} = \text{BaseAcceleration} + \text{AccelerationStat} \times \text{AccelerationStatScale}$$
- **Auto-Run Logic:** While `Fuel > 0` and run state is `Running`, target forward throttle is fixed at `1.0`. Current forward speed ramps toward `CruiseSpeed + ActiveBoostBonus` at `Accel * dt`.

### 2.2 Steering & Stability (`Handling`, `Suspension`)
- **Turn Rate (`deg/s`):**
  $$\text{TurnRate} = \min\left(125,\; \text{BaseTurnRate} + \text{HandlingStat} \times \text{HandlingTurnScale}\right)$$
- **Bump Stability (`Suspension`):**
  - When the 4-corner raycasts hit a bump strip (sudden surface height delta `> 0.25` studs):
    - Raw speed penalty is `12%` at `Suspension = 0`, damped down to `1.5%` at `Suspension >= 150`:
      `bumpLoss = math.max(0.015, 0.12 - SuspensionStat * 0.0007)`
    - Higher `Suspension` also raises `AlignOrientation.Responsiveness` (`25 -> 45`) so the car stays planted and flat over bumps.

### 2.3 Fuel & Coasting (`Fuel`)
- **Total Burn Time (`seconds`):**
  $$\text{MaxFuelSeconds} = \text{BaseFuelSeconds} + \text{FuelStat} \times \text{FuelSecondsPerStat}$$
  - Lv 1 All-Common (`Fuel = 40`): `16 + 40 * 0.28 = 27.2 seconds`.
  - Lv 10 All-Divine (`Fuel = 300`): `16 + 300 * 0.28 = 100.0 seconds`.
- **Fuel Drain:** Decrements linearly at `1.0 / MaxFuelSeconds` per second while `Running`.
- **Fuel = 0 Behavior:**
  - Engine cuts out (`TargetSpeed = 0`).
  - `LinearVelocity` applies exponential coasting drag (`currentVel *= CoastingDrag ^ (dt / 0.1)`).
  - Once `horizontalSpeed < 1.5 studs/s` continuously for `0.5s`, the client/server transition the Distance Test to completion. (In **Versus Race**, if a player's Fuel hits 0 early, they coast; if nobody can reach finish, `MaxRaceHardTimeoutSeconds = 180` ends the race cleanly.)

### 2.4 Active Booster (`Booster` Slot)
- **Trigger:** Player presses Boost button (Space / Touch button / Gamepad `A` or `R2`).
- **Effect:** Adds `BoostBonus = math.min(BoostMaxSpeedBonusCap, BoostStrength * 0.65)` to target speed and boosts acceleration `1.5×` for `BoostDuration` seconds (`1.5s–3.2s`).
- **Cooldown:** `BoostCooldown` (`3.2s–6.0s`) begins when the boost ends (or starts—standardized: **starts on activation**, with minimum `BoostCooldown > BoostDuration` guaranteed by catalog values).
- **Fuel Interaction:** Boosting works only while `Fuel > 0`.

---

## 3. Cross-Platform Driving Controls

| Action | PC (Keyboard) | Mobile (Touch UI) | Console (Gamepad) |
| :--- | :--- | :--- | :--- |
| **Accelerate** | Automatic (Auto-Run) | Automatic (Auto-Run) | Automatic (Auto-Run) |
| **Steer Left** | `A` or `LeftArrow` | Bottom-Left `<` Pad (hold) | `Thumbstick1` Left / `DPadLeft` |
| **Steer Right** | `D` or `RightArrow` | Bottom-Left `>` Pad (hold) | `Thumbstick1` Right / `DPadRight` |
| **Activate Booster** | `Space` or `LeftShift` | Bottom-Right `BOOST` Button | `ButtonA` or `ButtonR2` |
| **Exit / Return to Hub** | `Backspace` (or HUD button) | Top-Right `Exit` Button | `ButtonB` (double-tap / HUD confirm) |

---

## 4. Driving Mode State Machines

### 4.1 Distance Test (Solo)

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Spawning : "Step on Distance Pad"
    Spawning --> Running : "Car spawned + NetworkOwner set"
    Running --> Coasting : "Fuel hits 0"
    Coasting --> Validating : "Speed < 1.5 studs/s for 0.5s"
    Running --> Aborted : "Player exits / dies / leaves"
    Coasting --> Aborted : "Player exits / dies / leaves"
    Validating --> Summary : "Server computes LuckPoints"
    Summary --> Idle : "Cleanup car + Return to Hub"
    Aborted --> Idle : "Cleanup car + Return to Hub (0 reward)"
```

### 4.2 Versus Race (2–4 Players)

```mermaid
stateDiagram-v2
    [*] --> QueueOpen
    QueueOpen --> Countdown : "2nd player enters queue (15s)"
    Countdown --> QueueOpen : "Player leaves (< 2 left)"
    Countdown --> GridLock : "Timer hits 0 OR 4th player joins"
    GridLock --> Racing : "3s countdown finishes (Barrier drops)"
    Racing --> GracePeriod : "1st player crosses Z = 3600 (30s timer)"
    GracePeriod --> Finished : "All finish OR 30s expires"
    Racing --> Finished : "All leave OR HardTimeout (180s)"
    Finished --> QueueOpen : "Payout Coins+Luck, cleanup cars, return to Hub"
```

---

## 5. Failure & Edge-Case Handling

| Edge Case | Required System Behavior |
| :--- | :--- |
| **Player leaves mid-Distance Test** | `PlayerRemoving` triggers `DistanceTestService:AbortPlayerRun(player)`: destroys car model, cancels anti-exploit tracker, lets `DataService` save cleanly with `BestDistance` unchanged. |
| **Player leaves mid-Versus Race (before finishing)** | Remove player from `activeRacers`, destroy their car, notify remaining racers via `RaceState`. Remaining racers continue cleanly. If only `1` racer remains, they finish normally and earn 1st-place rewards. |
| **Player leaves mid-Versus Race (after finishing)** | Preserve their finished slot or compress remaining unfinished slots cleanly; `DataService` already saved their payout at finish (or skips payout if disconnected before finish). |
| **Player leaves Queue during `15s` Countdown** | Remove from queue; if `queueCount < 2`, immediately cancel countdown and revert pad UI to `QueueOpen`. |
| **Player character resets / dies mid-run** | `Humanoid.Died` immediately aborts the player's run, destroys car, clears Driving HUD, and respawns character safely in Hub. |
| **Car flips or clips off track** | `AlignOrientation` keeps pitch/roll within `±14°`; void catch-floor (`Y < -20`) or stuck detection (`0` progress for `12s` while `Fuel > 0`) safely aborts/finishes the run without soft-locking. |
| **Client attempts to edit equipped parts mid-run** | `InventoryService` rejects `RequestEquipPart` with `"IN_ACTIVE_RUN"` while player is in `DistanceTest` or `VersusRace`. |
