import Foundation

/// One line of the process list.
struct ProcessEntry: Equatable {
    let pid: pid_t
    let parent: pid_t
    let arguments: String

    var isServer: Bool { arguments.hasPrefix("omlx-server") || arguments.contains("/omlx-server") }
    var isEngine: Bool { arguments.contains("serve-native") || arguments.contains("-m server.server") }

    /// Reads the output of `ps -o pid=,ppid=,args=`.
    static func parse(_ output: String) -> [ProcessEntry] {
        output.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: " ", maxSplits: 2)
            guard fields.count == 3, let pid = pid_t(fields[0]), let parent = pid_t(fields[1]) else { return nil }
            return ProcessEntry(pid: pid, parent: parent, arguments: String(fields[2]))
        }
    }

    /// The oMLX server and everything it started.
    static func oMLXTree(in processes: [ProcessEntry]) -> [ProcessEntry] {
        let children = Dictionary(grouping: processes, by: \.parent)
        var tree = processes.filter(\.isServer)
        var seen = Set(tree.map(\.pid))
        var index = 0
        while index < tree.count {
            for child in children[tree[index].pid] ?? [] where seen.insert(child.pid).inserted {
                tree.append(child)
            }
            index += 1
        }
        return tree
    }
}
