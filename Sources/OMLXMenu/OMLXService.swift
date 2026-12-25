import Foundation

/// Controls the Homebrew launchd job that runs oMLX.
enum OMLXService {
    private static let domain = "gui/\(getuid())"

    /// Homebrew renamed its launchd jobs; both names are in use.
    private static var label: String? {
        ["sh.brew.omlx", "homebrew.mxcl.omlx"].first { FileManager.default.fileExists(atPath: plistPath(for: $0)) }
    }

    private static func plistPath(for label: String) -> String {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/\(label).plist").path
    }

    static var isInstalled: Bool { label != nil }

    static func isRunning() -> Bool {
        guard let label else { return false }
        return Command.succeeds("/bin/launchctl", ["print", "\(domain)/\(label)"])
    }

    static func start() async {
        guard let label else { return }
        _ = Command.succeeds("/bin/launchctl", ["enable", "\(domain)/\(label)"])
        _ = Command.succeeds("/bin/launchctl", ["bootstrap", domain, plistPath(for: label)])
        // Wait until the server answers, so "on" really means usable.
        await wait(upTo: 30) { await OMLXClient.status() != nil }
    }

    static func stop() async {
        guard let label else { return }
        let engines = processTree().filter(\.isEngine)
        _ = Command.succeeds("/bin/launchctl", ["bootout", "\(domain)/\(label)"])
        _ = Command.succeeds("/bin/launchctl", ["disable", "\(domain)/\(label)"])
        await wait(upTo: 10) { !isRunning() }
        await wait(upTo: 5) { leftovers(of: engines).isEmpty }
        // Only engines that oMLX started, never a Splash server the user runs separately.
        for engine in leftovers(of: engines) { kill(engine.pid, SIGTERM) }
    }

    private static func wait(upTo seconds: Double, until condition: () async -> Bool) async {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if await condition() { return }
            try? await Task.sleep(nanoseconds: 300_000_000)
        }
    }

    // MARK: Processes

    /// Memory of the oMLX server and everything it started, including the model on the graphics chip.
    static func memoryFootprint() -> UInt64 {
        processTree().reduce(0) { $0 + (ProcessFootprint.bytes(of: $1.pid) ?? 0) }
    }

    private static func leftovers(of engines: [ProcessEntry]) -> [ProcessEntry] {
        guard !engines.isEmpty else { return [] }
        let running = processes()
        return engines.filter { engine in
            running.contains { $0.pid == engine.pid && $0.arguments == engine.arguments }
        }
    }

    private static func processTree() -> [ProcessEntry] { ProcessEntry.oMLXTree(in: processes()) }

    private static func processes() -> [ProcessEntry] {
        ProcessEntry.parse(Command.output("/bin/ps", ["-axww", "-o", "pid=,ppid=,args="]))
    }
}
