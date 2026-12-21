# Notch Poker

A compact, competitive native macOS **Dynamic Island / Notch 1v1 Texas Hold'em** poker ladder styled like Apple's dark Dynamic Island UI with playful, cartoony playing cards.

## Beat the 4-Rival Knockout Ladder
Take all of each rival's chips to knock them out and advance:
1. **Milo** 🦊 — *Café Hustler* (`$450` stack)
2. **Nova** ⚡️ — *Turbo Bluffer* (`$600` stack)
3. **Rook** ♟️ — *Silent Trapper* (`$800` stack)
4. **Vex** 👑 — *High Roller* (`$1,000` stack)

- Blinds escalate every 4 hands (`$10/$20` → `$15/$30` → `$25/$50` → `$40/$80` → `$60/$120` → `$100/$200`).
- Smart draw-aware rival AI distinguishes overpairs, top pair, draws, board pairs, traps, pot odds, and bluffs — you can definitely lose big pots if you call too loose!
- Clear table UI: street badge (`PREFLOP`–`SHOWDOWN`), live blind level, committed `In $X` chips, rival chip bar, live hand label, `POT` delta flashes (`+$160` / `-$120`), and **Fold / Check-Call / Raise / All-In** buttons.

## Build & Run
```bash
./build_app.sh
open ./NotchDeck.app
```

> Requires macOS 14+ and an Apple Silicon Mac (with Xcode installed to build from source).
