import SwiftUI

@main
struct DockerKitApp: App {
    @StateObject private var viewModel = DockerViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
                .frame(minWidth: 900, minHeight: 600)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1100, height: 700)
        .commands {
            DockerCommands(viewModel: viewModel)
        }
    }
}

struct DockerCommands: Commands {
    @ObservedObject var viewModel: DockerViewModel

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Refresh") {
                Task { await viewModel.refreshAll() }
            }
            .keyboardShortcut("r", modifiers: .command)
        }
    }
}
