import SwiftUI
import MDKanbanCore

struct TaskCardView: View {
    let task: KanbanTask
    var onEdit: (KanbanTask) -> Void
    var onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(task.title)
                .font(.headline)
                .lineLimit(2)

            if !task.description.isEmpty {
                Text(task.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
        .draggable(task)
        .contextMenu {
            Button("Edit…") { onEdit(task) }
            Divider()
            Button("Delete", role: .destructive) { onDelete() }
        }
        .onTapGesture(count: 2) { onEdit(task) }
    }
}
