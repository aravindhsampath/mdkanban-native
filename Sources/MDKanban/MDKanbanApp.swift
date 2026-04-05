import AppKit
import SwiftUI
import MDKanbanCore

@main
struct MDKanbanApp: App {
    @State private var store = ProjectStore()
    @State private var selectedProjectID: UUID?

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)

        if let iconURL = Bundle.module.url(forResource: "AppIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: iconURL) {
            NSApplication.shared.applicationIconImage = icon
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView(store: store, selectedProjectID: $selectedProjectID)
        }
        .defaultSize(width: 1200, height: 700)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Open Project…") { openFile() }
                    .keyboardShortcut("o")
            }
        }
    }

    private func openFile() {
        if let url = showOpenPanel() {
            store.addProject(url: url)
            selectedProjectID = store.projects.last?.id
        }
    }
}

/// Shared file picker for mdkanban.md files.
@MainActor func showOpenPanel() -> URL? {
    let panel = NSOpenPanel()
    panel.title = "Choose mdkanban.md"
    panel.allowedContentTypes = [.plainText]
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    return panel.runModal() == .OK ? panel.url : nil
}
