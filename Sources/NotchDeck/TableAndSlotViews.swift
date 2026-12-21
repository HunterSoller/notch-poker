import SwiftUI

/// Compact reusable shared bet selector pill strip used across casino games.
struct SharedBetBar: View {
    @ObservedObject var store: CasinoStore
    var disabled: Bool = false

    var body: some View {
        HStack(spacing: 3) {
            ForEach(CasinoStore.betPresets, id: \.self) { amt in
                let active = store.betAmount == amt
                let affordable = store.bankroll >= amt
                Button {
                    SoundEngine.shared.playCardHold(held: false)
                    store.betAmount = amt
                } label: {
                    Text("$\(amt)")
                        .font(.system(size: 8.5, weight: .black, design: .rounded))
                        .foregroundColor(active ? .black : (affordable ? .white.opacity(0.75) : .white.opacity(0.28)))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(
                            Capsule().fill(active ? Theme.holdAmber : Color.white.opacity(0.08))
                        )
                        .monospacedDigit()
                }
                .buttonStyle(.plain)
                .disabled(disabled)
            }
        }
    }
}

// MARK: - 1. SLOTS (Staggered 3-Reel Turbo Slots)

struct SlotsGameView: View {
    @ObservedObject var store: CasinoStore
    private let symbols = ["🍒", "🍋", "🔔", "💎", "⭐️", "7️⃣"]
    @State private var reels: [String] = ["7️⃣", "💎", "7️⃣"]
    @State private var spinning: [Bool] = [false, false, false]
    @State private var isSpinning = false
    @State private var statusLine = "Match 2 for 2× · Match 3 up to 25×!"
    @State private var winGlow = false
    @State private var spinShake: CGFloat = 0

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("7️⃣7️⃣7️⃣ 25×").foregroundColor(Theme.holdAmber)
                Text("💎 12×").foregroundColor(Theme.chipsBlue)
                Text("⭐️ 8×").foregroundColor(Theme.charmViolet)
                Text("🔔 6×").foregroundColor(Theme.drawMint)
                Text("2 Match 2×").foregroundColor(.white.opacity(0.62))
            }
            .font(.system(size: 8.2, weight: .black, design: .rounded))

            Spacer(minLength: 0)

            HStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { idx in
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.black.opacity(0.45))
                            .offset(y: 3)
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Theme.cardFace)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(winGlow ? Theme.holdAmber : Color.black.opacity(0.15), lineWidth: winGlow ? 3 : 1)
                            )
                        Text(reels[idx])
                            .font(.system(size: 36))
                            .scaleEffect(spinning[idx] ? 0.90 : 1.0)
                            .animation(.spring(response: 0.16, dampingFraction: 0.52), value: reels[idx])
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 82)
                }
            }
            .padding(.horizontal, 10)
            .modifier(ShakeEffect(amount: 4, shakesPerUnit: 3, animatableData: spinShake))
            .animation(.easeOut(duration: 0.22), value: spinShake)

            Text(statusLine)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(winGlow ? Theme.holdAmber : .white.opacity(0.75))
                .lineLimit(1)

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                SharedBetBar(store: store, disabled: isSpinning)
                Spacer()
                Button(isSpinning ? "Spinning…" : "SPIN") {
                    spin()
                }
                .buttonStyle(ToyButtonStyle(
                    fill: (!isSpinning && store.bankroll >= 1) ? Theme.holdAmber : Color.white.opacity(0.14),
                    lipColor: (!isSpinning && store.bankroll >= 1) ? Theme.holdAmberLip : Color.black.opacity(0.3),
                    foreground: (!isSpinning && store.bankroll >= 1) ? .black : .white.opacity(0.4),
                    horizontalPadding: 20,
                    verticalPadding: 6
                ))
                .disabled(isSpinning || store.bankroll < 1)
            }
        }
    }

    private func spin() {
        guard !isSpinning, let bet = store.spendBet() else { return }
        isSpinning = true
        winGlow = false
        statusLine = "Betting $\(bet)…"
        spinning = [true, true, true]
        let final = (0..<3).map { _ in weightedSymbol() }

        Task { @MainActor in
            for tick in 0..<14 {
                for r in 0..<3 where spinning[r] {
                    reels[r] = symbols.randomElement()!
                }
                if tick % 2 == 0 { SoundEngine.shared.playSlotTick() }
                if tick == 6 {
                    spinning[0] = false
                    reels[0] = final[0]
                    SoundEngine.shared.playSlotStop(index: 0)
                }
                if tick == 10 {
                    spinning[1] = false
                    reels[1] = final[1]
                    SoundEngine.shared.playSlotStop(index: 1)
                }
                try? await Task.sleep(nanoseconds: 55_000_000)
            }
            spinning[2] = false
            reels[2] = final[2]
            SoundEngine.shared.playSlotStop(index: 2)

            evaluateSpin(final, bet: bet)
            isSpinning = false
        }
    }

    private func weightedSymbol() -> String {
        let r = Int.random(in: 0..<100)
        if r < 24 { return "🍒" }
        if r < 46 { return "🍋" }
        if r < 66 { return "🔔" }
        if r < 82 { return "⭐️" }
        if r < 94 { return "💎" }
        return "7️⃣"
    }

    private func evaluateSpin(_ res: [String], bet: Int) {
        if res[0] == res[1] && res[1] == res[2] {
            let mult: Int
            switch res[0] {
            case "7️⃣": mult = 40
            case "💎": mult = 16
            case "⭐️": mult = 10
            case "🔔": mult = 6
            case "🍋": mult = 5
            default: mult = 4
            }
            let payout = bet * mult
            store.awardWin(payout, netLabel: "+$\(payout)!")
            winGlow = true
            spinShake += 1.5
            statusLine = "JACKPOT! \(res[0]) \(mult)× → +$\(payout)!"
            SoundEngine.shared.playStageClear()
        } else if res[0] == res[1] {
            // Only adjacent left pair pays 1.5× (realistic tight casino near-miss feel!)
            let payout = Int((Double(bet) * 1.5).rounded())
            store.awardWin(payout, netLabel: "+$\(payout)")
            winGlow = true
            statusLine = "Near miss! Left pair 1.5× → $\(payout)"
            SoundEngine.shared.playCashOut()
        } else if res[0] == res[2] || res[1] == res[2] {
            store.registerLoss(amount: bet)
            statusLine = "So close! Missed the line · -$\(bet)"
            SoundEngine.shared.playBust()
        } else {
            store.registerLoss(amount: bet)
            statusLine = "No match · -$\(bet)"
            SoundEngine.shared.playBust()
        }
    }
}

// MARK: - 2. BLACKJACK (Dealer vs You 21)

@MainActor
final class BlackjackModel: ObservableObject {
    @Published var playerCards: [PlayingCard] = []
    @Published var dealerCards: [PlayingCard] = []
    @Published var deck: [PlayingCard] = []
    @Published var inRound = false
    @Published var dealerRevealed = false
    @Published var activeBet = 0
    @Published var status = "Tap Deal to beat the Dealer to 21"

    func total(_ cards: [PlayingCard]) -> Int {
        var sum = 0
        var aces = 0
        for c in cards {
            if c.rank == 14 { sum += 11; aces += 1 }
            else if c.rank >= 11 { sum += 10 }
            else { sum += c.rank }
        }
        while sum > 21 && aces > 0 {
            sum -= 10
            aces -= 1
        }
        return sum
    }

    private func draw() -> PlayingCard {
        if deck.isEmpty { deck = PlayingCard.fullDeck() }
        return deck.removeLast()
    }

    func deal(store: CasinoStore) {
        guard !inRound, let bet = store.spendBet() else { return }
        activeBet = bet
        deck = PlayingCard.fullDeck()
        playerCards = [draw(), draw()]
        dealerCards = [draw(), draw()]
        dealerRevealed = false
        inRound = true
        SoundEngine.shared.playCardDeal(count: 4)

        let p = total(playerCards)
        let d = total(dealerCards)
        if p == 21 {
            dealerRevealed = true
            inRound = false
            if d == 21 {
                store.awardWin(bet, netLabel: "PUSH")
                status = "Both Blackjack! Push"
            } else {
                let pay = Int(Double(bet) * 2.5)
                store.awardWin(pay, netLabel: "BJ +$\(pay)!")
                status = "BLACKJACK! 3:2 → +$\(pay)!"
                SoundEngine.shared.playStageClear()
            }
        } else {
            status = "You have \(p) · Hit, Stand, or 2× Double"
        }
    }

    func hit(store: CasinoStore) {
        guard inRound else { return }
        playerCards.append(draw())
        SoundEngine.shared.playCardDeal(count: 1)
        let p = total(playerCards)
        if p > 21 {
            dealerRevealed = true
            inRound = false
            store.registerLoss(amount: activeBet)
            status = "Bust (\(p))! Dealer wins"
            SoundEngine.shared.playBust()
        } else if p == 21 {
            stand(store: store)
        } else {
            status = "You have \(p) · Hit or Stand?"
        }
    }

    func doubleDown(store: CasinoStore) {
        guard inRound, playerCards.count == 2, store.bankroll >= activeBet else { return }
        store.bankroll -= activeBet
        activeBet *= 2
        playerCards.append(draw())
        SoundEngine.shared.playCardDeal(count: 1)
        if total(playerCards) > 21 {
            dealerRevealed = true
            inRound = false
            store.registerLoss(amount: activeBet)
            status = "Bust on Double (\(total(playerCards)))!"
            SoundEngine.shared.playBust()
        } else {
            stand(store: store)
        }
    }

    func stand(store: CasinoStore) {
        guard inRound else { return }
        dealerRevealed = true
        while total(dealerCards) < 17 {
            dealerCards.append(draw())
        }
        SoundEngine.shared.playCardDeal(count: 1)
        let p = total(playerCards)
        let d = total(dealerCards)
        inRound = false

        if d > 21 || p > d {
            let pay = activeBet * 2
            store.awardWin(pay, netLabel: "+$\(pay)")
            status = d > 21 ? "Dealer busts (\(d))! You win $\(pay)" : "You win \(p) vs \(d)!"
            SoundEngine.shared.playCashOut()
        } else if p == d {
            store.awardWin(activeBet, netLabel: "PUSH")
            status = "Push (\(p) vs \(d)) · Bet returned"
        } else {
            store.registerLoss(amount: activeBet)
            status = "Dealer wins \(d) vs \(p)"
            SoundEngine.shared.playBust()
        }
    }
}

struct BlackjackGameView: View {
    @ObservedObject var store: CasinoStore
    @StateObject private var model = BlackjackModel()

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Text("Dealer")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.72))
                if !model.dealerCards.isEmpty {
                    Text(model.dealerRevealed ? "\(model.total(model.dealerCards))" : "?")
                        .font(.system(size: 9.5, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Theme.multCoral.opacity(0.85)))
                }
                Spacer()
                if model.inRound {
                    Text("Bet $\(model.activeBet)")
                        .font(.system(size: 9.5, weight: .black, design: .rounded))
                        .foregroundColor(Theme.holdAmber)
                }
            }

            HStack(spacing: 5) {
                ForEach(Array(model.dealerCards.enumerated()), id: \.element.id) { idx, card in
                    MiniHoldemCard(
                        card: card,
                        faceUp: model.dealerRevealed || idx == 0,
                        accentBack: Theme.drawMint,
                        width: 40,
                        height: 54
                    )
                }
                if model.dealerCards.isEmpty { Spacer().frame(height: 54) }
            }
            .frame(maxWidth: .infinity)

            Text(model.status)
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.82))
                .lineLimit(1)

            HStack(spacing: 5) {
                ForEach(model.playerCards) { card in
                    MiniHoldemCard(
                        card: card,
                        faceUp: true,
                        accentBack: Theme.drawMint,
                        width: 42,
                        height: 56
                    )
                }
                if !model.playerCards.isEmpty {
                    Text("\(model.total(model.playerCards))")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundColor(.black)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.holdAmber))
                        .padding(.leading, 4)
                } else {
                    Spacer().frame(height: 56)
                }
            }
            .frame(maxWidth: .infinity)

            Spacer(minLength: 0)

            HStack(spacing: 5) {
                if model.inRound {
                    Spacer()
                    Button("Hit") { model.hit(store: store) }
                        .buttonStyle(ToyButtonStyle(fill: Theme.drawMint, lipColor: Theme.drawMintLip, horizontalPadding: 14, verticalPadding: 5.5))
                    Button("Stand") { model.stand(store: store) }
                        .buttonStyle(ToyButtonStyle(fill: Theme.chipsBlue, lipColor: Theme.chipsBlueLip, horizontalPadding: 14, verticalPadding: 5.5))
                    if model.playerCards.count == 2 && store.bankroll >= model.activeBet {
                        Button("2×") { model.doubleDown(store: store) }
                            .buttonStyle(ToyButtonStyle(fill: Theme.holdAmber, lipColor: Theme.holdAmberLip, foreground: .black, horizontalPadding: 11, verticalPadding: 5.5))
                    }
                    Spacer()
                } else {
                    SharedBetBar(store: store)
                    Spacer()
                    Button("DEAL") { model.deal(store: store) }
                        .buttonStyle(ToyButtonStyle(
                            fill: store.bankroll >= 1 ? Theme.drawMint : Color.white.opacity(0.14),
                            lipColor: store.bankroll >= 1 ? Theme.drawMintLip : Color.black.opacity(0.25),
                            horizontalPadding: 18,
                            verticalPadding: 5.5
                        ))
                        .disabled(store.bankroll < 1)
                }
            }
        }
    }
}

// MARK: - 3. MINES (4×4 Exponential Gem Grid)

struct MinesGameView: View {
    @ObservedObject var store: CasinoStore
    @State private var bombCount = 3
    @State private var mines: Set<Int> = []
    @State private var revealed: Set<Int> = []
    @State private var inRound = false
    @State private var busted = false
    @State private var activeBet = 0
    @State private var shake: CGFloat = 0

    private var currentMult: Double {
        guard !revealed.isEmpty else { return 1.0 }
        let total = 16.0
        let safe = total - Double(bombCount)
        var mult = 0.90 // sharper casino house edge — greed gets punished!
        for i in 0..<revealed.count {
            mult *= (total - Double(i)) / max(1.0, safe - Double(i))
        }
        return mult
    }

    private var currentPayout: Int {
        Int((Double(activeBet) * currentMult).rounded())
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                HStack(spacing: 3) {
                    Text("Bombs:")
                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.55))
                    ForEach([2, 3, 5], id: \.self) { b in
                        Button("\(b)") {
                            guard !inRound else { return }
                            bombCount = b
                        }
                        .font(.system(size: 8.5, weight: .black, design: .rounded))
                        .foregroundColor(bombCount == b ? .black : .white.opacity(0.75))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(bombCount == b ? Theme.multCoral : Color.white.opacity(0.1)))
                        .buttonStyle(.plain)
                    }
                }
                Spacer()
                if inRound && !revealed.isEmpty {
                    Text(String(format: "%.2f×  ($%d)", currentMult, currentPayout))
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(Theme.drawMint)
                        .monospacedDigit()
                } else {
                    Text(busted ? "BOOM! Try again" : "Find gems · Cash out anytime")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(busted ? Theme.multCoral : .white.opacity(0.55))
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 4), spacing: 5) {
                ForEach(0..<16, id: \.self) { idx in
                    let isRev = revealed.contains(idx)
                    let isBomb = mines.contains(idx)
                    Button {
                        tapTile(idx)
                    } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(
                                    busted && isBomb ? Theme.multCoral :
                                    isRev ? Theme.drawMint.opacity(0.26) :
                                    Color.white.opacity(inRound ? 0.12 : 0.06)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(
                                            busted && isBomb ? Theme.multCoral :
                                            isRev ? Theme.drawMint : Color.white.opacity(0.10),
                                            lineWidth: 1
                                        )
                                )
                            if busted && isBomb {
                                Text("💣").font(.system(size: 14))
                            } else if isRev {
                                Text("💎").font(.system(size: 14))
                            }
                        }
                        .frame(height: 30)
                    }
                    .buttonStyle(.plain)
                    .disabled(!inRound || isRev)
                }
            }
            .modifier(ShakeEffect(amount: 4.5, shakesPerUnit: 3, animatableData: shake))
            .animation(.easeOut(duration: 0.22), value: shake)

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                if inRound {
                    Spacer()
                    Button(revealed.isEmpty ? "Pick a Tile…" : "CASH OUT $\(currentPayout)") {
                        cashOut()
                    }
                    .buttonStyle(ToyButtonStyle(
                        fill: revealed.isEmpty ? Color.white.opacity(0.12) : Theme.holdAmber,
                        lipColor: revealed.isEmpty ? Color.black.opacity(0.25) : Theme.holdAmberLip,
                        foreground: revealed.isEmpty ? .white.opacity(0.45) : .black,
                        horizontalPadding: 18,
                        verticalPadding: 5.5
                    ))
                    .disabled(revealed.isEmpty)
                    Spacer()
                } else {
                    SharedBetBar(store: store)
                    Spacer()
                    Button("START") { startRound() }
                        .buttonStyle(ToyButtonStyle(
                            fill: store.bankroll >= 1 ? Theme.multCoral : Color.white.opacity(0.14),
                            lipColor: store.bankroll >= 1 ? Theme.multCoralLip : Color.black.opacity(0.25),
                            horizontalPadding: 18,
                            verticalPadding: 5.5
                        ))
                        .disabled(store.bankroll < 1)
                }
            }
        }
    }

    private func startRound() {
        guard let bet = store.spendBet() else { return }
        activeBet = bet
        revealed = []
        busted = false
        var set = Set<Int>()
        while set.count < bombCount { set.insert(Int.random(in: 0..<16)) }
        mines = set
        inRound = true
        SoundEngine.shared.playCardDeal(count: 2)
    }

    private func tapTile(_ idx: Int) {
        guard inRound else { return }
        if mines.contains(idx) {
            busted = true
            inRound = false
            shake += 2
            store.registerLoss(amount: activeBet)
            SoundEngine.shared.playCrashBoom()
        } else {
            revealed.insert(idx)
            SoundEngine.shared.playChipTick(step: min(7, revealed.count))
            if revealed.count == 16 - bombCount { cashOut() }
        }
    }

    private func cashOut() {
        guard inRound, !revealed.isEmpty else { return }
        let payout = currentPayout
        inRound = false
        store.awardWin(payout, netLabel: "+$\(payout)!")
        SoundEngine.shared.playCashOut()
    }
}
