import SwiftUI

struct ContainerDetailView: View {
    @EnvironmentObject var viewModel: DockerViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Container Details")
                    .font(.headline)
                Spacer()
                Button("Close") { dismiss() }
                    .buttonStyle(.bordered)
            }
            .padding()

            Divider()

            if let inspect = viewModel.containerInspect {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        DetailSection(title: "General") {
                            DetailRow(label: "Name", value: inspect.displayName)
                            DetailRow(label: "ID", value: inspect.id.prefix(12).lowercased())
                            DetailRow(label: "Image", value: inspect.config?.image ?? "N/A")
                            DetailRow(label: "Created", value: inspect.created)
                            DetailRow(label: "Path", value: inspect.path ?? "N/A")
                        }

                        if let state = inspect.state {
                            DetailSection(title: "State") {
                                DetailRow(label: "Status", value: state.status)
                                DetailRow(label: "Running", value: state.running ? "Yes" : "No")
                                DetailRow(label: "Started At", value: state.startedAt ?? "N/A")
                                DetailRow(label: "Finished At", value: state.finishedAt ?? "N/A")
                                if let exitCode = state.exitCode {
                                    DetailRow(label: "Exit Code", value: String(exitCode))
                                }
                            }
                        }

                        if let env = viewModel.containerInspect?.config?.env, !env.isEmpty {
                            DetailSection(title: "Environment Variables") {
                                ForEach(env, id: \.self) { variable in
                                    let parts = variable.split(separator: "=", maxSplits: 1)
                                    if parts.count == 2 {
                                        DetailRow(label: String(parts[0]), value: String(parts[1]))
                                    } else {
                                        DetailRow(label: variable, value: "")
                                    }
                                }
                            }
                        }

                        if let networks = inspect.networkSettings?.networks, !networks.isEmpty {
                            DetailSection(title: "Networks") {
                                ForEach(Array(networks.keys.sorted()), id: \.self) { name in
                                    if let detail = networks[name] {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(name).fontWeight(.semibold)
                                            if let ip = detail.ipAddress, !ip.isEmpty {
                                                Text("IP: \(ip)").font(.caption)
                                            }
                                            if let gw = detail.gateway, !gw.isEmpty {
                                                Text("Gateway: \(gw)").font(.caption)
                                            }
                                            if let mac = detail.macAddress, !mac.isEmpty {
                                                Text("MAC: \(mac)").font(.caption)
                                            }
                                        }
                                        .padding(.vertical, 2)
                                    }
                                }
                            }
                        }

                        if let labels = inspect.config?.labels, !labels.isEmpty {
                            DetailSection(title: "Labels") {
                                ForEach(Array(labels.keys.sorted()), id: \.self) { key in
                                    DetailRow(label: key, value: labels[key] ?? "")
                                }
                            }
                        }
                    }
                    .padding()
                }
            } else {
                ProgressView("Loading container details...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 500, minHeight: 400)
    }
}

struct DetailSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.bold())
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                content()
            }
            .padding(12)
            .background(.background.secondary)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}

struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 160, alignment: .trailing)
            Text(value.isEmpty ? "—" : value)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
            Spacer()
        }
    }
}
