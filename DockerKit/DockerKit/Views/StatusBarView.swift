import SwiftUI

struct StatusBarView: View {
    @EnvironmentObject var viewModel: DockerViewModel

    var body: some View {
        HStack(spacing: 12) {
            if viewModel.isConnected {
                Circle()
                    .fill(.green)
                    .frame(width: 8, height: 8)

                Label("\(viewModel.runningContainers)/\(viewModel.totalContainerCount) containers", systemImage: "cube.box")
                    .font(.caption)

                Label(viewModel.totalImageSize, systemImage: "externaldrive")
                    .font(.caption)
            } else {
                Circle()
                    .fill(.red)
                    .frame(width: 8, height: 8)
                Text("Disconnected")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
