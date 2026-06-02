import SwiftUI
import Combine

enum SidebarItem: String, CaseIterable, Identifiable {
    case containers = "Containers"
    case images = "Images"
    case networks = "Networks"
    case volumes = "Volumes"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .containers: return "cube.box"
        case .images: return "externaldrive"
        case .networks: return "network"
        case .volumes: return "externaldrive.fill.badge.plus"
        }
    }

    var systemImage: String { icon }
}

@MainActor
class DockerViewModel: ObservableObject {
    @Published var containers: [DockerContainer] = []
    @Published var images: [DockerImage] = []
    @Published var networks: [DockerNetwork] = []
    @Published var volumes: [DockerVolume] = []
    @Published var isConnected = false
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var selectedSidebarItem: SidebarItem = .containers
    @Published var selectedContainerID: String?
    @Published var containerLogs: String = ""
    @Published var containerStats: ContainerStats?
    @Published var containerInspect: ContainerInspect?
    @Published var showLogs = false
    @Published var showStats = false
    @Published var showInspect = false
    @Published var searchQuery = ""

    private let client = DockerClient()
    private var refreshTimer: Timer?

    var runningContainers: Int {
        containers.filter { $0.isRunning }.count
    }

    var totalContainerCount: Int {
        containers.count
    }

    var totalImageSize: String {
        let total = images.reduce(Int64(0)) { $0 + $1.size }
        return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
    }

    var filteredContainers: [DockerContainer] {
        guard !searchQuery.isEmpty else { return containers }
        return containers.filter {
            $0.displayName.localizedCaseInsensitiveContains(searchQuery) ||
            $0.image.localizedCaseInsensitiveContains(searchQuery) ||
            $0.shortID.localizedCaseInsensitiveContains(searchQuery)
        }
    }

    var filteredImages: [DockerImage] {
        guard !searchQuery.isEmpty else { return images }
        return images.filter {
            $0.displayName.localizedCaseInsensitiveContains(searchQuery) ||
            $0.shortID.localizedCaseInsensitiveContains(searchQuery)
        }
    }

    var filteredNetworks: [DockerNetwork] {
        guard !searchQuery.isEmpty else { return networks }
        return networks.filter {
            $0.name.localizedCaseInsensitiveContains(searchQuery) ||
            $0.driver.localizedCaseInsensitiveContains(searchQuery)
        }
    }

    var filteredVolumes: [DockerVolume] {
        guard !searchQuery.isEmpty else { return volumes }
        return volumes.filter {
            $0.name.localizedCaseInsensitiveContains(searchQuery) ||
            $0.driver.localizedCaseInsensitiveContains(searchQuery)
        }
    }

    func startRefreshing() {
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.refreshAll()
            }
        }
    }

    func stopRefreshing() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refreshAll() async {
        isLoading = true
        defer { isLoading = false }

        do {
            async let containersTask = client.listContainers(all: true)
            async let imagesTask = client.listImages()
            async let networksTask = client.listNetworks()
            async let volumesTask = client.listVolumes()

            let (fetchedContainers, fetchedImages, fetchedNetworks, fetchedVolumes) = try await (
                containersTask, imagesTask, networksTask, volumesTask
            )

            self.containers = fetchedContainers
            self.images = fetchedImages
            self.networks = fetchedNetworks
            self.volumes = fetchedVolumes
            self.isConnected = true
            self.errorMessage = nil
        } catch {
            self.isConnected = false
            self.errorMessage = error.localizedDescription
        }
    }

    func startContainer(_ id: String) async {
        do {
            try await client.startContainer(id: id)
            await refreshAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func stopContainer(_ id: String) async {
        do {
            try await client.stopContainer(id: id)
            await refreshAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func restartContainer(_ id: String) async {
        do {
            try await client.restartContainer(id: id)
            await refreshAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeContainer(_ id: String) async {
        do {
            try await client.removeContainer(id: id)
            if selectedContainerID == id {
                selectedContainerID = nil
            }
            await refreshAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func fetchContainerLogs(_ id: String) async {
        do {
            containerLogs = try await client.getContainerLogs(id: id, tail: 500)
            showLogs = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func fetchContainerStats(_ id: String) async {
        do {
            containerStats = try await client.getContainerStats(id: id)
            showStats = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func fetchContainerInspect(_ id: String) async {
        do {
            containerInspect = try await client.inspectContainer(id: id)
            showInspect = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeImage(_ id: String) async {
        do {
            try await client.removeImage(id: id)
            await refreshAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func pruneImages() async -> PruneResult? {
        do {
            let result = try await client.pruneImages()
            await refreshAll()
            return result
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func removeNetwork(_ id: String) async {
        do {
            try await client.removeNetwork(id: id)
            await refreshAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeVolume(_ name: String) async {
        do {
            try await client.removeVolume(name: name)
            await refreshAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func pruneVolumes() async -> VolumePruneResult? {
        do {
            let result = try await client.pruneVolumes()
            await refreshAll()
            return result
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
}
