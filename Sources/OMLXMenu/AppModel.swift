import Cocoa

enum Page: String, CaseIterable {
    case home, processor, memory, network
}

/// Everything the menu bar and the window show. Updated every two seconds.
@MainActor
final class AppModel: ObservableObject {
    nonisolated static let historyLength = 60
    private static let interval: TimeInterval = 2

    @Published var page = Page.home
    @Published private(set) var ai = AISnapshot.empty
    @Published private(set) var isStarting = false
    @Published private(set) var isStopping = false
    @Published private(set) var cpu: SystemStats.CPU?
    @Published private(set) var gpu: SystemStats.GPU?
    @Published private(set) var memory: SystemStats.Memory?
    @Published private(set) var cpuHistory: [Double] = []
    @Published private(set) var gpuHistory: [Double] = []
    @Published private(set) var downloads: [Double] = []
    @Published private(set) var uploads: [Double] = []
    @Published private(set) var received: UInt64 = 0
    @Published private(set) var sent: UInt64 = 0
    @Published private(set) var wifi: WiFiLink?
    @Published private(set) var topApps: [ProcessMemoryUsage] = []

    var onUpdate: (() -> Void)?
    var isWindowOpen = false {
        didSet { if isWindowOpen { refreshDetails() } }
    }

    private var timer: Timer?
    private var tick = 0
    private var isLoadingAI = false
    private var isLoadingDetails = false
    private var previousTicks: [SystemStats.CPUTicks]?
    private var previousCounters: (values: [String: SystemStats.InterfaceCounters], date: Date)?

    func start() {
        update()
        let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.update() }
        }
        timer.tolerance = 0.3
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func update() {
        updateSystem()
        updateNetwork()
        // The icon only needs to know whether the AI runs, so a closed window is refreshed less often.
        if isWindowOpen {
            refreshDetails()
        } else if tick % 3 == 0 {
            refreshAI()
        }
        tick += 1
        onUpdate?()
    }

    // MARK: Local AI

    var modelName: String {
        (ai.loadedModel ?? ai.samples.last?.modelName).map(ModelName.friendly) ?? "Local AI"
    }

    func refreshAI() {
        guard !isLoadingAI, !isStarting, !isStopping else { return }
        isLoadingAI = true
        let detailed = isWindowOpen
        Task {
            let snapshot = await AISnapshot.load(detailed: detailed)
            isLoadingAI = false
            // The switch may have been used while this was loading.
            guard !isStarting, !isStopping else { return }
            if detailed {
                ai = snapshot
            } else {
                // Keep the last details, so the window does not open with empty values.
                ai.isInstalled = snapshot.isInstalled
                ai.isRunning = snapshot.isRunning
            }
            onUpdate?()
        }
    }

    func setRunning(_ shouldRun: Bool) {
        guard !isStarting, !isStopping else { return }
        isStarting = shouldRun
        isStopping = !shouldRun
        Task {
            if shouldRun { await OMLXService.start() } else { await OMLXService.stop() }
            let snapshot = await AISnapshot.load(detailed: true)
            isStarting = false
            isStopping = false
            ai = snapshot
            onUpdate?()
        }
    }

    func freeMemory() {
        let models = ai.status?.loadedModels ?? []
        Task {
            for model in models { await OMLXClient.unload(model) }
            refreshAI()
        }
    }

    // MARK: System

    private func updateSystem() {
        if let ticks = SystemStats.cpuTicks() {
            if let previousTicks { cpu = SystemStats.cpu(from: previousTicks, to: ticks) }
            previousTicks = ticks
        }
        gpu = SystemStats.gpu()
        memory = SystemStats.memory()
        if let cpu { Self.append(Double(cpu.totalPercent), to: &cpuHistory) }
        if let gpu { Self.append(Double(gpu.utilizationPercent), to: &gpuHistory) }
    }

    private func updateNetwork() {
        guard let counters = SystemStats.networkCounters() else { return }
        let now = Date()
        defer { previousCounters = (counters, now) }
        guard let previousCounters else { return }
        let seconds = now.timeIntervalSince(previousCounters.date)
        guard seconds > 0 else { return }

        var receivedDelta: UInt64 = 0
        var sentDelta: UInt64 = 0
        for (name, current) in counters {
            guard let before = previousCounters.values[name] else { continue }
            receivedDelta += UInt64(current.receivedBytes &- before.receivedBytes)
            sentDelta += UInt64(current.sentBytes &- before.sentBytes)
        }
        received += receivedDelta
        sent += sentDelta
        Self.append(Double(receivedDelta) / seconds, to: &downloads)
        Self.append(Double(sentDelta) / seconds, to: &uploads)
    }

    /// Slower values that only the open window shows.
    private func refreshDetails() {
        refreshAI()
        guard !isLoadingDetails else { return }
        isLoadingDetails = true
        Task {
            let details = await Task.detached {
                (apps: ProcessMemory.topConsumers(limit: 6), wifi: WiFiLink.current())
            }.value
            topApps = details.apps
            wifi = details.wifi
            isLoadingDetails = false
        }
    }

    private static func append(_ value: Double, to history: inout [Double]) {
        history.append(value)
        if history.count > historyLength { history.removeFirst(history.count - historyLength) }
    }
}
