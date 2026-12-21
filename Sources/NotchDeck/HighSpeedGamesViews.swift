import SwiftUI

// MARK: - 1. DICE (Slider Roll Over / Under — Stake #1 Classic!)

struct DiceGameView: View {
    @ObservedObject var store: CasinoStore
    @State private var target: Double = 50
    @State private var rollOver: Bool = true
    @State private var lastRoll: Double? = nil
    @State private var lastWon: Bool? = nil
    @State private var history: [(val: Double, won: Bool)] = []

    private var winChance: Double {
        rollOver ? max(2, min(96, 100 - target)) : max(2, min(96, target))
    }

    private var multiplier: Double {
        92.0 / winChance // Tighter ~8% casino edge!
    }

    var body: some View {
        VStack(spacing: 8) {
            // Live Stats Pills + Recent History
            HStack(spacing: 6) {
                statPill(title: "WIN %", value: String(format: "%.0f%%", winChance), color: Theme.chipsBlue)
                statPill(title: "PAYOUT", value: String(format: "%.2f×", multiplier), color: Theme.holdAmber)
                Spacer()
                HStack(spacing: 3) {
                    ForEach(Array(history.prefix(4).enumerated()), id: \.offset) { _, h in
                        Text(String(format: "%.0f", h.val))
                            .font(.system(size: 8, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(h.won ? Theme.drawMint : Theme.multCoral))
                            .monospacedDigit()
                    }
                }
            }

            Spacer(minLength: 0)

            // Big visual number bar with animated marker dot!
            VStack(spacing: 6) {
                ZStack(alignment: .leading) {
                    GeometryReader { geo in
                        let w = geo.size.width
                        let tFrac = CGFloat(target / 100.0)
                        // Track segments
                        HStack(spacing: 0) {
                            Rectangle()
                                .fill(rollOver ? Theme.multCoral.opacity(0.68) : Theme.drawMint.opacity(0.85))
                                .frame(width: w * tFrac)
                            Rectangle()
                                .fill(rollOver ? Theme.drawMint.opacity(0.85) : Theme.multCoral.opacity(0.68))
                                .frame(width: w * (1 - tFrac))
                        }
                        .clipShape(Capsule())
                        .frame(height: 16)
                        .offset(y: 7)

                        // Last roll marker pop!
                        if let roll = lastRoll {
                            let rX = max(14, min(w - 14, w * CGFloat(roll / 100.0)))
                            Text(String(format: "%.1f", roll))
                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                .foregroundColor(.black)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule()
                                        .fill(lastWon == true ? Theme.drawMint : Theme.multCoral)
                                        .shadow(color: .black.opacity(0.4), radius: 3, y: 1)
                                )
                                .position(x: rX, y: 4)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                }
                .frame(height: 30)

                HStack(spacing: 8) {
                    Button(rollOver ? "Roll Over \(Int(target))" : "Roll Under \(Int(target))") {
                        SoundEngine.shared.playCardHold(held: rollOver)
                        rollOver.toggle()
                    }
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.12)))
                    .buttonStyle(.plain)

                    Slider(value: $target, in: 4...96, step: 1)
                        .tint(Theme.holdAmber)
                }
            }
            .padding(.horizontal, 4)

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                SharedBetBar(store: store)
                Spacer()
                Button("ROLL") { rollDice() }
                    .buttonStyle(ToyButtonStyle(
                        fill: store.bankroll >= 1 ? Theme.chipsBlue : Color.white.opacity(0.14),
                        lipColor: store.bankroll >= 1 ? Theme.chipsBlueLip : Color.black.opacity(0.25),
                        horizontalPadding: 22,
                        verticalPadding: 6
                    ))
                    .disabled(store.bankroll < 1)
            }
        }
        .animation(.spring(response: 0.22, dampingFraction: 0.65), value: lastRoll)
    }

    private func statPill(title: String, value: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 7.5, weight: .black, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
            Text(value)
                .font(.system(size: 10.5, weight: .black, design: .rounded))
                .foregroundColor(color)
                .monospacedDigit()
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Capsule().fill(Color.black.opacity(0.28)))
    }

    private func rollDice() {
        guard let bet = store.spendBet() else { return }
        let roll = Double.random(in: 0.0...100.0)
        let won = rollOver ? (roll > target) : (roll < target)
        lastRoll = roll
        lastWon = won
        history.insert((roll, won), at: 0)
        if history.count > 6 { history.removeLast() }

        if won {
            let pay = Int((Double(bet) * multiplier).rounded())
            store.awardWin(pay, netLabel: "+$\(pay)!")
            SoundEngine.shared.playCashOut()
        } else {
            store.registerLoss(amount: bet)
            SoundEngine.shared.playBust()
        }
    }
}

// MARK: - 2. HI-LO (Addictive Card Streak Climber)

struct HiLoGameView: View {
    @ObservedObject var store: CasinoStore
    @State private var currentCard: PlayingCard = PlayingCard.fullDeck().first!
    @State private var nextCard: PlayingCard? = nil
    @State private var inRound = false
    @State private var streakCount = 0
    @State private var mult: Double = 1.0
    @State private var activeBet = 0
    @State private var status = "Bet Higher or Lower · Cash out anytime!"
    @State private var shake: CGFloat = 0

    private var higherMult: Double {
        let wins = max(1, 14 - currentCard.rank)
        return max(1.08, (13.0 / Double(wins)) * 0.96)
    }

    private var lowerMult: Double {
        let wins = max(1, currentCard.rank - 2)
        return max(1.08, (13.0 / Double(wins)) * 0.96)
    }

    private var cashValue: Int {
        Int((Double(activeBet) * mult).rounded())
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(inRound ? String(format: "Streak %d  ·  %.2f×", streakCount, mult) : "HI-LO STREAK")
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .foregroundColor(inRound ? Theme.holdAmber : .white.opacity(0.65))
                Spacer()
                if inRound && streakCount > 0 {
                    Button("CASH $\(cashValue)") {
                        cashOut()
                    }
                    .buttonStyle(ToyButtonStyle(fill: Theme.holdAmber, lipColor: Theme.holdAmberLip, foreground: .black, horizontalPadding: 10, verticalPadding: 3))
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 14) {
                MiniHoldemCard(card: currentCard, faceUp: true, highlight: streakCount >= 2, width: 58, height: 78)
                    .tactileTilt(maxAngle: 10, sheenOpacity: 0.25)

                VStack(spacing: 6) {
                    Text(status)
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.82))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)

                    if inRound {
                        HStack(spacing: 6) {
                            Button(String(format: "▲ Higher %.2f×", higherMult)) {
                                guess(higher: true)
                            }
                            .buttonStyle(ToyButtonStyle(fill: Theme.drawMint, lipColor: Theme.drawMintLip, horizontalPadding: 9, verticalPadding: 5.5))

                            Button(String(format: "▼ Lower %.2f×", lowerMult)) {
                                guess(higher: false)
                            }
                            .buttonStyle(ToyButtonStyle(fill: Theme.multCoral, lipColor: Theme.multCoralLip, horizontalPadding: 9, verticalPadding: 5.5))
                        }
                    }
                }
                .frame(maxWidth: 230)
            }
            .modifier(ShakeEffect(amount: 4.5, shakesPerUnit: 3, animatableData: shake))
            .animation(.easeOut(duration: 0.22), value: shake)

            Spacer(minLength: 0)

            if !inRound {
                HStack(spacing: 6) {
                    SharedBetBar(store: store)
                    Spacer()
                    Button("START") { startRound() }
                        .buttonStyle(ToyButtonStyle(
                            fill: store.bankroll >= 1 ? Theme.chipsBlue : Color.white.opacity(0.14),
                            lipColor: store.bankroll >= 1 ? Theme.chipsBlueLip : Color.black.opacity(0.25),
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
        currentCard = PlayingCard.fullDeck().first!
        streakCount = 0
        mult = 1.0
        inRound = true
        status = "Will next card beat \(currentCard.rankLabel)?"
        SoundEngine.shared.playCardDeal(count: 1)
    }

    private func guess(higher: Bool) {
        guard inRound else { return }
        let draw = PlayingCard.fullDeck().first!
        let stepMult = higher ? higherMult : lowerMult
        let isTie = draw.rank == currentCard.rank
        let correct = isTie || (higher ? draw.rank > currentCard.rank : draw.rank < currentCard.rank)

        withAnimation(Theme.squish) {
            currentCard = draw
        }

        if correct {
            streakCount += 1
            if !isTie { mult *= stepMult }
            status = isTie ? "Tie! Keep going free!" : "YES! Keep climbing or cash out!"
            SoundEngine.shared.playChipTick(step: min(7, streakCount))
        } else {
            inRound = false
            shake += 1.6
            store.registerLoss(amount: activeBet)
            status = "Missed (\(draw.rankLabel))! Lost $\(activeBet)"
            SoundEngine.shared.playBust()
        }
    }

    private func cashOut() {
        guard inRound, streakCount > 0 else { return }
        let pay = cashValue
        inRound = false
        store.awardWin(pay, netLabel: "+$\(pay)!")
        status = "Cashed out $\(pay)!"
        SoundEngine.shared.playCashOut()
    }
}

// MARK: - 3. LIMBO (Target Multiplier Chase + Near-Miss Count-Up)

struct LimboGameView: View {
    @ObservedObject var store: CasinoStore
    @State private var targetMult: Double = 2.0
    @State private var displayMult: Double = 1.00
    @State private var rolling = false
    @State private var lastWon: Bool? = nil
    @State private var history: [(val: Double, won: Bool)] = []

    private var winChance: Double { min(96.0, 97.0 / targetMult) }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Text(String(format: "WIN %.1f%%", winChance))
                    .font(.system(size: 8.5, weight: .black, design: .rounded))
                    .foregroundColor(Theme.holdAmber)
                Spacer()
                ForEach(Array(history.prefix(4).enumerated()), id: \.offset) { _, h in
                    Text(String(format: "%.2f×", h.val))
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .foregroundColor(h.won ? Theme.drawMint : Theme.multCoral)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                        .monospacedDigit()
                }
            }

            Spacer(minLength: 0)

            Text(String(format: "%.2f×", displayMult))
                .font(.system(size: 40, weight: .black, design: .rounded))
                .foregroundColor(
                    lastWon == true ? Theme.drawMint :
                    lastWon == false ? Theme.multCoral : .white
                )
                .monospacedDigit()
                .contentTransition(.numericText())

            // Preset target multiplier buttons
            HStack(spacing: 4) {
                Text("Target:")
                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.55))
                ForEach([1.5, 2.0, 3.0, 5.0, 10.0, 25.0, 100.0], id: \.self) { m in
                    Button(m.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(m))×" : String(format: "%.1f×", m)) {
                        guard !rolling else { return }
                        SoundEngine.shared.playCardHold(held: false)
                        targetMult = m
                    }
                    .font(.system(size: 8.5, weight: .black, design: .rounded))
                    .foregroundColor(targetMult == m ? .black : .white.opacity(0.8))
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2.5)
                    .background(Capsule().fill(targetMult == m ? Theme.holdAmber : Color.white.opacity(0.10)))
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                SharedBetBar(store: store, disabled: rolling)
                Spacer()
                Button(rolling ? "…" : "PLAY") { runLimbo() }
                    .buttonStyle(ToyButtonStyle(
                        fill: (!rolling && store.bankroll >= 1) ? Theme.holdAmber : Color.white.opacity(0.14),
                        lipColor: (!rolling && store.bankroll >= 1) ? Theme.holdAmberLip : Color.black.opacity(0.25),
                        foreground: (!rolling && store.bankroll >= 1) ? .black : .white.opacity(0.4),
                        horizontalPadding: 22,
                        verticalPadding: 6
                    ))
                    .disabled(rolling || store.bankroll < 1)
            }
        }
    }

    private func runLimbo() {
        guard !rolling, let bet = store.spendBet() else { return }
        rolling = true
        lastWon = nil
        displayMult = 1.00

        let r = Double.random(in: 0.001...0.999)
        let result = min(250.0, max(1.00, 0.91 / (1.0 - r))) // Real casino edge — creates killer near-misses!
        let won = result >= targetMult

        Task { @MainActor in
            let steps = 12
            for i in 1...steps {
                let t = Double(i) / Double(steps)
                displayMult = 1.0 + (result - 1.0) * pow(t, 1.35)
                if i % 3 == 0 { SoundEngine.shared.playSlotTick() }
                try? await Task.sleep(nanoseconds: 26_000_000)
            }
            displayMult = result
            lastWon = won
            history.insert((result, won), at: 0)
            if history.count > 6 { history.removeLast() }
            rolling = false

            if won {
                let pay = Int((Double(bet) * targetMult).rounded())
                store.awardWin(pay, netLabel: "+$\(pay)!")
                SoundEngine.shared.playCashOut()
            } else {
                store.registerLoss(amount: bet)
                SoundEngine.shared.playBust()
            }
        }
    }
}
