import SwiftUI

// MARK: - 4. CRASH (Multiplier Rocket Curve)

@MainActor
final class CrashModel: ObservableObject {
    @Published var multiplier: Double = 1.00
    @Published var isFlying = false
    @Published var crashed = false
    @Published var cashedOutAt: Double? = nil
    @Published var activeBet = 0
    @Published var history: [Double] = []

    private var crashPoint: Double = 2.0
    private var timer: Timer?
    private var elapsed: Double = 0
    private var lastTickSound: Double = 1.0

    func launch(store: CasinoStore) {
        guard !isFlying, let bet = store.spendBet() else { return }
        activeBet = bet
        multiplier = 1.00
        elapsed = 0
        lastTickSound = 1.0
        crashed = false
        cashedOutAt = nil
        isFlying = true

        let r = Double.random(in: 0.001...0.999)
        crashPoint = min(35.0, max(1.01, 0.90 / (1.0 - r))) // Real ~10% house edge + occasional brutal instant crashes!

        SoundEngine.shared.playDrawerOpen()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick(store: store) }
        }
    }

    private func tick(store: CasinoStore) {
        guard isFlying else { return }
        elapsed += 0.03
        multiplier = exp(elapsed * 0.24)

        if multiplier >= lastTickSound + 0.35 {
            lastTickSound = multiplier
            SoundEngine.shared.playChipTick(step: min(7, Int((multiplier - 1) * 1.5)))
        }

        if multiplier >= crashPoint {
            timer?.invalidate()
            timer = nil
            multiplier = crashPoint
            isFlying = false
            crashed = true
            history.insert(crashPoint, at: 0)
            if history.count > 5 { history.removeLast() }
            if cashedOutAt == nil {
                store.registerLoss(amount: activeBet)
            }
            SoundEngine.shared.playCrashBoom()
        }
    }

    func cashOut(store: CasinoStore) {
        guard isFlying, cashedOutAt == nil else { return }
        cashedOutAt = multiplier
        let payout = Int((Double(activeBet) * multiplier).rounded())
        store.awardWin(payout, netLabel: "+$\(payout)!")
        SoundEngine.shared.playCashOut()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}

struct CrashGameView: View {
    @ObservedObject var store: CasinoStore
    @StateObject private var model = CrashModel()

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Text("CRASH")
                    .font(.system(size: 8.5, weight: .black, design: .rounded))
                    .foregroundColor(Theme.charmViolet)
                Spacer()
                ForEach(Array(model.history.enumerated()), id: \.offset) { _, val in
                    Text(String(format: "%.2f×", val))
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .foregroundColor(val >= 2.0 ? Theme.drawMint : Theme.multCoral)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                        .monospacedDigit()
                }
            }

            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black.opacity(0.32))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 0.8))

                Canvas { ctx, size in
                    let norm = min(1.0, log(max(1.0, model.multiplier)) / 2.2)
                    var path = Path()
                    path.move(to: CGPoint(x: 12, y: size.height - 12))
                    let steps = 28
                    for s in 1...steps {
                        let t = Double(s) / Double(steps)
                        let x = 12 + (size.width - 24) * CGFloat(t * norm)
                        let y = (size.height - 12) - (size.height - 28) * CGFloat(pow(t * norm, 1.45))
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                    let lineColor: Color = model.crashed ? Theme.multCoral : (model.cashedOutAt != nil ? Theme.drawMint : Theme.charmViolet)
                    ctx.stroke(path, with: .color(lineColor), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                }

                VStack(spacing: 2) {
                    Text(String(format: "%.2f×", model.multiplier))
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundColor(
                            model.crashed ? Theme.multCoral :
                            model.cashedOutAt != nil ? Theme.drawMint : .white
                        )
                        .monospacedDigit()

                    if let out = model.cashedOutAt {
                        Text(String(format: "Cashed @ %.2f×!", out))
                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                            .foregroundColor(Theme.drawMint)
                    } else if model.crashed {
                        Text("BOOM! 🚀💥")
                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                            .foregroundColor(Theme.multCoral)
                    } else if model.isFlying {
                        Text("Cash out for $\(Int((Double(model.activeBet) * model.multiplier).rounded()))")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.holdAmber)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(spacing: 6) {
                if model.isFlying && model.cashedOutAt == nil {
                    Spacer()
                    Button("CASH OUT $\(Int((Double(model.activeBet) * model.multiplier).rounded()))") {
                        model.cashOut(store: store)
                    }
                    .buttonStyle(ToyButtonStyle(fill: Theme.holdAmber, lipColor: Theme.holdAmberLip, foreground: .black, horizontalPadding: 20, verticalPadding: 6))
                    Spacer()
                } else {
                    SharedBetBar(store: store, disabled: model.isFlying)
                    Spacer()
                    Button(model.isFlying ? "Wait…" : "LAUNCH") {
                        model.launch(store: store)
                    }
                    .buttonStyle(ToyButtonStyle(
                        fill: (!model.isFlying && store.bankroll >= 1) ? Theme.charmViolet : Color.white.opacity(0.14),
                        lipColor: (!model.isFlying && store.bankroll >= 1) ? Color(red: 0.45, green: 0.25, blue: 0.78) : Color.black.opacity(0.25),
                        horizontalPadding: 18,
                        verticalPadding: 6
                    ))
                    .disabled(model.isFlying || store.bankroll < 1)
                }
            }
        }
        .onDisappear { model.stop() }
    }
}

// MARK: - 5. ROULETTE (Compact Wheel Spinner)

enum RouletteBet: String, CaseIterable, Identifiable {
    case red = "RED 2×"
    case black = "BLK 2×"
    case odd = "ODD 2×"
    case green = "0 · 14×"
    var id: String { rawValue }
}

struct RouletteGameView: View {
    @ObservedObject var store: CasinoStore
    @State private var selectedBet: RouletteBet = .red
    @State private var wheelAngle: Double = 0
    @State private var spinning = false
    @State private var lastResult: Int? = nil
    @State private var message = "Pick a color or Green 0 and spin!"

    private let pockets: [(num: Int, color: Color, isRed: Bool)] = [
        (0, Theme.drawMint, false),
        (1, Theme.multCoral, true), (2, Color(white: 0.16), false),
        (3, Theme.multCoral, true), (4, Color(white: 0.16), false),
        (5, Theme.multCoral, true), (6, Color(white: 0.16), false),
        (7, Theme.multCoral, true), (8, Color(white: 0.16), false),
        (9, Theme.multCoral, true), (10, Color(white: 0.16), false),
        (11, Theme.multCoral, true), (12, Color(white: 0.16), false)
    ]

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 12) {
                ZStack {
                    Canvas { ctx, size in
                        let c = CGPoint(x: size.width / 2, y: size.height / 2)
                        let r = min(size.width, size.height) / 2 - 2
                        let step = (2 * Double.pi) / Double(pockets.count)
                        for (i, p) in pockets.enumerated() {
                            let start = Angle(radians: Double(i) * step - Double.pi / 2)
                            let end = Angle(radians: Double(i + 1) * step - Double.pi / 2)
                            var path = Path()
                            path.move(to: c)
                            path.addArc(center: c, radius: r, startAngle: start, endAngle: end, clockwise: false)
                            path.closeSubpath()
                            ctx.fill(path, with: .color(p.color))
                            ctx.stroke(path, with: .color(.white.opacity(0.2)), lineWidth: 1)
                        }
                    }
                    .rotationEffect(.degrees(wheelAngle))
                    .frame(width: 96, height: 96)

                    Circle()
                        .fill(Theme.obsidian)
                        .frame(width: 34, height: 34)
                        .overlay(
                            Text(lastResult.map { "\($0)" } ?? "🎯")
                                .font(.system(size: lastResult != nil ? 13 : 14, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                        )

                    TrianglePointer()
                        .fill(Theme.holdAmber)
                        .frame(width: 10, height: 8)
                        .offset(y: -49)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(message)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.85))
                        .lineLimit(2)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
                        ForEach(RouletteBet.allCases) { b in
                            let active = selectedBet == b
                            let tint: Color = b == .red ? Theme.multCoral : (b == .green ? Theme.drawMint : (b == .black ? Color(white: 0.28) : Theme.chipsBlue))
                            Button {
                                guard !spinning else { return }
                                SoundEngine.shared.playCardHold(held: true)
                                selectedBet = b
                            } label: {
                                Text(b.rawValue)
                                    .font(.system(size: 9, weight: .black, design: .rounded))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(tint.opacity(active ? 1.0 : 0.42))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                    .stroke(active ? Theme.holdAmber : Color.clear, lineWidth: 2)
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)

            HStack(spacing: 6) {
                SharedBetBar(store: store, disabled: spinning)
                Spacer()
                Button(spinning ? "Spinning…" : "SPIN") { spin() }
                    .buttonStyle(ToyButtonStyle(
                        fill: (!spinning && store.bankroll >= 1) ? Color(red: 0.98, green: 0.48, blue: 0.24) : Color.white.opacity(0.14),
                        lipColor: (!spinning && store.bankroll >= 1) ? Color(red: 0.72, green: 0.30, blue: 0.12) : Color.black.opacity(0.25),
                        horizontalPadding: 18,
                        verticalPadding: 5.5
                    ))
                    .disabled(spinning || store.bankroll < 1)
            }
        }
    }

    private func spin() {
        guard !spinning, let bet = store.spendBet() else { return }
        spinning = true
        let winnerIdx = Int.random(in: 0..<pockets.count)
        let pocket = pockets[winnerIdx]
        let sliceDeg = 360.0 / Double(pockets.count)
        let targetMod = (360.0 - (Double(winnerIdx) + 0.5) * sliceDeg).truncatingRemainder(dividingBy: 360.0)
        let currentMod = wheelAngle.truncatingRemainder(dividingBy: 360.0)
        let delta = 1440.0 + ((targetMod - currentMod + 360.0).truncatingRemainder(dividingBy: 360.0))

        SoundEngine.shared.playCardDeal(count: 3)
        withAnimation(.timingCurve(0.16, 0.92, 0.28, 1.0, duration: 1.55)) {
            wheelAngle += delta
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_580_000_000)
            lastResult = pocket.num
            spinning = false

            let won: Bool
            let mult: Int
            switch selectedBet {
            case .red: won = pocket.isRed; mult = 2
            case .black: won = (pocket.num != 0 && !pocket.isRed); mult = 2
            case .odd: won = (pocket.num % 2 == 1); mult = 2
            case .green: won = (pocket.num == 0); mult = 14
            }

            if won {
                let pay = bet * mult
                store.awardWin(pay, netLabel: "+$\(pay)!")
                message = "Landed on \(pocket.num)! Won $\(pay)!"
                SoundEngine.shared.playCashOut()
            } else {
                store.registerLoss(amount: bet)
                message = "Landed on \(pocket.num) · Missed!"
                SoundEngine.shared.playBust()
            }
        }
    }
}

private struct TrianglePointer: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

// MARK: - 6. PLINKO (Live Peg-Drop Multi-Ball Physics)

struct PlinkoBall: Identifiable {
    let id = UUID()
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var bet: Int
    var color: Color
}

struct PlinkoGameView: View {
    @ObservedObject var store: CasinoStore
    @State private var balls: [PlinkoBall] = []
    @State private var timer: Timer?
    @State private var lastBucketHit: Int? = nil
    @State private var lastStatus = "Drop balls · Hit edges for 12×!"
    private let mults: [Double] = [12, 4, 1.5, 0.5, 0.5, 1.5, 4, 12]
    private let bucketColors: [Color] = [
        Theme.multCoral, Color(red: 0.98, green: 0.54, blue: 0.22),
        Theme.holdAmber, Color(white: 0.35),
        Color(white: 0.35), Theme.holdAmber,
        Color(red: 0.98, green: 0.54, blue: 0.22), Theme.multCoral
    ]

    var body: some View {
        VStack(spacing: 5) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height - 22
                ZStack {
                    Canvas { ctx, size in
                        let rows = 6
                        let topPad: CGFloat = 14
                        let rowGap = (h - topPad - 12) / CGFloat(rows)
                        for r in 0..<rows {
                            let count = r + 3
                            let spacing = min(38, (w - 40) / CGFloat(rows + 2))
                            let startX = size.width / 2 - CGFloat(count - 1) * spacing / 2
                            let y = topPad + CGFloat(r) * rowGap
                            for c in 0..<count {
                                let px = startX + CGFloat(c) * spacing
                                let rect = CGRect(x: px - 2.6, y: y - 2.6, width: 5.2, height: 5.2)
                                ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.65)))
                            }
                        }

                        for b in balls {
                            let bx = b.x * size.width
                            let by = b.y * h
                            let rect = CGRect(x: bx - 5, y: by - 5, width: 10, height: 10)
                            ctx.fill(Path(ellipseIn: rect), with: .color(b.color))
                        }
                    }

                    VStack {
                        Spacer()
                        HStack(spacing: 3) {
                            ForEach(0..<mults.count, id: \.self) { i in
                                let lit = lastBucketHit == i
                                Text(mults[i].truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(mults[i]))×" : String(format: "%.1f×", mults[i]))
                                    .font(.system(size: 8.5, weight: .black, design: .rounded))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 19)
                                    .background(
                                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                                            .fill(bucketColors[i].opacity(lit ? 1.0 : 0.72))
                                    )
                                    .scaleEffect(lit ? 1.12 : 1.0)
                                    .animation(.spring(response: 0.16, dampingFraction: 0.55), value: lit)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(spacing: 6) {
                SharedBetBar(store: store)
                Spacer()
                Button("DROP") { dropBall() }
                    .buttonStyle(ToyButtonStyle(
                        fill: store.bankroll >= 1 ? Theme.chipsBlue : Color.white.opacity(0.14),
                        lipColor: store.bankroll >= 1 ? Theme.chipsBlueLip : Color.black.opacity(0.25),
                        horizontalPadding: 18,
                        verticalPadding: 5.5
                    ))
                    .disabled(store.bankroll < 1)
            }
        }
        .onAppear { startPhysics() }
        .onDisappear { timer?.invalidate(); timer = nil }
    }

    private func dropBall() {
        guard let bet = store.spendBet() else { return }
        let color: Color = [Theme.holdAmber, Theme.chipsBlue, Theme.drawMint, Theme.multCoral].randomElement()!
        balls.append(PlinkoBall(
            x: 0.5 + CGFloat.random(in: -0.03...0.03),
            y: 0.03,
            vx: CGFloat.random(in: -0.06...0.06),
            vy: 0.05,
            bet: bet,
            color: color
        ))
        SoundEngine.shared.playSlotTick()
    }

    private func startPhysics() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.02, repeats: true) { _ in
            Task { @MainActor in stepPhysics() }
        }
    }

    private func stepPhysics() {
        guard !balls.isEmpty else { return }
        var finished: [PlinkoBall] = []
        let dt: CGFloat = 0.02
        for i in balls.indices {
            balls[i].vy += 1.45 * dt
            balls[i].x += balls[i].vx * dt
            balls[i].y += balls[i].vy * dt

            let prevRow = Int((balls[i].y - balls[i].vy * dt) * 7.2)
            let curRow = Int(balls[i].y * 7.2)
            if curRow != prevRow && curRow >= 1 && curRow <= 6 {
                let kick: CGFloat = Bool.random() ? 1 : -1
                balls[i].vx = kick * CGFloat.random(in: 0.14...0.24) + CGFloat.random(in: -0.04...0.04)
                balls[i].vy *= 0.62
                SoundEngine.shared.playPegBounce(intensity: 0.8)
            }

            if balls[i].x < 0.06 { balls[i].x = 0.06; balls[i].vx = abs(balls[i].vx) * 0.65 }
            if balls[i].x > 0.94 { balls[i].x = 0.94; balls[i].vx = -abs(balls[i].vx) * 0.65 }
            if balls[i].y >= 0.98 { finished.append(balls[i]) }
        }

        if !finished.isEmpty {
            for b in finished {
                let bucket = min(mults.count - 1, max(0, Int(b.x * CGFloat(mults.count))))
                let mult = mults[bucket]
                let pay = Int((Double(b.bet) * mult).rounded())
                lastBucketHit = bucket
                if pay >= b.bet {
                    store.awardWin(pay, netLabel: "+$\(pay)")
                    SoundEngine.shared.playCashOut()
                } else {
                    store.bankroll += pay
                    store.registerLoss(amount: b.bet - pay)
                }
                lastStatus = "\(mult)× → $\(pay)"
            }
            balls.removeAll { $0.y >= 0.98 }
        }
    }
}
