import SwiftUI

struct ImagesView: View {
    @EnvironmentObject var viewModel: DockerViewModel
    @State private var showRemoveConfirmation = false
    @State private var imageToRemove: DockerImage?
    @State private var showPruneConfirmation = false
    @State private var pruneResult: PruneResult?
    @State private var showPruneResult = false

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.filteredImages.isEmpty {
                emptyState
            } else {
                imageTable
            }
        }
        .navigationTitle("Images")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showPruneConfirmation = true
                } label: {
                    Label("Clean Up Dangling", systemImage: "trash.circle")
                }
                .help("Remove dangling (unused) images")
                .buttonStyle(.bordered)
            }
        }
        .confirmationDialog("Remove Image?", isPresented: $showRemoveConfirmation) {
            Button("Remove", role: .destructive) {
                if let image = imageToRemove {
                    Task { await viewModel.removeImage(image.id) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let image = imageToRemove {
                Text("Remove image \"\(image.displayName)\" (\(image.formattedSize))?")
            }
        }
        .confirmationDialog("Prune Dangling Images?", isPresented: $showPruneConfirmation) {
            Button("Prune", role: .destructive) {
                Task {
                    if let result = await viewModel.pruneImages() {
                        pruneResult = result
                        showPruneResult = true
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will remove all dangling (untagged and unused) images.")
        }
        .alert("Prune Result", isPresented: $showPruneResult) {
            Button("OK") {}
        } message: {
            if let result = pruneResult {
                let reclaimed = ByteCountFormatter.string(
                    fromByteCount: result.spaceReclaimed ?? 0,
                    countStyle: .file
                )
                let count = result.imagesDeleted?.count ?? 0
                Text("Removed \(count) image(s), reclaimed \(reclaimed)")
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "externaldrive")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("No Images")
                .font(.title3.bold())
            Text("Docker images will appear here.")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var imageTable: some View {
        Table(viewModel.filteredImages) {
            TableColumn("Repository Tag") { image in
                HStack(spacing: 4) {
                    if image.isDangling {
                        Text("<none>")
                            .foregroundStyle(.secondary)
                            .italic()
                    } else {
                        Text(image.displayName)
                            .fontWeight(.medium)
                    }
                }
            }
            .width(min: 200)

            TableColumn("Image ID") { image in
                Text(image.shortID)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            .width(120)

            TableColumn("Size") { image in
                Text(image.formattedSize)
                    .font(.caption)
            }
            .width(100)

            TableColumn("Created") { image in
                Text(formatDate(image.created))
                    .font(.caption)
            }
            .width(150)

            TableColumn("Containers") { image in
                Text(image.containers > 0 ? "\(image.containers)" : "—")
                    .font(.caption)
                    .foregroundStyle(image.containers > 0 ? .primary : .secondary)
            }
            .width(90)

            TableColumn("Actions") { image in
                Button {
                    imageToRemove = image
                    showRemoveConfirmation = true
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
                .help("Remove image")
            }
            .width(60)
        }
        .tableStyle(.inset(alternatesRowBackgrounds: true))
    }

    private func formatDate(_ timestamp: Int64) -> String {
        let date = Date(timeIntervalSince1970: Double(timestamp))
        let formatter = RelativeDateTimeFormatter()
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
