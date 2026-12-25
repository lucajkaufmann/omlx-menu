import SwiftUI

/// Takes keyboard focus without activating the app, so other windows keep their active look.
private final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// The one Liquid Glass window below the menu bar. Its size never changes; only the page inside does.
@MainActor
final class GlassWindow {
    static let size = NSSize(width: 340, height: 474)
    static let cornerRadius: CGFloat = 26
    private static let escapeKeyCode: UInt16 = 53

    /// Tells whether the pointer is on one of the app's own menu bar items.
    var ownsPointer: () -> Bool = { false }

    private let model: AppModel
    private let window: FloatingPanel
    private let hostingView: NSHostingView<RootView>
    private var monitors: [Any] = []
    private weak var highlightedButton: NSStatusBarButton?

    init(model: AppModel) {
        self.model = model
        let frame = NSRect(origin: .zero, size: Self.size)
        window = FloatingPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        // The system shadow follows the square window frame and shows as a black outline around the round glass.
        window.hasShadow = false
        window.level = .popUpMenu
        window.animationBehavior = .none
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        hostingView = NSHostingView(rootView: RootView(model: model))
        hostingView.sizingOptions = []
        // The page lies on top of the glass, not inside it: glass turns the colors of its own content black and white.
        let content = NSView(frame: frame)
        for view in [Self.makeGlass(), hostingView] {
            view.frame = frame
            view.autoresizingMask = [.width, .height]
            content.addSubview(view)
        }
        window.contentView = content

        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didActivateApplicationNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.close() }
            }
        }
    }

    private static func makeGlass() -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            glass.cornerRadius = cornerRadius
            return glass
        }
        let effect = NSVisualEffectView()
        effect.material = .popover
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = cornerRadius
        effect.layer?.cornerCurve = .continuous
        effect.layer?.masksToBounds = true
        return effect
    }

    func toggle(_ page: Page, below button: NSStatusBarButton) {
        if window.isVisible {
            if highlightedButton === button { close() } else { select(page, button) }
            return
        }
        select(page, button)
        place(below: button)
        window.makeKeyAndOrderFront(nil)
        model.isWindowOpen = true
        startMonitoring()
    }

    private func select(_ page: Page, _ button: NSStatusBarButton) {
        model.page = page
        highlightedButton?.highlight(false)
        highlightedButton = button
        // The button clears its own highlight when the click ends, so this has to come after it.
        DispatchQueue.main.async { [weak self, weak button] in
            if let button, self?.highlightedButton === button { button.highlight(true) }
        }
    }

    private func place(below button: NSStatusBarButton) {
        guard let buttonWindow = button.window else { return }
        let anchor = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        var origin = NSPoint(x: anchor.midX - Self.size.width / 2, y: anchor.minY - 6 - Self.size.height)
        if let visible = (buttonWindow.screen ?? NSScreen.main)?.visibleFrame {
            origin.x = min(max(origin.x, visible.minX + 8), visible.maxX - Self.size.width - 8)
        }
        window.setFrameOrigin(origin)
    }

    private func close() {
        guard window.isVisible, !monitors.isEmpty else { return }
        for monitor in monitors { NSEvent.removeMonitor(monitor) }
        monitors = []
        window.orderOut(nil)
        model.isWindowOpen = false
        highlightedButton?.highlight(false)
        highlightedButton = nil
    }

    private func startMonitoring() {
        let clicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                // Clicks on the app's own items are left to their buttons, otherwise the window would close and reopen.
                guard let self, !self.ownsPointer() else { return }
                self.close()
            }
        }
        let keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == Self.escapeKeyCode else { return event }
            Task { @MainActor [weak self] in self?.close() }
            return nil
        }
        monitors = [clicks, keys].compactMap { $0 }
    }

    /// Saves a picture of every page and quits. Used by build.sh to check the layout and for the README.
    func saveSnapshots(to directory: URL, after seconds: Double) {
        window.appearance = NSAppearance(named: .darkAqua)
        window.center()
        window.makeKeyAndOrderFront(nil)
        model.isWindowOpen = true
        Task {
            // The graphs need some time to fill.
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            for page in Page.allCases {
                model.page = page
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                try? picture()?.write(to: directory.appendingPathComponent("\(page.rawValue).png"))
            }
            NSApplication.shared.terminate(nil)
        }
    }

    /// The glass itself cannot be captured, so the page is drawn on a plain dark background.
    private func picture() -> Data? {
        let bounds = hostingView.bounds
        guard let page = hostingView.bitmapImageRepForCachingDisplay(in: bounds),
              let result = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: page.pixelsWide, pixelsHigh: page.pixelsHigh, bitsPerSample: 8,
                samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        hostingView.cacheDisplay(in: bounds, to: page)
        result.size = bounds.size

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: result)
        NSColor(red: 0.13, green: 0.14, blue: 0.17, alpha: 1).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: Self.cornerRadius, yRadius: Self.cornerRadius).fill()
        page.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
        NSGraphicsContext.restoreGraphicsState()
        return result.representation(using: .png, properties: [:])
    }
}
