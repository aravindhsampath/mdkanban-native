import SwiftUI
import MDKanbanCore

struct ColumnView: View {
    let sectionType: SectionType
    @Binding var tasks: [KanbanTask]
    let selectedTaskID: UUID?
    var onAdd: (String) -> Void
    var onMove: (KanbanTask, Int?) -> Void
    var onSelect: (KanbanTask) -> Void
    var onEdit: (KanbanTask) -> Void
    var onDelete: (KanbanTask) -> Void

    @State private var isAddingTask = false
    @State private var newTaskTitle = ""
    @State private var isTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            cardList
            Spacer(minLength: 0)
            footer
        }
        .frame(width: 300)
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
            // Colored top strip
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

    // MARK: - Card list

    private var cardList: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                if tasks.isEmpty {
                    EmptyColumnMessage(sectionType: sectionType)
                        .transition(.opacity)
                } else {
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
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .animation(.easeInOut(duration: 0.2), value: tasks.count)
        }
    }

    // MARK: - Footer: add task + count

    private var footer: some View {
        VStack(spacing: 0) {
            Divider()
                .padding(.horizontal, 10)

            if isAddingTask {
                HStack(spacing: 8) {
                    TextField("Task title…", text: $newTaskTitle)
                        .textFieldStyle(.plain)
                        .font(.subheadline)
                        .onSubmit {
                            let title = newTaskTitle.trimmingCharacters(in: .whitespaces)
                            if !title.isEmpty { onAdd(title) }
                            newTaskTitle = ""
                            isAddingTask = false
                        }
                        .onExitCommand {
                            newTaskTitle = ""
                            isAddingTask = false
                        }

                    Button {
                        newTaskTitle = ""
                        isAddingTask = false
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            } else {
                Button {
                    isAddingTask = true
                } label: {
                    Label("Add task", systemImage: "plus")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
            }
        }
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
