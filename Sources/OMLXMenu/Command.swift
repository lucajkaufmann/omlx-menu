import Foundation

enum Command {
    static func succeeds(_ executable: String, _ arguments: [String]) -> Bool {
        let process = makeProcess(executable, arguments)
        process.standardOutput = FileHandle.nullDevice
        do { try process.run() } catch { return false }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    /// Standard output, or an empty string when the command cannot be started.
    static func output(_ executable: String, _ arguments: [String]) -> String {
        let process = makeProcess(executable, arguments)
        let pipe = Pipe()
        process.standardOutput = pipe
        do { try process.run() } catch { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }

    private static func makeProcess(_ executable: String, _ arguments: [String]) -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardError = FileHandle.nullDevice
        return process
    }
}
