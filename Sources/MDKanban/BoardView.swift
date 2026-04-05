import SwiftUI
import MDKanbanCore

struct BoardView: View {
    let project: ProjectEntry
    @Bindable var store: ProjectStore
    @State private var board = KanbanBoard()
    @State private var errorMessage: String?
    @State private var pendingWrite: Task<Void, Never>?
    @State private var watcher: FileWatcher?
    @State private var lastContentHash: Int = 0
    @State private var editingTask: KanbanTask?
    @State private var editingSection: SectionType?
    @State private var showDeleteConfirm = false
    @State private var taskToDelete: (task: KanbanTask, section: SectionType)?
    @State private var undoStack: [String] = []  // previous file contents, capped at 50

    var body: some View {
        Group {
            if let error = errorMessage {
                errorState(error)
            } else {
                boardContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: project.id, initial: true) {
            setupWatcher()
            loadBoard()
        }
        .onDisappear {
            watcher?.stop()
            watcher = nil
        }
        .sheet(item: $editingTask) { task in
            let sectionType = editingSection ?? .todo
            let taskIndex = board[sectionType].firstIndex(where: { $0.id == task.id })
            if let idx = taskIndex {
                TaskEditorView(
                    task: Binding(
                        get: { board[sectionType][idx] },
                        set: { board[sectionType][idx] = $0 }
                    ),
                    onSave: {
                        editingTask = nil
                        pushUndo()
                        saveBoard()
                    },
                    onCancel: { editingTask = nil }
                )
            }
        }
        .alert("Delete Task?", isPresented: $showDeleteConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                if let info = taskToDelete {
                    pushUndo()
                    board[info.section].removeAll { $0.id == info.task.id }
                    saveBoard()
                }
            }
        } message: {
            if let info = taskToDelete {
                Text("Delete \"\(info.task.title)\"? This cannot be undone.")
            }
        }
    }

    // MARK: - Board content

    private var boardContent: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(SectionType.allCases, id: \.self) { sectionType in
                    ColumnView(
                        sectionType: sectionType,
                        tasks: Binding(
                            get: { board[sectionType] },
                            set: { board[sectionType] = $0 }
                        ),
                        onAdd: { title in
                            addTask(title: title, to: sectionType)
                        },
                        onMove: { task, index in
                            moveTask(task, to: sectionType, at: index)
                        },
                        onEdit: { task in
                            editingSection = sectionType
                            editingTask = task
                        },
                        onDelete: { task in
                            taskToDelete = (task, sectionType)
                            showDeleteConfirm = true
                        }
                    )
                }
            }
            .padding(16)
        }
        .toolbar {
            ToolbarItem {
                Button(action: undo) {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                .keyboardShortcut("z")
                .disabled(undoStack.isEmpty)
            }
            ToolbarItem {
                Button(action: loadBoard) {
                    Label("Reload", systemImage: "arrow.clockwise")
                }
                .keyboardShortcut("r")
            }
        }
    }

    // MARK: - Error state

    private func errorState(_ message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(message)
                .foregroundStyle(.secondary)
            Button("Retry") { loadBoard() }
                .buttonStyle(.bordered)
        }
    }

    // MARK: - Mutations

    private func addTask(title: String, to section: SectionType) {
        pushUndo()
        withAnimation(.spring(duration: 0.25)) {
            board[section].append(KanbanTask(title: title))
        }
        saveBoard()
    }

    private func moveTask(_ task: KanbanTask, to targetSection: SectionType, at index: Int?) {
        // Remove from source section
        for sectionType in SectionType.allCases {
            if let i = board[sectionType].firstIndex(where: { $0.id == task.id }) {
                // If dropping in the same section at same position, no-op
                if sectionType == targetSection && index == nil { return }
                pushUndo()
                withAnimation(.spring(duration: 0.25)) {
                    board[sectionType].remove(at: i)
                    if let idx = index {
                        board[targetSection].insert(task, at: min(idx, board[targetSection].count))
                    } else {
                        board[targetSection].append(task)
                    }
                }
                saveBoard()
                return
            }
        }
    }

    // MARK: - File Watcher

    private func setupWatcher() {
        watcher?.stop()
        watcher = FileWatcher(path: project.path) {
            loadBoard()
        }
    }

    // MARK: - File I/O (background)

    private func loadBoard() {
        let path = project.path
        let currentBoard = board
        let currentHash = lastContentHash
        Task.detached(priority: .userInitiated) {
            do {
                let content = try String(contentsOfFile: path, encoding: .utf8)
                // Content-hash skip: don't re-parse if nothing changed
                let hash = content.hashValue
                if hash == currentHash { return }
                let parsed = Parser.mergePreservingIdentity(old: currentBoard, newContent: content)
                await MainActor.run {
                    lastContentHash = hash
                    board = parsed
                    errorMessage = nil
                    if parsed.name != project.name, !parsed.name.isEmpty {
                        store.updateName(id: project.id, name: parsed.name)
                    }
                }
            } catch {
                await MainActor.run {
                    errorMessage = "Could not read file: \(error.localizedDescription)"
                }
            }
        }
    }

    private func saveBoard() {
        let content = Parser.write(board)
        let path = project.path
        lastContentHash = content.hashValue
        watcher?.suppressFor(milliseconds: 300)
        pendingWrite?.cancel()
        pendingWrite = Task.detached(priority: .utility) {
            try? await Task.sleep(for: .milliseconds(50))
            guard !Task.isCancelled else { return }
            let data = Data(content.utf8)
            try? data.write(to: URL(fileURLWithPath: path), options: .atomic)
        }
    }

    private func pushUndo() {
        let snapshot = Parser.write(board)
        undoStack.append(snapshot)
        if undoStack.count > 50 { undoStack.removeFirst() }
    }

    private func undo() {
        guard let previous = undoStack.popLast() else { return }
        let parsed = Parser.mergePreservingIdentity(old: board, newContent: previous)
        withAnimation(.spring(duration: 0.25)) {
            board = parsed
        }
        // Write the restored state to disk
        let path = project.path
        let content = previous
        lastContentHash = content.hashValue
        watcher?.suppressFor(milliseconds: 300)
        Task.detached(priority: .utility) {
            let data = Data(content.utf8)
            try? data.write(to: URL(fileURLWithPath: path), options: .atomic)
        }
    }
}
