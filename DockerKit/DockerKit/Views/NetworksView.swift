import SwiftUI

struct NetworksView: View {
    @EnvironmentObject var viewModel: DockerViewModel
    @State private var showRemoveConfirmation = false
    @State private var networkToRemove: DockerNetwork?

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.filteredNetworks.isEmpty {
                emptyState
            } else {
                networkTable
            }
        }
        .navigationTitle("Networks")
        .confirmationDialog("Remove Network?", isPresented: $showRemoveConfirmation) {
            Button("Remove", role: .destructive) {
                if let network = networkToRemove {
                    Task { await viewModel.removeNetwork(network.id) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let network = networkToRemove {
                Text("Remove network \"\(network.name)\"?")
            }
        }

    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "network")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("No Networks")
                .font(.title3.bold())
            Text("Docker networks will appear here.")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var networkTable: some View {
        Table(viewModel.filteredNetworks) {
            TableColumn("Name") { network in
                Text(network.name)
                    .fontWeight(.medium)
            }
            .width(min: 180)

            TableColumn("ID") { network in
                Text(network.shortID)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            .width(120)

            TableColumn("Driver") { network in
                Text(network.driver)
                    .font(.caption)
            }
            .width(100)

            TableColumn("Scope") { network in
                Text(network.scope)
                    .font(.caption)
            }
            .width(80)

            TableColumn("Subnet") { network in
                let subnet = network.ipam?.config?.first?.subnet ?? "—"
                Text(subnet)
                    .font(.system(.caption, design: .monospaced))
            }
            .width(min: 140)

            TableColumn("Internal") { network in
                if network.isInternal == true {
                    Image(systemName: "lock.fill")
                        .foregroundStyle(.orange)
                } else {
                    Text("—")
                        .foregroundStyle(.secondary)
                }
            }
            .width(80)

            TableColumn("Actions") { network in
                let isSystem = network.name == "bridge" || network.name == "host" || network.name == "none"
                Button {
                    networkToRemove = network
                    showRemoveConfirmation = true
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(isSystem ? .gray : .red)
                }
                .buttonStyle(.plain)
                .disabled(isSystem)
                .help(isSystem ? "Cannot remove system network" : "Remove network")
            }
            .width(60)
        }
        .tableStyle(.inset(alternatesRowBackgrounds: true))
    }
}
