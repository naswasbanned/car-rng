# 02 — Parts Catalog & Configuration Specification

All **40 car parts** (25 Normal + 15 Special) live in one shared data-driven module (`src/shared/Catalog/PartCatalog.luau`), and every tunable constant lives in `src/shared/Config/`. No gameplay formula should hardcode magic numbers inline.

---

## 1. Slots & Stat Identity

Every assembled car consists of **5 fixed slots** contributing to **4 core stats**:

| Slot | Primary Stat Focus | Secondary Stat Focus | Visual Anchor on Car Chassis |
| :--- | :--- | :--- | :--- |
| `Body` | `Fuel` (tank capacity), `Handling` | `TopSpeed` (aerodynamics) | Main chassis shell + cabin block |
| `Engine` | `TopSpeed`, `Acceleration` | — | Front/mid engine block + intake wedge |
| `Wheels` | `Handling`, `TopSpeed` | `Acceleration` | 4 wheel cylinders (FR, FL, RR, RL) |
| `Suspension` | `Handling` + bump stability | `Fuel` (rolling efficiency) | 4 visible strut/spring bars connecting chassis & wheel hubs |
| `Booster` | `Acceleration`, `TopSpeed` + Active Boost | — | Twin rear thruster nozzles + neon exhaust ring |

### Core Stats Summary
- **`TopSpeed`:** Controls peak cruising velocity (`studs/s`).
- **`Acceleration`:** Controls how quickly the car reaches `TopSpeed` and recovers from bumps/turns.
- **`Handling`:** Controls steering turn rate (`deg/s`) and lateral grip stability.
- **`Fuel`:** Controls tank capacity (run duration before coasting to a stop).

---

## 2. Rarity Palette & Visual Material Table

All placeholder visuals are built from Roblox `Part` primitives colored by rarity (`Color3`), paired with subtle material progression so rarities read clearly even without custom meshes.

| Rarity | Source | Spin Tier Index | Spin Weight | Belt Weight | Belt Price (Coins) | Color Hex | RGB | Material |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- | :--- | :--- |
| `Common` | Spin | `0` | `60` | — | — | `#9CA3AF` | `(156, 163, 175)` | `SmoothPlastic` |
| `Uncommon` | Spin | `1` | `25` | — | — | `#22C55E` | `(34, 197, 94)` | `SmoothPlastic` |
| `Rare` | Spin | `2` | `10` | — | — | `#3B82F6` | `(59, 130, 246)` | `SmoothPlastic` |
| `Epic` | Spin | `3` | `4` | — | — | `#A855F7` | `(168, 85, 247)` | `Metal` |
| `Legendary` | Spin | `4` | `1` | — | — | `#F59E0B` | `(245, 158, 11)` | `Metal` + `Neon` trim |
| `Special` | Belt | — | — | `70` | `500` | `#06B6D4` | `(6, 182, 212)` | `Glass` / `SmoothPlastic` |
| `Mythic` | Belt | — | — | `25` | `5,000` | `#F43F5E` | `(244, 63, 94)` | `Metal` + `Neon` trim |
| `Divine` | Belt | — | — | `5` | `50,000` | `#FDE047` | `(253, 224, 71)` | `Neon` / `ForceField` accent |

---

## 3. Complete 40-Part Data Catalog

### Design Curve Targets
- **Starter All-Common (Lv 1):** `TopSpeed = 65`, `Acceleration = 38`, `Handling = 42`, `Fuel = 40`. Comfortable, forgiving starter car (~20s Distance Test run, ~1,100–1,400 studs).
- **Max Normal All-Legendary (Lv 1 / Lv 10):**
  - Lv 1: `TopSpeed = 165`, `Acceleration = 100`, `Handling = 105`, `Fuel = 110`.
  - Lv 10 (`1.72×`): `TopSpeed ≈ 284`, `Acceleration ≈ 172`, `Handling ≈ 181`, `Fuel ≈ 189`.
- **Special Tier Positioning:**
  - `Special` sits roughly between `Rare` and `Epic` (early Coin upgrade at `500` Coins).
  - `Mythic` surpasses `Legendary` (`5,000` Coins).
  - `Divine` is the ultimate vertical-slice tier (`50,000` Coins); Lv 10 All-Divine reaches `TopSpeed ≈ 447` stat points, mapped through `DrivingConfig` speed curve up to a safe physics cap of `260 studs/s` (see [04-vehicle-physics-and-driving.md](04-vehicle-physics-and-driving.md)).

---

### 3.1 Normal Parts (25 Parts — Free Spin Only)

#### Slot: `Body` (Normal)
| Id | Display Name | Rarity | TopSpeed | Acceleration | Handling | Fuel | Primitive Geometry Recipe |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `body_common` | Boxy Sedan | `Common` | `10` | `6` | `10` | `18` | Block chassis `(6, 1.8, 12)` + cabin Block `(4.6, 1.4, 5.5)` |
| `body_uncommon` | Sport Coupe | `Uncommon` | `15` | `9` | `14` | `24` | Wedge front `(6, 1.6, 4)` + Block body `(6, 1.6, 8)` + low cabin |
| `body_rare` | Rally Hatch | `Rare` | `22` | `13` | `19` | `32` | Tapered Block + Wedge roof + rear spoiler bar `(6.2, 0.3, 1.2)` |
| `body_epic` | Aero GT | `Epic` | `30` | `18` | `25` | `40` | Sleek Wedge nose + low wide Block + dual wing pylons |
| `body_legendary` | Solar Hyperframe | `Legendary` | `40` | `24` | `32` | `50` | Sculpted triple-wedge chassis + neon canopy trim |

#### Slot: `Engine` (Normal)
| Id | Display Name | Rarity | TopSpeed | Acceleration | Handling | Fuel | Primitive Geometry Recipe |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `engine_common` | Inline-4 Scrap | `Common` | `16` | `12` | `2` | `6` | Compact Block `(2.4, 1.4, 2.6)` |
| `engine_uncommon` | Twin-Cam V6 | `Uncommon` | `24` | `18` | `3` | `8` | Block `(2.6, 1.5, 3)` + dual Cylinder headers |
| `engine_rare` | Turbocharged V8 | `Rare` | `34` | `25` | `4` | `10` | V-angled dual Blocks + Cylinder turbo snail |
| `engine_epic` | Twin-Turbo V10 | `Epic` | `46` | `34` | `6` | `12` | Wide engine Block + twin glowing Cylinder turbos |
| `engine_legendary` | Fusion V12 Core | `Legendary` | `60` | `44` | `8` | `15` | Ribbed Block + Neon core Cylinder + twin intake Wedges |

#### Slot: `Wheels` (Normal)
| Id | Display Name | Rarity | TopSpeed | Acceleration | Handling | Fuel | Primitive Geometry Recipe |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `wheels_common` | Steel Rollers | `Common` | `12` | `6` | `14` | `4` | 4× Cylinder `(1.1, 2.4, 2.4)` |
| `wheels_uncommon` | Street Treads | `Uncommon` | `16` | `9` | `20` | `5` | 4× wider Cylinder `(1.3, 2.5, 2.5)` + hubcap disc |
| `wheels_rare` | Grip Slicks | `Rare` | `22` | `13` | `27` | `6` | 4× wide Cylinder `(1.5, 2.6, 2.6)` + colored rim ring |
| `wheels_epic` | Carbon Alloys | `Epic` | `28` | `17` | `35` | `8` | 4× low-profile Cylinder + inset metallic hub |
| `wheels_legendary` | Apex Mag-Tires | `Legendary` | `35` | `22` | `44` | `10` | 4× wide Cylinder + Neon rim accent ring |

#### Slot: `Suspension` (Normal)
| Id | Display Name | Rarity | TopSpeed | Acceleration | Handling | Fuel | Primitive Geometry Recipe |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `suspension_common` | Leaf Springs | `Common` | `4` | `4` | `12` | `8` | 4× thin Block struts `(0.35, 1.2, 0.35)` |
| `suspension_uncommon` | Coil Struts | `Uncommon` | `6` | `6` | `18` | `11` | 4× Cylinder coil columns `(0.45, 1.3, 0.45)` |
| `suspension_rare` | Gas Shocks | `Rare` | `8` | `8` | `25` | `15` | 4× dual-tube Cylinder dampers |
| `suspension_epic` | Active Hydraulics | `Epic` | `11` | `11` | `33` | `20` | 4× heavy Cylinder piston + cross brace Block |
| `suspension_legendary` | Mag-Lev Dampers | `Legendary` | `14` | `14` | `42` | `25` | 4× Neon-ringed Cylinder floating struts |

#### Slot: `Booster` (Normal)
| Id | Display Name | Rarity | TopSpeed | Acceleration | Handling | Fuel | BoostStrength | BoostDuration | BoostCooldown | Primitive Geometry Recipe |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| `booster_common` | Spark Exhaust | `Common` | `8` | `10` | `4` | `4` | `25` | `1.5s` | `6.0s` | Single rear Cylinder `(1.0, 1.0, 1.4)` |
| `booster_uncommon` | Nitro Canister | `Uncommon` | `12` | `15` | `5` | `5` | `35` | `1.8s` | `5.5s` | Dual rear Cylinders `(0.8, 0.8, 1.6)` |
| `booster_rare` | Twin Afterburner | `Rare` | `16` | `21` | `6` | `6` | `48` | `2.0s` | `5.0s` | Dual flared Cylinders + Wedge cowling |
| `booster_epic` | Plasma Thruster | `Epic` | `22` | `28` | `8` | `8` | `62` | `2.3s` | `4.5s` | Wide thruster Block + twin Neon nozzles |
| `booster_legendary` | Starlight Jet | `Legendary` | `28` | `36` | `10` | `10` | `80` | `2.6s` | `4.0s` | Triple-nozzle jet pod + Neon core rings |

---

### 3.2 Special Parts (15 Parts — Shared Special Belt Only)

#### Slot: `Body` (Special)
| Id | Display Name | Rarity | Belt Price | TopSpeed | Acceleration | Handling | Fuel | Primitive Geometry Recipe |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| `body_special` | Prism Roadster | `Special` | `500` | `26` | `15` | `22` | `36` | Sharp Wedge nose + Glass-finish wide shell |
| `body_mythic` | Crimson Phantom | `Mythic` | `5,000` | `46` | `28` | `36` | `58` | Twin-fin aero hull + low Neon visor |
| `body_divine` | Celestia Sovereign | `Divine` | `50,000` | `64` | `40` | `48` | `78` | Sculpted halo wing + glowing golden trim shell |

#### Slot: `Engine` (Special)
| Id | Display Name | Rarity | Belt Price | TopSpeed | Acceleration | Handling | Fuel | Primitive Geometry Recipe |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| `engine_special` | Cryo Turbine | `Special` | `500` | `40` | `30` | `5` | `11` | Glass-cased Cylinder turbine + intake scoop |
| `engine_mythic` | Hellfire Reactor | `Mythic` | `5,000` | `68` | `52` | `10` | `18` | Twin crimson Neon cylinders + armored Block |
| `engine_divine` | Aether Singularity | `Divine` | `50,000` | `94` | `72` | `14` | `24` | Floating Neon Ball core inside framed Block |

#### Slot: `Wheels` (Special)
| Id | Display Name | Rarity | Belt Price | TopSpeed | Acceleration | Handling | Fuel | Primitive Geometry Recipe |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| `wheels_special` | Glaze Slicks | `Special` | `500` | `25` | `15` | `31` | `7` | 4× translucent-rim Cylinders |
| `wheels_mythic` | Razor Blades | `Mythic` | `5,000` | `40` | `26` | `50` | `12` | 4× deep-dish Cylinders + glowing spokes |
| `wheels_divine` | Halo Gyro-Wheels | `Divine` | `50,000` | `56` | `36` | `66` | `16` | 4× wide Cylinders + twin Neon halo rings |

#### Slot: `Suspension` (Special)
| Id | Display Name | Rarity | Belt Price | TopSpeed | Acceleration | Handling | Fuel | Primitive Geometry Recipe |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| `suspension_special` | Frost Dampers | `Special` | `500` | `10` | `10` | `29` | `18` | 4× Cyan-core Cylinder struts |
| `suspension_mythic` | Pulse Stabilizers | `Mythic` | `5,000` | `17` | `17` | `48` | `29` | 4× twin-piston Neon struts + stabilizer bar |
| `suspension_divine` | Zero-G Floaters | `Divine` | `50,000` | `24` | `24` | `64` | `40` | 4× golden Neon field struts |

#### Slot: `Booster` (Special)
| Id | Display Name | Rarity | Belt Price | TopSpeed | Acceleration | Handling | Fuel | BoostStrength | BoostDuration | BoostCooldown | Primitive Geometry Recipe |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| `booster_special` | Ice-Jet Thruster | `Special` | `500` | `19` | `25` | `7` | `7` | `55` | `2.2s` | `4.8s` | Twin icy-cyan nozzles + finned pod |
| `booster_mythic` | Nova Surge | `Mythic` | `5,000` | `32` | `42` | `12` | `12` | `92` | `2.8s` | `3.8s` | Quad-barrel Neon afterburner cluster |
| `booster_divine` | Helios Warp Drive | `Divine` | `50,000` | `44` | `58` | `16` | `16` | `120` | `3.2s` | `3.2s` | Ringed golden warp emitter + dual exhaust cones |

---

## 4. Shared Config Modules (`src/shared/Config/`)

Every module below returns a frozen (`table.freeze`) `--!strict` table.

### `SpinConfig.luau`
| Key | Type | Default | Description |
| :--- | :--- | :---: | :--- |
| `RarityWeights` | `{ [NormalRarity]: number }` | `{ Common=60, Uncommon=25, Rare=10, Epic=4, Legendary=1 }` | Base spin weights at LuckLevel 0 |
| `RarityTierIndex` | `{ [NormalRarity]: number }` | `{ Common=0, Uncommon=1, Rare=2, Epic=3, Legendary=4 }` | Tier exponent factor in Luck formula |
| `LuckWeightScalePerLevel` | `number` | `0.05` | `+5%` weight per `LuckLevel * tierIndex` |
| `MaxLuckLevel` | `number` | `50` | Maximum effective LuckLevel |
| `LuckPointsPerSquare` | `number` | `10` | Divisor inside `sqrt(LuckPoints / X)` |
| `WheelAnimationSeconds` | `number` | `1.5` | Client spin animation duration |
| `SkipAvailableAfterSeconds` | `number` | `0.35` | Delay before player can tap to skip wheel anim |
| `RateLimitSeconds` | `number` | `0.5` | Minimum interval between server spin requests |

### `BeltConfig.luau`
| Key | Type | Default | Description |
| :--- | :--- | :---: | :--- |
| `RarityWeights` | `{ [SpecialRarity]: number }` | `{ Special=70, Mythic=25, Divine=5 }` | Belt spawn weights (unaffected by Luck) |
| `Prices` | `{ [SpecialRarity]: number }` | `{ Special=500, Mythic=5000, Divine=50000 }` | Coin cost per special rarity |
| `SpawnIntervalSeconds` | `number` | `6` | Seconds between belt item spawns |
| `TravelDurationSeconds` | `number` | `30` | Seconds from belt start to despawn |
| `BeltLengthStuds` | `number` | `75` | Physical length of the Hub belt conveyor |
| `MaxConcurrentItems` | `number` | `6` | Safety cap (`ceil(30 / 6) + 1`) |
| `BuyPromptDistance` | `number` | `12` | Max interaction distance (`ProximityPrompt` + server check) |
| `RateLimitSeconds` | `number` | `0.25` | Minimum interval between buy attempts per player |

### `LevelConfig.luau`
| Key | Type | Default | Description |
| :--- | :--- | :---: | :--- |
| `MaxLevel` | `number` | `10` | Maximum level any part can reach |
| `BaseCopiesPerLevel` | `number` | `1` | Copies for `N -> N+1` = `BaseCopiesPerLevel * N` |
| `StatBonusPerLevel` | `number` | `0.08` | `+8%` multiplier per level above 1 |

### `DrivingConfig.luau`
| Key | Type | Default | Description |
| :--- | :--- | :---: | :--- |
| `BaseTopSpeedStudsPerSec` | `number` | `45` | Minimum forward cruising speed baseline |
| `TopSpeedStatScale` | `number` | `0.78` | Studs/s added per `TopSpeed` stat point (soft-capped) |
| `HardMaxSpeedStudsPerSec` | `number` | `260` | Physics stability cap (before active Booster bonus) |
| `BoostMaxSpeedBonusCap` | `number` | `75` | Max extra studs/s added while Booster is active |
| `BaseAcceleration` | `number` | `28` | Baseline acceleration (studs/s²) |
| `AccelerationStatScale` | `number` | `1.15` | Accel added per `Acceleration` stat point |
| `BaseTurnRateDegPerSec` | `number` | `42` | Baseline steering turn rate |
| `HandlingTurnScale` | `number` | `0.65` | Turn rate deg/s added per `Handling` point (clamped at `125 deg/s`) |
| `BaseFuelSeconds` | `number` | `16` | Baseline run duration at `0` Fuel stat |
| `FuelSecondsPerStat` | `number` | `0.28` | Seconds added per `Fuel` stat point |
| `CoastingDrag` | `number` | `0.92` | Velocity damping factor per `0.1s` after Fuel hits 0 |
| `StopSpeedThreshold` | `number` | `1.5` | Speed (`studs/s`) below which coasting ends |
| `StopConfirmSeconds` | `number` | `0.5` | Time below threshold before ending Distance Test |
| `RideHeightStuds` | `number` | `2.6` | Target chassis raycast hover height |
| `SuspensionStiffness` | `number` | `140` | Vertical spring stiffness |
| `SuspensionDamping` | `number` | `22` | Vertical spring damping |
| `MaxPitchRollDeg` | `number` | `14` | Upright `AlignOrientation` clamp preventing flips |

### `DistanceConfig.luau`
| Key | Type | Default | Description |
| :--- | :--- | :---: | :--- |
| `StudsPerUnit` | `number` | `1` | `1` Distance Unit = `1` stud |
| `StudsPerLuckPoint` | `number` | `100` | `floor((newBest - oldBest) / 100)` |
| `TrackLengthStuds` | `number` | `25000` | Length of Distance Test track before safety turn/finish cap |
| `BumpIntervalStuds` | `number` | `450` | Spacing between mild bump strips |

### `RaceConfig.luau`
| Key | Type | Default | Description |
| :--- | :--- | :---: | :--- |
| `MinPlayers` | `number` | `2` | Minimum queued players to start countdown |
| `MaxPlayers` | `number` | `4` | Maximum racers per match (instant start when reached) |
| `CountdownSeconds` | `number` | `15` | Queue countdown for 2–3 players |
| `GridLockSeconds` | `number` | `3` | Pre-race `"3..2..1..GO!"` hold on starting grid |
| `TrackLengthStuds` | `number` | `3600` | Distance from start line to finish gantry |
| `FinishGraceSeconds` | `number` | `30` | Remaining time after 1st place crosses finish |
| `MaxRaceHardTimeoutSeconds` | `number` | `180` | Safety timeout if nobody finishes (e.g., all stall) |
| `CoinRewards` | `{ number }` | `{ 300, 200, 120, 80 }` | Coins by placement `1..4` |
| `LuckRewards` | `{ number }` | `{ 20, 14, 8, 4 }` | LuckPoints by placement `1..4` |

### `AntiExploitConfig.luau`
| Key | Type | Default | Description |
| :--- | :--- | :---: | :--- |
| `PositionSampleInterval` | `number` | `0.25` | Server polling interval for active car positions |
| `SpeedToleranceMultiplier` | `number` | `1.25` | Allowed overshoot above theoretical max speed |
| `LatencySlackStuds` | `number` | `18` | Flat per-interval network jitter buffer |
| `MaxSingleStepJumpStuds` | `number` | `140` | Hard teleport threshold per `0.25s` sample |
| `DurationToleranceMultiplier` | `number` | `1.20` | Max Fuel duration tolerance before clamping Distance Test |
| `CoastGraceSeconds` | `number` | `10` | Extra coasting time allowed after Fuel exhaustion |
| `ViolationsBeforeAbort` | `number` | `3` | Consecutive violations before cancelling a run safely |

### `HubConfig.luau`
| Key | Type | Default | Description |
| :--- | :--- | :---: | :--- |
| `HubOrigin` | `Vector3` | `Vector3.new(0, 0, 0)` | Center of Hub Plaza |
| `DistanceTrackOrigin` | `Vector3` | `Vector3.new(600, 0, 0)` | Start origin of Distance Test track (`+Z` direction) |
| `RaceTrackOrigin` | `Vector3` | `Vector3.new(-600, 0, 0)` | Start origin of Versus Race track (`+Z` direction) |
| `StarterCoins` | `number` | `0` | Initial coins for new profiles |
| `StarterLuckPoints` | `number` | `0` | Initial LuckPoints for new profiles |
| `StarterEquipped` | `{ [Slot]: string }` | All 5 `*_common` IDs | Guaranteed playable starter loadout |
