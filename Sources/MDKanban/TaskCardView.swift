import SwiftUI
import MDKanbanCore

struct TaskCardView: View {
    let task: KanbanTask
    let isSelected: Bool
    let accentColor: Color
    var onSelect: () -> Void
    var onEdit: (KanbanTask) -> Void
    var onDelete: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    Text(task.title)
                        .font(.headline)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if isHovered {
                        HStack(spacing: 2) {
                            CardActionButton(label: "Edit", icon: "pencil") { onEdit(task) }
                            CardActionButton(label: "Delete", icon: "trash") { onDelete() }
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.8)))
                    }
                }

                if !task.description.isEmpty {
                    Text(task.description)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .fill(.regularMaterial)
                    .shadow(
                        color: .black.opacity(isHovered ? 0.12 : 0.06),
                        radius: isHovered ? 4 : 2,
                        y: isHovered ? 2 : 1
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(
                        isSelected ? accentColor : (isHovered ? accentColor.opacity(0.3) : .clear),
                        lineWidth: isSelected ? 2 : 1
                    )
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(isHovered ? 1.01 : 1.0)
        .animation(.easeOut(duration: 0.15), value: isHovered)
        .animation(.easeOut(duration: 0.1), value: isSelected)
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { onEdit(task) }
        .accessibilityAction(named: "Edit") { onEdit(task) }
        .accessibilityAction(named: "Delete") { onDelete() }
        .draggable(task) {
            TaskDragPreview(task: task, color: accentColor)
        }
        .contextMenu {
            Button("Edit…") { onEdit(task) }
            Divider()
            Button("Delete", role: .destructive) { onDelete() }
        }
    }
}

// MARK: - Card Action Button

struct CardActionButton: View {
    let label: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(label, systemImage: icon, action: action)
            .labelStyle(.iconOnly)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(width: 22, height: 22)
            .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 4))
    }
}

// MARK: - Drag Preview

struct TaskDragPreview: View {
    let task: KanbanTask
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(task.title)
                .font(.headline)
                .lineLimit(2)
            if !task.description.isEmpty {
                Text(task.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(10)
        .frame(width: 240)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(color.opacity(0.5), lineWidth: 1.5)
        }
        .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
        .rotationEffect(.degrees(-2))
        .opacity(0.9)
    }
}
