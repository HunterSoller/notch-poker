# Notch Casino

A unique, ultra-addicting **13-game MacBook Notch / Dynamic Island Arcade Casino** styled like Apple's dark Dynamic Island UI — with a **Home Grid Hub**, **draggable resize handle**, **realistic tight casino odds**, and one hilarious twist:

> **No free refills.** When you go broke (`< $10`), the **only** way to get money back is **on-device camera-verified push-ups**:
> - **10 push-ups = `$100`**
> - **15 push-ups = `$175`**
> - **20 push-ups = `$260`**
> Powered 100% locally by Apple's `AVFoundation` + `Vision` (`VNDetectHumanBodyPoseRequest`). No video is ever saved or uploaded.

## Features
- **Apple-Style 13-Game Home Grid Hub:** All 13 games visible in a crisp 5-column tile grid with pulsing gold borders whenever you can afford to unlock the next game, plus a `⊞ Grid` button inside every game.
- **Draggable Resize Handle:** Pull the bottom pill down to expand from `484 × 312 pt` up to `560 × 456 pt` (double-click to reset). Saved automatically.
- **Real House Edge & Stakes:** Tighter casino odds across Slots, Dice, Mines, Crash, Limbo, and Pump — plus real Hold'em bankroll penalties when you lose a pot — so going broke actually happens and push-ups actually matter!
- **Persistent Sweat Stats:** Tracks your Bankroll (`$`), Unlocked (`X/13`), Total Push-Ups (`💪`), Total Busts, and Biggest Win.

## All 13 Games
1. **Hold'em** ♠️ *(Free)* — 1v1 Texas Hold'em rival ladder (`Milo → Nova → Rook → Vex`).
2. **Slots** 🎰 *(Free)* — Tight 3-reel turbo slots (adjacent pair `1.5×`, near-misses, up to **`40×`**!).
3. **21 (Blackjack)** 🃏 *(`$350`)* — Classic Dealer Blackjack (`Hit`, `Stand`, `2× Double`, `3:2` naturals).
4. **Dice** 🎲 *(`$450`)* — Roll Over / Under slider (`2%–96%`, real casino edge).
5. **Mines** 💣 *(`$600`)* — `4×4` gem grid (`2 / 3 / 5` bombs) with exponential cash-out multipliers.
6. **Hi-Lo** 🔼 *(`$800`)* — Card streak climber with live exact Higher / Lower odds.
7. **Crash** 🚀 *(`$1,000`)* — Live rising rocket curve with brutal instant-crash risk.
8. **Limbo** ⚡️ *(`$1,250`)* — Target multiplier chase (`1.5× → 100×`) with near-miss count-ups.
9. **Wheel (Roulette)** 🎯 *(`$1,600`)* — Spinning wheel: `RED 2×`, `BLK 2×`, `ODD 2×`, or **`0 · 14×`**.
10. **Keno** 🔢 *(`$1,850`)* — `4×5` lucky pick grid with Auto Pick (up to **`120×`**!).
11. **Plinko** ⚪️ *(`$2,400`)* — Multi-ball peg-bounce physics (`0.5× → 12×`).
12. **Towers** 🏰 *(`$2,800`)* — 5-floor door climb (`Easy` / `Hard`, up to **`195×`**!).
13. **Pump** 🎈 *(`$3,600`)* — Balloon-inflation push-your-luck (up to **`50×`**!).

## Build & Run
```bash
./build_app.sh
open ./NotchDeck.app
```

> Requires macOS 14+ and an Apple Silicon Mac (with Xcode installed to build from source).
