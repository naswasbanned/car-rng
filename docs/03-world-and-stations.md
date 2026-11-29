# 03 — World Design, Hub Stations & Performance Budget

All game zones live inside **one Roblox place** (zero `TeleportService` transitions). World geometry is cleanly separated along the `X` axis so Hub players, Distance Test runners, and Versus Racers never interfere visually or physically.

---

## 1. Single-Place Spatial Topology

```mermaid
flowchart LR
    RaceTrack["Versus Race Track (X = -600, Z = 0 -> +3,600)"]
    Hub["Hub Plaza (X = 0, Z = 0, Radius ~120 studs)"]
    DistTrack["Distance Test Track (X = +600, Z = 0 -> +25,000)"]

    Hub <-->|"Queue Launch / Return"| RaceTrack
    Hub <-->|"Solo Launch / Return"| DistTrack
```

- **Hub Plaza (`0, 0, 0`):** Circular/octagonal open courtyard (`~240 × 240` studs) with clear sightlines from the central `SpawnLocation` to all 4 stations.
- **Distance Test Track (`+600, 0, 0` → `+600, 0, +25,000`):** Isolated `600` studs east of the Hub, running straight/gently undulating along `+Z`. Multiple solo testers spawn simultaneously at the same start pad with `Cars <-> Cars` collisions disabled.
- **Versus Race Track (`-600, 0, 0` → `-600, 0, +3,600`):** Isolated `600` studs west of the Hub, running along `+Z` with wide sweeping curves and a 4-lane grid.

---

## 2. Hub Area & Four Interactive Stations

All Hub stations use `ProximityPrompt` (works natively with keyboard `E`, mobile tap, and console `X`/`Square`) plus clear floor pads and overhead signage.

### 2.1 Spin Station (North-West Quadrant)
- **Visual Landmark:** Tall rotating/upright wheel display built from colored primitive wedges corresponding to the 5 normal rarities, flanked by a neon arch.
- **Trigger:** `ProximityPrompt` ("Spin Free Wheel" — `MaxActivationDistance = 10`, `HoldDuration = 0`).
- **Behavior:** Opens the Spin Station Fusion modal (`SpinController`). The wheel plays its server-synced animation when the player triggers **FREE SPIN**.

### 2.2 Special Belt Station (North-East Quadrant)
- **Visual Landmark:** Elevated conveyor track (`75` studs long, `10` studs wide, waist-high deck) with animated scrolling chevron stripes and entry/exit portals.
- **Server / Client Sync Architecture:**
  - Server spawns a belt item record `{ ItemId, PartId, SpawnTime, Duration = 30 }` every `6s` and replicates `BeltItemSpawned` (or `BeltSnapshot` on join).
  - **Smooth 60 FPS Client Motion:** Clients compute each item's world `CFrame` locally on `RenderStepped` using `alpha = math.clamp((Workspace:GetServerTimeNow() - item.SpawnTime) / item.Duration, 0, 1)` along the belt's start-to-end vector. Zero per-frame physics/CFrame network replication is needed!
  - **Item Presentation:** Each item spawns as its procedural primitive part model slowly rotating on a plinth, carrying:
    - `BillboardGui` (`MaxDistance = 45`): Part Display Name, Rarity badge (`SPECIAL` / `MYTHIC` / `DIVINE`), Coin Price (`500` / `5,000` / `50,000`), and 2–3 top stat icons (`+46 SPD`, `+58 FUEL`).
    - `ProximityPrompt` (`ActionText = "Buy"`, `ObjectText = "<Name> (<Price> Coins)"`, `MaxActivationDistance = 12`).
  - **Despawn:** When `alpha >= 1` (`30s` elapsed) or upon purchase, the item disappears cleanly for all clients.

### 2.3 Garage Station (South-West Quadrant)
- **Visual Landmark:** Elevated turntable pad showing a miniature holographic/primitive car silhouette + overhead `"GARAGE"` sign.
- **Trigger:** `ProximityPrompt` ("Open Garage") **plus** a persistent HUD `"Garage"` button available while idle in the Hub.
- **Behavior:** Opens the 5-slot Garage Fusion modal (`GarageController`).

### 2.4 Track Entrances (South-East Quadrant)
Two clearly color-coded portals side-by-side:
1. **Distance Test Pad (Solo — Cyan/Blue):**
   - `ProximityPrompt` ("Start Distance Test") or step-on zone confirmation.
   - Immediately spawns the player's assembled car at `DistanceTrackOrigin` (`+600, 3, 0`) and begins the solo run.
2. **Versus Race Queue Pad (Multiplayer — Gold/Red):**
   - Walk onto the glowing floor zone (or trigger `ProximityPrompt` "Join / Leave Race Queue").
   - Overhead `BillboardGui` displays live status: `"QUEUE: 2 / 4"`, `"STARTING IN 12s..."`, or `"RACE IN PROGRESS — WAIT OR NEXT LOBBY"`.
   - At `2–3` players: `15s` countdown begins. At `4` players: starts immediately.

---

## 3. Track Designs

### 3.1 Distance Test Track (`25,000` Studs)
- **Corridor Dimensions:** `60` studs wide (`X: 570..630`), `25,000` studs long (`Z: 0..25,000`), bounded by continuous low-friction angled side guardrails (`Height = 6` studs).
- **Road Features:**
  - Smooth flat segments interspersed with mild speed-bump strips every `450` studs (`0.6`-stud tall bevelled strips) so **Suspension** stat differences produce noticeable speed retention and stability.
  - Distance marker gantries/signs every `500` studs (`500`, `1000`, `1500`, ...).
  - Invisible void safety catch-floor beneath the track (`Y = -20`) that cleanly aborts/returns any out-of-bounds vehicle.
- **Instancing Optimization:** Generated at server startup (or streamed in modular `500`-stud road chunks) using minimal `Part` counts (`~3–4` parts per `500`-stud chunk = `< 200` parts total for the entire `25,000`-stud runway!).

### 3.2 Versus Race Track (`3,600` Studs)
- **Start Grid (`Z = 0`):** `4` side-by-side lanes (`Lane X` offsets: `-15, -5, +5, +15` relative to `RaceTrackOrigin.X = -600`), with a translucent red start barrier that drops on `"GO!"`.
- **Course Profile (`Z = 0 -> 3,600`):**
  - `0 – 800`: Launch straightaway with 1 mild bump strip.
  - `800 – 1,800`: Gentle S-curve sweepers (`±45` studs lateral offset, wide `50`-stud roadbed) rewarding **Handling** while staying effortless on mobile touch controls.
  - `1,800 – 2,600`: Double bump-strip chicane rewarding **Suspension** + **Acceleration**.
  - `2,600 – 3,600`: Long final sprint ideal for saving a **Booster** burst across the checkered finish gantry (`Z = 3,600`).

---

## 4. Collision Groups (`PhysicsService`)

Registered once on server startup by `HubService` / `VehicleService`:

| Group | `Players` | `Cars` | `Track` | `Guardrails` | `HubWorld` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **`Players`** | `true` | `false` | `true` | `true` | `true` |
| **`Cars`** | `false` | **`false`** | `true` | `true` | `false` |
| **`Track`** | `true` | `true` | `false` | `false` | `false` |
| **`Guardrails`** | `true` | `true` | `false` | `false` | `false` |
| **`HubWorld`** | `true` | `false` | `false` | `false` | `false` |

- **Key Guarantees:**
  - `Cars <-> Cars = false`: Racers and Distance Testers never bump, block, or physics-glitch each other.
  - `Cars <-> Players = false`: A spawned car never flings walking characters.
  - Every `BasePart` inside a player's `Character` is assigned `CollisionGroup = "Players"` on `CharacterAdded`.

---

## 5. Procedural Placeholder Car Assembly & Mobile Performance Budget

Because custom imported meshes are out of scope, `CarBuilder.luau` constructs each car deterministically from its 5 equipped catalog parts:

1. **Physics Root (`Chassis`):** Single invisible/low-profile `Part` (`Size = (6, 1.5, 11)`, `CanCollide = true`, `CollisionGroup = "Cars"`, `Massless = false`). All driving constraints (`LinearVelocity`, `AlignOrientation`) attach here.
2. **Visual Parts (8–14 Primitives Max):**
   - `Body`, `Engine`, `Wheels` (4×), `Suspension` (4×), and `Booster` primitives welded to `Chassis` via `WeldConstraint`.
   - Every visual primitive sets `CanCollide = false`, `Massless = true`, `CastShadow = false` (except main Body), `CollisionGroup = "Cars"`.
   - Colors and `Enum.Material` come straight from the part's rarity in `PartCatalog`.

### Low-End Mobile Performance Budget

| Budget Category | Target Limit | Notes |
| :--- | :---: | :--- |
| **Parts per Car** | `<= 15` `BasePart`s | Only `1` colliding physics `Chassis` |
| **Hub World Parts** | `<= 150` `BasePart`s | Clean primitive architecture, zero unions |
| **Distance + Race Track Parts** | `<= 350` `BasePart`s | Long `500`-stud road segments, minimal markers |
| **Lighting Technology** | `ShadowMap` or `Voxel` | Avoid `Future` lighting; `GlobalShadows = true` with `CastShadow = false` on small parts |
| **ParticleEmitters** | `<= 2` per active car | Lightweight low-rate Booster exhaust trail only while boosting |
| **Target Client Framerate** | `60 FPS` PC / `30–60 FPS` low-end mobile | Zero per-frame instance allocation during driving |
