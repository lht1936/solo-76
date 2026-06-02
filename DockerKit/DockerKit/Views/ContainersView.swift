import SwiftUI

struct ContainersView: View {
    @EnvironmentObject var viewModel: DockerViewModel
    @State private var selectedContainer: DockerContainer?
    @State private var showRemoveConfirmation = false
    @State private var containerToRemove: DockerContainer?

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.filteredContainers.isEmpty {
                emptyState
            } else {
                containerTable
            }
        }
        .navigationTitle("Containers")
        .sheet(isPresented: $viewModel.showLogs) {
            LogsView()
        }
        .sheet(isPresented: $viewModel.showStats) {
            StatsView()
        }
        .sheet(isPresented: $viewModel.showInspect) {
            ContainerDetailView()
        }
        .confirmationDialog("Remove Container?", isPresented: $showRemoveConfirmation) {
            Button("Remove", role: .destructive) {
                if let container = containerToRemove {
                    Task { await viewModel.removeContainer(container.id) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let container = containerToRemove {
                Text("This will forcefully remove container \"\(container.displayName)\".")
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "cube.box")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("No Containers")
                .font(.title3.bold())
            Text("Containers will appear here when Docker is running.")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var containerTable: some View {
        Table(viewModel.filteredContainers, selection: $viewModel.selectedContainerID) {
            TableColumn("Status") { container in
                HStack(spacing: 6) {
                    Circle()
                        .fill(container.isRunning ? Color.green : Color.gray)
                        .frame(width: 8, height: 8)
                    Text(container.status)
                        .font(.caption)
                }
            }
            .width(min: 140)

            TableColumn("Name") { container in
                Text(container.displayName)
                    .fontWeight(.medium)
            }
            .width(min: 160)

            TableColumn("Image") { container in
                Text(container.image)
                    .font(.caption)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .width(min: 180)

            TableColumn("Container ID") { container in
                Text(container.shortID)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            .width(120)

            TableColumn("Ports") { container in
                let portStr = container.ports?.compactMap { port -> String in
                    if let pub = port.publicPort {
                        return "\(pub)->\(port.privatePort)"
                    }
                    return "\(port.privatePort)"
                }.joined(separator: ", ") ?? ""
                Text(portStr)
                    .font(.caption)
                    .lineLimit(1)
            }
            .width(min: 100)

            TableColumn("Actions") { container in
                HStack(spacing: 4) {
                    if container.isRunning {
                        actionButton(icon: "stop.fill", color: .orange, help: "Stop") {
                            Task { await viewModel.stopContainer(container.id) }
                        }
                        actionButton(icon: "arrow.clockwise", color: .blue, help: "Restart") {
                            Task { await viewModel.restartContainer(container.id) }
                        }
                    } else {
                        actionButton(icon: "play.fill", color: .green, help: "Start") {
                            Task { await viewModel.startContainer(container.id) }
                        }
                    }
                    actionButton(icon: "doc.text", color: .cyan, help: "Logs") {
                        Task { await viewModel.fetchContainerLogs(container.id) }
                    }
                    actionButton(icon: "chart.bar", color: .purple, help: "Stats") {
                        Task { await viewModel.fetchContainerStats(container.id) }
                    }
                    actionButton(icon: "info.circle", color: .blue, help: "Inspect") {
                        Task { await viewModel.fetchContainerInspect(container.id) }
                    }
                    actionButton(icon: "trash", color: .red, help: "Remove") {
                        containerToRemove = container
                        showRemoveConfirmation = true
                    }
                }
            }
            .width(min: 200)
        }
        .tableStyle(.inset(alternatesRowBackgrounds: true))
    }

    private func actionButton(icon: String, color: Color, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .frame(width: 24, height: 24)
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
