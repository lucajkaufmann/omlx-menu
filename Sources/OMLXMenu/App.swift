import Cocoa

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let shared = AppDelegate()
    private lazy var model = AppModel()
    private var statusBar: StatusBar?

    static func main() {
        // Autostart and a manual launch must not leave two copies in the menu bar.
        // The system releases the lock when the app exits.
        let lock = open(NSTemporaryDirectory() + "OMLXMenu.lock", O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        if lock >= 0, flock(lock, LOCK_EX | LOCK_NB) != 0 { exit(0) }

        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        application.delegate = shared
        application.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let window = GlassWindow(model: model)
        let arguments = CommandLine.arguments
        if let flag = arguments.firstIndex(of: "--snapshot"), arguments.indices.contains(flag + 1) {
            model.start()
            let delay = arguments.indices.contains(flag + 2) ? Double(arguments[flag + 2]) : nil
            window.saveSnapshots(to: URL(fileURLWithPath: arguments[flag + 1]), after: delay ?? 9)
            return
        }
        let statusBar = StatusBar(model: model, window: window)
        model.onUpdate = { [weak statusBar] in statusBar?.render() }
        self.statusBar = statusBar
        model.start()
    }
}
