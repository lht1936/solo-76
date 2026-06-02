import SwiftUI

struct ContentView: View {
    @EnvironmentObject var viewModel: DockerViewModel

    var body: some View {
        NavigationSplitView {
            SidebarView()
        } detail: {
            detailView
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .searchable(text: $viewModel.searchQuery, prompt: "Search...")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                StatusBarView()
            }
            ToolbarItem(placement: .automatic) {
                Button {
                    Task { await viewModel.refreshAll() }
                } label: {
                    Image(systemName: viewModel.isLoading ? "arrow.clockwise" : "arrow.clockwise")
                        .rotationEffect(.degrees(viewModel.isLoading ? 360 : 0))
                        .animation(viewModel.isLoading ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: viewModel.isLoading)
                }
                .help("Refresh")
            }
        }
        .overlay {
            if !viewModel.isConnected && viewModel.errorMessage != nil {
                ConnectionErrorView()
            }
        }
        .task {
            await viewModel.refreshAll()
            viewModel.startRefreshing()
        }
        .onDisappear {
            viewModel.stopRefreshing()
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch viewModel.selectedSidebarItem {
        case .containers:
            ContainersView()
        case .images:
            ImagesView()
        case .networks:
            NetworksView()
        case .volumes:
            VolumesView()
        }
    }
}

struct ConnectionErrorView: View {
    @EnvironmentObject var viewModel: DockerViewModel

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48))
                .foregroundStyle(.orange)
            Text("Cannot Connect to Docker")
                .font(.title2.bold())
            Text(viewModel.errorMessage ?? "Make sure Docker Desktop is running.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
            Button("Retry") {
                Task { await viewModel.refreshAll() }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThinMaterial)
    }
}
