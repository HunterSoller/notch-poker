import SwiftUI

/// Compact Apple-style Dynamic Island shell housing the cartoony Poker mini-game.
struct NotchRootView: View {
    @ObservedObject var controller: NotchController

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
                                        colors: [.clear, .white.opacity(0.14), .white.opacity(0.08)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                    : LinearGradient(
                                        colors: [
                                            .clear,
                                            (controller.isHoveringNotch || controller.hasActiveRunHint)
                                                ? Theme.holdAmber.opacity(controller.isHoveringNotch ? 0.60 : 0.30)
                                                : .clear
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                lineWidth: controller.isExpanded ? 0.8 : 1.1
                            )
                    )
                    .shadow(
                        color: .black.opacity(controller.isExpanded ? 0.48 : 0.0),
                        radius: controller.isExpanded ? 18 : 0,
                        y: controller.isExpanded ? 8 : 0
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

                            PokerView(engine: controller.poker)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 7)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .padding(.top, controller.metrics.collapsedHeight + 3)
                    .padding(.horizontal, topShoulder + 8)
                    .padding(.bottom, 10)
                    .transition(.opacity.combined(with: .offset(y: -8)))
                }
            }
            .frame(width: drawerWidth, height: drawerHeight)
            .clipShape(NotchDrawerShape(topCornerRadius: topShoulder, bottomCornerRadius: bottomCorner))
            .animation(controller.isExpanded ? Theme.drawerOpen : Theme.drawerClose, value: controller.isExpanded)
            .animation(.easeOut(duration: 0.13), value: controller.isHoveringNotch)
        }
        .frame(width: controller.hostWidth, height: controller.hostHeight, alignment: .top)
    }

    private var headerBar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "suit.spade.fill")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(Theme.multCoral)
                Text("Notch Poker")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.92))
            }

            Text("· \(controller.poker.rivalIndex + 1)/\(RivalProfile.ladder.count) \(controller.poker.rival.title)")
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundColor(controller.poker.rival.accent.opacity(0.9))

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
                    symbol: "arrow.counterclockwise",
                    active: false,
                    tint: .white,
                    help: "Restart ladder at Milo"
                ) { controller.poker.startMatch(rivalIdx: 0) }

                iconButton(
                    symbol: "chevron.up",
                    active: false,
                    tint: .white,
                    help: "Hide"
                ) { controller.collapse(force: true) }
            }
        }
        .frame(height: 19)
        .padding(.horizontal, 2)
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
