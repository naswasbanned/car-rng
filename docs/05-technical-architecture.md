# 05 — Technical Architecture & API Contracts

---

## 1. Strict Luau & Code Organization Policy

- **Mandatory Header:** Every `.luau` file in `src/` and `tests/` starts with `--!strict`.
- **Zero `any` Rule:** Type `any` is forbidden in application code. The *only* permitted exception is deserializing raw untyped `ProfileStore` data at the boundary inside `DataService`, which must immediately narrow into `PlayerProfileData` and include a `-- SAFETY: ...` comment explaining the boundary.
- **Plain Module Architecture:** No external application frameworks (no Knit, Flamework, or Reflex). Each server service and client controller is a plain Luau module table exposing `.Init()` and `.Start()`.

---

## 2. Repository Layout & Rojo Project Tree

### File Tree
```text
buildacar/
├── default.project.json
├── rokit.toml
├── wally.toml
├── selene.toml
├── stylua.toml
├── README.md
├── PRD.md
├── docs/
│   └── ...
├── Packages/                    # Wally server+shared packages (plus vendored ProfileStore if needed)
├── DevPackages/                 # Wally dev/test packages (Jest, JestGlobals)
├── src/
│   ├── shared/
│   │   ├── Types.luau
│   │   ├── Signal.luau
│   │   ├── Remotes.luau
│   │   ├── LuckHook.luau
│   │   ├── Config/
│   │   │   ├── SpinConfig.luau
│   │   │   ├── BeltConfig.luau
│   │   │   ├── LevelConfig.luau
│   │   │   ├── DrivingConfig.luau
│   │   │   ├── DistanceConfig.luau
│   │   │   ├── RaceConfig.luau
│   │   │   ├── AntiExploitConfig.luau
│   │   │   └── HubConfig.luau
│   │   ├── Catalog/
│   │   │   └── PartCatalog.luau
│   │   └── Logic/
│   │       ├── SpinOdds.luau
│   │       ├── StatCalculator.luau
│   │       ├── Leveling.luau
│   │       ├── BeltLogic.luau
│   │       └── CarBuilder.luau
│   ├── server/
│   │   ├── Main.server.luau
│   │   └── Services/
│   │       ├── DataService.luau
│   │       ├── InventoryService.luau
│   │       ├── SpinService.luau
│   │       ├── BeltService.luau
│   │       ├── HubService.luau
│   │       ├── VehicleService.luau
│   │       ├── AntiExploitService.luau
│   │       ├── DistanceTestService.luau
│   │       └── RaceService.luau
│   └── client/
│       ├── Main.client.luau
│       └── Controllers/
│           ├── StateController.luau
│           ├── InputController.luau
│           ├── SpinController.luau
│           ├── BeltController.luau
│           ├── GarageController.luau
│           ├── DrivingController.luau
│           ├── HudController.luau
│           └── UI/
│               ├── Theme.luau
│               ├── Components/
│               ├── HubHud.luau
│               ├── SpinModal.luau
│               ├── GarageModal.luau
│               ├── DrivingHud.luau
│               └── SummaryModal.luau
└── tests/
    ├── run.luau
    └── specs/
        ├── SpinOdds.spec.luau
        ├── StatCalculator.spec.luau
        ├── Leveling.spec.luau
        └── BeltLogic.spec.luau
```

### Rojo Mapping (`default.project.json`)
- `ReplicatedStorage.Shared` → `src/shared`
- `ReplicatedStorage.Packages` → `Packages`
- `ServerScriptService.Server` → `src/server`
- `StarterPlayer.StarterPlayerScripts.Client` → `src/client`

---

## 3. Module Responsibilities & Boot Order

### Server Services (`src/server/Services/`)
| Module | Responsibility |
| :--- | :--- |
| `DataService` | `ProfileStore` session lifecycle, autosave, schema migration, profile read/mutate helpers, snapshots/deltas to client. |
| `InventoryService` | Grants parts (via `Leveling`), validates & applies `EquipPart`, locks loadout edits during active runs, tracks player run state (`Hub` / `DistanceTest` / `VersusRace`). |
| `SpinService` | Rate-limited free wheel RNG (`SpinOdds`), grants rolled part via `InventoryService`, fires `SpinResult`. |
| `BeltService` | Server-wide Special Belt spawner (`6s` tick, `30s` lifetime), atomic zero-yield `BuyBeltItem`, broadcasts `BeltSnapshot`/`Spawned`/`Removed`. |
| `HubService` | Builds Hub plaza, 4 stations, Distance Track, Race Track, and registers `PhysicsService` collision groups on boot. |
| `VehicleService` | Builds & spawns car `Model` via `CarBuilder`, binds `Chassis` network ownership, cleans up cars safely. |
| `AntiExploitService` | Polls active car positions (`0.25s`), checks speed/teleport/duration envelopes, triggers strikes or aborts invalid runs. |
| `DistanceTestService` | Solo Distance Test lifecycle, computes validated distance & `LuckPoints` gain on `BestDistance` beats. |
| `RaceService` | Race queue (`2–4` players), `15s` countdown / instant 4-player start, `3s` grid lock, finish detection, `30s` grace timer, placement payouts, disconnect safety. |

### Client Controllers (`src/client/Controllers/`)
| Module | Responsibility |
| :--- | :--- |
| `StateController` | Holds all Fusion reactive `Value` state atoms; listens to `ProfileSnapshot`, `ProfileDelta`, `Belt*`, `Race*`, `Distance*`. |
| `InputController` | Unified Keyboard / Touch / Gamepad abstraction, tracks active input device for button glyph hints, enforces modal gamepad focus. |
| `SpinController` | Opens/closes Spin Modal, sends `RequestSpin`, animates wheel rotation to land on server's exact slice. |
| `BeltController` | Renders client-side belt models (`RenderStepped` interpolation from `SpawnTime`), updates `BillboardGui`s & `ProximityPrompt`s. |
| `GarageController` | Manages Garage Modal, live 3D `ViewportFrame` car preview via `CarBuilder`, stat comparison deltas, sends `RequestEquipPart`. |
| `DrivingController` | Runs client-owned Raycast + `LinearVelocity` + `AlignOrientation` driving loop, Booster timer, visual wheel spin, fuel countdown, reports run stop / boost FX. |
| `HudController` | Mounts Fusion root `ScreenGui`s (`HubHud`, `SpinModal`, `GarageModal`, `DrivingHud`, `SummaryModal`) and toast queue. |

### Dependency Graph & Boot Sequence

```mermaid
flowchart TD
    MainS["Main.server.luau"] --> HubS["HubService (World + CollisionGroups)"]
    MainS --> DataS["DataService (ProfileStore)"]
    DataS --> InvS["InventoryService"]
    InvS --> SpinS["SpinService"]
    InvS --> BeltS["BeltService"]
    InvS --> VehS["VehicleService"]
    VehS --> AntiS["AntiExploitService"]
    AntiS --> DistS["DistanceTestService"]
    AntiS --> RaceS["RaceService"]
```

- **Strict Rule:** Dependencies flow strictly downward (`Init()` wires references; `Start()` binds remotes, loops, and `Players.PlayerAdded`). No circular `require` calls.

---

## 4. Typed Signals (`src/shared/Signal.luau`)

Custom zero-dependency `--!strict` Signal implementation supporting:
- `export type Connection = { Connected: boolean, Disconnect: (self: Connection) -> () }`
- `export type Signal<T...> = { Connect: (self: Signal<T...>, fn: (T...) -> ()) -> Connection, Once: (self: Signal<T...>, fn: (T...) -> ()) -> Connection, Fire: (self: Signal<T...>, T...) -> (), Wait: (self: Signal<T...>) -> T..., DisconnectAll: (self: Signal<T...>) -> () }`
- Used internally between services (e.g., `DataService.ProfileLoaded`, `InventoryService.LoadoutChanged`, `DistanceTestService.RunEnded`, `RaceService.RaceFinished`) and controllers (`InputController.DeviceChanged`).

---

## 5. Complete Remote Contract Registry (`ReplicatedStorage.Remotes`)

All RemoteEvents are created by the server in `Remotes.InitServer()` before clients load.

### 5.1 Client → Server Intents

| Remote Name | Payload Type | Rate Limit | Server Validation Rules | Error Codes |
| :--- | :--- | :---: | :--- | :--- |
| `RequestSpin` | `nil` (empty) | `0.5s` | Profile loaded; not in active run (`Hub` state); rate limit ok. | `RATE_LIMITED`, `IN_ACTIVE_RUN` |
| `RequestBuyBeltItem` | `{ ItemId: string }` | `0.25s` | Payload is table & `ItemId` is string; item exists on belt; player within `12+4` studs of item world pos (grace for lag); `Coins >= price`. | `INVALID_PAYLOAD`, `RATE_LIMITED`, `ITEM_UNAVAILABLE`, `TOO_FAR`, `INSUFFICIENT_COINS` |
| `RequestEquipPart` | `{ Slot: Slot, PartId: string }` | `0.15s` | Valid `Slot` enum; `PartId` exists in `PartCatalog`; part matches `Slot`; player owns `PartId`; player not in active run. | `INVALID_PAYLOAD`, `RATE_LIMITED`, `PART_NOT_OWNED`, `WRONG_SLOT`, `IN_ACTIVE_RUN` |
| `RequestStartDistanceTest` | `nil` | `1.0s` | Profile loaded; currently in `Hub` (not queued or racing); near Distance Pad (`<= 24` studs). | `RATE_LIMITED`, `IN_ACTIVE_RUN`, `TOO_FAR` |
| `RequestAbortRun` | `nil` | `0.5s` | Player currently in `DistanceTest` or `VersusRace`. | `RATE_LIMITED`, `NOT_IN_RUN` |
| `RequestToggleRaceQueue` | `{ Join: boolean }` | `0.5s` | `Join` is boolean; if joining: in `Hub`, near Queue Pad (`<= 28` studs), race not in `GridLock`/`Racing`. | `INVALID_PAYLOAD`, `RATE_LIMITED`, `IN_ACTIVE_RUN`, `TOO_FAR`, `QUEUE_FULL` |
| `NotifyBoostActivated` | `nil` | `Booster.Cooldown` | Player in active run; `Fuel > 0`; server cooldown elapsed. Used for server speed-envelope tolerance + FX sync. | (Silently ignored if invalid) |
| `NotifyRunStopped` | `nil` | `1.0s` | Player in `DistanceTest`; server verifies `Fuel <= 0` (or elapsed >= `MaxFuelSeconds * 0.95`) and speed near 0. | (Server falls back to Fuel timer if spoofed early) |

### 5.2 Server → Client Events

| Remote Name | Payload Type | Purpose |
| :--- | :--- | :--- |
| `ProfileSnapshot` | `PlayerProfileData` | Full initial state sent once `ProfileStore` finishes loading. |
| `ProfileDelta` | `{ Coins?: number, LuckPoints?: number, BestDistance?: number, UpdatedPart?: OwnedPartRecord, Equipped?: EquippedLoadout }` | Lightweight partial state updates after spin, buy, equip, or reward. |
| `SpinResult` | `{ Ok: boolean, Reason?: ErrorCode, PartId?: string, Slot?: Slot, Rarity?: NormalRarity, IsNew?: boolean, PreviousLevel?: number, NewLevel?: number, Copies?: number, CopiesNeeded?: number }` | Authoritative wheel result + level-up metadata for animation. |
| `BeltSnapshot` | `{ Items: { BeltItemSnapshot } }` | Current active items on the Special Belt sent to newly joined players. |
| `BeltItemSpawned` | `BeltItemSnapshot` (`{ ItemId, PartId, SpawnTime, Duration }`) | Replicated to all clients when a new item enters the belt. |
| `BeltItemRemoved` | `{ ItemId: string, Reason: "Purchased" \| "Expired", BuyerUserId?: number }` | Replicated immediately when bought or expired. |
| `PurchaseResult` | `{ Ok: boolean, Reason?: ErrorCode, ItemId: string, PartId?: string }` | Feedback to the attempting buyer for toast/UI celebration. |
| `DistanceTestState` | `{ Phase: "Running" \| "Ended" \| "Aborted", StartTime?: number, MaxFuelSeconds?: number, FinalDistance?: number, OldBest?: number, NewBest?: number, LuckGained?: number }` | Drives Distance Test HUD and post-run summary modal. |
| `RaceQueueState` | `{ Status: "Open" \| "Countdown" \| "InProgress", QueuedUserIds: { number }, CountdownEndsAt?: number }` | Updates Race Queue Pad `BillboardGui` and HUD pill. |
| `RaceState` | `{ Phase: "GridLock" \| "Racing" \| "GracePeriod" \| "Finished" \| "Aborted", GoTime?: number, GraceEndsAt?: number, Racers: { RacerStateEntry }, Results?: { RaceResultEntry } }` | Drives live Versus Race HUD, standings, `30s` grace countdown, and podium summary. |
| `ToastNotification` | `{ Kind: "Info" \| "Success" \| "Warning" \| "Error", Message: string }` | User-friendly localized/readable feedback banner. |
