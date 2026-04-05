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
    @State private var undoStack: [String] = []
    @State private var selectedTaskID: UUID?

    var body: some View {
        Group {
            if let error = errorMessage {
                errorState(error)
            } else {
                boardContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .onChange(of: project.id, initial: true) {
            selectedTaskID = nil
            setupWatcher()
            loadBoard()
        }
        .onDisappear {
            watcher?.stop()
            watcher = nil
        }
        .sheet(item: $editingTask) { task in
            let sectionType = editingSection ?? findSection(for: task.id) ?? .todo
            TaskEditorView(
                task: task,
                sectionType: sectionType,
                onSave: { editedTask in
                    if let idx = board[sectionType].firstIndex(where: { $0.id == editedTask.id }) {
                        board[sectionType][idx] = editedTask
                    }
                    editingTask = nil
                    pushUndo()
                    saveBoard()
                },
                onCancel: { editingTask = nil }
            )
        }
        .alert("Delete Task?", isPresented: $showDeleteConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                if let info = taskToDelete {
                    pushUndo()
                    withAnimation(.spring(duration: 0.25)) {
                        board[info.section].removeAll { $0.id == info.task.id }
                    }
                    selectedTaskID = nil
                    saveBoard()
                }
            }
        } message: {
            if let info = taskToDelete {
                Text("Delete \"\(info.task.title)\"? This cannot be undone.")
            }
        }
        .onKeyPress(.return) {
            if let id = selectedTaskID, let section = findSection(for: id),
               let task = board[section].first(where: { $0.id == id }) {
                editingSection = section
                editingTask = task
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.delete) {
            if let id = selectedTaskID, let section = findSection(for: id),
               let task = board[section].first(where: { $0.id == id }) {
                taskToDelete = (task, section)
                showDeleteConfirm = true
                return .handled
            }
            return .ignored
        }
        .onKeyPress(.escape) {
            if selectedTaskID != nil {
                selectedTaskID = nil
                return .handled
            }
            return .ignored
        }
    }

    // MARK: - Board content

    private var boardContent: some View {
        VStack(spacing: 0) {
            // Project title bar
            boardHeader

            Divider()

            // Columns — responsive: fill available width, scroll if too narrow
            GeometryReader { geo in
                let columnCount = CGFloat(SectionType.allCases.count)
                let spacing: CGFloat = 14
                let padding: CGFloat = 32 // 16 each side
                let available = geo.size.width - padding - spacing * (columnCount - 1)
                let natural = available / columnCount
                let minWidth: CGFloat = 240
                let columnWidth = max(natural, minWidth)
                let needsScroll = natural < minWidth

                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: spacing) {
                        ForEach(SectionType.allCases, id: \.self) { sectionType in
                            ColumnView(
                                sectionType: sectionType,
                                tasks: Binding(
                                    get: { board[sectionType] },
                                    set: { board[sectionType] = $0 }
                                ),
                                columnWidth: columnWidth,
                                selectedTaskID: selectedTaskID,
                                onAdd: { title in addTask(title: title, to: sectionType) },
                                onMove: { task, index in moveTask(task, to: sectionType, at: index) },
                                onSelect: { task in selectedTaskID = task.id },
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
                .scrollIndicators(needsScroll ? .automatic : .hidden)
                .scrollDisabled(!needsScroll)
            }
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

    // MARK: - Board header

    private var boardHeader: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(board.name.isEmpty ? "Untitled Project" : board.name)
                    .font(.title2.weight(.semibold))

                if let url = board.repoURL, !url.isEmpty, let linkURL = URL(string: url) {
                    Link(destination: linkURL) {
                        Text(url.replacing("https://github.com/", with: ""))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()

            // Summary badges
            HStack(spacing: 12) {
                summaryBadge(count: board[.todo].count, label: "todo", color: .blue)
                summaryBadge(count: board[.inProgress].count, label: "active", color: .orange)
                summaryBadge(count: board[.done].count, label: "done", color: .green)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private func summaryBadge(count: Int, label: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Text("\(count)")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(color)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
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

    // MARK: - Helpers

    private func findSection(for taskID: UUID) -> SectionType? {
        SectionType.allCases.first { board[$0].contains { $0.id == taskID } }
    }

    // MARK: - Mutations

    private func addTask(title: String, to section: SectionType) {
        pushUndo()
        let newTask = KanbanTask(title: title)
        withAnimation(.spring(duration: 0.25)) {
            board[section].append(newTask)
        }
        selectedTaskID = newTask.id
        saveBoard()
    }

    private func moveTask(_ task: KanbanTask, to targetSection: SectionType, at index: Int?) {
        for sectionType in SectionType.allCases {
            if let i = board[sectionType].firstIndex(where: { $0.id == task.id }) {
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
                selectedTaskID = task.id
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
        Task {
            do {
                let content = try await readFile(at: path)
                let hash = content.hashValue
                if hash == currentHash { return }
                let parsed = Parser.mergePreservingIdentity(old: currentBoard, newContent: content)
                lastContentHash = hash
                withAnimation(.easeInOut(duration: 0.2)) {
                    board = parsed
                }
                errorMessage = nil
                if parsed.name != project.name, !parsed.name.isEmpty {
                    store.updateName(id: project.id, name: parsed.name)
                }
            } catch {
                errorMessage = "Could not read file: \(error.localizedDescription)"
            }
        }
    }

    private func saveBoard() {
        let content = Parser.write(board)
        let path = project.path
        lastContentHash = content.hashValue
        watcher?.suppressFor(milliseconds: 300)
        pendingWrite?.cancel()
        pendingWrite = Task {
            try? await Task.sleep(for: .milliseconds(50))
            guard !Task.isCancelled else { return }
            do {
                let data = Data(content.utf8)
                try await writeFile(data, to: path)
            } catch {
                errorMessage = "Save failed: \(error.localizedDescription)"
            }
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
        let path = project.path
        let content = previous
        lastContentHash = content.hashValue
        watcher?.suppressFor(milliseconds: 300)
        Task {
            do {
                let data = Data(content.utf8)
                try await writeFile(data, to: path)
            } catch {
                errorMessage = "Save failed: \(error.localizedDescription)"
            }
        }
    }
}

// MARK: - Nonisolated file I/O helpers

nonisolated func readFile(at path: String) async throws -> String {
    try String(contentsOfFile: path, encoding: .utf8)
}

nonisolated func writeFile(_ data: Data, to path: String) async throws {
    try data.write(to: URL(fileURLWithPath: path), options: .atomic)
}
