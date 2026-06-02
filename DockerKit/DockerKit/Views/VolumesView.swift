import SwiftUI

struct VolumesView: View {
    @EnvironmentObject var viewModel: DockerViewModel
    @State private var showRemoveConfirmation = false
    @State private var volumeToRemove: DockerVolume?
    @State private var showPruneConfirmation = false
    @State private var pruneResult: VolumePruneResult?
    @State private var showPruneResult = false

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.filteredVolumes.isEmpty {
                emptyState
            } else {
                volumeTable
            }
        }
        .navigationTitle("Volumes")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showPruneConfirmation = true
                } label: {
                    Label("Clean Up Unused", systemImage: "trash.circle")
                }
                .help("Remove unused volumes")
                .buttonStyle(.bordered)
            }
        }
        .confirmationDialog("Remove Volume?", isPresented: $showRemoveConfirmation) {
            Button("Remove", role: .destructive) {
                if let volume = volumeToRemove {
                    Task { await viewModel.removeVolume(volume.name) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let volume = volumeToRemove {
                Text("Remove volume \"\(volume.name)\"? This cannot be undone.")
            }
        }
        .confirmationDialog("Prune Unused Volumes?", isPresented: $showPruneConfirmation) {
            Button("Prune", role: .destructive) {
                Task {
                    if let result = await viewModel.pruneVolumes() {
                        pruneResult = result
                        showPruneResult = true
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will remove all unused volumes. Data will be permanently lost.")
        }
        .alert("Prune Result", isPresented: $showPruneResult) {
            Button("OK") {}
        } message: {
            if let result = pruneResult {
                let reclaimed = ByteCountFormatter.string(
                    fromByteCount: result.spaceReclaimed ?? 0,
                    countStyle: .file
                )
                let count = result.volumesDeleted?.count ?? 0
                Text("Removed \(count) volume(s), reclaimed \(reclaimed)")
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "externaldrive.fill.badge.plus")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("No Volumes")
                .font(.title3.bold())
            Text("Docker volumes will appear here.")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var volumeTable: some View {
        Table(viewModel.filteredVolumes) {
            TableColumn("Name") { volume in
                Text(volume.name)
                    .fontWeight(.medium)
                    .lineLimit(1)
            }
            .width(min: 200)

            TableColumn("Driver") { volume in
                Text(volume.driver)
                    .font(.caption)
            }
            .width(80)

            TableColumn("Mountpoint") { volume in
                Text(volume.mountpoint)
                    .font(.system(.caption, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .width(min: 200)

            TableColumn("Size") { volume in
                Text(volume.formattedSize)
                    .font(.caption)
            }
            .width(100)

            TableColumn("Created") { volume in
                if let createdAt = volume.createdAt {
                    Text(createdAt)
                        .font(.caption)
                        .lineLimit(1)
                } else {
                    Text("—")
                        .foregroundStyle(.secondary)
                }
            }
            .width(min: 160)

            TableColumn("Refs") { volume in
                if let usage = volume.usageData {
                    Text("\(usage.refCount)")
                        .font(.caption)
                } else {
                    Text("—")
                        .foregroundStyle(.secondary)
                }
            }
            .width(60)

            TableColumn("Actions") { volume in
                Button {
                    volumeToRemove = volume
                    showRemoveConfirmation = true
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
                .help("Remove volume")
            }
            .width(60)
        }
        .tableStyle(.inset(alternatesRowBackgrounds: true))
    }
}
