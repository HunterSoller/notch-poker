import SwiftUI

/// Apple-style Dynamic Island Casino with a 13-game Home Grid Hub, draggable resize,
/// and camera-verified 10-push-up bailout when broke.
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
                                        colors: [
                                            .clear,
                                            .white.opacity(0.14),
                                            (store.isBroke ? Theme.multCoral : store.activeGame.accent).opacity(0.32)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                    : LinearGradient(
                                        colors: [
                                            .clear,
                                            (controller.isHoveringNotch || controller.hasActiveRunHint)
                                                ? (store.isBroke ? Theme.multCoral : Theme.holdAmber).opacity(controller.isHoveringNotch ? 0.65 : 0.30)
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

                            Group {
                                if store.showPushUpBailout || (store.isBroke && store.pendingUnlockGame == nil && !store.showGrid) {
                                    PushUpBailoutView(store: store)
                                        .padding(10)
                                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                                } else if let locked = store.pendingUnlockGame {
                                    unlockOverlay(for: locked)
                                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                                } else if store.showGrid {
                                    homeGridHub
                                        .padding(9)
                                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                                } else {
                                    activeGameView
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 7)
                                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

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

    // MARK: - Header Bar

    private var headerBar: some View {
        HStack(spacing: 5) {
            if !store.showGrid || store.showPushUpBailout || store.pendingUnlockGame != nil {
                Button {
                    store.openGrid()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "square.grid.2x2.fill")
                            .font(.system(size: 8.5, weight: .bold))
                        Text("Grid")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white.opacity(0.9))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(Capsule().fill(Color.white.opacity(0.11)))
                }
                .buttonStyle(.plain)
            } else {
                HStack(spacing: 4) {
                    Text("🎰")
                        .font(.system(size: 10.5))
                    Text("Notch Casino")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.94))
                }
            }

            // Shared Bankroll Wallet Pill
            HStack(spacing: 3.5) {
                Text("$\(store.bankroll)")
                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                    .foregroundColor(store.isBroke ? Theme.multCoral : Theme.holdAmber)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill((store.isBroke ? Theme.multCoral : Theme.holdAmber).opacity(0.15))
                    .overlay(Capsule().stroke((store.isBroke ? Theme.multCoral : Theme.holdAmber).opacity(0.40), lineWidth: 0.8))
            )

            // Persistent Push-Up Sweat Counter
            if store.totalPushUps > 0 {
                Text("💪\(store.totalPushUps)")
                    .font(.system(size: 8.8, weight: .black, design: .rounded))
                    .foregroundColor(Theme.drawMint)
            }

            if let flash = store.lastFlash {
                Text(flash)
                    .font(.system(size: 8.5, weight: .black, design: .rounded))
                    .foregroundColor(store.lastFlashPositive ? Theme.drawMint : Theme.multCoral)
                    .lineLimit(1)
            }

            Spacer()

            // Broke shortcut → Push-Up Camera!
            if store.isBroke && !store.showPushUpBailout {
                Button("💪 10 = $100") {
                    store.openPushUpBailout()
                }
                .font(.system(size: 8.5, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 7)
                .padding(.vertical, 2.5)
                .background(Capsule().fill(Theme.multCoral))
                .buttonStyle(.plain)
            }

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
        .frame(height: 20)
        .padding(.horizontal, 2)
    }

    // MARK: - Home Grid Hub (All 13 Games at One Glance!)

    private var homeGridHub: some View {
        VStack(spacing: 6) {
            HStack {
                Text("Unlocked \(store.unlockedCount)/\(CasinoGame.allCases.count)")
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.60))

                if store.totalBusts > 0 {
                    Text("· Busts \(store.totalBusts)")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundColor(Theme.multCoral.opacity(0.85))
                }

                Spacer()

                if store.isBroke {
                    Button("Broke! Do 10 Push-Ups → $100") {
                        store.openPushUpBailout()
                    }
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2.5)
                    .background(Capsule().fill(Theme.multCoral))
                    .buttonStyle(.plain)
                } else {
                    Text("Best $\(store.biggestWin)")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.holdAmber.opacity(0.85))
                        .monospacedDigit()
                }
            }

            let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 5)
            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(CasinoGame.allCases) { game in
                        let unlocked = store.isUnlocked(game)
                        let affordable = store.canUnlock(game)

                        Button {
                            store.selectGame(game)
                        } label: {
                            VStack(spacing: 2.5) {
                                ZStack(alignment: .topTrailing) {
                                    Text(game.emoji)
                                        .font(.system(size: 19))
                                        .opacity(unlocked ? 1 : 0.45)

                                    if !unlocked {
                                        Image(systemName: affordable ? "lock.open.fill" : "lock.fill")
                                            .font(.system(size: 7.5, weight: .bold))
                                            .foregroundColor(affordable ? Theme.holdAmber : .white.opacity(0.55))
                                            .offset(x: 6, y: -2)
                                    }
                                }

                                Text(game.title)
                                    .font(.system(size: 8.8, weight: .black, design: .rounded))
                                    .foregroundColor(unlocked ? .white : .white.opacity(0.55))
                                    .lineLimit(1)

                                if !unlocked {
                                    Text("$\(game.unlockCost)")
                                        .font(.system(size: 7.5, weight: .black, design: .rounded))
                                        .foregroundColor(affordable ? Theme.holdAmber : .white.opacity(0.38))
                                        .monospacedDigit()
                                } else {
                                    Text("PLAY")
                                        .font(.system(size: 7, weight: .black, design: .rounded))
                                        .foregroundColor(game.accent.opacity(0.9))
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 60)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(
                                        unlocked
                                            ? game.accent.opacity(0.14)
                                            : (affordable ? Theme.holdAmber.opacity(0.12) : Color.white.opacity(0.05))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .stroke(
                                                unlocked
                                                    ? game.accent.opacity(0.35)
                                                    : (affordable ? Theme.holdAmber.opacity(0.75) : Color.white.opacity(0.08)),
                                                lineWidth: affordable ? 1.5 : 0.8
                                            )
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .tactileTilt(maxAngle: 6, sheenOpacity: 0.16)
                        .help(unlocked ? game.pitch : "Unlock \(game.title) for $\(game.unlockCost)")
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - Active Game Switcher

    @ViewBuilder
    private var activeGameView: some View {
        switch store.activeGame {
        case .holdem: PokerView(engine: controller.poker)
        case .slots: SlotsGameView(store: store)
        case .blackjack: BlackjackGameView(store: store)
        case .dice: DiceGameView(store: store)
        case .mines: MinesGameView(store: store)
        case .hilo: HiLoGameView(store: store)
        case .crash: CrashGameView(store: store)
        case .limbo: LimboGameView(store: store)
        case .roulette: RouletteGameView(store: store)
        case .keno: KenoGameView(store: store)
        case .plinko: PlinkoGameView(store: store)
        case .towers: TowersGameView(store: store)
        case .pump: PumpGameView(store: store)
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
