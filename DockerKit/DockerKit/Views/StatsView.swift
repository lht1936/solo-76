import SwiftUI

struct StatsView: View {
    @EnvironmentObject var viewModel: DockerViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Resource Usage")
                    .font(.headline)
                Spacer()
                Button("Refresh") {
                    if let id = viewModel.selectedContainerID {
                        Task { await viewModel.fetchContainerStats(id) }
                    }
                }
                .buttonStyle(.bordered)
                Button("Close") { dismiss() }
                    .buttonStyle(.bordered)
            }
            .padding()

            Divider()

            if let stats = viewModel.containerStats {
                ScrollView {
                    VStack(spacing: 20) {
                        cpuSection(stats: stats)
                        memorySection(stats: stats)
                        networkSection(stats: stats)
                    }
                    .padding()
                }
            } else {
                ProgressView("Loading stats...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 500, minHeight: 400)
    }

    private func cpuSection(stats: ContainerStats) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("CPU Usage", systemImage: "cpu")
                .font(.subheadline.bold())

            let cpuPercent = max(0, min(100, stats.cpuPercent))
            let cpuCores = stats.cpuStats.onlineCpus ?? 1

            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(Color.accentColor.opacity(0.2), lineWidth: 8)
                        .frame(width: 80, height: 80)
                    Circle()
                        .trim(from: 0, to: cpuPercent / 100.0)
                        .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .frame(width: 80, height: 80)
                        .rotationEffect(.degrees(-90))
                    Text(String(format: "%.1f%%", cpuPercent))
                        .font(.caption.bold())
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("CPU Cores: \(cpuCores)")
                        .font(.caption)
                    Text("System CPU: \(String(format: "%.1f%%", cpuPercent))")
                        .font(.caption)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background.secondary)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func memorySection(stats: ContainerStats) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Memory Usage", systemImage: "memorychip")
                .font(.subheadline.bold())

            let usageMB = stats.memoryUsageMB
            let limitMB = stats.memoryLimitMB
            let memPercent = max(0, min(100, stats.memoryPercent))

            VStack(spacing: 8) {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.accentColor.opacity(0.15))
                            .frame(height: 20)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.accentColor)
                            .frame(width: geometry.size.width * min(CGFloat(memPercent / 100.0), 1.0), height: 20)
                    }
                }
                .frame(height: 20)

                HStack {
                    Text(String(format: "%.1f MB / %.1f MB", usageMB, limitMB))
                        .font(.system(.caption, design: .monospaced))
                    Spacer()
                    Text(String(format: "%.1f%%", memPercent))
                        .font(.caption.bold())
                }
            }
            .padding(12)
            .background(.background.secondary)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func networkSection(stats: ContainerStats) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Network I/O", systemImage: "network")
                .font(.subheadline.bold())

            if let networks = stats.networks, !networks.isEmpty {
                ForEach(Array(networks.keys.sorted()), id: \.self) { name in
                    let net = networks[name]!
                    HStack(spacing: 24) {
                        VStack(alignment: .leading) {
                            Text(name)
                                .font(.caption.bold())
                            HStack {
                                Label(ByteCountFormatter.string(fromByteCount: net.rxBytes, countStyle: .file), systemImage: "arrow.down")
                                    .font(.caption)
                                    .foregroundStyle(.green)
                                Label(ByteCountFormatter.string(fromByteCount: net.txBytes, countStyle: .file), systemImage: "arrow.up")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                        Spacer()
                    }
                    .padding(8)
                    .background(.background.tertiary)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            } else {
                Text("No network data")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.background.secondary)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }
}
