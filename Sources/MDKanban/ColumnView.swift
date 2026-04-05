import SwiftUI
import MDKanbanCore

struct ColumnView: View {
    let sectionType: SectionType
    @Binding var tasks: [KanbanTask]
    var onAdd: (String) -> Void
    var onMove: (KanbanTask, Int?) -> Void
    var onEdit: (KanbanTask) -> Void
    var onDelete: (KanbanTask) -> Void

    @State private var isAddingTask = false
    @State private var newTaskTitle = ""
    @State private var isTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            cardList
            addButton
        }
        .frame(width: 280)
        .background(.background.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(isTargeted ? AnyShapeStyle(sectionType.color) : AnyShapeStyle(.tertiary),
                              lineWidth: isTargeted ? 2 : 0.5)
        )
        .animation(.easeInOut(duration: 0.15), value: isTargeted)
        .dropDestination(for: KanbanTask.self) { droppedTasks, _ in
            guard let task = droppedTasks.first else { return false }
            onMove(task, nil)
            return true
        } isTargeted: { targeted in
            isTargeted = targeted
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Circle()
                .fill(sectionType.color)
                .frame(width: 8, height: 8)
            Text(sectionType.displayName)
                .font(.headline)
                .foregroundStyle(.secondary)
            Spacer()
            Text("\(tasks.count)")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(.fill.tertiary, in: Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    // MARK: - Card list

    private var cardList: some View {
        ScrollView {
            LazyVStack(spacing: 6) {
                ForEach(tasks) { task in
                    TaskCardView(
                        task: task,
                        onEdit: { onEdit($0) },
                        onDelete: { onDelete(task) }
                    )
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: - Add task

    private var addButton: some View {
        VStack(spacing: 0) {
            Divider()
            if isAddingTask {
                TextField("Task title…", text: $newTaskTitle)
                    .textFieldStyle(.plain)
                    .padding(8)
                    .onSubmit {
                        let title = newTaskTitle.trimmingCharacters(in: .whitespaces)
                        if !title.isEmpty {
                            onAdd(title)
                        }
                        newTaskTitle = ""
                        isAddingTask = false
                    }
                    .onExitCommand {
                        newTaskTitle = ""
                        isAddingTask = false
                    }
            } else {
                Button {
                    isAddingTask = true
                } label: {
                    Label("Add task", systemImage: "plus")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
