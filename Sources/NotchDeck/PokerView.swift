import SwiftUI

/// Crystal-clear, competitive Apple-style cartoony 1v1 Heads-Up Texas Hold'em table.
struct PokerView: View {
    @ObservedObject var engine: HoldemEngine

    var body: some View {
        VStack(spacing: 6) {
            rivalRow
            communityRow
                .modifier(ShakeEffect(amount: 4.5, shakesPerUnit: 3, animatableData: engine.shakeTrigger))
                .animation(.easeOut(duration: 0.22), value: engine.shakeTrigger)
            playerRow
        }
    }

    // MARK: - Top Row: Named Rival + Stack Bar + Pot

    private var rivalRow: some View {
        HStack(spacing: 7) {
            // Rival avatar with active-turn ring
            ZStack {
                Circle()
                    .fill(engine.turn == .rival ? engine.rival.accent.opacity(0.35) : Color.white.opacity(0.10))
                    .frame(width: 26, height: 26)
                Text(engine.rival.emoji)
                    .font(.system(size: 13.5))
            }
            .overlay(
                Circle()
                    .stroke(engine.turn == .rival ? engine.rival.accent : Color.white.opacity(0.14), lineWidth: engine.turn == .rival ? 2 : 0.8)
            )

            // Rival name, stack, and visual knockout bar
            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 3.5) {
                    Text(engine.rival.name)
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    if !engine.playerIsButton {
                        dealerChip
                    }
                    Text("$\(engine.rivalChips)")
                        .font(.system(size: 9.5, weight: .black, design: .rounded))
                        .foregroundColor(engine.rival.accent)
                        .monospacedDigit()
                }

                // Mini chip-share tug-of-war bar (shows how close they are to going broke!)
                GeometryReader { geo in
                    let pct = min(1.0, max(0, CGFloat(engine.rivalChips) / CGFloat(max(1, engine.totalTableChips))))
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.12))
                        Capsule()
                            .fill(engine.rival.accent)
                            .frame(width: max(pct > 0 ? 4 : 0, geo.size.width * pct))
                            .animation(.spring(response: 0.32, dampingFraction: 0.8), value: pct)
                    }
                }
                .frame(width: 72, height: 4)
            }

            // Rival's 2 cards (flip open at showdown!)
            HStack(spacing: 3) {
                ForEach(engine.rivalHand) { card in
                    MiniHoldemCard(
                        card: card,
                        faceUp: engine.rivalCardsRevealed,
                        highlight: engine.rivalCardsRevealed && engine.winningCardIDs.contains(card.id),
                        accentBack: engine.rival.accent,
                        width: 24,
                        height: 32
                    )
                }
            }

            // Clear action OR showdown hand bubble
            if let bubble = engine.rivalActionBubble, !engine.rivalCardsRevealed {
                Text(bubble)
                    .font(.system(size: 8, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(engine.rival.accent.opacity(0.85)))
                    .lineLimit(1)
            } else if engine.rivalBet > 0 && !engine.handEnded {
                Text("In $\(engine.rivalBet)")
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.75))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(Color.white.opacity(0.11)))
                    .monospacedDigit()
            } else if let rLabel = engine.rivalHandLabel {
                Text(rLabel)
                    .font(.system(size: 8, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.white.opacity(0.18)))
                    .lineLimit(1)
            }

            Spacer(minLength: 2)

            // Pot badge (+ winning/losing delta flash at end of hand)
            VStack(alignment: .trailing, spacing: 0.5) {
                Text("POT")
                    .font(.system(size: 7, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.42))
                    .tracking(0.6)
                Text(engine.resultDelta ?? "$\(engine.pot)")
                    .font(.system(size: 12.5, weight: .black, design: .rounded))
                    .foregroundColor(
                        engine.resultDelta != nil
                            ? (engine.resultDeltaPositive ? Theme.drawMint : Theme.multCoral)
                            : Theme.holdAmber
                    )
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 8.5)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.32))
                    .overlay(
                        Capsule().stroke(
                            engine.resultDelta != nil
                                ? (engine.resultDeltaPositive ? Theme.drawMint.opacity(0.55) : Theme.multCoral.opacity(0.55))
                                : Theme.holdAmber.opacity(0.35),
                            lineWidth: 1
                        )
                    )
            )
        }
        .animation(.spring(response: 0.22, dampingFraction: 0.72), value: engine.rivalActionBubble)
    }

    // MARK: - Center: Street Header + 5 Community Cards + Clear Status

    private var communityRow: some View {
        VStack(spacing: 4) {
            // Micro street + blinds indicator for instant clarity
            HStack(spacing: 6) {
                Text(engine.street.label)
                    .font(.system(size: 7.5, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.70))
                    .tracking(0.8)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(Color.white.opacity(0.09)))

                Text("Blinds $\(engine.smallBlind)/$\(engine.bigBlind)")
                    .font(.system(size: 8, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.42))
                    .monospacedDigit()

                Spacer()

                Text("Hand #\(engine.handNumber)")
                    .font(.system(size: 8, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.36))
                    .monospacedDigit()
            }
            .padding(.horizontal, 8)

            HStack(spacing: 6) {
                ForEach(0..<5, id: \.self) { idx in
                    if idx < engine.community.count {
                        let card = engine.community[idx]
                        MiniHoldemCard(
                            card: card,
                            faceUp: true,
                            highlight: engine.winningCardIDs.contains(card.id),
                            accentBack: engine.rival.accent,
                            width: 45,
                            height: 60
                        )
                        .tactileTilt(maxAngle: 7, sheenOpacity: 0.18)
                        .transition(.scale(scale: 0.72).combined(with: .opacity))
                    } else {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.11), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            .frame(width: 45, height: 60)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color.white.opacity(0.025))
                            )
                    }
                }
            }
            .animation(Theme.squish, value: engine.community.count)

            Text(engine.statusText)
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .foregroundColor(
                    engine.handEnded
                        ? (engine.resultDeltaPositive ? Theme.drawMint : Theme.multCoral)
                        : Color.white.opacity(0.80)
                )
                .lineLimit(1)
                .frame(height: 13)
        }
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.black.opacity(0.24))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.06), lineWidth: 0.8))
        )
    }

    // MARK: - Bottom Row: Your Cards + Live Hand + Clear Action Pills

    private var playerRow: some View {
        HStack(spacing: 7) {
            HStack(spacing: 4.5) {
                ForEach(engine.playerHand) { card in
                    MiniHoldemCard(
                        card: card,
                        faceUp: true,
                        highlight: engine.winningCardIDs.contains(card.id),
                        accentBack: engine.rival.accent,
                        width: 37,
                        height: 49
                    )
                    .tactileTilt(maxAngle: 10, sheenOpacity: 0.24)
                }
            }

            VStack(alignment: .leading, spacing: 2.5) {
                HStack(spacing: 3.5) {
                    Text("You")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.85))
                    if engine.playerIsButton {
                        dealerChip
                    }
                    Text("$\(engine.playerChips)")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(Theme.drawMint)
                        .monospacedDigit()
                }

                HStack(spacing: 4) {
                    if let best = engine.playerBestHand {
                        Text(best.shortLabel)
                            .font(.system(size: 8.5, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 1.8)
                            .background(Capsule().fill(best.badgeColor))
                            .lineLimit(1)
                    }
                    if engine.playerBet > 0 && !engine.handEnded {
                        Text("In $\(engine.playerBet)")
                            .font(.system(size: 7.5, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.55))
                            .monospacedDigit()
                    }
                }
            }

            Spacer(minLength: 2)

            if engine.handEnded {
                Button {
                    engine.dealNextHand()
                } label: {
                    switch engine.outcome {
                    case .ongoing:
                        Text("Next Hand")
                    case .rivalBusted:
                        let nextName = RivalProfile.ladder[min(engine.rivalIndex + 1, RivalProfile.ladder.count - 1)].name
                        Text("Face \(nextName)")
                    case .champion:
                        Text("Play Again")
                    case .playerBusted:
                        Text("Rematch \(engine.rival.name)")
                    }
                }
                .buttonStyle(ToyButtonStyle(
                    fill: Theme.holdAmber,
                    lipColor: Theme.holdAmberLip,
                    foreground: .black,
                    horizontalPadding: 13,
                    verticalPadding: 6
                ))
            } else {
                let isMyTurn = (engine.turn == .player)
                HStack(spacing: 4) {
                    Button("Fold") {
                        engine.playerFold()
                    }
                    .buttonStyle(ToyButtonStyle(
                        fill: isMyTurn ? Theme.multCoral : Color.white.opacity(0.10),
                        lipColor: isMyTurn ? Theme.multCoralLip : Color.black.opacity(0.2),
                        foreground: isMyTurn ? .white : .white.opacity(0.35),
                        horizontalPadding: 8,
                        verticalPadding: 5.5
                    ))
                    .disabled(!isMyTurn)

                    Button(engine.playerToCall == 0 ? "Check" : "Call $\(min(engine.playerToCall, engine.playerChips))") {
                        engine.playerCheckOrCall()
                    }
                    .buttonStyle(ToyButtonStyle(
                        fill: isMyTurn ? Theme.chipsBlue : Color.white.opacity(0.10),
                        lipColor: isMyTurn ? Theme.chipsBlueLip : Color.black.opacity(0.2),
                        foreground: isMyTurn ? .white : .white.opacity(0.35),
                        horizontalPadding: 8.5,
                        verticalPadding: 5.5
                    ))
                    .disabled(!isMyTurn)

                    Button("Raise") {
                        engine.playerRaise()
                    }
                    .buttonStyle(ToyButtonStyle(
                        fill: engine.canPlayerRaise ? Theme.drawMint : Color.white.opacity(0.10),
                        lipColor: engine.canPlayerRaise ? Theme.drawMintLip : Color.black.opacity(0.2),
                        foreground: engine.canPlayerRaise ? .white : .white.opacity(0.35),
                        horizontalPadding: 8.5,
                        verticalPadding: 5.5
                    ))
                    .disabled(!engine.canPlayerRaise)
                    .help("Raise to $\(engine.playerRaiseToTotal)")

                    Button("All-In") {
                        engine.playerAllIn()
                    }
                    .buttonStyle(ToyButtonStyle(
                        fill: engine.canPlayerAllIn ? Theme.holdAmber : Color.white.opacity(0.10),
                        lipColor: engine.canPlayerAllIn ? Theme.holdAmberLip : Color.black.opacity(0.2),
                        foreground: engine.canPlayerAllIn ? .black : .white.opacity(0.35),
                        horizontalPadding: 7.5,
                        verticalPadding: 5.5
                    ))
                    .disabled(!engine.canPlayerAllIn)
                }
            }
        }
    }

    private var dealerChip: some View {
        Text("D")
            .font(.system(size: 6.5, weight: .black, design: .rounded))
            .foregroundColor(.black)
            .frame(width: 11, height: 11)
            .background(Circle().fill(Theme.holdAmber))
    }
}

struct MiniHoldemCard: View {
    let card: PlayingCard
    var faceUp: Bool
    var highlight: Bool = false
    var accentBack: Color = Theme.chipsBlue
    var width: CGFloat
    var height: CGFloat

    var body: some View {
        ZStack {
            if faceUp {
                RoundedRectangle(cornerRadius: width * 0.2, style: .continuous)
                    .fill(highlight ? Theme.holdAmberLip : Theme.cardLip)
                    .offset(y: 2.5)

                RoundedRectangle(cornerRadius: width * 0.2, style: .continuous)
                    .fill(Theme.cardFace)
                    .overlay(
                        RoundedRectangle(cornerRadius: width * 0.2, style: .continuous)
                            .stroke(
                                highlight ? Theme.holdAmber : Color.black.opacity(0.10),
                                lineWidth: highlight ? 2.2 : 0.8
                            )
                    )

                if width <= 30 {
                    VStack(spacing: 0) {
                        Text(card.rankLabel)
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .foregroundColor(card.suit.color)
                        Image(systemName: card.suit.symbolName)
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(card.suit.color)
                    }
                } else {
                    VStack(spacing: 0) {
                        HStack {
                            Text(card.rankLabel)
                                .font(.system(size: width * 0.24, weight: .black, design: .rounded))
                                .foregroundColor(card.suit.color)
                            Spacer()
                        }
                        .padding(.top, height * 0.06)
                        .padding(.leading, width * 0.11)

                        Spacer()

                        Image(systemName: card.suit.symbolName)
                            .font(.system(size: width * 0.37, weight: .bold))
                            .foregroundColor(card.suit.color)
                            .offset(y: -height * 0.06)

                        Spacer()
                    }
                }
            } else {
                RoundedRectangle(cornerRadius: width * 0.2, style: .continuous)
                    .fill(Color.black.opacity(0.45))
                    .offset(y: 2)

                RoundedRectangle(cornerRadius: width * 0.2, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [accentBack, accentBack.opacity(0.65)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: width * 0.15, style: .continuous)
                            .stroke(Color.white.opacity(0.55), lineWidth: 1)
                            .padding(2.5)
                    )
                    .overlay(
                        Image(systemName: "suit.spade.fill")
                            .font(.system(size: width * 0.34, weight: .bold))
                            .foregroundColor(.white.opacity(0.88))
                    )
            }
        }
        .frame(width: width, height: height)
    }
}
