import SwiftUI
import MDKanbanCore

struct TaskEditorView: View {
    let task: KanbanTask
    let sectionType: SectionType
    var onSave: (KanbanTask) -> Void
    var onCancel: () -> Void

    @State private var editTitle: String = ""
    @State private var editDescription: String = ""
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Edit Task")
                    .font(.title3.weight(.semibold))
                Spacer()
                Text(sectionType.displayName)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(sectionType.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(sectionType.color.opacity(0.12), in: Capsule())
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Title")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                TextField("Task title", text: $editTitle)
                    .textFieldStyle(.roundedBorder)
                    .font(.body)
                    .focused($titleFocused)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Description")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(editDescription.count) chars")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                TextField("Task description…", text: $editDescription, axis: .vertical)
                    .font(.body.monospaced())
                    .lineLimit(5...)
                    .padding(8)
                    .background(.fill.quinary, in: RoundedRectangle(cornerRadius: 8))
            }

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { onCancel() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    var edited = task
                    edited.title = editTitle.trimmingCharacters(in: .whitespaces)
                    edited.description = editDescription.trimmingCharacters(in: .whitespacesAndNewlines)
                    onSave(edited)
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(editTitle.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 440)
        .onAppear {
            editTitle = task.title
            editDescription = task.description
            titleFocused = true
        }
    }
}
