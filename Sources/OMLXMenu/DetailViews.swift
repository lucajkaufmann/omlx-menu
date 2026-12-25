import SwiftUI

struct ProcessorDetails: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ChartCard(title: "Processor", value: MenuBarImage.percent(model.cpu?.totalPercent), values: model.cpuHistory, color: .blue, maximum: 100)
        ChartCard(title: "Graphics", value: MenuBarImage.percent(model.gpu?.utilizationPercent), values: model.gpuHistory, color: .green, maximum: 100)
        VStack(alignment: .leading, spacing: 8) {
            Text("Processor cores").fontWeight(.semibold)
            Bars(values: model.cpu?.corePercents.map(Double.init) ?? [], color: .blue, maximum: 100).frame(height: 36)
        }
        .card()
        VStack(spacing: 8) {
            InfoRow(title: "Chip", value: SystemStats.chipName())
            InfoRow(title: "Used by apps", value: MenuBarImage.percent(model.cpu?.userPercent))
            InfoRow(title: "Used by macOS", value: MenuBarImage.percent(model.cpu?.systemPercent))
            InfoRow(title: "Graphics memory", value: model.gpu.map { Format.gigabytes($0.inUseMemoryBytes) } ?? "–")
        }
        .card()
    }
}

struct MemoryDetails: View {
    /// Plain names for processes that do not belong to a visible app.
    private static let friendlyNames = [
        "splash": "AI model (Splash)",
        "Virtualization.VirtualMachine": "Virtual machine",
        "WebKit.WebContent": "Web pages",
        "WebKit.GPU": "Web pages (graphics)",
        "python": "Python",
        "node": "Node.js",
    ]

    @ObservedObject var model: AppModel

    var body: some View {
        if let memory = model.memory {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(memory.usedPercent)%").font(.system(size: 26, weight: .semibold)).monospacedDigit()
                    Spacer()
                    Text("\(Format.gigabytes(memory.usedBytes)) of \(Format.gigabytes(memory.totalBytes, decimals: 0))").foregroundStyle(.secondary)
                }
                Meter(fraction: Double(memory.usedPercent) / 100, color: .purple)
                InfoRow(title: "Apps", value: Format.gigabytes(memory.appBytes))
                InfoRow(title: "macOS and AI model", value: Format.gigabytes(memory.wiredBytes))
                InfoRow(title: "Compressed", value: Format.gigabytes(memory.compressedBytes))
                InfoRow(title: "Moved to disk", value: Format.gigabytes(memory.swapUsedBytes))
            }
            .card()
        }
        VStack(alignment: .leading, spacing: 10) {
            Text("Using the most").fontWeight(.semibold)
            ForEach(model.topApps, id: \.name) { app in
                VStack(spacing: 4) {
                    HStack {
                        Text(Self.friendlyNames[app.name] ?? app.name).lineLimit(1)
                        Spacer(minLength: 8)
                        Text(Format.gigabytes(app.bytes)).fontWeight(.medium).monospacedDigit()
                    }
                    Meter(fraction: Double(app.bytes) / Double(max(model.topApps.first?.bytes ?? 1, 1)), color: .blue)
                }
            }
        }
        .card()
    }
}

struct NetworkDetails: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ChartCard(title: "Download", value: Format.rate(model.downloads.last ?? 0), values: model.downloads, color: .orange, maximum: nil)
        ChartCard(title: "Upload", value: Format.rate(model.uploads.last ?? 0), values: model.uploads, color: .pink, maximum: nil)
        VStack(spacing: 8) {
            InfoRow(title: "Wi-Fi signal", value: model.wifi?.quality ?? "Not connected")
            InfoRow(title: "Wi-Fi speed", value: model.wifi.map { "\($0.transmitRateMbps.formatted()) Mbit/s" } ?? "–")
            InfoRow(title: "Wi-Fi type", value: model.wifi?.standard ?? "–")
            InfoRow(title: "Downloaded since start", value: Format.bytes(Double(model.received)))
            InfoRow(title: "Uploaded since start", value: Format.bytes(Double(model.sent)))
        }
        .card()
    }
}

/// Title, current value and the last two minutes.
private struct ChartCard: View {
    let title: String
    let value: String
    let values: [Double]
    let color: Color
    let maximum: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).fontWeight(.semibold)
                Spacer()
                Text(value).font(.system(size: 18, weight: .semibold)).monospacedDigit()
            }
            Sparkline(values: values, color: color, maximum: maximum).frame(height: 44)
            Text("Last 2 minutes").font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .card()
    }
}
