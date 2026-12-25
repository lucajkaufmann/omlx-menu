import Cocoa

/// The items in the menu bar. All of them open the same window, each on its own page.
@MainActor
final class StatusBar: NSObject {
    private let model: AppModel
    private let window: GlassWindow
    private var items: [Page: NSStatusItem] = [:]
    private var rendered: [Page: String] = [:]

    init(model: AppModel, window: GlassWindow) {
        self.model = model
        self.window = window
        super.init()
        // Items appear right to left in creation order.
        for page in [Page.network, .processor, .memory, .home] {
            let item = NSStatusBar.system.statusItem(withLength: page == .home ? NSStatusItem.squareLength : NSStatusItem.variableLength)
            item.button?.target = self
            item.button?.action = #selector(clicked(_:))
            item.button?.toolTip = page.title
            item.button?.setAccessibilityLabel(page.title)
            item.button?.imagePosition = .imageOnly
            items[page] = item
        }
        window.ownsPointer = { [weak self] in self?.isPointerOnItem ?? false }
        render()
    }

    private var isPointerOnItem: Bool {
        items.values.contains { $0.button?.window?.frame.contains(NSEvent.mouseLocation) == true }
    }

    @objc private func clicked(_ sender: NSStatusBarButton) {
        guard let page = items.first(where: { $0.value.button === sender })?.key else { return }
        window.toggle(page, below: sender)
    }

    func render() {
        for page in Page.allCases where page != .home {
            let isVisible = Preferences.showsInMenuBar(page)
            if items[page]?.isVisible != isVisible { items[page]?.isVisible = isVisible }
        }
        let isOn = model.ai.isRunning
        draw(.home, key: "\(isOn)") {
            LucideIcon.image(isOn ? LucideIcon.brain : LucideIcon.slashed(LucideIcon.brain))
        }
        let cpu = MenuBarImage.percent(model.cpu?.totalPercent)
        let gpu = MenuBarImage.percent(model.gpu?.utilizationPercent)
        draw(.processor, key: cpu + gpu) {
            MenuBarImage.make(leadingIcon: nil, rows: [
                .init(glyph: .icon(LucideIcon.cpu), text: cpu), .init(glyph: .icon(LucideIcon.gpu), text: gpu),
            ], glyphWidth: 14, textWidth: 30, fontSize: 10.5)
        }
        let memory = MenuBarImage.percent(model.memory?.usedPercent)
        draw(.memory, key: memory) {
            MenuBarImage.make(leadingIcon: LucideIcon.memoryStick, rows: [.init(glyph: .none, text: memory)],
                              glyphWidth: 0, textWidth: 32, fontSize: 12)
        }
        let download = model.downloads.last ?? 0
        let upload = model.uploads.last ?? 0
        let threshold = 1_000.0
        draw(.network, key: "\(Format.rate(download))\(Format.rate(upload))\(download >= threshold)\(upload >= threshold)") {
            MenuBarImage.make(leadingIcon: nil, rows: [
                .init(glyph: .triangle(pointingUp: false, active: download >= threshold), text: Format.rate(download)),
                .init(glyph: .triangle(pointingUp: true, active: upload >= threshold), text: Format.rate(upload)),
            ], glyphWidth: 8, textWidth: 54, fontSize: 10)
        }
    }

    /// Sets a new image only when the content changed.
    private func draw(_ page: Page, key: String, image: () -> NSImage?) {
        guard rendered[page] != key else { return }
        rendered[page] = key
        items[page]?.button?.image = image()
    }
}

extension Page {
    var title: String {
        switch self {
        case .home: return "Local AI"
        case .processor: return "Processor and graphics"
        case .memory: return "Memory"
        case .network: return "Network"
        }
    }
}

enum Preferences {
    static func key(for page: Page) -> String { "showInMenuBar.\(page.rawValue)" }

    static func showsInMenuBar(_ page: Page) -> Bool {
        UserDefaults.standard.object(forKey: key(for: page)) as? Bool ?? true
    }

    static func setShowsInMenuBar(_ page: Page, _ isShown: Bool) {
        UserDefaults.standard.set(isShown, forKey: key(for: page))
    }
}
