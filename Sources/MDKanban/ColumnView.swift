import SwiftUI
import MDKanbanCore

struct ColumnView: View {
    let sectionType: SectionType
    @Binding var tasks: [KanbanTask]
    var columnWidth: CGFloat = 300
    let selectedTaskID: UUID?
    var onAdd: (String) -> Void
    var onMove: (KanbanTask, Int?) -> Void
    var onSelect: (KanbanTask) -> Void
    var onEdit: (KanbanTask) -> Void
    var onDelete: (KanbanTask) -> Void

    @State private var isAddingTask = false
    @State private var newTaskTitle = ""
    @State private var isTargeted = false
    @FocusState private var addFieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            cardList
        }
        .frame(width: columnWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.background.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    isTargeted ? AnyShapeStyle(sectionType.color.opacity(0.6)) : AnyShapeStyle(.tertiary.opacity(0.3)),
                    lineWidth: isTargeted ? 2 : 0.5
                )
        }
        .animation(.easeInOut(duration: 0.15), value: isTargeted)
        .dropDestination(for: KanbanTask.self) { droppedTasks, _ in
            guard let task = droppedTasks.first else { return false }
            onMove(task, nil)
            return true
        } isTargeted: { targeted in
            isTargeted = targeted
        }
    }

    // MARK: - Header with colored top strip

    private var header: some View {
        VStack(spacing: 0) {
            sectionType.color
                .frame(height: 3)
                .clipShape(UnevenRoundedRectangle(
                    topLeadingRadius: 12, topTrailingRadius: 12
                ))

            HStack(alignment: .center) {
                Text(sectionType.displayName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)

                Spacer()

                Text("\(tasks.count)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(sectionType.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(sectionType.color.opacity(0.12), in: Capsule())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }

    // MARK: - Card list with inline add-card at bottom

    private var cardList: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                if tasks.isEmpty && !isAddingTask {
                    EmptyColumnMessage(sectionType: sectionType)
                        .transition(.opacity)
                }

                ForEach(tasks) { task in
                    TaskCardView(
                        task: task,
                        isSelected: selectedTaskID == task.id,
                        accentColor: sectionType.color,
                        onSelect: { onSelect(task) },
                        onEdit: { onEdit($0) },
                        onDelete: { onDelete(task) }
                    )
                }

                // Add-task placeholder card
                addTaskCard
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .animation(.easeInOut(duration: 0.2), value: tasks.count)
        }
    }

    // MARK: - Add task card

    private var addTaskCard: some View {
        Group {
            if isAddingTask {
                // Active input card
                VStack(alignment: .leading, spacing: 6) {
                    TextField("What needs to be done?", text: $newTaskTitle)
                        .textFieldStyle(.plain)
                        .font(.headline)
                        .focused($addFieldFocused)
                        .onSubmit {
                            submitNewTask()
                        }
                        .onExitCommand {
                            cancelAdd()
                        }

                    HStack {
                        Text("Press Return to add, Esc to cancel")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        Spacer()
                        Button("Cancel") { cancelAdd() }
                            .font(.caption)
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(sectionType.color.opacity(0.06))
                        .stroke(sectionType.color.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [5, 3]))
                }
                .onAppear {
                    addFieldFocused = true
                }
            } else {
                // Placeholder card
                Button {
                    isAddingTask = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(sectionType.color.opacity(0.5))
                        Text("Add task")
                            .foregroundStyle(.secondary)
                    }
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
                            .foregroundStyle(.tertiary.opacity(0.5))
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func submitNewTask() {
        let title = newTaskTitle.trimmingCharacters(in: .whitespaces)
        if !title.isEmpty {
            onAdd(title)
        }
        newTaskTitle = ""
        isAddingTask = false
        addFieldFocused = false
    }

    private func cancelAdd() {
        newTaskTitle = ""
        isAddingTask = false
        addFieldFocused = false
    }
}

// MARK: - Empty column message

struct EmptyColumnMessage: View {
    let sectionType: SectionType

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.quaternary)
            Text(message)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    private var icon: String {
        switch sectionType {
        case .todo: "tray"
        case .inProgress: "hourglass"
        case .done: "checkmark.circle"
        case .cancelled: "xmark.circle"
        }
    }

    private var message: String {
        switch sectionType {
        case .todo: "Nothing to do!"
        case .inProgress: "All clear"
        case .done: "No completed tasks"
        case .cancelled: "Nothing cancelled"
        }
    }
}
