import SwiftUI
import MDKanbanCore

struct TaskEditorView: View {
    @Binding var task: KanbanTask
    var onSave: () -> Void
    var onCancel: () -> Void

    @State private var editTitle: String = ""
    @State private var editDescription: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Edit Task")
                .font(.headline)

            TextField("Title", text: $editTitle)
                .textFieldStyle(.roundedBorder)

            Text("Description")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextEditor(text: $editDescription)
                .font(.body)
                .frame(minHeight: 100)
                .scrollContentBackground(.hidden)
                .padding(4)
                .background(.fill.quinary, in: RoundedRectangle(cornerRadius: 6))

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
                .disabled(editTitle.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 400)
        .onAppear {
            editTitle = task.title
            editDescription = task.description
        }
    }
}
