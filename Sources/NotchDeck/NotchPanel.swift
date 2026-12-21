import AppKit
import Combine
import SwiftUI

/// Exact geometry of the MacBook hardware notch (or top-center pill fallback on external displays).
struct NotchMetrics: Equatable {
    var screenFrame: CGRect
    var notchCenterX: CGFloat
    var collapsedWidth: CGFloat
    var collapsedHeight: CGFloat
    var hasHardwareNotch: Bool

    var collapsedGlobalRect: CGRect {
        CGRect(
            x: notchCenterX - collapsedWidth / 2,
            y: screenFrame.maxY - collapsedHeight,
            width: collapsedWidth,
            height: collapsedHeight
        )
    }

    static func measure(screen: NSScreen) -> NotchMetrics {
        let frame = screen.frame
        let safeTop = screen.safeAreaInsets.top

        if safeTop > 0,
           let leftArea = screen.auxiliaryTopLeftArea,
           let rightArea = screen.auxiliaryTopRightArea,
           rightArea.minX > leftArea.maxX {
            let notchW = rightArea.minX - leftArea.maxX
            let centerX = (leftArea.maxX + rightArea.minX) / 2
            return NotchMetrics(
                screenFrame: frame,
                notchCenterX: centerX,
                collapsedWidth: max(notchW, 170),
                collapsedHeight: max(safeTop, 30),
                hasHardwareNotch: true
            )
        }

        return NotchMetrics(
            screenFrame: frame,
            notchCenterX: frame.midX,
            collapsedWidth: 184,
            collapsedHeight: 28,
            hasHardwareNotch: false
        )
    }
}

/// Transparent, borderless, non-activating panel living seamlessly inside the notch.
final class NotchWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel, .utilityWindow],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        becomesKeyOnlyIfNeeded = true
    }
}

@MainActor
final class NotchController: ObservableObject {
    @Published var isExpanded: Bool = false
    @Published var isHoveringNotch: Bool = false
    @Published var isPinned: Bool = false
    @Published var isMuted: Bool = SoundEngine.shared.isMuted
    @Published var metrics: NotchMetrics

    let poker = HoldemEngine()

    // Compact Apple Dynamic Island size tailored for competitive 1v1 Texas Hold'em
    let hostWidth: CGFloat = 500
    let hostHeight: CGFloat = 318
    let expandedWidth: CGFloat = 462
    let expandedHeight: CGFloat = 286

    var window: NotchWindow?
    private var trackingTimer: Timer?
    private var hoverOpenWork: DispatchWorkItem?
    private var collapseWork: DispatchWorkItem?
    private var screenObserver: NSObjectProtocol?

    init() {
        self.metrics = NotchMetrics.measure(screen: Self.preferredScreen())
    }

    static func preferredScreen() -> NSScreen {
        if let notched = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) {
            return notched
        }
        return NSScreen.main ?? NSScreen.screens[0]
    }

    func start() {
        let screen = Self.preferredScreen()
        metrics = NotchMetrics.measure(screen: screen)

        let panelRect = windowFrame(for: metrics)
        let panel = NotchWindow(contentRect: panelRect)
        let hostingView = FirstClickHostingView(rootView: NotchRootView(controller: self))
        hostingView.frame = NSRect(origin: .zero, size: panelRect.size)
        hostingView.autoresizingMask = [.width, .height]
        panel.contentView = hostingView
        panel.ignoresMouseEvents = true
        panel.orderFrontRegardless()
        self.window = panel

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.repositionWindow() }
        }

        trackingTimer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.evaluateMouseLocation() }
        }
        if let timer = trackingTimer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    func stop() {
        trackingTimer?.invalidate()
        trackingTimer = nil
        hoverOpenWork?.cancel()
        collapseWork?.cancel()
        if let obs = screenObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        window?.close()
        window = nil
    }

    func repositionWindow() {
        metrics = NotchMetrics.measure(screen: Self.preferredScreen())
        window?.setFrame(windowFrame(for: metrics), display: true)
    }

    private func windowFrame(for m: NotchMetrics) -> NSRect {
        NSRect(
            x: m.notchCenterX - hostWidth / 2,
            y: m.screenFrame.maxY - hostHeight,
            width: hostWidth,
            height: hostHeight
        )
    }

    private var expandedGlobalRect: CGRect {
        CGRect(
            x: metrics.notchCenterX - expandedWidth / 2,
            y: metrics.screenFrame.maxY - expandedHeight,
            width: expandedWidth,
            height: expandedHeight
        )
    }

    private func evaluateMouseLocation() {
        let mouse = NSEvent.mouseLocation

        if isExpanded {
            let keepOpenRect = expandedGlobalRect.insetBy(dx: -16, dy: -14)
            if keepOpenRect.contains(mouse) {
                collapseWork?.cancel()
                collapseWork = nil
                window?.ignoresMouseEvents = false
            } else if !isPinned {
                if collapseWork == nil {
                    let work = DispatchWorkItem { [weak self] in
                        Task { @MainActor in self?.collapse() }
                    }
                    collapseWork = work
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.36, execute: work)
                }
            }
        } else {
            let triggerRect = metrics.collapsedGlobalRect.insetBy(dx: -12, dy: -6)
            let hitRect = CGRect(
                x: triggerRect.minX,
                y: triggerRect.minY,
                width: triggerRect.width,
                height: triggerRect.height + 10
            )
            if hitRect.contains(mouse) {
                isHoveringNotch = true
                if hoverOpenWork == nil {
                    let work = DispatchWorkItem { [weak self] in
                        Task { @MainActor in self?.expand() }
                    }
                    hoverOpenWork = work
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: work)
                }
            } else {
                isHoveringNotch = false
                hoverOpenWork?.cancel()
                hoverOpenWork = nil
            }
        }
    }

    func expand() {
        hoverOpenWork?.cancel()
        hoverOpenWork = nil
        collapseWork?.cancel()
        collapseWork = nil
        guard !isExpanded else { return }
        repositionWindow()
        window?.ignoresMouseEvents = false
        window?.orderFrontRegardless()
        SoundEngine.shared.playDrawerOpen()
        withAnimation(Theme.drawerOpen) {
            isExpanded = true
        }
    }

    func collapse(force: Bool = false) {
        hoverOpenWork?.cancel()
        hoverOpenWork = nil
        collapseWork?.cancel()
        collapseWork = nil
        if isPinned && !force { return }
        guard isExpanded else { return }
        SoundEngine.shared.playDrawerClose()
        withAnimation(Theme.drawerClose) {
            isExpanded = false
            isHoveringNotch = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            guard let self, !self.isExpanded else { return }
            self.window?.ignoresMouseEvents = true
        }
    }

    func togglePin() {
        isPinned.toggle()
        SoundEngine.shared.playCardHold(held: isPinned)
    }

    func toggleMute() {
        isMuted.toggle()
        SoundEngine.shared.isMuted = isMuted
        if !isMuted { SoundEngine.shared.playChipTick(step: 3) }
    }

    var hasActiveRunHint: Bool {
        poker.pot > 0 && !poker.handEnded
    }
}

final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
