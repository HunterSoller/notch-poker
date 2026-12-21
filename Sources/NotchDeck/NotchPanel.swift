import AppKit
import Combine
import SwiftUI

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
    @Published var isResizing: Bool = false
    @Published var isMuted: Bool = SoundEngine.shared.isMuted
    @Published var metrics: NotchMetrics

    // User-draggable height (smoothly grows width too for a roomier casino arcade!)
    @Published var userHeight: CGFloat {
        didSet {
            UserDefaults.standard.set(Double(userHeight), forKey: "notchcasino.height")
        }
    }

    let store = CasinoStore()
    let poker: HoldemEngine

    let minExpandedHeight: CGFloat = 312
    let maxExpandedHeight: CGFloat = 456
    let hostWidth: CGFloat = 600
    let hostHeight: CGFloat = 488

    var expandedHeight: CGFloat {
        min(maxExpandedHeight, max(minExpandedHeight, userHeight))
    }

    var expandedWidth: CGFloat {
        let progress = (expandedHeight - minExpandedHeight) / max(1, (maxExpandedHeight - minExpandedHeight))
        return 484 + progress * 76 // smoothly scales 484 → 560 pt as you pull down!
    }

    var window: NotchWindow?
    private var trackingTimer: Timer?
    private var hoverOpenWork: DispatchWorkItem?
    private var collapseWork: DispatchWorkItem?
    private var screenObserver: NSObjectProtocol?
    private var dragStartHeight: CGFloat?

    init() {
        let savedH = UserDefaults.standard.double(forKey: "notchcasino.height")
        self.userHeight = savedH > 200 ? CGFloat(savedH) : 332
        self.metrics = NotchMetrics.measure(screen: Self.preferredScreen())
        self.poker = HoldemEngine()
        self.poker.attachStore(store)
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

    func updateDragResize(translationY: CGFloat) {
        if dragStartHeight == nil {
            dragStartHeight = expandedHeight
            isResizing = true
            collapseWork?.cancel()
            collapseWork = nil
        }
        let target = (dragStartHeight ?? expandedHeight) + translationY
        userHeight = min(maxExpandedHeight, max(minExpandedHeight, target))
    }

    func endDragResize() {
        dragStartHeight = nil
        isResizing = false
    }

    func resetSize() {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
            userHeight = 332
        }
    }

    private func evaluateMouseLocation() {
        if isResizing { return }
        let mouse = NSEvent.mouseLocation

        if isExpanded {
            let keepOpenRect = expandedGlobalRect.insetBy(dx: -18, dy: -18)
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
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.42, execute: work)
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
        if (isPinned || isResizing) && !force { return }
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
