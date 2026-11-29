# Build a Car — What's Next (Action Plan for Windows Session)

Start here when resuming on Windows! Read [`progress.md`](./progress.md) first for full codebase context and rules.

---

## Priority 0 (Immediate): Connect Studio MCP & Clean Up Cloud Place

The user moved to **Windows** specifically so they can turn on **Roblox Studio's built-in MCP server** and work exclusively against their **Roblox Cloud Place** (no local `build.rbxl` workflow).

### 1. Connect Native Roblox Studio MCP (Windows)
- In Roblox Studio: **Assistant** (top right) → **`...`** → **Manage MCP Servers** → toggle **Enable Studio as MCP server** ON.
- Copy the generated Windows JSON config into Antigravity's `~/.gemini/config/mcp_config.json` (merge inside `"mcpServers"`).
- Verify the agent can inspect the live Cloud Place directly.

### 2. Inspect & Fix the Cloud Place Map via Studio MCP
The user reported leftover imported models sitting on the map in their Cloud Place (from running **Import 3D** on `f1_pitstop_roblox.glb` and `batch1_bodies.glb`–`batch5_boosters.glb`).

Using live Studio inspection + Rojo live sync (`rojo serve`):
1. **Clean up `Workspace` in the Cloud Place:**
   - Move `batch1_bodies`, `batch2_engines`, `batch3_wheels`, `batch4_suspensions`, and `batch5_boosters` out of `Workspace` into **`ReplicatedStorage.CarAssets`** (so their real cloud `MeshId`s & `TextureID`s stay intact!).
   - Move `F1_Pitstop` out of `Workspace` into **`ReplicatedStorage.WorldAssets`**.
   - Delete any duplicate/unused raw models or `Baseplate` sitting directly in `Workspace`.
2. **Switch `default.project.json` + Hub Garages to Cloud-Native Rojo Live Sync:**
   - **Important:** Over `rojo serve`, Rojo's Studio plugin cannot write `MeshPart.MeshId`. Verify right away in Studio whether `rojo serve` preserves or strips `MeshPart`s inside `ReplicatedStorage.CarAssets` and `Workspace.BuildACarWorld.Hub.PlayerGarages`:
     - If `rojo serve` strips `MeshId`s or warns on `MeshPart`s:
       - Remove the `.rbxm` paths under `ReplicatedStorage.CarAssets` in `default.project.json` (let the Cloud Place own `ReplicatedStorage.CarAssets` and `ReplicatedStorage.WorldAssets` untouched by Rojo!).
       - Replace the 40 `MeshPart`s in `world/BuildACarWorld.model.json`'s `PlayerGarages` with Rojo-safe anchor pads/markers, and have `HubService.Init()` (plus/or a one-time Studio MCP script for Edit Mode) clone `ReplicatedStorage.WorldAssets.F1_Pitstop` onto all 8 Garages (`scale = 2.4×`, `Anchored = true`, `ControlGlass` tinted, `StationSign` + `ProximityPrompt` + `TurntableAnchor` + spotlights attached).
3. **Visual Audit in Studio Play Solo (via Studio MCP / screenshots):**
   - Confirm `Lighting` (`Future`, Golden Hour, `Atmosphere`, `Sky`, `StadiumClouds`, `Bloom`, `ColorCorrection`, `SunRays`) looks crisp — adjust mood if user requests.
   - Confirm all **8 `F1_Pitstop` Garages** render cleanly with zero overlaps and live car showcase tires resting flush on `TurntableAnchor`.
   - Equip several Bodies, Engines, Wheels, Suspensions, and Boosters across rarities in Garage: verify all **40 3D models** align cleanly on the car (no floating wheels/boosters/engines, proper Left/Right wheel rim mirroring, `Glass`/`Neon` styling), inside the Garage `ViewportFrame`, on the **Special Belt** plinths, and during a live **Distance Test** run!
   - Fix any attachment offset or scale tweaks before moving to M6.

---

## Priority 1: Milestone 6 — Versus Race (2–4 Players)

Follow [`docs/04-driving-tracks-and-anti-exploit.md`](./docs/04-driving-tracks-and-anti-exploit.md) and [`docs/08-toolchain-testing-and-milestones.md`](./docs/08-toolchain-testing-and-milestones.md).

### Checklist
- [ ] **Shared Types (`src/shared/Types.luau`):** Add `RacePhase`, `RaceQueueStatePayload`, `RacerStateEntry`, `RaceResultEntry`, `RaceStatePayload`.
- [ ] **Pure Logic (`src/shared/Logic/RaceLogic.luau`) + Unit Tests (`tests/specs/RaceLogic.spec.luau`):**
  - Placement ranking (finish time ascending; DNF ranked behind finishers by furthest distance traveled).
  - Payout tables from `RaceConfig`: Coins `300 / 200 / 120 / 80`, LuckPoints `20 / 14 / 8 / 4`.
  - Edge cases: 2-player, 3-player, 4-player races, ties, DNF, mid-race disconnects.
- [ ] **Versus Race Track (`src/server/Services/TrackService.luau`):**
  - Build the `3,600`-stud **Versus Race Track** at `HubConfig.RaceTrackOrigin = Vector3.new(-600, 0, 0)` matching our polished `Asphalt` + `Concrete` FIA barrier + `DiamondPlate` bump strip + `Neon` gantry aesthetic.
  - 4-lane start grid (`>= 44` studs wide), drop-down start barrier (visual), straightaways + gentle curves/chicanes + bump strips + checkered finish gantry + `GetRaceStartCFrames()` & `GetRaceTrackBounds()`.
- [ ] **Race Server Service (`src/server/Services/RaceService.luau`) + `Main.server.luau`:**
  - Queue management via `RequestToggleRaceQueue`: `2–3` players starts `15s` countdown; `4` players starts immediately; drops below `2` cancels countdown.
  - Update `VersusRacePad` overhead `BillboardGui` with live `X/4` queue count & countdown.
  - Spawn all queued players onto the 4-lane start grid (non-colliding `Cars` group), lock movement for `3s` countdown (`3..2..1..GO!`), start race.
  - Poll progress & anti-exploit validation via `AntiExploitService` every `0.25s`, validate minimum finish time, trigger `30s` finish grace timer when 1st crosses the finish line, enforce `180s` hard timeout.
  - Award placement Coins & LuckPoints via `DataService`, handle mid-race `Humanoid.Died` and `BeforeProfileEnd` disconnects cleanly without soft-locking remaining racers, return everyone safely to Hub.
  - Wire `NotifyBoostActivated` and `RequestAbortRun` during Versus Race.
- [ ] **Client Race Controller & UI:**
  - `src/client/Controllers/RaceController.luau` reusing `DrivingController.BeginDrivingSession`, `EndDrivingSession`, and `SetGridLocked`!
  - Extend `DrivingHud.luau` for Versus Race mode: live `Place: 1st / N`, track progress bar, `3..2..1..GO!` grid-lock banner, `30s` finish grace timer countdown.
  - Add `RacePodiumModal.luau` (or extend `SummaryModal.luau`) showing 1st–4th standings, finish times / DNF, Coins & LuckPoints earned, and `BACK TO HUB`.
  - Add live queue status pill to `HubHud.luau` and wire `RaceQueue` prompt in `HudController.luau` (replacing the `"Versus Race unlocks in M6!"` placeholder toast) + `Main.client.luau`.
- [ ] **Verification & Studio Audit:**
  - Run all 5 CLI gates (`stylua`, `rojo sourcemap`, `selene`, `luau-lsp`, `lune run tests/run.luau`), commit & push.
  - Audit in Roblox Studio **Local Server (2–4 players)** via Studio Test tab: test queue join/leave, 2-player 15s countdown, 4-player instant start, non-colliding passing, 1st-place grace timer, mid-race disconnect, and persisted Coin/Luck payouts.

---

## Priority 2: Milestone 7 — Cross-Platform UX Polish, Hardening & Final README

- [ ] **Cross-Platform Input Audit:** Verify PC (Keyboard/Mouse), Mobile Touch (landscape/portrait safe areas, touch steering + Boost + prompt ergonomics), and Gamepad (focus order, `B`/Circle close, `LB`/`RB` slot tabs, stick steering + RT/A Boost) across Hub, Spin, Garage, Special Belt, Distance Test, and Versus Race.
- [ ] **Edge-Case & Perf Hardening:** Rapid button spam, mid-spin/mid-buy/mid-race disconnects, double-equip/buy races, verify mobile frame rate and clean zero-error Studio Output.
- [ ] **Root `README.md`:** Setup instructions (Rokit, Wally, Rojo 7.7.1, Cloud Place workflow), CLI test command (`lune run tests/run.luau`), architecture/module map, and where to tune every game parameter in `src/shared/Config/`.
- [ ] **Final Verification & Delivery:** All gates pass with `0 errors, 0 warnings`, zero leftover debug code, committed and pushed to `origin/main`.
