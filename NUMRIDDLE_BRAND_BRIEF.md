# NumRiddle: Product, Brand, and Motion Brief

This document describes the app as it exists today and gives an asset-generation brief for future visual work. Treat the multiplayer details and brand recommendations below as direction, not as implemented features.

## Product in one sentence

NumRiddle is a pocket-sized codebreaking arcade: infer a hidden four-digit code from compact clues, one deliberate guess at a time.

## Brand direction

- **Name:** NumRiddle (wordmark may be uppercase: `NUMRIDDLE`). Keep this spelling consistent; avoid `Numrriddle`.
- **Tagline:** Think sharp. Crack the code.
- **Supporting line:** A little logic goes a long way.
- **Personality:** Clever, focused, tactile, warm, and lightly competitive. It should feel like a modern puzzle arcade, not a casino, finance app, or stern brain-training tool.
- **Visual idea:** A secret code being revealed through a precise grid, numbered tiles, and small moments of discovery. Use four slots as a recurring signature; a 4x4 grid can inform the mark, but the game code itself is four digits.
- **Color cues already in the app:** charcoal `#171A18`, warm paper `#FBF8F1`, orange `#ED713E`, amber `#FFB15C`, sage green `#44896E`, and slate blue `#6D88C4`. Green means exact; orange means a digit is in the code but misplaced; muted gray means absent. Keep these meanings consistent and never rely on color alone.
- **Typography already in use:** DM Serif Display for expressive headlines, Space Mono for digits/timers/compact labels, and DM Sans for body text and controls. These make a good core system to standardize around.
- **Logo today:** There is no custom logo asset yet. The app currently uses a rounded square with a Material 4x4-grid icon beside a text wordmark. Replace the placeholder with a distinctive, legible code-grid mark; preserve a text-only wordmark option.

## Current screen flow

1. **Launch splash**
   - Full-screen charcoal background with a subtle square grid.
   - Orange-amber grid icon, `NUMRIDDLE`, headline `Think sharp. Crack the code.`, supporting line `A little logic goes a long way.`, and `Enter the game` button.
   - The splash fades/slides in and moves to the app after about 2.4 seconds, or immediately when the button is tapped.
2. **Play / home hub**
   - Header has the NumRiddle mark/wordmark and a help button.
   - A dark hero panel repeats the tagline and `4 digits · 1-9 · no repeats`, with a decorative numbered tile grid.
   - `Choose your game` offers four rows: Single Player / Logic Guess (10 attempts, count clues); Single Player / Color Match (8 attempts, color clues); Multiplayer / Logic Guess; Multiplayer / Color Match.
   - Each row has a mode icon, description, and forward arrow. The help button and bottom `How to play` tab open the rules.
3. **Single-player game**
   - Header: back button, selected mode, elapsed timer.
   - Main area: `Crack the code`, attempts used / maximum, and four input slots.
   - Center area: empty state (`No guesses yet` / `Enter four unique digits to begin.`) or a newest-first history of guesses and their clues.
   - Bottom controls: keypad `1` through `9`, backspace, and `Check code`. There is no zero key.
   - A valid submitted guess is added to history; the input clears unless the round ends.
4. **Round result**
   - A blocking result dialog reveals the secret, result, attempt count, and elapsed time.
   - Win: `Code cracked!` with a celebration icon. Loss: `Out of tries` with a reset/lock icon.
   - `Done` returns to the previous screen. `Play again` starts a fresh secret in the same mode.
5. **How to play tab**
   - Explains mode choice, four unique digits from 1-9, the clue key, and attempt limits.
   - The example is secret `4235`, guess `2185`, feedback `O - - X`.
6. **Statistics tab**
   - Shows games, win rate, wins, losses, average attempts on wins, fastest win, mode totals, and up to 12 recent rounds.
   - These records are currently held in memory for the current app session and reset when the app closes.
7. **Settings tab**
   - Controls for dark theme, keypad sound, and haptics, plus the NumRiddle name/version/about row.
8. **Multiplayer room screen (prototype only)**
   - Shows a `SERVER OFFLINE` state and explains the code-duel concept.
   - `Private room` switch, `Create room` button, six-character room-code field, and `Join with code` button.
   - Create/join currently show a server-connection notice; no live match, account, or online duel is implemented yet.

The four bottom tabs are `Play`, `How to play`, `Stats`, and `Settings`. A single-player round is pushed over the hub; multiplayer opens its own room screen.

## Game logic for visual storytelling

- At round start, the engine chooses four distinct digits from `1` to `9`. Zero and repeated digits are not allowed. The secret stays hidden until the result dialog.
- The player enters a four-digit guess using the keypad. Repeated digits are ignored, input stops at four digits, backspace removes the last digit, and `Check code` is enabled only with four unique digits.
- Each guess is evaluated position by position:
  - `X`: digit is correct and in the correct position.
  - `O`: digit exists in the secret but is in a different position.
  - `-`: digit is not in the secret.
- **Logic Guess** displays two counts: exact-position matches and total digits present in the secret. The second count includes exact matches. **Color Match** displays four marks in the order of the guessed digits. In both displays, green represents exact, orange represents present/misplaced, and gray represents absent.
- Logic Guess allows 10 guesses; Color Match allows 8. The timer counts up from round start and stops at win/loss. A win is four exact matches. The round ends on a win or when the final allowed guess is used.
- Sound and haptics are optional, controlled in Settings.
- Important copy detail: do not label the Logic Guess second count as “misplaced only”; it counts all digits that occur in the secret, including exact matches.

## Asset direction

Create assets that complement the existing Flutter controls and typography; do not redraw screens, buttons, text, keypad digits, clue labels, or the navigation bar inside the animation. Avoid baked-in text and numbers so the app can localize and animate live game state. Keep motion short, readable, and calm enough for repeated play.

### Highest-value assets

1. **Brand mark and wordmark**: a compact code-grid/slot symbol that still reads at app-icon size; a horizontal lockup for splash/about; one-color and light/dark variants. Keep the wordmark spelling exactly `NumRiddle` or `NUMRIDDLE`.
2. **Home hero loop**: four empty code slots receive abstract numbered tiles, shuffle once, then settle into a poised “unsolved” state. Seamless loop, no legible generated numbers, no flashing.
3. **Guess feedback reveal**: four tiles reveal sequentially with distinct exact / present / absent motion cues. The reveal should work with runtime-supplied states, not a fixed sequence of marks.
4. **Win moment**: the four slots align, lock, and release a restrained burst of warm particles or a short glow. Keep the code legible and leave space around the animation for the result dialog copy.
5. **Loss / reveal moment**: the hidden code turns over or softly unlocks; keep it encouraging rather than punitive.
6. **Multiplayer duel motif (future)**: two opposing code rows racing toward a solved state. Mark this as future-only; the current app has no live multiplayer.

### Delivery notes for generated files

- Prefer lightweight vector motion (Lottie JSON or Rive source) with transparent backgrounds where the asset sits over UI. Include a static SVG/PNG fallback for the logo and any essential state.
- Provide editable source plus exported files, sensible mobile dimensions, and a short note for each asset: intended screen, loop/one-shot behavior, duration, and expected app trigger.
- Keep loops seamless and generally under 3 seconds; use one-shot celebrations only after a real game event. Respect reduced-motion settings and avoid rapid flashes, tiny particle noise, or essential information conveyed only by animation.
- Do not add a new animation dependency as part of the artwork handoff. The app currently has no bundled image assets or Lottie/Rive dependency; integration can be chosen separately.

## Copy-ready prompt for Claude

```text
Create an animated visual asset package for NumRiddle, a Flutter codebreaking puzzle game. The full product, screen-flow, game-rule, brand, and delivery brief is in the surrounding context; follow it as the source of truth.

Brand: NumRiddle / NUMRIDDLE. Tagline: "Think sharp. Crack the code." The personality is clever, focused, tactile, warm, and lightly competitive: a modern puzzle arcade, never casino-like. Build on charcoal #171A18, warm paper #FBF8F1, orange #ED713E, amber #FFB15C, sage #44896E, and slate #6D88C4. Green means exact-position match, orange means present but misplaced, and gray means absent. Typography direction is DM Serif Display for headlines, Space Mono for digits and timers, and DM Sans for UI.

The game uses a hidden four-digit code made from four distinct digits 1-9; no zero or repeats. Player guesses are four unique digits. X means correct digit and position, O means correct digit in another position, and - means absent. Logic Guess allows 10 attempts and shows exact matches plus total present digits (including exact matches); Color Match allows 8 attempts and shows one mark per guessed digit. Do not invent extra game rules or display fixed example numbers as if they were live state.

Create: (1) a distinctive responsive logo mark and wordmark, (2) a subtle looping home-hero code shuffle, (3) a reusable four-tile feedback reveal driven by runtime exact/present/absent states, (4) a restrained win celebration, and (5) an encouraging loss/code-reveal animation. Optionally propose a clearly labeled future multiplayer duel motif, but do not imply multiplayer is live.

Do not include UI text, buttons, keypad digits, or navigation inside the artwork. Keep animations readable, lightweight, accessible, and appropriate for repeated use. Prefer transparent vector animation (Lottie JSON or Rive source) and provide editable source, static logo SVG/PNG fallbacks, mobile-ready exports, and a concise integration note listing each asset's trigger, duration, and loop behavior. Keep the four code slots central to the visual language. Avoid flashing, casino imagery, visual clutter, and animation that communicates rules by color alone.
```

## Current implementation references

- App shell, splash, tabs, and theme: `lib/app/numriddle_app.dart`
- Home hub: `lib/features/home/presentation/home_screen.dart`
- Round UI and result dialog: `lib/features/single_player/presentation/game_screen.dart`
- Secret generation and feedback evaluation: `lib/features/single_player/domain/engine/guess_engine.dart`
- Mode names and attempt limits: `lib/shared/domain/feedback_mode.dart`
- Rules, stats, settings, and multiplayer prototype: their corresponding `lib/features/*/presentation/` screens.