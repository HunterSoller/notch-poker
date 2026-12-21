import SwiftUI

// MARK: - 4. KENO (4×5 Lucky Number Draw — Up to 120×!)

struct KenoGameView: View {
    @ObservedObject var store: CasinoStore
    @State private var picked: Set<Int> = [2, 7, 11, 14, 18]
    @State private var drawn: Set<Int> = []
    @State private var drawing = false
    @State private var status = "Pick up to 5 numbers · Hit 5 for 120×!"

    private let maxPicks = 5
    private let payouts: [Int: Double] = [0: 0, 1: 0.4, 2: 1.5, 3: 6.0, 4: 24.0, 5: 120.0]

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 6) {
                Text("Keno (\(picked.count)/\(maxPicks))")
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundColor(Theme.drawMint)
                Button("Auto") {
                    guard !drawing else { return }
                    picked = Set((1...20).shuffled().prefix(maxPicks))
                    drawn = []
                    SoundEngine.shared.playCardHold(held: true)
                }
                .font(.system(size: 8.5, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.white.opacity(0.14)))
                .buttonStyle(.plain)

                Spacer()
                Text(status)
                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.72))
                    .lineLimit(1)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 5), spacing: 4) {
                ForEach(1...20, id: \.self) { num in
                    let isPicked = picked.contains(num)
                    let isDrawn = drawn.contains(num)
                    let isHit = isPicked && isDrawn
                    Button {
                        toggle(num)
                    } label: {
                        Text("\(num)")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .foregroundColor(isHit ? .black : (isPicked ? .white : (isDrawn ? Theme.holdAmber : .white.opacity(0.6))))
                            .frame(maxWidth: .infinity)
                            .frame(height: 24)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(
                                        isHit ? Theme.drawMint :
                                        isPicked ? Theme.chipsBlue :
                                        isDrawn ? Theme.holdAmber.opacity(0.22) :
                                        Color.white.opacity(0.08)
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(drawing)
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                SharedBetBar(store: store, disabled: drawing)
                Spacer()
                Button(drawing ? "Drawing…" : "DRAW") { drawKeno() }
                    .buttonStyle(ToyButtonStyle(
                        fill: (!drawing && !picked.isEmpty && store.bankroll >= 1) ? Theme.drawMint : Color.white.opacity(0.14),
                        lipColor: (!drawing && !picked.isEmpty && store.bankroll >= 1) ? Theme.drawMintLip : Color.black.opacity(0.25),
                        horizontalPadding: 18,
                        verticalPadding: 5.5
                    ))
                    .disabled(drawing || picked.isEmpty || store.bankroll < 1)
            }
        }
    }

    private func toggle(_ n: Int) {
        guard !drawing else { return }
        drawn = []
        if picked.contains(n) {
            picked.remove(n)
            SoundEngine.shared.playCardHold(held: false)
        } else if picked.count < maxPicks {
            picked.insert(n)
            SoundEngine.shared.playCardHold(held: true)
        }
    }

    private func drawKeno() {
        guard !drawing, !picked.isEmpty, let bet = store.spendBet() else { return }
        drawing = true
        drawn = []
        let winners = Array((1...20).shuffled().prefix(6))

        Task { @MainActor in
            var hits = 0
            for (idx, w) in winners.enumerated() {
                try? await Task.sleep(nanoseconds: 110_000_000)
                drawn.insert(w)
                if picked.contains(w) {
                    hits += 1
                    SoundEngine.shared.playChipTick(step: min(7, hits + 2))
                } else {
                    SoundEngine.shared.playSlotTick()
                }
                status = "Ball \(idx + 1)/6 · \(hits) hit!"
            }

            drawing = false
            let mult = payouts[hits] ?? 0
            let pay = Int((Double(bet) * mult).rounded())
            if pay >= bet {
                store.awardWin(pay, netLabel: "+$\(pay)!")
                status = "\(hits) Hits! \(mult)× → $\(pay)!"
                SoundEngine.shared.playCashOut()
            } else {
                if pay > 0 { store.bankroll += pay }
                store.registerLoss(amount: bet - pay)
                status = "\(hits) Hit\(hits == 1 ? "" : "s") · Try again!"
            }
        }
    }
}

// MARK: - 5. TOWERS (5-Floor Ascending Door Climb!)

struct TowersGameView: View {
    @ObservedObject var store: CasinoStore
    @State private var hardMode = false
    @State private var inRound = false
    @State private var currentFloor = 0 // 0 = bottom
    @State private var trapsByFloor: [Set<Int>] = []
    @State private var chosenByFloor: [Int: Int] = [:]
    @State private var busted = false
    @State private var activeBet = 0

    private let floors = 5
    private var floorMults: [Double] {
        hardMode ? [2.8, 8.2, 24.0, 68.0, 195.0] : [1.4, 2.1, 3.1, 4.7, 7.2]
    }
    private var currentPayout: Int {
        guard currentFloor > 0 else { return activeBet }
        return Int((Double(activeBet) * floorMults[currentFloor - 1]).rounded())
    }

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                Button(hardMode ? "Hard (1 safe)" : "Easy (2 safe)") {
                    guard !inRound else { return }
                    hardMode.toggle()
                    SoundEngine.shared.playCardHold(held: hardMode)
                }
                .font(.system(size: 8.5, weight: .black, design: .rounded))
                .foregroundColor(hardMode ? Theme.multCoral : Theme.drawMint)
                .padding(.horizontal, 6.5)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.white.opacity(0.10)))
                .buttonStyle(.plain)

                Spacer()
                Text(busted ? "Trapped! Try again" : (inRound ? "Floor \(currentFloor + 1)/\(floors)" : "Climb to top!"))
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(busted ? Theme.multCoral : .white.opacity(0.68))
            }

            // 5 rows (drawn top-down so floor 5 sits at the summit!)
            VStack(spacing: 3) {
                ForEach((0..<floors).reversed(), id: \.self) { floor in
                    let isActive = inRound && floor == currentFloor
                    let isPassed = floor < currentFloor && !busted
                    HStack(spacing: 5) {
                        Text(String(format: "%.1f×", floorMults[floor]))
                            .font(.system(size: 8.5, weight: .black, design: .rounded))
                            .foregroundColor(isActive ? Theme.holdAmber : (isPassed ? Theme.drawMint : .white.opacity(0.45)))
                            .frame(width: 38, alignment: .trailing)
                            .monospacedDigit()

                        ForEach(0..<3, id: \.self) { door in
                            let chosen = chosenByFloor[floor] == door
                            let isTrap = trapsByFloor.indices.contains(floor) && trapsByFloor[floor].contains(door)
                            let showTrap = busted && isTrap && (chosen || floor <= currentFloor)
                            Button {
                                pickDoor(floor: floor, door: door)
                            } label: {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(
                                        showTrap ? Theme.multCoral :
                                        chosen && !isTrap ? Theme.drawMint.opacity(0.45) :
                                        isActive ? Theme.charmViolet.opacity(0.32) :
                                        Color.white.opacity(0.07)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .stroke(isActive ? Theme.holdAmber : Color.white.opacity(0.08), lineWidth: isActive ? 1.2 : 0.7)
                                    )
                                    .overlay(
                                        Text(showTrap ? "💀" : (chosen && !isTrap ? "⭐️" : ""))
                                            .font(.system(size: 11))
                                    )
                                    .frame(height: 21)
                            }
                            .buttonStyle(.plain)
                            .disabled(!isActive)
                        }
                    }
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                if inRound && currentFloor > 0 {
                    Spacer()
                    Button("CASH OUT $\(currentPayout)") { cashOut() }
                        .buttonStyle(ToyButtonStyle(fill: Theme.holdAmber, lipColor: Theme.holdAmberLip, foreground: .black, horizontalPadding: 18, verticalPadding: 5.5))
                    Spacer()
                } else if inRound {
                    Spacer()
                    Text("Pick a door on Floor 1")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.55))
                    Spacer()
                } else {
                    SharedBetBar(store: store)
                    Spacer()
                    Button("CLIMB") { startClimb() }
                        .buttonStyle(ToyButtonStyle(
                            fill: store.bankroll >= 1 ? Theme.charmViolet : Color.white.opacity(0.14),
                            lipColor: store.bankroll >= 1 ? Color(red: 0.45, green: 0.25, blue: 0.78) : Color.black.opacity(0.25),
                            horizontalPadding: 18,
                            verticalPadding: 5.5
                        ))
                        .disabled(store.bankroll < 1)
                }
            }
        }
    }

    private func startClimb() {
        guard let bet = store.spendBet() else { return }
        activeBet = bet
        currentFloor = 0
        chosenByFloor = [:]
        busted = false
        let trapCount = hardMode ? 2 : 1
        trapsByFloor = (0..<floors).map { _ in
            var s = Set<Int>()
            while s.count < trapCount { s.insert(Int.random(in: 0..<3)) }
            return s
        }
        inRound = true
        SoundEngine.shared.playCardDeal(count: 2)
    }

    private func pickDoor(floor: Int, door: Int) {
        guard inRound, floor == currentFloor else { return }
        chosenByFloor[floor] = door
        if trapsByFloor[floor].contains(door) {
            busted = true
            inRound = false
            store.registerLoss(amount: activeBet)
            SoundEngine.shared.playCrashBoom()
        } else {
            currentFloor += 1
            SoundEngine.shared.playChipTick(step: min(7, currentFloor + 1))
            if currentFloor >= floors {
                cashOut()
            }
        }
    }

    private func cashOut() {
        guard inRound, currentFloor > 0 else { return }
        let pay = currentPayout
        inRound = false
        store.awardWin(pay, netLabel: "+$\(pay)!")
        SoundEngine.shared.playStageClear()
    }
}

// MARK: - 6. PUMP (Trending Balloon Inflation Push-Your-Luck!)

struct PumpGameView: View {
    @ObservedObject var store: CasinoStore
    @State private var pumps = 0
    @State private var inRound = false
    @State private var popped = false
    @State private var popLimit = 4
    @State private var activeBet = 0
    @State private var shake: CGFloat = 0

    private let mults: [Double] = [1.0, 1.25, 1.65, 2.25, 3.20, 4.60, 6.80, 10.5, 17.0, 29.0, 50.0]

    private var currentMult: Double {
        mults[min(pumps, mults.count - 1)]
    }

    private var nextMult: Double {
        mults[min(pumps + 1, mults.count - 1)]
    }

    private var payout: Int {
        Int((Double(activeBet) * currentMult).rounded())
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(popped ? "POP! 💥" : (inRound ? String(format: "Next: %.2f×", nextMult) : "Pump without popping!"))
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .foregroundColor(popped ? Theme.multCoral : .white.opacity(0.68))
                Spacer()
                if inRound && pumps > 0 {
                    Text("$\(payout)")
                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                        .foregroundColor(Theme.holdAmber)
                        .monospacedDigit()
                }
            }

            Spacer(minLength: 0)

            // Bouncy growing cartoony balloon!
            ZStack {
                let scale = 0.72 + CGFloat(pumps) * 0.14
                Circle()
                    .fill(
                        RadialGradient(
                            colors: popped
                                ? [Color.white.opacity(0.25), Color.clear]
                                : [Color(red: 1.0, green: 0.45, blue: 0.62), Theme.multCoral],
                            center: .topLeading,
                            startRadius: 6,
                            endRadius: 55
                        )
                    )
                    .frame(width: 74, height: 74)
                    .scaleEffect(popped ? 1.45 : scale)
                    .opacity(popped ? 0.25 : 1.0)
                    .animation(.spring(response: 0.22, dampingFraction: 0.45), value: pumps)
                    .animation(.easeOut(duration: 0.18), value: popped)

                Text(popped ? "💥" : String(format: "%.2f×", currentMult))
                    .font(.system(size: popped ? 30 : 18, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .monospacedDigit()
            }
            .frame(height: 92)
            .modifier(ShakeEffect(amount: 5, shakesPerUnit: 3, animatableData: shake))
            .animation(.easeOut(duration: 0.22), value: shake)

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                if inRound {
                    Spacer()
                    Button("PUMP 💨") { doPump() }
                        .buttonStyle(ToyButtonStyle(fill: Theme.multCoral, lipColor: Theme.multCoralLip, horizontalPadding: 18, verticalPadding: 6))

                    if pumps > 0 {
                        Button("CASH $\(payout)") { cashOut() }
                            .buttonStyle(ToyButtonStyle(fill: Theme.holdAmber, lipColor: Theme.holdAmberLip, foreground: .black, horizontalPadding: 14, verticalPadding: 6))
                    }
                    Spacer()
                } else {
                    SharedBetBar(store: store)
                    Spacer()
                    Button("PLAY") { startPump() }
                        .buttonStyle(ToyButtonStyle(
                            fill: store.bankroll >= 1 ? Color(red: 1.0, green: 0.38, blue: 0.56) : Color.white.opacity(0.14),
                            lipColor: store.bankroll >= 1 ? Color(red: 0.72, green: 0.18, blue: 0.34) : Color.black.opacity(0.25),
                            horizontalPadding: 18,
                            verticalPadding: 6
                        ))
                        .disabled(store.bankroll < 1)
                }
            }
        }
    }

    private func startPump() {
        guard let bet = store.spendBet() else { return }
        activeBet = bet
        pumps = 0
        popped = false
        // Geometric survival roll matching juicy risk/reward
        var limit = 1
        while limit < mults.count - 1 && Double.random(in: 0...1) < 0.64 { // Tighter pop odds!
            limit += 1
        }
        popLimit = limit
        inRound = true
        SoundEngine.shared.playPumpInflate(level: 0)
    }

    private func doPump() {
        guard inRound else { return }
        pumps += 1
        if pumps >= popLimit {
            popped = true
            inRound = false
            shake += 2.2
            store.registerLoss(amount: activeBet)
            SoundEngine.shared.playBalloonPop()
        } else {
            SoundEngine.shared.playPumpInflate(level: pumps)
            if pumps == mults.count - 1 {
                cashOut()
            }
        }
    }

    private func cashOut() {
        guard inRound, pumps > 0 else { return }
        let pay = payout
        inRound = false
        store.awardWin(pay, netLabel: "+$\(pay)!")
        SoundEngine.shared.playStageClear()
    }
}
