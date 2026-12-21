# Notch Casino (NotchDeck)

A full, compact **MacBook Notch / Dynamic Island Arcade Casino** styled like Apple's dark Dynamic Island UI with playful, cartoony visuals, a **draggable resize handle**, a **shared persistent wallet**, and **7 addicting games** you unlock in the top Game Dock as you win!

## Features
- **Draggable Resize Handle:** Grab the pill handle at the bottom edge of the notch drawer and pull down to grow smoothly from `484 × 312 pt` up to `560 × 456 pt` (double-click handle to reset). Your size is saved automatically.
- **Shared Casino Bankroll (`$`):** Starts at `$500` (persisted across launches). Every win feeds the same wallet — plus a free `+$250` refill button if you ever hit `$0`.
- **Unlockable Game Dock:** Locked games glow gold once you can afford them!

## The 7 Games
1. **Hold'em** ♠️ *(Unlocked)* — Competitive 1v1 Texas Hold'em against the 4-rival knockout ladder (`Milo → Nova → Rook → Vex`) with escalating blinds & knockout bankroll bonuses.
2. **Slots** 🎰 *(Unlocked)* — Fast 3-reel turbo slots with staggered stops (`2×` pairs, up to `25×` jackpot!).
3. **Blackjack (`21`)** 🃏 *(Unlock: `$350`)* — Classic Dealer Blackjack with `Hit`, `Stand`, `2× Double`, soft Aces, and `3:2` naturals.
4. **Mines** 💣 *(Unlock: `$600`)* — `4×4` tile grid (`2 / 3 / 5` bombs) with exponential gem multipliers & instant cash-out.
5. **Crash** 🚀 *(Unlock: `$1,000`)* — Live rising multiplier rocket curve with history pills — cash out before boom!
6. **Wheel (Roulette)** 🎯 *(Unlock: `$1,600`)* — Compact spinning wheel: `RED 2×`, `BLK 2×`, `ODD 2×`, or `0 · 14×`.
7. **Plinko** ⚪️ *(Unlock: `$2,400`)* — Multi-ball live peg-bounce physics dropping into `0.5× → 12×` buckets!

## Build & Run
```bash
./build_app.sh
open ./NotchDeck.app
```

> Requires macOS 14+ and an Apple Silicon Mac (with Xcode installed to build from source).
