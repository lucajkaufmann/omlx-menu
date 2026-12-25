import Foundation

/// The parts of ~/.omlx/settings.json this app needs.
struct OMLXSettings {
    static let directory = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".omlx")

    let port: Int
    fileprivate let apiKey: String?

    static func load() -> OMLXSettings {
        let data = try? Data(contentsOf: directory.appendingPathComponent("settings.json"))
        let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
        let server = json?["server"] as? [String: Any]
        let auth = json?["auth"] as? [String: Any]
        return OMLXSettings(port: server?["port"] as? Int ?? 8000, apiKey: auth?["api_key"] as? String)
    }

    /// Always the loopback address: the key must not leave this Mac.
    var baseURL: URL { URL(string: "http://127.0.0.1:\(port)")! }
}

/// Talks to the oMLX server on this Mac.
enum OMLXClient {
    struct Status: Decodable, Sendable {
        let loadedModels: [String]
        let modelsLoading: Int
        let activeRequests: Int
    }

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 2
        return URLSession(configuration: configuration)
    }()

    /// nil while the server is starting or too busy to answer.
    static func status() async -> Status? {
        guard let data = await send("GET", path: ["api", "status"]) else { return nil }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try? decoder.decode(Status.self, from: data)
    }

    /// Removes a model from memory. oMLX loads it again with the next message.
    static func unload(_ model: String) async {
        _ = await send("POST", path: ["v1", "models", model, "unload"])
    }

    private static func send(_ method: String, path: [String]) async -> Data? {
        let settings = OMLXSettings.load()
        var request = URLRequest(url: path.reduce(settings.baseURL) { $0.appendingPathComponent($1) })
        request.httpMethod = method
        if let key = settings.apiKey, !key.isEmpty {
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode)
        else { return nil }
        return data
    }
}
