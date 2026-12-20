import SwiftUI

/// Apple-native dark Dynamic Island glass meets playful Apple Arcade cartoony feel.
enum Theme {
    // Pure black outer notch seamlessly merges with the MacBook camera bezel
    static let obsidian = Color.black

    // Soft Apple Control-Center-inspired translucent charcoal card table surface
    static let surfaceTop = Color(red: 0.145, green: 0.148, blue: 0.165)
    static let surfaceBottom = Color(red: 0.102, green: 0.105, blue: 0.118)
    static let hairline = Color.white.opacity(0.11)

    // Friendly Apple-matched cartoony accent colors (bright, crisp, rounded, joyful)
    static let chipsBlue = Color(red: 0.22, green: 0.59, blue: 1.0)      // Apple systemBlue pop
    static let chipsBlueLip = Color(red: 0.12, green: 0.39, blue: 0.78)
    static let multCoral = Color(red: 1.0, green: 0.35, blue: 0.45)       // Playful systemPink/coral
    static let multCoralLip = Color(red: 0.74, green: 0.17, blue: 0.27)
    static let holdAmber = Color(red: 1.0, green: 0.78, blue: 0.24)       // Warm sticker yellow
    static let holdAmberLip = Color(red: 0.78, green: 0.54, blue: 0.08)
    static let drawMint = Color(red: 0.24, green: 0.80, blue: 0.56)       // Fresh systemGreen/mint
    static let drawMintLip = Color(red: 0.12, green: 0.54, blue: 0.36)
    static let charmViolet = Color(red: 0.68, green: 0.46, blue: 1.0)     // Friendly systemPurple

    // Warm cream cartoony playing card stock
    static let cardFace = Color(red: 0.995, green: 0.985, blue: 0.962)
    static let cardLip = Color(red: 0.81, green: 0.79, blue: 0.75)
    static let suitRed = Color(red: 0.96, green: 0.27, blue: 0.36)        // Soft cherry red ♥ ♦
    static let suitInk = Color(red: 0.16, green: 0.19, blue: 0.29)        // Cozy navy-indigo ♠ ♣

    static let secondaryText = Color.white.opacity(0.58)

    // Squishy, cheerful Apple Arcade spring physics
    static let drawerOpen = Animation.spring(response: 0.30, dampingFraction: 0.76, blendDuration: 0.04)
    static let drawerClose = Animation.spring(response: 0.24, dampingFraction: 0.88, blendDuration: 0.04)
    static let squish = Animation.spring(response: 0.22, dampingFraction: 0.56)
    static let pop = Animation.spring(response: 0.26, dampingFraction: 0.48)
}

/// Smooth concave-shouldered Dynamic Island silhouette that melts into the MacBook Pro notch bezel.
struct NotchDrawerShape: Shape {
    var topCornerRadius: CGFloat
    var bottomCornerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let tr = min(topCornerRadius, rect.width / 4, rect.height / 2)
        let br = min(bottomCornerRadius, rect.width / 2, rect.height / 2)

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + tr, y: rect.minY + tr),
            control: CGPoint(x: rect.minX + tr, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.minX + tr, y: rect.maxY - br))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + tr + br, y: rect.maxY),
            control: CGPoint(x: rect.minX + tr, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - tr - br, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - tr, y: rect.maxY - br),
            control: CGPoint(x: rect.maxX - tr, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY + tr))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.maxX - tr, y: rect.minY)
        )
        path.closeSubpath()
        return path
    }
}

/// Gentle, playful 3D card tilt with soft glossy specular highlight on hover.
struct TactileTiltModifier: ViewModifier {
    var maxAngle: Double = 9
    var sheenOpacity: Double = 0.24
    @State private var hoverPoint: CGPoint? = nil
    @State private var size: CGSize = CGSize(width: 58, height: 80)

    func body(content: Content) -> some View {
        let nx = hoverPoint.map { (($0.x / max(size.width, 1)) - 0.5) * 2 } ?? 0
        let ny = hoverPoint.map { (($0.y / max(size.height, 1)) - 0.5) * 2 } ?? 0
        let isHovered = hoverPoint != nil

        content
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { size = geo.size }
                        .onChange(of: geo.size) { _, newValue in size = newValue }
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                .white.opacity(isHovered ? sheenOpacity : 0),
                                .clear,
                                .white.opacity(isHovered ? sheenOpacity * 0.25 : 0)
                            ],
                            startPoint: UnitPoint(x: 0.2 + nx * 0.4, y: 0.1 + ny * 0.4),
                            endPoint: UnitPoint(x: 0.8 + nx * 0.2, y: 0.9 + ny * 0.2)
                        )
                    )
                    .allowsHitTesting(false)
            )
            .rotation3DEffect(
                .degrees(isHovered ? -ny * maxAngle : 0),
                axis: (x: 1, y: 0, z: 0),
                perspective: 0.72
            )
            .rotation3DEffect(
                .degrees(isHovered ? nx * maxAngle : 0),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.72
            )
            .scaleEffect(isHovered ? 1.05 : 1.0)
            .animation(.spring(response: 0.18, dampingFraction: 0.62), value: hoverPoint)
            .onContinuousHover { phase in
                switch phase {
                case .active(let loc):
                    hoverPoint = loc
                case .ended:
                    hoverPoint = nil
                }
            }
    }
}

extension View {
    func tactileTilt(maxAngle: Double = 9, sheenOpacity: Double = 0.22) -> some View {
        modifier(TactileTiltModifier(maxAngle: maxAngle, sheenOpacity: sheenOpacity))
    }
}

/// Plump, Apple-rounded cartoony pill button with a tactile toy-like bottom lip.
struct ToyButtonStyle: ButtonStyle {
    var fill: Color
    var lipColor: Color
    var foreground: Color = .white
    var horizontalPadding: CGFloat = 12
    var verticalPadding: CGFloat = 5.5

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundColor(foreground)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(
                ZStack {
                    Capsule()
                        .fill(lipColor)
                        .offset(y: configuration.isPressed ? 0 : 2.5)
                    Capsule()
                        .fill(fill)
                        .overlay(
                            Capsule()
                                .stroke(Color.white.opacity(0.28), lineWidth: 1)
                        )
                }
            )
            .offset(y: configuration.isPressed ? 2.5 : 0)
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.13, dampingFraction: 0.62), value: configuration.isPressed)
    }
}

/// Gentle horizontal wiggle when a multiplier pops or a stage is missed.
struct ShakeEffect: GeometryEffect {
    var amount: CGFloat = 4
    var shakesPerUnit: CGFloat = 3
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(
            CGAffineTransform(
                translationX: amount * sin(animatableData * .pi * shakesPerUnit),
                y: 0
            )
        )
    }
}
