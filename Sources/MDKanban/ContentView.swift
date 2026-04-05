import SwiftUI
import MDKanbanCore

struct ContentView: View {
    @Bindable var store: ProjectStore
    @Binding var selectedProjectID: UUID?

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            if let id = selectedProjectID,
               let project = store.projects.first(where: { $0.id == id }) {
                BoardView(project: project, store: store)
            } else {
                emptyState
            }
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List(selection: $selectedProjectID) {
            Section("Projects") {
                ForEach(store.projects) { project in
                    Label(project.name, systemImage: "doc.text")
                        .tag(project.id)
                        .contextMenu {
                            Button("Remove", role: .destructive) {
                                if selectedProjectID == project.id {
                                    selectedProjectID = nil
                                }
                                store.removeProject(id: project.id)
                            }
                        }
                }
            }
        }
        .listStyle(.sidebar)
        .frame(minWidth: 180)
        .toolbar {
            ToolbarItem {
                Button(action: openFile) {
                    Label("Add Project", systemImage: "plus")
                }
            }
        }
        .navigationTitle("MDKanban")
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "kanban.rectangle")
                .font(.system(size: 48))
                .foregroundStyle(.tertiary)
            Text("No project selected")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Open a mdkanban.md file to get started")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Button("Open File…") { openFile() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
    }

    // MARK: - File picker

    private func openFile() {
        let panel = NSOpenPanel()
        panel.title = "Choose mdkanban.md"
        panel.allowedContentTypes = [.plainText]
        panel.allowsMultipleSelection = false
        panel.nameFieldStringValue = "mdkanban.md"
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url {
            store.addProject(url: url)
            selectedProjectID = store.projects.last?.id
        }
    }
}
