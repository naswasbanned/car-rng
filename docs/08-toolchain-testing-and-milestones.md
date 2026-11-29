# 08 — Toolchain Setup, Testing Strategy & Milestones

---

## 1. Host Environment Status & Setup Steps

### Observed Local Environment
During pre-implementation inspection on this Linux host:
- `/usr/bin/git` is installed.
- `~/.rokit/bin` is present in `$PATH`, but **`rokit`, `rojo`, `wally`, `stylua`, `selene`, `luau-lsp`, and `lune` are not yet installed**.

### Setup Commands (Executed in M0)
1. Install **Rokit** (toolchain manager):
   ```bash
   curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash
   ```
2. Install pinned toolchain binaries and Wally packages:
   ```bash
   rokit install
   wally install
   ```
3. Download Roblox type definitions for `luau-lsp` strict checking (if not bundled automatically):
   ```bash
   curl -sSfL -o globalTypes.d.luau https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/api-docs/en-us/globalTypes.d.luau
   ```
   *(If `luau-lsp` is unavailable through Rokit on the user's machine or cannot fetch `globalTypes.d.luau`, pause and inform the user explicitly per project rules.)*

---

## 2. Reference Configuration Blueprints

*(Documented as specs here; actual config files are created during **M0** after PRD approval.)*

### `rokit.toml`
```toml
[tools]
rojo = "rojo-rbx/rojo@7.4.4"
wally = "UpliftGames/wally@0.3.2"
stylua = "JohnnyMorganz/stylua@2.0.2"
selene = "Kampfkarren/selene@0.27.1"
luau-lsp = "JohnnyMorganz/luau-lsp@1.36.0"
lune = "lune-org/lune@0.8.9"
```

### `wally.toml` (Approved Packages Only)
```toml
[package]
name = "buildacar/vertical-slice"
version = "0.1.0"
registry = "https://github.com/UpliftGames/wally-index"
realm = "shared"

[dependencies]
Fusion = "elttob/fusion@0.3.0"
# ProfileStore = "..." (Resolved in M0; vendored under Packages/ProfileStore if absent from Wally)

[dev-dependencies]
Jest = "jsdotlua/jest@3.10.0"
JestGlobals = "jsdotlua/jest-globals@3.10.0"
```
> **Strict Package Constraint:** Zero additional Wally packages may be added beyond `Fusion`, `ProfileStore` (if on Wally), and `Jest` / `JestGlobals` without explicit user approval.

### `default.project.json`
```json
{
  "name": "BuildACar",
  "tree": {
    "$className": "DataModel",
    "ReplicatedStorage": {
      "Shared": { "$path": "src/shared" },
      "Packages": { "$path": "Packages" }
    },
    "ServerScriptService": {
      "Server": { "$path": "src/server" }
    },
    "StarterPlayer": {
      "StarterPlayerScripts": {
        "Client": { "$path": "src/client" }
      }
    }
  }
}
```

### `stylua.toml` & `selene.toml`
- `stylua.toml`: `column_width = 100`, `line_endings = "Unix"`, `indent_type = "Tabs"`, `indent_width = 4`, `quote_style = "AutoPreferDouble"`.
- `selene.toml`: `std = "roblox"` (with test runner exemptions scoped cleanly to `tests/`).

---

## 3. Verification Gate Commands

Run after every milestone (**M1–M7**) before advancing:

```bash
rokit install && wally install
rojo build -o build.rbxl
stylua --check src tests
selene src
luau-lsp analyze --definitions=globalTypes.d.luau --settings=.luau-lsp.json src
lune run tests/run.luau
```

---

## 4. Automated Unit Test Plan (Jest-Lua via Lune)

All pure shared modules in `src/shared/` avoid Roblox `Workspace`/`Players` dependencies so they execute deterministically from the CLI via `lune run tests/run.luau`:

| Test Suite | Key Test Cases & Assertions |
| :--- | :--- |
| **`SpinOdds.spec.luau`** | 1. **100,000 Seeded Spins (`LuckLevel = 0`):** Assert empirical rarity frequencies match `[0.60, 0.25, 0.10, 0.04, 0.01]` within `±0.006` tolerance, and each of the 5 slots hits `0.20 ± 0.006`.<br>2. **Luck Scaling (`LuckLevel = 25`, `50`):** Run 100,000 seeded spins and assert `Epic` and `Legendary` frequencies measurably exceed `LuckLevel 0` and match renormalized analytical weights within `±0.006`.<br>3. **`LuckPoints -> LuckLevel`:** Verify `0 -> 0`, `10 -> 1`, `1000 -> 10`, `25000 -> 50`, `100000 -> 50` (cap enforced), and `LuckHook.GetMultiplier` integration. |
| **`StatCalculator.spec.luau`** | 1. All-Common Lv 1 loadout equals exact sum of base stats.<br>2. Mixed levels (`Lv 1`, `Lv 5`, `Lv 10`) apply `1 + 0.08 * (Level - 1)` accurately.<br>3. Special/Mythic/Divine loadouts and Booster active stats (`BoostStrength` scales with level; `Duration`/`Cooldown` preserved). |
| **`Leveling.spec.luau`** | 1. `Lv 1 -> Lv 2` requires `1` copy; `Lv 9 -> Lv 10` requires `9` copies (45 cumulative extra copies).<br>2. Multi-copy batch grant rolls over properly across multiple levels.<br>3. Drops at `Lv 10` keep `Level == 10` and `Copies == 0`. |
| **`BeltLogic.spec.luau`** | 1. Belt rarity distribution (`70 / 25 / 5`) across 50,000 rolls is completely unaffected by `LuckLevel = 50`.<br>2. Pure purchase eligibility checks (`insufficient coins`, `missing item`, `valid purchase`) return exact expected outcomes. |

---

## 5. Manual Roblox Studio QA Matrix

### Play Solo Checks
- **Spin Flow:** Trigger Spin Station → spin 10+ times → verify wheel lands on exact server-rolled part, duplicates increment copies and trigger level-up, `Luck` odds table displays accurately.
- **Garage Flow:** Equip parts in all 5 slots → verify 3D `ViewportFrame` updates live → verify 4 stat bars change immediately.
- **Distance Test Flow:** Step on Distance Pad → verify auto-run, steer (`A/D`, Touch, Gamepad), Booster activation & cooldown, bump stability, coasting when Fuel hits 0, `LuckPoints` awarded *only* on `BestDistance` beat.
- **Persistence Check:** Leave Play Solo and rejoin → confirm `Coins`, `LuckPoints`, `BestDistance`, `OwnedParts`, and `Equipped` persist identically.
- **Mobile & Gamepad Emulator:** Test Touch controls on Phone preset and Gamepad navigation (`L1/R1`, `A`, `B`, `Thumbstick1`).

### Local Server Checks (2–4 Players)
- **Shared Belt Sync:** Confirm all 4 clients see identical parts at identical positions along the belt.
- **Atomic Buy Race:** Have 2 clients click Buy on the same belt item simultaneously → verify exactly 1 receives the part & loses Coins, the other receives `"ITEM_UNAVAILABLE"` with unchanged Coins.
- **Versus Race Flow:**
  - `2` players queue → `15s` countdown runs → race starts after `3s` grid lock.
  - `4` players queue → countdown skips immediately to `3s` grid lock.
  - Verify `Cars <-> Cars` non-collision.
  - Player 1 crosses finish → `30s` grace timer appears; remaining player(s) finishing vs timing out receive exact placement Coins (`300/200/120/80`) and Luck (`20/14/8/4`).
- **Mid-Run Disconnects:** Disconnect 1 player mid-Distance Test and 1 player mid-Versus Race → verify zero script errors, remaining racers finish normally, and disconnected player's prior data remains intact.

---

## 6. Implementation Milestones (M0–M7)

| Milestone | Scope | Exit Gate |
| :---: | :--- | :--- |
| **M0** | Bootstrap toolchain (`rokit.toml`, `wally.toml`, `default.project.json`, `stylua.toml`, `selene.toml`), resolve `Fusion`, `ProfileStore`, `Jest`. | `rokit install`, `wally install`, `rojo build`, `stylua`, `selene` succeed cleanly. |
| **M1** | `Types.luau`, `Signal.luau`, `Config/*`, `PartCatalog.luau` (40 parts), `SpinOdds`, `StatCalculator`, `Leveling`, `BeltLogic`, Jest-Lua unit tests. | All CLI Jest-Lua tests (incl. 100k spin test), `luau-lsp`, `selene`, `stylua` pass. |
| **M2** | `DataService` (`ProfileStore` + schema v1 + migrations), `InventoryService`, `SpinService`, `Remotes` validation & rate limiting. | Clean `rojo build`, static checks pass, profile & spin flow verified in Studio. |
| **M3** | `HubService` (plaza + 4 stations), `CarBuilder` (3D primitives), `SpinController`/`SpinModal`, `GarageController`/`GarageModal`, `HubHud`. | Play Solo test of Spin wheel animation, duplicate level-ups, and Garage 3D preview & live stats. |
| **M4** | `BeltService` (6s spawn, 30s travel, atomic buy) + `BeltController` (smooth client interpolation + `BillboardGui` + `ProximityPrompt`). | Local Server 2-player test confirms synced belt and atomic single-winner buy. |
| **M5** | `VehicleService`, `AntiExploitService`, `DistanceTestService`, `DrivingController` (Raycast + LinearVelocity + AlignOrientation), `DrivingHud`. | Play Solo Distance Test: auto-run, boost, fuel drain -> stop, Luck reward, anti-exploit active. |
| **M6** | `RaceService` (queue, 15s/4p start, 3s grid lock, 30s grace timer, placement payouts, disconnect safety) + Race HUD + Podium Modal. | Local Server 2–4 player Versus Race + mid-race disconnect tests pass. |
| **M7** | Touch & Gamepad polish, low-end mobile performance pass, edge-case hardening, complete `README.md`, final verification report. | All 13 acceptance criteria and every automated + Studio verification gate pass. |

---

## 7. Risk Register

| Risk | Likelihood | Impact | Mitigation |
| :--- | :---: | :---: | :--- |
| **Toolchain / `luau-lsp` missing on host** | High (observed) | Medium | Install via `rokit` in M0; if `luau-lsp` or Roblox definitions cannot be fetched, report exact blocker immediately. |
| **`ProfileStore` absent from Wally index** | Medium | Low | Explicitly permitted to vendor official `ProfileStore` module under `Packages/ProfileStore/` and document it. |
| **Mobile `30 FPS` physics instability at `260+ studs/s`** | Medium | High | Use `LinearVelocity` + `AlignOrientation` upright clamping + smooth raycast springs instead of physical wheels; cap `HardMaxSpeedStudsPerSec`. |
| **Laggy mobile clients tripping Anti-Exploit** | Medium | Medium | Include `LatencySlackStuds = 18`, `1.25×` speed envelope tolerance, and a `3`-strike window before aborting runs. |
| **Fusion `0.3.0` API drift vs `0.2.0`** | Low | Low | Pin exact Fusion version in `wally.toml` in M0 and verify all UI modules against `luau-lsp` strict checks. |
