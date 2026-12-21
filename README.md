# Notch Poker

A compact, native macOS **Dynamic Island / Notch 1v1 Heads-Up Texas Hold'em** poker game styled like Apple's dark Dynamic Island UI with playful, cartoony playing cards (`SF Pro Rounded`, warm cream cards, toy-lip buttons, and synthesized card-flick audio).

## How to Play
- **Hover the MacBook Notch** to slide the table open (`436 × 268 pt`); move away to tuck it cleanly back into the notch mid-hand.
- **You vs. Bot** — both start with **$500** (`$10 / $20` blinds, alternating dealer button `D`).
- Use **Fold**, **Check / Call**, or **Raise** across **Flop → Turn → River → Showdown** until you bust the Bot!
- Winning cards highlight in warm amber, and your live hand rank (`Pair`, `Two Pair`, `Flush`, etc.) stays visible next to your stack.

## Build & Run
```bash
./build_app.sh
open ./NotchDeck.app
```

> Requires macOS 14+ and an Apple Silicon Mac (with Xcode installed to build from source).

## Structure
- `Sources/NotchDeck/NotchDeckApp.swift` — App lifecycle & menu bar controls
- `Sources/NotchDeck/NotchPanel.swift` — Hardware notch geometry, non-activating panel, hover tracking
- `Sources/NotchDeck/NotchRootView.swift` — Compact Apple-style Dynamic Island shell
- `Sources/NotchDeck/Theme.swift` — Apple dark charcoal glass + playful cartoony palette
- `Sources/NotchDeck/SoundEngine.swift` — Procedural playing-card flick & chime synthesizer
- `Sources/NotchDeck/PokerEngine.swift` — Heads-Up Texas Hold'em rules, Bot AI & exact 7-card evaluator
- `Sources/NotchDeck/PokerView.swift` — 1v1 table UI, community board, hole cards & action pills
