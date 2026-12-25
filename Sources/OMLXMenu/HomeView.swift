import SwiftUI

struct HomeView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 10) {
            AICard(model: model)
            HStack(spacing: 10) {
                Tile(title: "Processor", symbol: "cpu", value: MenuBarImage.percent(model.cpu?.totalPercent),
                     values: model.cpuHistory, color: .blue, maximum: 100) { model.page = .processor }
                Tile(title: "Graphics", symbol: "square.3.layers.3d", value: MenuBarImage.percent(model.gpu?.utilizationPercent),
                     values: model.gpuHistory, color: .green, maximum: 100) { model.page = .processor }
            }
            HStack(spacing: 10) {
                MemoryTile(memory: model.memory) { model.page = .memory }
                Tile(title: "Download", symbol: "arrow.down", value: Format.rate(model.downloads.last ?? 0),
                     values: model.downloads, color: .orange, maximum: nil) { model.page = .network }
            }
            Spacer(minLength: 0)
            Footer(model: model)
        }
    }
}

// MARK: Local AI

private struct AICard: View {
    @ObservedObject var model: AppModel
    @State private var hasCopied = false

    private var status: (text: String, color: Color) {
        if model.isStarting { return ("Starting…", .orange) }
        if model.isStopping { return ("Stopping…", .orange) }
        if !model.ai.isInstalled { return ("oMLX is not installed", .red) }
        guard model.ai.isRunning else { return ("Off", .gray) }
        guard let server = model.ai.status else { return ("On", .green) }
        if server.modelsLoading > 0 { return ("Loading the model…", .orange) }
        if server.loadedModels.isEmpty { return ("On, loads with your next message", .green) }
        return server.activeRequests > 0 ? ("Writing an answer…", .blue) : ("Ready", .green)
    }

    private var power: Binding<Bool> {
        Binding(
            get: { model.isStarting || (model.ai.isRunning && !model.isStopping) },
            set: { model.setRunning($0) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            statistics
            VStack(alignment: .leading, spacing: 5) {
                Bars(values: model.ai.samples.map(\.tokensPerSecond), color: .blue).frame(height: 34)
                Text("Speed of the last answers").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            actions
        }
        .card()
    }

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(model.modelName).font(.system(size: 18, weight: .semibold)).lineLimit(1)
                HStack(spacing: 5) {
                    Circle().fill(status.color).frame(width: 7, height: 7)
                    Text(status.text).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Toggle("Local AI", isOn: power)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(.green)
                .disabled(!model.ai.isInstalled || model.isStarting || model.isStopping)
        }
    }

    private var statistics: some View {
        HStack(alignment: .top, spacing: 0) {
            Statistic(value: speed, label: "tokens/s")
            Statistic(value: model.ai.memoryBytes > 0 ? Format.gigabytes(model.ai.memoryBytes) : "–", label: "memory")
            Statistic(value: model.ai.totals.map { Format.short($0.totalRequests) } ?? "–", label: "answers so far")
        }
    }

    private var speed: String {
        model.ai.samples.last.map { Format.number($0.tokensPerSecond) } ?? "–"
    }

    private var actions: some View {
        HStack(spacing: 8) {
            Button("Open Chat") {
                NSWorkspace.shared.open(OMLXSettings.load().baseURL.appendingPathComponent("admin/chat"))
            }
            .disabled(!model.ai.isRunning)
            Button("Free Memory") { model.freeMemory() }
                .disabled(model.ai.loadedModel == nil)
                .help("Removes the model from memory. It loads again with your next message.")
            Spacer(minLength: 0)
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString("\(OMLXSettings.load().baseURL.absoluteString)/v1", forType: .string)
                hasCopied = true
                Task {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    hasCopied = false
                }
            } label: {
                Image(systemName: hasCopied ? "checkmark" : "link").frame(width: 14, height: 14)
            }
            .help("Copy the server address for other apps")
            .accessibilityLabel("Copy server address")
        }
        .buttonStyle(SoftButtonStyle())
    }
}

private struct Statistic: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(.system(size: 16, weight: .semibold)).monospacedDigit()
            Text(label).font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: Tiles

private struct TileLayout<Chart: View>: View {
    let title: String
    let symbol: String
    let value: String
    let color: Color
    let action: () -> Void
    @ViewBuilder let chart: Chart

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Label(title, systemImage: symbol)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(value).font(.system(size: 17, weight: .semibold)).monospacedDigit().lineLimit(1)
                chart.frame(height: 22)
            }
            .card()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct Tile: View {
    let title: String
    let symbol: String
    let value: String
    let values: [Double]
    let color: Color
    let maximum: Double?
    let action: () -> Void

    var body: some View {
        TileLayout(title: title, symbol: symbol, value: value, color: color, action: action) {
            Sparkline(values: values, color: color, maximum: maximum)
        }
    }
}

private struct MemoryTile: View {
    let memory: SystemStats.Memory?
    let action: () -> Void

    var body: some View {
        TileLayout(title: "Memory", symbol: "memorychip", value: MenuBarImage.percent(memory?.usedPercent), color: .purple, action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Meter(fraction: Double(memory?.usedPercent ?? 0) / 100, color: .purple)
                Text(memory.map { "\(Format.gigabytes($0.usedBytes, decimals: 0)) of \(Format.gigabytes($0.totalBytes, decimals: 0))" } ?? "–")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: Footer

private struct Footer: View {
    @ObservedObject var model: AppModel
    @State private var opensAtLogin = LoginItem.isEnabled

    var body: some View {
        HStack {
            Menu {
                Section("Show in menu bar") {
                    ForEach([Page.memory, .processor, .network], id: \.self) { page in
                        Toggle(page.title, isOn: visibility(of: page))
                    }
                }
                Toggle("Open at login", isOn: Binding(
                    get: { opensAtLogin },
                    set: { LoginItem.setEnabled($0); opensAtLogin = LoginItem.isEnabled }
                ))
                Divider()
                Button("Quit") { NSApplication.shared.terminate(nil) }
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            Spacer()
        }
        .foregroundStyle(.secondary)
    }

    private func visibility(of page: Page) -> Binding<Bool> {
        Binding(
            get: { Preferences.showsInMenuBar(page) },
            set: { Preferences.setShowsInMenuBar(page, $0); model.onUpdate?() }
        )
    }
}
