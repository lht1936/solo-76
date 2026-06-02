import SwiftUI

struct SidebarView: View {
    @EnvironmentObject var viewModel: DockerViewModel

    var body: some View {
        List(selection: $viewModel.selectedSidebarItem) {
            ForEach(SidebarItem.allCases) { item in
                Label(item.rawValue, systemImage: item.systemImage)
                    .badge(badgeCount(for: item))
                    .tag(item)
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("DockerKit")
    }

    private func badgeCount(for item: SidebarItem) -> Int {
        switch item {
        case .containers: return viewModel.runningContainers
        case .images: return viewModel.images.count
        case .networks: return viewModel.networks.count
        case .volumes: return viewModel.volumes.count
        }
    }
}
