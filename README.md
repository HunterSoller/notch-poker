# Notch Poker (NotchDeck)

A compact, native macOS **Dynamic Island / Notch 5-card Poker game** styled like Apple's dark Dynamic Island UI with a playful, cartoony twist (`SF Pro Rounded`, warm puffy playing cards, soft 3D toy-lip buttons, and synthesized card-flick sounds).

## Controls
- **Hover the MacBook Notch** to smoothly pop out the drawer (`398 × 208 pt`).
- **Move your cursor away** to tuck it back into the notch automatically while keeping your run alive.
- **Click any card** to `HOLD` it, hit **Draw** to replace the rest (2 draws per hand), and hit **Play** to score left-to-right with `Chips × Mult` and synergy stickers.
- **Pin, Mute, Reset, Hide** icons sit cleanly in the top header; there's also a small spade icon in your menu bar.

## Build & Run
```bash
./build_app.sh
open ./NotchDeck.app
```

## Structure
- `Sources/NotchDeck/NotchDeckApp.swift` — App entry & menu bar controls
- `Sources/NotchDeck/NotchPanel.swift` — Exact notch geometry, non-activating panel, hover tracking
- `Sources/NotchDeck/NotchRootView.swift` — Compact Apple-style Dynamic Island shell
- `Sources/NotchDeck/Theme.swift` — Apple dark charcoal glass + playful cartoony palette & toy buttons
- `Sources/NotchDeck/SoundEngine.swift` — Procedural playing-card flick & chime synthesizer
- `Sources/NotchDeck/PokerEngine.swift` — Full 52-card poker engine, hand evaluator, stickers/shop
- `Sources/NotchDeck/PokerView.swift` — Plump cream playing cards, live `Chips × Mult` bubbles, sticker picker
