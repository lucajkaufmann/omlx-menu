import Foundation

struct ProcessMemoryUsage: Sendable {
    let name: String
    let bytes: UInt64
}

enum ProcessMemory {
    /// Memory footprint per application (all helper processes of one app are summed), largest first.
    static func topConsumers(limit: Int) -> [ProcessMemoryUsage] {
        // "ww" stops ps from cutting long paths, which would hide the app name.
        let output = Command.output("/bin/ps", ["-axww", "-o", "pid=,rss=,comm="])

        var bytesByName: [String: UInt64] = [:]
        for line in output.split(separator: "\n") {
            let fields = line.split(separator: " ", maxSplits: 2)
            guard fields.count == 3, let pid = pid_t(fields[0]), let residentKilobytes = UInt64(fields[1]) else { continue }
            let path = fields[2].trimmingCharacters(in: .whitespaces)
            // Other users' processes only expose the resident size.
            bytesByName[displayName(forExecutable: path), default: 0] += ProcessFootprint.bytes(of: pid) ?? residentKilobytes * 1024
        }
        return bytesByName
            .map { ProcessMemoryUsage(name: $0.key, bytes: $0.value) }
            .sorted { $0.bytes > $1.bytes }
            .prefix(limit)
            .map { $0 }
    }

    /// "/Applications/Google Chrome.app/Contents/.../Helper" -> "Google Chrome"; plain binaries keep their file name.
    private static func displayName(forExecutable path: String) -> String {
        if let appRange = path.range(of: ".app/"),
           let nameStart = path[..<appRange.lowerBound].lastIndex(of: "/") {
            return String(path[path.index(after: nameStart)..<appRange.lowerBound])
        }
        let fileName = (path as NSString).lastPathComponent
        return fileName.hasPrefix("com.apple.") ? String(fileName.dropFirst("com.apple.".count)) : fileName
    }
}
