import SwiftUI
import MDKanbanCore

struct TaskEditorView: View {
    @Binding var task: KanbanTask
    let sectionType: SectionType
    var onSave: () -> Void
    var onCancel: () -> Void

    @State private var editTitle: String = ""
    @State private var editDescription: String = ""
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header with section badge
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

            // Title field
            VStack(alignment: .leading, spacing: 4) {
                Text("Title")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                TextField("Task title", text: $editTitle)
                    .textFieldStyle(.roundedBorder)
                    .font(.body)
                    .focused($titleFocused)
            }

            // Description field
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Description")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(editDescription.count) chars")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                TextEditor(text: $editDescription)
                    .font(.body.monospaced())
                    .frame(minHeight: 120)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .background(.fill.quinary, in: RoundedRectangle(cornerRadius: 8))
            }

            // Actions
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { onCancel() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    task.title = editTitle.trimmingCharacters(in: .whitespaces)
                    task.description = editDescription.trimmingCharacters(in: .whitespacesAndNewlines)
                    onSave()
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
