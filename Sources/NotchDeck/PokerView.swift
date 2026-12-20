import SwiftUI

struct PokerView: View {
    @ObservedObject var engine: PokerEngine

    var body: some View {
        ZStack {
            VStack(spacing: 6) {
                topStrip

                // 5 crisp cartoony playing cards
                HStack(spacing: 7) {
                    ForEach(Array(engine.hand.enumerated()), id: \.element.id) { idx, card in
                        let pop = engine.pops.last(where: { $0.slotIndex == idx })
                        ZStack(alignment: .top) {
                            CartoonCardView(card: card)
                                .onTapGesture {
                                    engine.toggleHold(idx)
                                }
                                .tactileTilt(maxAngle: 9, sheenOpacity: 0.25)
                                .offset(y: card.isHeld ? -6 : 0)
                                .scaleEffect(card.isBouncing ? 1.12 : 1.0)
                                .rotationEffect(.degrees(card.isHeld ? 0 : card.restingTilt))
                                .animation(Theme.squish, value: card.isHeld)
                                .animation(Theme.pop, value: card.isBouncing)

                            if let pop {
                                Text(pop.text)
                                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(Capsule().fill(pop.color))
                                    .offset(y: -16)
                                    .transition(.scale.combined(with: .opacity))
                                    .allowsHitTesting(false)
                            }
                        }
                    }
                }
                .padding(.top, 2)
                .modifier(ShakeEffect(amount: 4, shakesPerUnit: 3, animatableData: engine.shakeTrigger))
                .animation(.easeOut(duration: 0.22), value: engine.shakeTrigger)

                bottomBar
            }

            // Center score pop sticker (+2M, ×2!, +144!)
            if let centerPop = engine.pops.last(where: { $0.slotIndex == -1 }) {
                Text(centerPop.text)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(centerPop.color)
                            .overlay(Capsule().stroke(Color.white.opacity(0.4), lineWidth: 1.5))
                            .shadow(color: .black.opacity(0.4), radius: 6, y: 3)
                    )
                    .offset(y: -2)
                    .transition(.scale(scale: 0.5).combined(with: .opacity))
                    .allowsHitTesting(false)
            }

            if engine.phase == .shop {
                charmPickerOverlay
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }

            if engine.phase == .gameOver {
                gameOverOverlay
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        .animation(.spring(response: 0.2, dampingFraction: 0.72), value: engine.pops)
    }

    private var topStrip: some View {
        HStack(spacing: 6) {
            // Compact stage progress bar
            HStack(spacing: 5) {
                Text("S\(engine.stage)")
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .foregroundColor(Theme.holdAmber)

                GeometryReader { geo in
                    let pct = min(1.0, CGFloat(engine.stageScore) / CGFloat(max(1, engine.stageTarget)))
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.12))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Theme.chipsBlue, Theme.charmViolet],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(pct > 0 ? 5 : 0, geo.size.width * pct))
                            .animation(.spring(response: 0.30, dampingFraction: 0.78), value: pct)
                    }
                }
                .frame(width: 68, height: 5)

                Text("\(engine.stageScore)/\(engine.stageTarget)")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.secondaryText)
                    .monospacedDigit()
            }

            Spacer(minLength: 4)

            // Cute tiny Charm sticker pills
            HStack(spacing: 3.5) {
                ForEach(Array(engine.charms.enumerated()), id: \.element.id) { idx, charm in
                    let firing = engine.activeCharmIndex == idx
                    HStack(spacing: 2.5) {
                        Image(systemName: charm.icon)
                            .font(.system(size: 8, weight: .bold))
                        Text(charm.label)
                            .font(.system(size: 7.5, weight: .black, design: .rounded))
                    }
                    .foregroundColor(firing ? .black : charm.color)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2.5)
                    .background(
                        Capsule()
                            .fill(firing ? charm.color : charm.color.opacity(0.18))
                            .overlay(Capsule().stroke(charm.color.opacity(firing ? 1 : 0.45), lineWidth: 1))
                    )
                    .scaleEffect(firing ? 1.16 : 1.0)
                    .animation(Theme.pop, value: firing)
                    .help("\(charm.label): \(charm.effect)")
                }
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 6) {
            // Friendly rounded hand rank + Chips × Mult bubbles
            HStack(spacing: 4) {
                Text(engine.currentHandRank.rawValue)
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundColor(engine.currentHandRank.badgeColor)
                    .frame(minWidth: 46, alignment: .leading)
                    .lineLimit(1)

                Text("\(engine.liveChips)")
                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.chipsBlue))
                    .contentTransition(.numericText())

                Text("×")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))

                let multStr = engine.liveMult.truncatingRemainder(dividingBy: 1) == 0
                    ? "\(Int(engine.liveMult))"
                    : String(format: "%.1f", engine.liveMult)
                Text(multStr)
                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.multCoral))
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3.5)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1))
            )

            Spacer(minLength: 2)

            Button {
                engine.drawReplacements()
            } label: {
                Text("Draw \(engine.drawsLeft)")
            }
            .buttonStyle(ToyButtonStyle(
                fill: (engine.drawsLeft > 0 && engine.phase == .playing) ? Theme.drawMint : Color.white.opacity(0.14),
                lipColor: (engine.drawsLeft > 0 && engine.phase == .playing) ? Theme.drawMintLip : Color.black.opacity(0.25),
                foreground: (engine.drawsLeft > 0 && engine.phase == .playing) ? .white : .white.opacity(0.45),
                horizontalPadding: 10,
                verticalPadding: 4.5
            ))
            .disabled(engine.drawsLeft <= 0 || engine.phase != .playing)

            Button {
                engine.playHand()
            } label: {
                Text("Play \(engine.handsLeft)")
            }
            .buttonStyle(ToyButtonStyle(
                fill: engine.phase == .playing ? Theme.multCoral : Color.white.opacity(0.14),
                lipColor: engine.phase == .playing ? Theme.multCoralLip : Color.black.opacity(0.25),
                foreground: engine.phase == .playing ? .white : .white.opacity(0.45),
                horizontalPadding: 11,
                verticalPadding: 4.5
            ))
            .disabled(engine.phase != .playing)
        }
    }

    private var charmPickerOverlay: some View {
        VStack(spacing: 7) {
            HStack {
                Text("Stage \(engine.stage) Clear! Pick a Sticker")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundColor(Theme.holdAmber)
                Spacer()
                Button("Skip") {
                    engine.skipShop()
                }
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .foregroundColor(Theme.secondaryText)
                .buttonStyle(.plain)
            }

            HStack(spacing: 7) {
                ForEach(engine.shopOptions) { charm in
                    Button {
                        engine.pickCharm(charm)
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: charm.icon)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(charm.color)
                            Text(charm.label)
                                .font(.system(size: 9.5, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                            Text(charm.effect)
                                .font(.system(size: 8, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.72))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(6)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.white.opacity(0.08))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(charm.color.opacity(0.75), lineWidth: 1.5)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .tactileTilt(maxAngle: 7, sheenOpacity: 0.22)
                }
            }
            .frame(height: 76)
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color(red: 0.11, green: 0.11, blue: 0.13).opacity(0.96))
        )
    }

    private var gameOverOverlay: some View {
        VStack(spacing: 6) {
            Text("Out of Hands!")
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundColor(Theme.multCoral)

            HStack(spacing: 14) {
                Text("Score \(engine.totalScore)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text("Best \(engine.bestScore)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.holdAmber)
            }

            Button("Play Again") {
                engine.startNewRun()
            }
            .buttonStyle(ToyButtonStyle(
                fill: Theme.holdAmber,
                lipColor: Theme.holdAmberLip,
                foreground: .black,
                horizontalPadding: 14,
                verticalPadding: 5
            ))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color(red: 0.11, green: 0.11, blue: 0.13).opacity(0.95))
        )
    }
}

/// Plump, friendly Apple Arcade–style cartoony playing card.
struct CartoonCardView: View {
    let card: PlayingCard

    var body: some View {
        ZStack {
            // Soft toy-like 3D edge thickness lip
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(card.isHeld ? Theme.holdAmberLip : Theme.cardLip)
                .offset(y: 3)

            // Warm cream card face
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Theme.cardFace)
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(
                            card.isHeld ? Theme.holdAmber : Color.black.opacity(0.10),
                            lineWidth: card.isHeld ? 2.5 : 1
                        )
                )

            // Crisp corner rank + playful center suit emblem
            VStack(spacing: 0) {
                HStack {
                    Text(card.rankLabel)
                        .font(.system(size: 11.5, weight: .black, design: .rounded))
                        .foregroundColor(card.suit.color)
                    Spacer()
                }
                .padding(.top, 5)
                .padding(.leading, 6)

                Spacer()

                Image(systemName: card.suit.symbolName)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(card.suit.color)
                    .offset(y: -3)

                Spacer()
            }

            // Bottom-right subtle mirrored suit dot
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Image(systemName: card.suit.symbolName)
                        .font(.system(size: 7.5, weight: .bold))
                        .foregroundColor(card.suit.color.opacity(0.55))
                        .padding(.bottom, 5)
                        .padding(.trailing, 6)
                }
            }

            // Playful amber sticker dot when held
            if card.isHeld {
                VStack {
                    Spacer()
                    Text("HOLD")
                        .font(.system(size: 6.5, weight: .black, design: .rounded))
                        .foregroundColor(.black)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Theme.holdAmber))
                        .offset(y: 5.5)
                }
            }
        }
        .frame(width: 56, height: 73)
    }
}
