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
                    ProjectRow(project: project)
                        .tag(project.id)
                        .contextMenu {
                            Button("Show in Finder") {
                                NSWorkspace.shared.selectFile(
                                    project.path,
                                    inFileViewerRootedAtPath: ""
                                )
                            }
                            Divider()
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
        .frame(minWidth: 200)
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
        VStack(spacing: 16) {
            Image(systemName: "rectangle.on.rectangle.angled")
                .font(.system(size: 56, weight: .thin))
                .foregroundStyle(.quaternary)

            VStack(spacing: 4) {
                Text("No project selected")
                    .font(.title2.weight(.medium))
                    .foregroundStyle(.secondary)
                Text("Open an mdkanban.md file to get started")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
            }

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
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            store.addProject(url: url)
            selectedProjectID = store.projects.last?.id
        }
    }
}

// MARK: - Sidebar project row

struct ProjectRow: View {
    let project: ProjectEntry
    @State private var taskCounts: (todo: Int, active: Int, done: Int)?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Label(project.name, systemImage: "doc.text")
                .font(.body)

            if let counts = taskCounts {
                HStack(spacing: 8) {
                    countLabel(counts.todo, "to do", .blue)
                    countLabel(counts.active, "active", .orange)
                    countLabel(counts.done, "done", .green)
                }
                .font(.caption2)
            }
        }
        .padding(.vertical, 2)
        .task {
            loadCounts()
        }
    }

    private func countLabel(_ count: Int, _ label: String, _ color: Color) -> some View {
        HStack(spacing: 2) {
            Text("\(count)")
                .foregroundStyle(color)
                .fontWeight(.medium)
            Text(label)
                .foregroundStyle(.tertiary)
        }
    }

    private func loadCounts() {
        Task.detached(priority: .background) {
            guard let content = try? String(contentsOfFile: project.path, encoding: .utf8) else { return }
            let board = Parser.parse(content)
            let counts = (
                todo: board[.todo].count,
                active: board[.inProgress].count,
                done: board[.done].count
            )
            await MainActor.run {
                taskCounts = counts
            }
        }
    }
}
