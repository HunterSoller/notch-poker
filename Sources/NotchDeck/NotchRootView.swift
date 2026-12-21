import SwiftUI

/// Draggable, Apple-style Dynamic Island Casino housing 7 games + unlockable Game Dock.
struct NotchRootView: View {
    @ObservedObject var controller: NotchController
    @ObservedObject var store: CasinoStore

    init(controller: NotchController) {
        self.controller = controller
        self.store = controller.store
    }

    private var drawerWidth: CGFloat {
        controller.isExpanded
            ? controller.expandedWidth
            : controller.metrics.collapsedWidth + (controller.isHoveringNotch ? 14 : 0)
    }

    private var drawerHeight: CGFloat {
        controller.isExpanded
            ? controller.expandedHeight
            : controller.metrics.collapsedHeight + (controller.isHoveringNotch ? 5 : 0)
    }

    private var topShoulder: CGFloat {
        controller.isExpanded ? 16 : 9
    }

    private var bottomCorner: CGFloat {
        controller.isExpanded ? 24 : 13
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            ZStack(alignment: .top) {
                NotchDrawerShape(topCornerRadius: topShoulder, bottomCornerRadius: bottomCorner)
                    .fill(Theme.obsidian)
                    .overlay(
                        NotchDrawerShape(topCornerRadius: topShoulder, bottomCornerRadius: bottomCorner)
                            .stroke(
                                controller.isExpanded
                                    ? LinearGradient(
                                        colors: [.clear, .white.opacity(0.14), store.activeGame.accent.opacity(0.28)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                    : LinearGradient(
                                        colors: [
                                            .clear,
                                            (controller.isHoveringNotch || controller.hasActiveRunHint)
                                                ? Theme.holdAmber.opacity(controller.isHoveringNotch ? 0.65 : 0.30)
                                                : .clear
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                lineWidth: controller.isExpanded ? 0.9 : 1.1
                            )
                    )
                    .shadow(
                        color: .black.opacity(controller.isExpanded ? 0.55 : 0.0),
                        radius: controller.isExpanded ? 20 : 0,
                        y: controller.isExpanded ? 9 : 0
                    )

                if controller.isExpanded {
                    VStack(spacing: 5) {
                        headerBar
                        gameDockStrip

                        // Active Casino Game Stage (or Lock Unlock Prompt!)
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Theme.surfaceTop, Theme.surfaceBottom],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(Theme.hairline, lineWidth: 0.8)
                                )

                            if let locked = store.pendingUnlockGame {
                                unlockOverlay(for: locked)
                                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            } else {
                                activeGameView
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 7)
                                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                        // Sleek bottom pill grab handle — drag down to expand the casino!
                        resizeHandle
                    }
                    .padding(.top, controller.metrics.collapsedHeight + 3)
                    .padding(.horizontal, topShoulder + 8)
                    .padding(.bottom, 5)
                    .transition(.opacity.combined(with: .offset(y: -8)))
                }
            }
            .frame(width: drawerWidth, height: drawerHeight)
            .clipShape(NotchDrawerShape(topCornerRadius: topShoulder, bottomCornerRadius: bottomCorner))
            .animation(
                controller.isResizing ? nil : (controller.isExpanded ? Theme.drawerOpen : Theme.drawerClose),
                value: controller.isExpanded
            )
            .animation(controller.isResizing ? nil : .easeOut(duration: 0.13), value: controller.isHoveringNotch)
        }
        .frame(width: controller.hostWidth, height: controller.hostHeight, alignment: .top)
    }

    // MARK: - Top Header Bar

    private var headerBar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 4) {
                Text("🎰")
                    .font(.system(size: 10.5))
                Text("Notch Casino")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.94))
                Text("\(store.unlockedCount)/\(CasinoGame.allCases.count)")
                    .font(.system(size: 8.5, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.45))
                    .monospacedDigit()
            }

            // Glowing shared bankroll wallet pill
            HStack(spacing: 4) {
                Text("$\(store.bankroll)")
                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                    .foregroundColor(Theme.holdAmber)
                    .monospacedDigit()
                    .contentTransition(.numericText())

                if store.streak >= 2 {
                    Text("🔥\(store.streak)")
                        .font(.system(size: 8.5, weight: .black, design: .rounded))
                        .foregroundColor(Theme.multCoral)
                }
            }
            .padding(.horizontal, 7.5)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(Theme.holdAmber.opacity(0.14))
                    .overlay(Capsule().stroke(Theme.holdAmber.opacity(0.35), lineWidth: 0.8))
            )

            if let flash = store.lastFlash {
                Text(flash)
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundColor(store.lastFlashPositive ? Theme.drawMint : Theme.multCoral)
                    .transition(.scale.combined(with: .opacity))
                    .lineLimit(1)
            } else if store.bankroll < 10 {
                Button("+$250") {
                    store.claimBailout()
                }
                .font(.system(size: 8.5, weight: .black, design: .rounded))
                .foregroundColor(.black)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(Theme.drawMint))
                .buttonStyle(.plain)
                .help("Free refill when broke!")
            }

            Spacer()

            HStack(spacing: 3) {
                iconButton(
                    symbol: controller.isPinned ? "pin.fill" : "pin",
                    active: controller.isPinned,
                    tint: Theme.holdAmber,
                    help: controller.isPinned ? "Unpin drawer" : "Pin drawer open"
                ) { controller.togglePin() }

                iconButton(
                    symbol: controller.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                    active: !controller.isMuted,
                    tint: Theme.drawMint,
                    help: controller.isMuted ? "Unmute" : "Mute"
                ) { controller.toggleMute() }

                iconButton(
                    symbol: "chevron.up",
                    active: false,
                    tint: .white,
                    help: "Hide into notch"
                ) { controller.collapse(force: true) }
            }
        }
        .frame(height: 19)
        .padding(.horizontal, 2)
    }

    // MARK: - Unlockable Scrollable Game Dock Strip

    private var gameDockStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(CasinoGame.allCases) { game in
                    let unlocked = store.isUnlocked(game)
                    let selected = (store.pendingUnlockGame == nil && store.activeGame == game) || store.pendingUnlockGame == game
                    let affordable = store.canUnlock(game)

                    Button {
                        store.selectGame(game)
                    } label: {
                        HStack(spacing: 2.5) {
                            Text(game.emoji)
                                .font(.system(size: 9.5))
                                .opacity(unlocked ? 1 : 0.65)
                            if unlocked {
                                Text(game.title)
                                    .font(.system(size: 8.8, weight: .black, design: .rounded))
                                    .foregroundColor(selected ? .black : .white.opacity(0.84))
                                    .lineLimit(1)
                            } else {
                                Image(systemName: affordable ? "lock.open.fill" : "lock.fill")
                                    .font(.system(size: 7.5, weight: .bold))
                                    .foregroundColor(affordable ? Theme.holdAmber : .white.opacity(0.42))
                                Text("$\(game.unlockCost)")
                                    .font(.system(size: 8, weight: .bold, design: .rounded))
                                    .foregroundColor(affordable ? Theme.holdAmber : .white.opacity(0.42))
                                    .monospacedDigit()
                            }
                        }
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 3.5)
                        .background(
                            Capsule()
                                .fill(
                                    selected
                                        ? (unlocked ? game.accent : Color.white.opacity(0.18))
                                        : (affordable ? Theme.holdAmber.opacity(0.14) : Color.white.opacity(0.06))
                                )
                                .overlay(
                                    Capsule()
                                        .stroke(
                                            affordable && !selected ? Theme.holdAmber.opacity(0.68) : Color.clear,
                                            lineWidth: 1
                                        )
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .help(unlocked ? game.pitch : "Unlock \(game.title) for $\(game.unlockCost)")
                }
            }
            .padding(.horizontal, 1)
        }
        .frame(height: 23)
    }

    // MARK: - Active Game Switcher

    @ViewBuilder
    private var activeGameView: some View {
        switch store.activeGame {
        case .holdem:
            PokerView(engine: controller.poker)
        case .slots:
            SlotsGameView(store: store)
        case .blackjack:
            BlackjackGameView(store: store)
        case .dice:
            DiceGameView(store: store)
        case .mines:
            MinesGameView(store: store)
        case .hilo:
            HiLoGameView(store: store)
        case .crash:
            CrashGameView(store: store)
        case .limbo:
            LimboGameView(store: store)
        case .roulette:
            RouletteGameView(store: store)
        case .keno:
            KenoGameView(store: store)
        case .plinko:
            PlinkoGameView(store: store)
        case .towers:
            TowersGameView(store: store)
        case .pump:
            PumpGameView(store: store)
        }
    }

    // MARK: - Unlock Game Overlay

    private func unlockOverlay(for game: CasinoGame) -> some View {
        let canBuy = store.bankroll >= game.unlockCost
        let missing = max(0, game.unlockCost - store.bankroll)

        return VStack(spacing: 8) {
            Text(game.emoji)
                .font(.system(size: 36))

            Text("Unlock \(game.title)")
                .font(.system(size: 16, weight: .black, design: .rounded))
                .foregroundColor(.white)

            Text(game.pitch)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundColor(Theme.secondaryText)
                .multilineTextAlignment(.center)

            HStack(spacing: 8) {
                Button("Back") {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) {
                        store.pendingUnlockGame = nil
                    }
                }
                .buttonStyle(ToyButtonStyle(
                    fill: Color.white.opacity(0.14),
                    lipColor: Color.black.opacity(0.3),
                    foreground: .white.opacity(0.85),
                    horizontalPadding: 14,
                    verticalPadding: 6
                ))

                Button(canBuy ? "Unlock · $\(game.unlockCost)" : "Need $\(missing) more") {
                    _ = store.unlock(game)
                }
                .buttonStyle(ToyButtonStyle(
                    fill: canBuy ? Theme.holdAmber : Color.white.opacity(0.12),
                    lipColor: canBuy ? Theme.holdAmberLip : Color.black.opacity(0.25),
                    foreground: canBuy ? .black : .white.opacity(0.42),
                    horizontalPadding: 16,
                    verticalPadding: 6
                ))
                .disabled(!canBuy)
            }
            .padding(.top, 2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Draggable Bottom Resize Handle

    private var resizeHandle: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(controller.isResizing ? Theme.holdAmber : Color.white.opacity(0.28))
                .frame(width: controller.isResizing ? 54 : 38, height: 3.5)
                .padding(.vertical, 3)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 11)
        .contentShape(Rectangle())
        .help("Drag down to enlarge casino (double-click to reset)")
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    controller.updateDragResize(translationY: value.translation.height)
                }
                .onEnded { _ in
                    controller.endDragResize()
                }
        )
        .onTapGesture(count: 2) {
            controller.resetSize()
        }
    }

    private func iconButton(symbol: String, active: Bool, tint: Color, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9.5, weight: .bold))
                .foregroundColor(active ? tint : .white.opacity(0.55))
                .frame(width: 20, height: 18)
                .background(
                    Circle()
                        .fill(active ? tint.opacity(0.18) : Color.white.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
