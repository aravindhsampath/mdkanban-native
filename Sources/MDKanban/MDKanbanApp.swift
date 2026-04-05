import SwiftUI
import MDKanbanCore

@main
struct MDKanbanApp: App {
    @State private var store = ProjectStore()
    @State private var selectedProjectID: UUID?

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
        let panel = NSOpenPanel()
        panel.title = "Choose mdkanban.md"
        panel.allowedContentTypes = [.plainText]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            store.addProject(url: url)
            selectedProjectID = store.projects.last?.id
        }
    }
}
