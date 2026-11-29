# 07 — UI/UX Architecture & Cross-Platform Accessibility

All UI is built exclusively with **Fusion** (latest stable from Wally). No other UI libraries are used.

---

## 1. Reactive State & UI Ownership

- **`StateController` (Single Client Source of Truth):** Holds Fusion `Value` atoms populated from `ProfileSnapshot`, `ProfileDelta`, `Belt*`, `DistanceTestState`, `RaceQueueState`, and `RaceState`.
- **Pure UI Modules (`src/client/Controllers/UI/`):** Stateless builder functions receiving `(scope, state, actions)` and returning Roblox `GuiObject` trees. UI components never fire Remotes directly—they call action callbacks wired to Controllers.
- **Scale & Layout:** Use `UIScale` / `UIAspectRatioConstraint` / `UIListLayout` / `UIGridLayout` so every screen adapts smoothly from `320×568` phones up to `1920×1080` PC monitors and TV consoles.

---

## 2. Multi-Platform Accessibility Standards (Kids & Teens)

### Mobile (Touch)
- **Hit Targets:** Minimum `48×48` logical pixels for all interactive buttons; `>= 68×68` px for primary Driving controls (`Left`, `Right`, `Boost`).
- **Safe Area:** Respect `ScreenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets` so notches and home bars never clip HUD elements.
- **No Hover-Only Info:** Stat comparisons, prices, and rarity details appear on tap/select—never gated behind mouse hover.

### Console (Gamepad)
- **Focus Management:** Opening any modal (`SpinModal`, `GarageModal`, `SummaryModal`) sets `GuiService.SelectedObject` to the modal's primary button and restores/clears selection on close.
- **Controller Shortcuts:**
  - `ButtonB`: Close active modal / exit Garage or Spin.
  - `ButtonL1` / `ButtonR1`: Switch between the 5 part slots in the Garage.
  - `ButtonA` / `ButtonR2`: Trigger Spin / Equip / Booster.
- **Dynamic Button Prompts:** Display platform-aware glyph badges (`E` / `Tap` / `X`) on station prompts and driving buttons based on `InputController.ActiveDevice`.

### Visual Clarity & Colorblind Safety
- Every rarity chip pairs its color (`Common` gray → `Divine` gold) with an uppercase text label (`COMMON`, `LEGENDARY`, `DIVINE`) and distinct border contrast.
- Large, rounded, kid-friendly sans-serif typography (`FredokaOne` / `GothamBold`) with crisp dark outlines/shadows for readability against bright 3D scenes.

---

## 3. Screen & Component Specifications

### 3.1 Hub HUD (`HubHud.luau`)
Visible while idle or queuing in the Hub (hidden when driving or inside full-screen Garage/Spin modals, except currency pills if desired):
- **Top-Left Resource Bar:**
  - `Coins` pill (gold coin icon + formatted number, e.g., `1,250`).
  - `Luck` pill (`Luck Lv. 12` + mini progress bar to next `LuckLevel` + `"Best: 4,200"`).
- **Bottom-Center / Right Quick Actions:**
  - `Garage` button (opens Garage Modal while idle in Hub; shows lock badge during race countdown).
  - `Queue Status` pill (appears when player is in Versus Race Queue: `"In Queue (2/4) — 11s"` + `"Leave"` button).
- **Top-Center Toast Stack:** Auto-dismissing `2.5s` notification banners (`"Not enough Coins!"`, `"Equipped Twin-Turbo V8!"`).

### 3.2 Spin Station Modal (`SpinModal.luau`)
- **Layout:**
  - **Center:** 5-segment/multi-slice animated Spin Wheel displaying the 5 Normal rarities scaled visually + pointer arrow at 12 o'clock.
  - **Right/Bottom Panel:**
    - Current `Luck Lv. X` badge + live odds breakdown table (`Common 45.98% ... Legendary 2.30%`) updating dynamically as Luck rises.
    - Large green **`FREE SPIN`** button (`Unlimited • Free`).
    - Optional **`Skip`** button enabled after `0.35s` of spinning.
  - **Result Overlay Card (post-spin):**
    - Shows rolled Part Name, Slot icon (`Engine`), Rarity badge (`EPIC`), procedural mini-icon/color swatch, and progression status:
      - First drop: **`NEW PART!`**
      - Duplicate: **`+1 COPY (2 / 3 to Lv 4)`**
      - Level up: **`LEVEL UP! Lv 3 → Lv 4 (+8% Stats)`**
      - Maxed: **`MAX LEVEL (Lv 10)`**
    - Quick action buttons: **`Equip Now`** (if higher/desired) and **`Spin Again`**.

### 3.3 Special Belt World UI (`BeltController.luau`)
- **Overhead `BillboardGui` per Belt Item:**
  - Part Name (`"Nova Surge"`), Rarity tag (`MYTHIC`), Price (`5,000 Coins`), and top 2 stat highlights (`+32 SPD  +42 ACC`).
- **Interaction:** Roblox `ProximityPrompt` (`Buy — 5,000 Coins`) triggers `RequestBuyBeltItem`.
- **Feedback:** Success fires celebratory toast (`"Bought Nova Surge! (Lv 1)"`); insufficient coins fires clear error toast (`"Need 5,000 Coins (You have 1,200)"`).

### 3.4 Garage Modal (`GarageModal.luau`)
- **3-Column Responsive Layout (stacks vertically on narrow portrait phones):**
  - **Left Column — 5 Fixed Slot Tabs:** `Body`, `Engine`, `Wheels`, `Suspension`, `Booster`. Each tab displays currently equipped part name, rarity border, and `Lv X`.
  - **Center Column — Live 3D Car Preview + 4 Stat Bars:**
    - Interactive `ViewportFrame` displaying the assembled car via `CarBuilder` (slow turntable spin + drag/stick rotate).
    - 4 Stat Bars (`Top Speed`, `Acceleration`, `Handling`, `Fuel`) updating **live** on equip, plus green/red delta preview (`+18`, `-4`) when highlighting an unequipped part!
    - Booster sub-line showing `Boost Strength`, `Duration`, and `Cooldown`.
  - **Right Column — Owned Parts Grid (for Selected Slot):**
    - Lists all owned parts matching the active slot, sorted by Rarity descending then Level.
    - Each card shows: Name, Rarity badge, `Lv X / 10`, copy progress bar (`Copies / CopiesNeeded`, or `MAX`), and `EQUIPPED` badge or `EQUIP` button.

### 3.5 Driving HUD (`DrivingHud.luau`)
- **Top-Center Mode Banner:**
  - *Distance Test:* Live `Distance: 1,842` vs `Best: 2,100` (flashes gold `"NEW RECORD!"` once `Distance > Best`).
  - *Versus Race:* `Place: 1st / 4` · Progress bar (`0% -> 100%`) · `30s Grace Timer` banner once 1st place finishes!
- **Bottom-Center Gauges:**
  - Digital Speedometer (`142 STUDS/S`) + `Fuel` horizontal bar (shifts green → amber → pulsing red below `20%`; shows `"OUT OF FUEL — COASTING"` at `0%`).
- **Bottom-Left (Touch Only, auto-shown on touch devices):**
  - Large translucent `<` (Steer Left) and `>` (Steer Right) touch pads (`76×76` px).
- **Bottom-Right:**
  - Large **`BOOST`** button with circular/fill cooldown overlay (`"READY"` or `"3.2s"`).
- **Top-Right:**
  - **`Exit to Hub`** button (with quick confirmation if race active, or immediate exit on Distance Test).

### 3.6 Post-Run Summary & Race Podium Modal (`SummaryModal.luau`)
- **Distance Test Summary:** Distance reached, Previous Best vs New Best, `+X LuckPoints` earned, current `Luck Lv. Y`, and **`Test Again`** / **`Return to Hub`** buttons.
- **Versus Race Podium:** Ranked table (`1st`–`4th`) showing Player Name, Finish Time (or `"DNF (Grace Expired)"`), `+Coins`, and `+LuckPoints`, plus **`Return to Hub`** button.
