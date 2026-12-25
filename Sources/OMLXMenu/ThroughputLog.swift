import Foundation

/// Generation speed of the local model, read from the oMLX server log (one line per finished chat completion).
enum ThroughputLog {
    struct Sample: Sendable {
        let date: Date
        let modelName: String
        let tokensPerSecond: Double
        let promptTokens: Int
        /// Only streamed replies report it.
        let timeToFirstTokenSeconds: Double?
    }

    private static let directory = OMLXSettings.directory.appendingPathComponent("logs")
    private static let tailBytes: UInt64 = 1_000_000

    private static let pattern = try! NSRegularExpression(
        pattern: #"^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d),\d+ .*Chat completion: model=([^,]+), .*\(([\d.]+) tok/s\), prompt: (\d+),(?:.*stream_model_ttft=([\d.]+)s)?"#
    )

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    static func recentSamples(limit: Int) -> [Sample] {
        var samples = self.samples(in: directory.appendingPathComponent("server.log"))
        // oMLX starts a new log at midnight, so the newest older log fills the gap.
        if samples.count < limit, let older = newestRotatedLog() {
            samples = self.samples(in: older) + samples
        }
        return Array(samples.suffix(limit))
    }

    private static func newestRotatedLog() -> URL? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        return names.filter { $0.hasPrefix("server.log.") }.max().map { directory.appendingPathComponent($0) }
    }

    private static func samples(in file: URL) -> [Sample] {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return [] }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        try? handle.seek(toOffset: size > tailBytes ? size - tailBytes : 0)
        guard let data = try? handle.readToEnd() else { return [] }
        return String(decoding: data, as: UTF8.self).split(separator: "\n").compactMap { sample(from: $0) }
    }

    static func sample(from line: Substring) -> Sample? {
        guard line.contains("Chat completion:") else { return nil }
        let text = String(line)
        guard let match = pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        func group(_ index: Int) -> String? { Range(match.range(at: index), in: text).map { String(text[$0]) } }
        guard let date = group(1).flatMap({ timestampFormatter.date(from: $0) }), let modelName = group(2),
              let speed = group(3).flatMap({ Double($0) }), let prompt = group(4).flatMap({ Int($0) })
        else { return nil }
        return Sample(date: date, modelName: modelName, tokensPerSecond: speed, promptTokens: prompt,
                      timeToFirstTokenSeconds: group(5).flatMap { Double($0) })
    }
}
