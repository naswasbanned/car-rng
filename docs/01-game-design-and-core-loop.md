# 01 — Game Design & Core Loop

This document defines the player experience, dual progression economy, and exact mathematical formulas governing RNG, part leveling, car stats, and rewards. All numeric constants map directly to shared config modules specified in [02-parts-catalog-and-config.md](02-parts-catalog-and-config.md).

---

## 1. First-Time User Experience (FTUE — First 60 Seconds)

1. **Spawn & Orientation:** Player spawns in the center of the Hub Plaza facing the glowing **Spin Station** and **Garage** pad. Their starter profile already owns and equips **5× Level 1 `Common` parts** (`body_common`, `engine_common`, `wheels_common`, `suspension_common`, `booster_common`), `0` Coins, and `0` LuckPoints—allowing immediate driving with zero dead-end setup.
2. **First Free Spin (~10s):** Player walks up to the Spin Station (or taps the Spin prompt), hits **FREE SPIN**, watches the 1.5-second wheel spin land on a server-rolled part, and either unlocks a higher-rarity part (`Uncommon`–`Legendary`) or stacks a duplicate toward Level 2 (`1` extra copy immediately levels a Level 1 part to Level 2!).
3. **First Equip (~20s):** Player opens the **Garage**, equips their newly upgraded/rare part, and sees their car's 3D preview and 4 live stat bars jump upward.
4. **First Distance Test (~35s):** Player steps onto the **Distance Test** pad, auto-accelerates down the test runway while steering and tapping **Boost**, runs until Fuel empties, beats `BestDistance` (`0 -> ~1,200+`), and earns their first `LuckPoints`.
5. **First Versus Race & Belt Goal (~60s+):** Player joins the **Versus Race** queue pad (`2–4` players), earns `80–300` Coins + bonus LuckPoints, and eyes a `500`-Coin `Special` part gliding along the shared **Special Belt**.

---

## 2. Core Loop & Dual Progression Tracks

**Build a Car** balances two complementary progression loops so solo grinders and competitive racers both move forward:

- **Track A — The Luck Loop (Free RNG Scaling):**
  - Driving in **Distance Test** beats `BestDistance` → awards `LuckPoints` (`floor((newBest - oldBest) / 100)`).
  - Higher `LuckPoints` raise `LuckLevel` (up to `50`).
  - Higher `LuckLevel` permanently shifts the **Free Spin Wheel** away from `Common` and toward `Rare`, `Epic`, and `Legendary` parts.
  - Duplicate drops level up parts (`+8%` stats per level, up to Level `10`), enabling even farther Distance Tests.
- **Track B — The Coin Loop (Deterministic Power):**
  - Competing in **Versus Races** (`2–4` players) awards **Coins** (`300 / 200 / 120 / 80`) plus a small amount of `LuckPoints` (`20 / 14 / 8 / 4`).
  - Coins buy `Special`, `Mythic`, and `Divine` parts off the shared **Special Belt** (`500 / 5,000 / 50,000` Coins).
  - Special parts carry higher base stats than Normal parts, fueling faster Versus Race times and longer Distance Tests.

---

## 3. Exact Math & Probability Tables

### 3.1 LuckPoints → LuckLevel Conversion

$$\text{LuckLevel} = \min\left(50,\; \left\lfloor \sqrt{\frac{\text{LuckPoints}}{10}} \right\rfloor\right)$$

In Luau (`SpinConfig` defaults: `MaxLuckLevel = 50`, `LuckPointsPerSquare = 10`):

```lua
--!strict
local baseLuckLevel = math.min(SpinConfig.MaxLuckLevel, math.floor(math.sqrt(math.max(0, luckPoints) / SpinConfig.LuckPointsPerSquare)))
local effectiveLuckLevel = math.min(SpinConfig.MaxLuckLevel, math.floor(baseLuckLevel * LuckHook.GetMultiplier(player)))
```

| `LuckPoints` Threshold | `LuckLevel` | Typical Source Milestone |
| :---: | :---: | :--- |
| `0` – `9` | **0** | Starting state |
| `10` | **1** | First Distance Test (`1,000+` studs) |
| `250` | **5** | Early Normal upgrades + a few Versus Races |
| `1,000` | **10** | Mid-tier Normal build (`Rare`/`Epic` parts) |
| `4,000` | **20** | `Special` / `Legendary` build |
| `6,250` | **25** | Halfway to Luck cap |
| `9,000` | **30** | `Mythic` build |
| `25,000+` | **50 (Cap)** | Endgame `Mythic` / `Divine` build |

### 3.2 Future Luck Multiplier Hook (Non-Monetized)

A dedicated pure module `LuckHook.luau` exposes:
- `LuckHook.GetMultiplier(player: Player): number` — returns `1.0` unconditionally in the vertical slice.
- **Constraint Check:** No Robux, Developer Products, Gamepasses, or shop UI are wired to this hook. It exists purely as a clean extension point.

### 3.3 Free Spin Wheel Algorithm

Each free spin executes strictly on the server in two independent steps:

1. **Step 1 — Slot Roll (Uniform):** Pick 1 of the 5 slots (`Body`, `Engine`, `Wheels`, `Suspension`, `Booster`) with equal `20%` (`1/5`) probability.
2. **Step 2 — Rarity Roll (Luck-Weighted):** Compute adjusted weight for each Normal rarity $r$ with tier index $t(r) \in \{0, 1, 2, 3, 4\}$:

$$W(r) = W_{\text{base}}(r) \times \left(1 + 0.05 \times \text{EffectiveLuckLevel} \times t(r)\right)$$

$$P(r) = \frac{W(r)}{\sum_{k} W(k)}$$

3. **Step 3 — Grant Part:** Select the catalog part matching `(Slot, Rarity)` and apply duplicate/level-up rules.

#### Pre-Computed Rarity Probability Table

| Rarity | Tier Index ($t$) | Base Weight | Lv 0 Odds | Lv 10 Odds | Lv 25 Odds | Lv 50 Odds (Cap) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Common** | `0` | `60` | `60.00%` | `45.98%` | `34.04%` | `23.76%` |
| **Uncommon** | `1` | `25` | `25.00%` | `28.74%` | `31.91%` | `34.65%` |
| **Rare** | `2` | `10` | `10.00%` | `15.33%` | `19.86%` | `23.76%` |
| **Epic** | `3` | `4` | `4.00%` | `7.66%` | `10.78%` | `13.47%` |
| **Legendary** | `4` | `1` | `1.00%` | `2.30%` | `3.40%` | `4.36%` |
| **Total Weight** | — | `100.00` | `100.00` | `130.50` | `176.25` | `252.50` |

> At Luck Level 50, `Legendary` odds increase **4.36×** (`1.00% -> 4.36%`) and `Epic` odds increase **3.37×** (`4.00% -> 13.47%`).

### 3.4 Duplicate Stacking & Level-Up Curve

- Every owned part stores `{ Id: string, Level: number, Copies: number }`.
- First acquisition creates `{ Id = partId, Level = 1, Copies = 0 }`.
- Subsequent acquisitions of the same `partId` increment `Copies` by `1` (or `amount` for batched grants).
- **Level-Up Threshold:** Advancing from `Level N` to `Level N + 1` requires **`N` copies** (`LevelConfig.BaseCopiesPerLevel * N`, default `1 * N`).
- **Level Cap:** `10` (`LevelConfig.MaxLevel = 10`).
- **Overflow Rollover:** If multiple copies are added at once (or after config tuning), excess copies roll into the next level iteratively while `Level < MaxLevel`.
- **At Cap (`Level == 10`):** `Copies` clamps to `0` (additional duplicates are acknowledged cleanly in UI as `"MAX LEVEL"` with no wasted overflow errors or level > 10).
- **Stat Bonus Formula:** `+8%` (`LevelConfig.StatBonusPerLevel = 0.08`) per level above Level 1:

$$\text{LevelMultiplier}(L) = 1 + 0.08 \times (L - 1)$$

| Level | Copies Required (`N -> N+1`) | Cumulative Extra Copies | Total Drops (incl. Unlock) | Stat Multiplier |
| :---: | :---: | :---: | :---: | :---: |
| **1** | — | `0` | `1` | `1.00×` (`+0%`) |
| **2** | `1` | `1` | `2` | `1.08×` (`+8%`) |
| **3** | `2` | `3` | `4` | `1.16×` (`+16%`) |
| **4** | `3` | `6` | `7` | `1.24×` (`+24%`) |
| **5** | `4` | `10` | `11` | `1.32×` (`+32%`) |
| **6** | `5` | `15` | `16` | `1.40×` (`+40%`) |
| **7** | `6` | `21` | `22` | `1.48×` (`+48%`) |
| **8** | `7` | `28` | `29` | `1.56×` (`+56%`) |
| **9** | `8` | `36` | `37` | `1.64×` (`+64%`) |
| **10 (Cap)** | `9` | `45` | `46` | `1.72×` (`+72%`) |

### 3.5 Car Final Stat Calculation

For each of the 4 car stats $s \in \{\text{TopSpeed}, \text{Acceleration}, \text{Handling}, \text{Fuel}\}$:

$$\text{FinalStat}[s] = \sum_{\text{slot} \in \text{5 Slots}} \left( \text{Catalog}[\text{Equipped}[\text{slot}]].\text{BaseStats}[s] \times \text{LevelMultiplier}(\text{Owned}[\text{Equipped}[\text{slot}]].\text{Level}) \right)$$

- **Booster-Specific Active Stats:** `BoostStrength`, `BoostDuration`, and `BoostCooldown` come exclusively from the equipped **Booster** part (`BoostStrength` scales with the Booster part's `LevelMultiplier`; `BoostDuration` and `BoostCooldown` remain fixed per Booster tier for crisp gameplay predictability).

---

## 4. Mode Rewards & Economy Pacing

### 4.1 Distance Test Rewards (Solo)
- **Currency:** `LuckPoints` only (`0` Coins).
- **Rule:**
  ```lua
  --!strict
  if validatedDistance > oldBestDistance then
      local gainedLuck = math.floor((validatedDistance - oldBestDistance) / DistanceConfig.StudsPerLuckPoint) -- default 100
      newBestDistance = validatedDistance
      newLuckPoints += gainedLuck
  end
  ```
- **Zero-Regression Guarantee:** Falling short of `BestDistance` awards `0` LuckPoints and never lowers `BestDistance`.

### 4.2 Versus Race Rewards (2–4 Players)
- **Track:** Shared `3,600`-stud race course (`RaceConfig.TrackLengthStuds = 3600`).
- **Finish Rule:** First player crosses finish → remaining players have `30s` (`RaceConfig.FinishGraceSeconds = 30`) to cross; any player who does not finish before `30s` expires receives the last placement among active finishers/remaining racers.
- **Payout Table (by Placement):**

| Placement | Coins Awarded | LuckPoints Awarded |
| :---: | :---: | :---: |
| **1st** | `300` | `20` |
| **2nd** | `200` | `14` |
| **3rd** | `120` | `8` |
| **4th** | `80` | `4` |

*(If a race starts with 2 or 3 players, placements `1..N` read the top `N` entries from the arrays above.)*

### 4.3 Special Belt Economy & Pacing
- **Spawn Cadence:** `1` part every `6s` (`BeltConfig.SpawnIntervalSeconds = 6`), traveling for `30s` (`BeltConfig.TravelDurationSeconds = 30`). Up to `5` parts are on the belt simultaneously.
- **Belt Rarity Weights (Unaffected by Luck):**
  - `Special`: `70%` (`70`) — Price: **`500` Coins** (~2× 1st-place race wins or ~3–4 mid-pack races)
  - `Mythic`: `25%` (`25`) — Price: **`5,000` Coins** (~17× 1st-place wins)
  - `Divine`: `5%` (`5`) — Price: **`50,000` Coins** (~167× 1st-place wins; long-term vertical slice chase goal)
- **Duplicate Purchases on Belt:** Players *may* buy a Special/Mythic/Divine part they already own from the belt; doing so adds `+1` copy and levels it up via the same `Leveling` rules as spun parts.
