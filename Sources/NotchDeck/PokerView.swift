import SwiftUI

/// Crisp, instantly readable Apple-style cartoony 1v1 Texas Hold'em table.
struct PokerView: View {
    @ObservedObject var engine: HoldemEngine

    var body: some View {
        VStack(spacing: 7) {
            // Top Row: Bot stack + mini face-down/revealed hole cards + Center Pot
            botRow

            // Middle Row: 5 Community Cards (Flop / Turn / River)
            communityRow
                .modifier(ShakeEffect(amount: 4, shakesPerUnit: 3, animatableData: engine.shakeTrigger))
                .animation(.easeOut(duration: 0.22), value: engine.shakeTrigger)

            // Bottom Row: Your 2 cards + Live Hand Rank + Action Pills (Fold / Check-Call / Raise)
            playerRow
        }
    }

    // MARK: - Top Row: Bot + Pot

    private var botRow: some View {
        HStack(spacing: 8) {
            // Bot avatar badge + stack
            HStack(spacing: 5) {
                ZStack {
                    Circle()
                        .fill(engine.turn == .bot ? Theme.charmViolet : Color.white.opacity(0.12))
                        .frame(width: 24, height: 24)
                    Text("🤖")
                        .font(.system(size: 13))
                }
                .overlay(
                    Circle()
                        .stroke(engine.turn == .bot ? Theme.holdAmber : Color.clear, lineWidth: 1.5)
                )

                VStack(alignment: .leading, spacing: 0.5) {
                    HStack(spacing: 3) {
                        Text("Bot")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.92))
                        if !engine.playerIsButton {
                            dealerChip
                        }
                    }
                    Text("$\(engine.botChips)")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(Theme.holdAmber)
                        .monospacedDigit()
                }
            }

            // Bot's 2 tiny hole cards (face down until showdown!)
            HStack(spacing: 3.5) {
                ForEach(engine.botHand) { card in
                    MiniHoldemCard(
                        card: card,
                        faceUp: engine.botCardsRevealed,
                        highlight: engine.botCardsRevealed && engine.winningCardIDs.contains(card.id),
                        width: 25,
                        height: 33
                    )
                }
            }

            if let bubble = engine.botActionBubble {
                Text(bubble)
                    .font(.system(size: 8, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.white.opacity(0.16)))
                    .transition(.scale.combined(with: .opacity))
            }

            Spacer()

            // Center-right Pot Pill
            VStack(alignment: .trailing, spacing: 1) {
                Text("POT")
                    .font(.system(size: 7.5, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.45))
                    .tracking(0.6)
                Text("$\(engine.pot)")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundColor(Theme.holdAmber)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 3.5)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.32))
                    .overlay(Capsule().stroke(Theme.holdAmber.opacity(0.35), lineWidth: 1))
            )
        }
        .animation(.spring(response: 0.22, dampingFraction: 0.72), value: engine.botActionBubble)
    }

    // MARK: - Middle Row: 5 Community Cards

    private var communityRow: some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                ForEach(0..<5, id: \.self) { idx in
                    if idx < engine.community.count {
                        let card = engine.community[idx]
                        MiniHoldemCard(
                            card: card,
                            faceUp: true,
                            highlight: engine.winningCardIDs.contains(card.id),
                            width: 45,
                            height: 60
                        )
                        .tactileTilt(maxAngle: 7, sheenOpacity: 0.18)
                        .transition(.scale(scale: 0.72).combined(with: .opacity))
                    } else {
                        // Subtle ghost slot showing upcoming Flop / Turn / River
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

            // Crisp single-line status readout (never confusing!)
            Text(engine.statusText)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(engine.handEnded ? Theme.holdAmber : Color.white.opacity(0.75))
                .lineLimit(1)
                .frame(height: 13)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.black.opacity(0.22))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.06), lineWidth: 0.8))
        )
    }

    // MARK: - Bottom Row: Player Cards + Actions

    private var playerRow: some View {
        HStack(spacing: 8) {
            // Player's 2 plump hole cards
            HStack(spacing: 5) {
                ForEach(engine.playerHand) { card in
                    MiniHoldemCard(
                        card: card,
                        faceUp: true,
                        highlight: engine.winningCardIDs.contains(card.id),
                        width: 38,
                        height: 50
                    )
                    .tactileTilt(maxAngle: 10, sheenOpacity: 0.24)
                }
            }

            // Stack + Live hand name badge
            VStack(alignment: .leading, spacing: 2.5) {
                HStack(spacing: 3.5) {
                    Text("You")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.85))
                    if engine.playerIsButton {
                        dealerChip
                    }
                    Text("$\(engine.playerChips)")
                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                        .foregroundColor(Theme.drawMint)
                        .monospacedDigit()
                }

                if let best = engine.playerBestHand {
                    Text(best.shortLabel)
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(best.badgeColor))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            // Simple, unmistakable action buttons
            if engine.handEnded {
                Button {
                    engine.dealNextHand()
                } label: {
                    Text(engine.outcome == .ongoing ? "Next Hand" : "New Match")
                }
                .buttonStyle(ToyButtonStyle(
                    fill: Theme.holdAmber,
                    lipColor: Theme.holdAmberLip,
                    foreground: .black,
                    horizontalPadding: 14,
                    verticalPadding: 6.5
                ))
            } else {
                let isMyTurn = (engine.turn == .player)
                HStack(spacing: 5) {
                    Button("Fold") {
                        engine.playerFold()
                    }
                    .buttonStyle(ToyButtonStyle(
                        fill: isMyTurn ? Theme.multCoral : Color.white.opacity(0.10),
                        lipColor: isMyTurn ? Theme.multCoralLip : Color.black.opacity(0.2),
                        foreground: isMyTurn ? .white : .white.opacity(0.35),
                        horizontalPadding: 9,
                        verticalPadding: 6
                    ))
                    .disabled(!isMyTurn)

                    Button(engine.playerToCall == 0 ? "Check" : "Call $\(min(engine.playerToCall, engine.playerChips))") {
                        engine.playerCheckOrCall()
                    }
                    .buttonStyle(ToyButtonStyle(
                        fill: isMyTurn ? Theme.chipsBlue : Color.white.opacity(0.10),
                        lipColor: isMyTurn ? Theme.chipsBlueLip : Color.black.opacity(0.2),
                        foreground: isMyTurn ? .white : .white.opacity(0.35),
                        horizontalPadding: 10,
                        verticalPadding: 6
                    ))
                    .disabled(!isMyTurn)

                    Button("Raise") {
                        engine.playerRaise()
                    }
                    .buttonStyle(ToyButtonStyle(
                        fill: engine.canPlayerRaise ? Theme.drawMint : Color.white.opacity(0.10),
                        lipColor: engine.canPlayerRaise ? Theme.drawMintLip : Color.black.opacity(0.2),
                        foreground: engine.canPlayerRaise ? .white : .white.opacity(0.35),
                        horizontalPadding: 9.5,
                        verticalPadding: 6
                    ))
                    .disabled(!engine.canPlayerRaise)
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

/// Cute plump cartoony playing card scaling cleanly for bot hole cards, player hole cards, and community board.
struct MiniHoldemCard: View {
    let card: PlayingCard
    var faceUp: Bool
    var highlight: Bool = false
    var width: CGFloat
    var height: CGFloat

    var body: some View {
        ZStack {
            if faceUp {
                // Soft toy lip
                RoundedRectangle(cornerRadius: width * 0.2, style: .continuous)
                    .fill(highlight ? Theme.holdAmberLip : Theme.cardLip)
                    .offset(y: 2.5)

                // Cream face
                RoundedRectangle(cornerRadius: width * 0.2, style: .continuous)
                    .fill(Theme.cardFace)
                    .overlay(
                        RoundedRectangle(cornerRadius: width * 0.2, style: .continuous)
                            .stroke(
                                highlight ? Theme.holdAmber : Color.black.opacity(0.10),
                                lineWidth: highlight ? 2.2 : 0.8
                            )
                    )

                if width <= 32 {
                    // Ultra-clean compact face for tiny revealed Bot cards
                    VStack(spacing: 0) {
                        Text(card.rankLabel)
                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                            .foregroundColor(card.suit.color)
                        Image(systemName: card.suit.symbolName)
                            .font(.system(size: 8.5, weight: .bold))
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
                // Cute Apple-blue patterned card back for Bot's hidden cards
                RoundedRectangle(cornerRadius: width * 0.2, style: .continuous)
                    .fill(Theme.chipsBlueLip)
                    .offset(y: 2)

                RoundedRectangle(cornerRadius: width * 0.2, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Theme.chipsBlue, Theme.charmViolet],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: width * 0.16, style: .continuous)
                            .stroke(Color.white.opacity(0.55), lineWidth: 1)
                            .padding(3)
                    )
                    .overlay(
                        Image(systemName: "suit.spade.fill")
                            .font(.system(size: width * 0.34, weight: .bold))
                            .foregroundColor(.white.opacity(0.85))
                    )
            }
        }
        .frame(width: width, height: height)
    }
}
