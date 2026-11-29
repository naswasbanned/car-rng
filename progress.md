# Build a Car — Project Progress & Handoff Context

**Last updated:** 2026-11-30 (`main` @ `3cccf4d`)  
**Repository:** `https://github.com/naswasbanned/car-rng.git` (branch `main`)  
**Specs & Design Docs:** [`PRD.md`](./PRD.md) and [`docs/README.md`](./docs/README.md) (`docs/01`–`docs/08`, 0 TBDs)

---

## 1. Critical Workflow & User Preferences (Read First!)

1. **Cloud Place Workflow Only:** The user saved the Roblox Studio place to **Roblox Cloud** so they can work from anywhere. **Do NOT tell the user to open local `build.rbxl` anymore.** Treat this as a **Cloud Place synced via Rojo 7.7.1 (`rojo serve`)** + **Roblox Studio MCP**.
2. **Naming:** Call player car bays **"Garage"** (`Garage_1`–`Garage_8`), **not** "F1 Pit".
3. **Milestone Discipline:** Provide a **confirmation checklist** and clear **Roblox Studio audit steps** at the end of every milestone/task, and wait for user confirmation before starting the next milestone.
4. **Strict Code Quality Gates:**
   - `--!strict` at the top of every `.luau` file.
   - **Zero `:: any`** anywhere (only 3 commented `-- SAFETY:` casts exist in the entire repo, all inside `src/server/Services/DataService.luau` for untyped `ProfileStore`).
   - All tunable numbers live in `src/shared/Config/` — no magic numbers inline in logic.
   - **Approved Wally packages ONLY** (do not add packages without asking):
     - `elttob/fusion@0.3.0` (`Packages/`)
     - `lm-loleris/profilestore@1.0.3` (`ServerPackages/`, server-realm)
     - `jsdotlua/jest@3.10.0` + `jsdotlua/jest-globals@3.10.0` (`DevPackages/`)
   - **No monetization / Robux / gamepasses** (only `LuckHook.GetMultiplier` returning `1.0`).

---

## 2. Milestone Status

| Milestone | Scope | Status | Commit(s) |
| :--- | :--- | :--- | :--- |
| **Docs & PRD** | `PRD.md` + `docs/01`–`08` | Done | `4537df5` |
| **M0 — Toolchain** | Rokit, Rojo `7.7.1`, Wally, StyLua, Selene, Luau-LSP `1.70.1`, Lune `0.8.9` | Done | `4537df5`, `347be80` |
| **M1 — Shared Core & Tests** | `Types`, `Signal`, `LuckHook`, 8 Configs, 40-part `PartCatalog`, pure Logic + Lune Jest runner | Done | `98d3e0e` |
| **M2 — Persistence & Spin** | 20 `Remotes`, `ProfileSchema`, `RateLimiter`, `DataService` (`ProfileStore`), `InventoryService`, `SpinService` | Done | `fc8fe2c` |
| **M3 — Hub, Garage & Spin UI** | Pre-rendered `BuildACarWorld`, 8 claimable `Garage_1..8`, `HubService`, `CarBuilder`, Fusion Hub/Spin/Garage UI (`ViewportFrame`) | Done | `42bc30c`, `87ccca7`, `d18719b` |
| **M4 — Special Part Belt** | `BeltService` (6s spawn, 30s travel, atomic zero-yield buy), `BeltController` (60 FPS synced plinths, billboards, prompts) | Done | `3e7f6c3` |
| **M5 — Driving & Distance Test** | `DrivingMath`, `TrackService` (25k-stud runway), `VehicleService`, `AntiExploitService`, `DistanceTestService`, `DrivingController` (hybrid Raycast hover + `LinearVelocity` + `AlignOrientation`), `DrivingHud`, `SummaryModal` | Done | `7895ca3` |
| **Visual Polish — Map & Lighting** | `Future` Lighting, Golden-Hour Sun, `Atmosphere`, `Sky`, `Clouds`, `Bloom`/`ColorCorrection`/`SunRays`, PBR `Asphalt`/`Concrete`/`Metal`/`Glass`/`Grass` Hub + 8 `F1_Pitstop` Garages + Grandstands + 8 Floodlight Masts + Distance Track polish | Done | `8446cd6`, `925fe2d` |
| **Visual Polish — 3D Car Assets** | 5 Blender-sculpted `.glb` packs (40/40 parts) + 5 Studio-imported `.rbxm` packs + `CarBuilder` 3D `MeshPart` loader & pivot alignment | Done *(needs Cloud Place cleanup/verify)* | `1d505e7`, `f5f5653`, `b58af52`, `3cccf4d` |
| **M6 — Versus Race (2–4p)** | Queue pad, countdown, 3,600-stud shared non-colliding race track, 30s grace timer, placement payouts, Race HUD + Podium | **Next** | — |
| **M7 — Polish & Final README** | Touch/Gamepad full audit, edge-case hardening, root `README.md`, final verification | Pending | — |

---

## 3. Current Codebase Map

### Shared (`src/shared/` → `ReplicatedStorage.Shared`)
- `Types.luau`, `Signal.luau`, `LuckHook.luau`, `Remotes.luau` (all 20 RemoteEvents)
- `Config/`: `SpinConfig`, `BeltConfig`, `LevelConfig`, `DrivingConfig`, `DistanceConfig`, `RaceConfig`, `AntiExploitConfig`, `HubConfig` (all frozen)
- `Catalog/PartCatalog.luau`: **40 parts** = 25 Normal Spin (5 slots × `Common`/`Uncommon`/`Rare`/`Epic`/`Legendary`) + 15 Special Belt (5 slots × `Special`/`Mythic`/`Divine`)
- `Logic/`:
  - `Leveling.luau` (`N -> N+1` needs `N` copies, cap 10, `+8%`/level)
  - `SpinOdds.luau` (LuckPoints -> LuckLevel cap 50, smooth rarity shift)
  - `StatCalculator.luau` (sums 5 equipped slots with level scaling -> `TopSpeed`, `Acceleration`, `Handling`, `Fuel`, `Boost*`)
  - `BeltLogic.luau` (70/25/5 Special/Mythic/Divine weights unaffected by Luck, prices `500/5,000/50,000`, atomic buy validation)
  - `ProfileSchema.luau` (`SchemaVersion = 1`, defaults, sanitizer, deep clone)
  - `DrivingMath.luau` (speed envelopes, boost multiplier, bump speed retention, fuel burn, `floor((newBest - oldBest) / 100)` `LuckPoints`)
  - `CarBuilder.luau` (loads real 3D `MeshPart` models from `ReplicatedStorage.CarAssets` with authored-pivot alignment, styles `*_Glass` as reflective `Glass` and `*_Glow` as `Neon`, welds to `Chassis`, builds scaled `BuildPartPreview` for Special Belt plinths, falls back gracefully if any asset is missing)

### Server (`src/server/` → `ServerScriptService.Server`)
- `Main.server.luau`
- `Services/`:
  - `RateLimiter.luau`, `DataService.luau` (`ProfileStore` session lock + autosave + `BeforeProfileEnd` signal), `InventoryService.luau`, `SpinService.luau`
  - `HubService.luau` (collision groups `Cars <-> Cars = false`, `Cars <-> Players = false`; auto-claims `Garage_1..8` with 8 livery colors; spawns/updates live 3D car on `TurntableAnchor` at `+1.8` studs; cleans up stray Workspace imports on startup; releases on leave)
  - `BeltService.luau` (spawns every `6s`, travels `30s`, `BeltSnapshot` on join, atomic zero-yield `AttemptPurchase`)
  - `TrackService.luau` (`25,000`-stud Distance Track at `X = +600`, `Asphalt` + `Concrete` guardrails + `DiamondPlate` bump strips every `450` studs + glowing `1,000`-stud marker arches; ready to add M6 Versus Race track at `HubConfig.RaceTrackOrigin = (-600, 0, 0)`)
  - `VehicleService.luau` (`CarBuilder` + `DriverSeat` + `LinearVelocity` + `AlignOrientation` + `VectorForce` hover rig, network ownership to driver, safe despawn + Hub teleport)
  - `AntiExploitService.luau` (`0.25s` polling of `Chassis.Position`, corridor/void/speed/teleport/fuel bounds, 3-strike safe abort)
  - `DistanceTestService.luau` (solo run lifecycle, `Humanoid.Died` & disconnect cleanup, server-authoritative distance -> `BestDistance` + `LuckPoints` payout)

### Client (`src/client/` → `StarterPlayerScripts.Client`)
- `Main.client.luau`
- `Controllers/`:
  - `StateController.luau`, `InputController.luau`, `SpinController.luau`, `GarageController.luau`, `BeltController.luau`, `HudController.luau`
  - `DrivingController.luau` — **already built to be reused by M6 Versus Race**, exposing `BeginDrivingSession`, `EndDrivingSession`, and `SetGridLocked(bool)`!
- `Controllers/UI/`: `Theme.luau`, `HubHud.luau`, `SpinModal.luau`, `GarageModal.luau` (live 3D `ViewportFrame` + stat hover deltas), `DrivingHud.luau`, `SummaryModal.luau`

### World & 3D Assets
- `default.project.json`: Maps `Workspace.Terrain.StadiumClouds`, `Workspace.BuildACarWorld`, `Lighting` (`Future` + Golden Hour + `Atmosphere` + `Sky` + `Bloom` + `ColorCorrection` + `SunRays`), `ReplicatedStorage.CarAssets` (currently pointing to the 5 `.rbxm` packs — see `whats-next.md` for Cloud Place live-sync note!), `Shared`, `Packages`, `Server`, `ServerPackages`, `Client`.
- `world/BuildACarWorld.model.json`: Pre-rendered Grand Prix Stadium Hub (`748` anchored parts/meshes, `22` local lights):
  - `PaddockFloor` (`Asphalt`) + `PaddockApron` (`Concrete`) + `HubSpawn` (`Z = 92`)
  - `SpecialBeltStation`: 116-stud central `DiamondPlate` + `Glass` conveyor (`Z = -58..+58`)
  - `PlayerGarages`: 8 spacious `Garage_1..8` (4 West at `X = -86`, 4 East at `X = +86`, `Z = -70, -23.5, +23.5, +70`), built from the 5 real `F1_Pitstop` `MeshPart`s scaled `2.4×`, with illuminated turntables, overhead car spotlights, and glowing team accents
  - `SpinStation` (South-West), `GarageStation` (South-East), `TrackEntrances` (`DistanceTestPad` North-West with 5 F1 start lights, `VersusRacePad` North-East with 4 grid boxes)
  - `StadiumCircuit`: 36-segment circular `Asphalt` racecar track (`radius = 192`), inner & outer kerbs, sealed barriers & glass catch fences, 8 towering floodlight masts, 4 tiered grandstands
- `assets/f1_pitstop_roblox.glb` & `assets/f1_pitstop.rbxm` (the user's F1 garage 3D model)
- `assets/cars/`: All 5 Blender-sculpted `.glb` packs AND Studio-imported `.rbxm` packs (40/40 car models, 86 car `MeshPart`s + 40 garage `MeshPart`s = 126 total):
  - `batch1_bodies.glb` / `.rbxm` (8 Bodies)
  - `batch2_engines.glb` / `.rbxm` (8 Engines)
  - `batch3_wheels.glb` / `.rbxm` (8 Wheels)
  - `batch4_suspensions.glb` / `.rbxm` (8 Suspensions)
  - `batch5_boosters.glb` / `.rbxm` (8 Boosters)

### Tests (`tests/`)
- `tests/run.luau`: Lune CLI runner (`@lune/roblox` + `@lune/luau` + real `jsdotlua/expect` + Xoshiro128++ `Random` shim).
- `tests/specs/`: `Catalog`, `SpinOdds` (100k spins at Lv 0/25/50), `StatCalculator`, `Leveling`, `BeltLogic`, `Signal`, `ProfileSchema`, `DrivingMath`.
- **Current test status:** **`27 passed, 0 failed`** (`0 errors, 0 warnings` on `stylua`, `selene`, `luau-lsp`, `rojo build`).

---

## 4. Windows Setup & Verification Commands (Fresh Pull)

After pulling on Windows:
```powershell
rokit install
wally install
# Download Roblox API definitions for luau-lsp (gitignored):
Invoke-WebRequest -Uri "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau" -OutFile "globalTypes.d.luau"
```

Standard verification gates (run after every milestone):
```powershell
stylua --check src tests
rojo sourcemap default.project.json -o sourcemap.json
selene src
luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json --ignore="Packages/**" --ignore="ServerPackages/**" --ignore="DevPackages/**" src
lune run tests/run.luau
```

Live-syncing into the Roblox Cloud Place:
```powershell
rojo serve
```
*(Connect using Roblox Studio's **Rojo 7.7.1** plugin.)*

---

## 5. Known Gotchas Already Solved (Don't Repeat!)

- **Rojo Version:** User's Studio plugin is **Rojo `7.7.1`** (`rokit.toml` is pinned to `rojo-rbx/rojo@7.7.1`). Older Rojo CLI throws `attempt to index number with 'protocolVersion'`.
- **Luau-LSP Old Solver Quirks (`1.70.1`):**
  - Explicitly annotate union-string locals (`local slot: Types.Slot = ...`) so they don't widen to `string`.
  - Omit `: Fusion.Use` / `: Fusion.Value<T>` on `scope:Computed(function(use) ... end)` (Wally's `Fusion.lua` shim doesn't re-export types); type `innerScope: typeof(StateController.Scope)` in `ForValues`.
  - Cast the first item `:: unknown` (never `:: any`) in heterogeneous Fusion `[Children]` tables.
  - Use static `require(...)` paths, not `WaitForChild` casts, so `luau-lsp` resolves types.
- **Car Orientation:** `CarBuilder` faces `-Z` locally; tracks run along `+Z`, so spawned cars rotate yaw by `math.pi`.
- **Rojo Live Sync + `MeshPart.MeshId`:** Roblox Studio plugins cannot directly assign `MeshPart.MeshId` over `rojo serve`. See `whats-next.md` Priority #0 for how to keep Cloud Place `MeshPart`s intact!
