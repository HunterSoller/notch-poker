import SwiftUI

/// Hardcore, hilarious camera-verified Push-Up Bailout screen when your wallet hits < $10.
/// 10 real push-ups = $100 | 15 = $175 | 20 = $260!
struct PushUpBailoutView: View {
    @ObservedObject var store: CasinoStore
    @StateObject private var tracker = PushUpTracker()

    private var rewardAmount: Int {
        if tracker.repCount >= 20 { return 260 }
        if tracker.repCount >= 15 { return 175 }
        if tracker.repCount >= 10 { return 100 }
        return 0
    }

    private var progress: CGFloat {
        min(1.0, CGFloat(tracker.repCount) / 10.0)
    }

    var body: some View {
        HStack(spacing: 10) {
            // Left: Live mirrored camera preview with glowing Vision pose dots
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black.opacity(0.65))

                if tracker.authState == .authorized && tracker.isRunning {
                    CameraPreviewLayerView(session: tracker.session)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    // Glowing skeleton joint dots overlay
                    GeometryReader { geo in
                        ForEach(Array(tracker.joints.enumerated()), id: \.offset) { _, pt in
                            Circle()
                                .fill(tracker.isDown ? Theme.holdAmber : Theme.drawMint)
                                .frame(width: 7, height: 7)
                                .overlay(Circle().stroke(Color.white, lineWidth: 1))
                                .position(x: pt.x * geo.size.width, y: pt.y * geo.size.height)
                        }
                    }
                    .allowsHitTesting(false)

                    // Depth gauge pill on left edge
                    VStack {
                        Spacer()
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.black.opacity(0.5))
                                Capsule()
                                    .fill(tracker.isDown ? Theme.holdAmber : Theme.drawMint)
                                    .frame(width: max(4, geo.size.width * tracker.depthProgress))
                            }
                        }
                        .frame(height: 5)
                        .padding(6)
                    }
                } else {
                    VStack(spacing: 6) {
                        Text(tracker.authState == .denied ? "🔒" : "📷")
                            .font(.system(size: 26))
                        Text(cameraStatusLabel)
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.72))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 10)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        tracker.isDown ? Theme.holdAmber : (tracker.bodyDetected ? Theme.drawMint : Color.white.opacity(0.14)),
                        lineWidth: 1.5
                    )
            )

            // Right: Giant Rep Counter, Cue, & Claim Button
            VStack(spacing: 7) {
                Text("BROKE!")
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .foregroundColor(Theme.multCoral)
                    .tracking(1.1)

                // Ring rep counter
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.12), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(
                            tracker.repCount >= 10 ? Theme.drawMint : Theme.holdAmber,
                            style: StrokeStyle(lineWidth: 6, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: progress)

                    VStack(spacing: -2) {
                        Text("\(tracker.repCount)")
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text(tracker.repCount >= 10 ? "$\(rewardAmount)" : "/ 10")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .foregroundColor(tracker.repCount >= 10 ? Theme.drawMint : .white.opacity(0.5))
                    }
                }
                .frame(width: 72, height: 72)

                Text(tracker.formCue)
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .foregroundColor(tracker.isDown ? Theme.holdAmber : .white.opacity(0.85))
                    .lineLimit(1)

                Text("10=$100 · 15=$175 · 20=$260")
                    .font(.system(size: 7.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.45))
                    .lineLimit(1)

                Spacer(minLength: 0)

                if tracker.repCount >= 10 {
                    Button("CLAIM $\(rewardAmount)") {
                        let payout = rewardAmount
                        let reps = tracker.repCount
                        tracker.stop()
                        store.completePushUpBailout(reps: reps, payout: payout)
                    }
                    .buttonStyle(ToyButtonStyle(fill: Theme.drawMint, lipColor: Theme.drawMintLip, horizontalPadding: 14, verticalPadding: 6))
                } else if tracker.authState == .denied {
                    Button("Allow Camera") {
                        tracker.openSystemCameraSettings()
                    }
                    .buttonStyle(ToyButtonStyle(fill: Theme.holdAmber, lipColor: Theme.holdAmberLip, foreground: .black, horizontalPadding: 12, verticalPadding: 5.5))
                } else if !tracker.isRunning {
                    Button("Start Camera") {
                        Task { await tracker.start() }
                    }
                    .buttonStyle(ToyButtonStyle(fill: Theme.multCoral, lipColor: Theme.multCoralLip, horizontalPadding: 12, verticalPadding: 5.5))
                } else {
                    Text("Camera active")
                        .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                        .foregroundColor(Theme.drawMint.opacity(0.85))
                }
            }
            .frame(width: 146)
        }
        .onDisappear {
            tracker.stop()
        }
    }

    private var cameraStatusLabel: String {
        switch tracker.authState {
        case .idle: return "10 real push-ups in\ncamera to earn $100"
        case .requesting: return "Requesting camera…"
        case .denied: return "Camera blocked.\nEnable in Settings."
        case .unavailable: return "No webcam found"
        case .authorized: return "Starting camera…"
        }
    }
}
