import Foundation

/// State of the local AI at one moment.
struct AISnapshot: Sendable {
    var isInstalled = true
    var isRunning = false
    var status: OMLXClient.Status?
    var memoryBytes: UInt64 = 0
    var samples: [ThroughputLog.Sample] = []
    var totals: UsageTotals?

    static let empty = AISnapshot()

    var loadedModel: String? { status?.loadedModels.first }

    static func load(detailed: Bool) async -> AISnapshot {
        await Task.detached(priority: .userInitiated) {
            var snapshot = AISnapshot()
            snapshot.isInstalled = OMLXService.isInstalled
            snapshot.isRunning = OMLXService.isRunning()
            if detailed {
                snapshot.samples = ThroughputLog.recentSamples(limit: 30)
                snapshot.totals = UsageTotals.load()
                if snapshot.isRunning {
                    snapshot.status = await OMLXClient.status()
                    snapshot.memoryBytes = OMLXService.memoryFootprint()
                }
            }
            return snapshot
        }.value
    }
}

/// All-time counters oMLX keeps in stats.json.
struct UsageTotals: Decodable, Sendable {
    let totalRequests: Int
    let totalCompletionTokens: Int

    static func load() -> UsageTotals? {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return (try? Data(contentsOf: OMLXSettings.directory.appendingPathComponent("stats.json")))
            .flatMap { try? decoder.decode(UsageTotals.self, from: $0) }
    }
}
