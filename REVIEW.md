# SwiftUI Code Review: mdkanban-native

## Models.swift

### 1. `@Observable` class missing `@MainActor` (line 62)
**Rule:** data.md -- "@Observable classes must be marked @MainActor unless the project has Main Actor default actor isolation."

`KanbanBoard` is `@Observable` but not `@MainActor`. The `@unchecked Sendable` is a workaround that hides the real problem.

```swift
// Before
@Observable
public final class KanbanBoard: @unchecked Sendable {

// After
@MainActor @Observable
public final class KanbanBoard: Sendable {
```

### 2. Multiple types in one file (lines 7, 31, 49, 62)
**Rule:** views.md -- "Each type (struct, class, enum) should be in its own Swift file."

`SectionType`, `KanbanTask`, `KanbanSection`, `KanbanBoard` are all in Models.swift. Split into separate files.

---

## ProjectStore.swift

### 3. `@Observable` class missing `@MainActor` (line 19)
**Rule:** data.md -- same as issue 1.

```swift
// Before
@Observable
public final class ProjectStore: @unchecked Sendable {

// After
@MainActor @Observable
public final class ProjectStore: Sendable {
```

---

## BoardView.swift

### 4. `Binding(get:set:)` in sheet content (lines 43-46)
**Rule:** data.md -- "Strongly prefer to avoid creating bindings using Binding(get:set:) in view body code."

This is inside the `sheet(item:)` closure, which is body code. The `Binding(get:set:)` recaptures indices every time the sheet content is evaluated and is fragile (the `if let idx` guard can fail silently, showing nothing).

```swift
// Before
.sheet(item: $editingTask) { task in
    let sectionType = editingSection ?? findSection(for: task.id) ?? .todo
    let taskIndex = board[sectionType].firstIndex(where: { $0.id == task.id })
    if let idx = taskIndex {
        TaskEditorView(
            task: Binding(
                get: { board[sectionType][idx] },
                set: { board[sectionType][idx] = $0 }
            ),
            ...
        )
    }
}

// After -- make TaskEditorView take the task by value, return edits via callback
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
```

### 5. `GeometryReader` where `containerRelativeFrame` would work (line 111)
**Rule:** api.md -- "Do not use GeometryReader if a newer alternative works: containerRelativeFrame(), visualEffect(), or the Layout protocol."

The `GeometryReader` is used to compute column widths. Since this targets macOS 15+, `containerRelativeFrame` or a custom `Layout` would be cleaner. However, the conditional scroll logic (enable scroll only when columns don't fit) makes this a borderline case. A custom `Layout` is the cleanest fix but is a larger refactor. Flag but not critical.

### 6. `showsIndicators:` instead of `.scrollIndicators()` (line 121)
**Rule:** api.md -- "When hiding scroll indicators, use .scrollIndicators(.hidden) rather than showsIndicators: false in the initializer."

```swift
// Before
ScrollView(.horizontal, showsIndicators: needsScroll) {

// After
ScrollView(.horizontal) {
    ...
}
.scrollIndicators(needsScroll ? .automatic : .hidden)
```

### 7. `Task.detached` usage (lines 276, 306, 330)
**Rule:** swift.md -- "Task.detached() is often a bad idea. Check any usage extremely carefully."

`loadBoard()` and `saveBoard()` use `Task.detached`. These read/write files, which is fine off the main actor, but `Task.detached` drops actor context entirely. A plain `Task` with the file I/O in a non-isolated async function would be safer and simpler, especially once `@MainActor` is added to the observable classes.

```swift
// Before (loadBoard)
Task.detached(priority: .userInitiated) {
    do {
        let content = try String(contentsOfFile: path, encoding: .utf8)
        ...
        await MainActor.run { ... }
    } catch { ... }
}

// After
Task {
    do {
        let content = try await readFile(at: path)
        let parsed = Parser.mergePreservingIdentity(old: currentBoard, newContent: content)
        lastContentHash = content.hashValue
        withAnimation(.easeInOut(duration: 0.2)) { board = parsed }
        errorMessage = nil
        ...
    } catch { ... }
}

// Where readFile is a nonisolated helper:
nonisolated func readFile(at path: String) async throws -> String {
    try String(contentsOfFile: path, encoding: .utf8)
}
```

### 8. `replacingOccurrences(of:with:)` instead of `replacing(_:with:)` (line 178)
**Rule:** swift.md -- "Prefer Swift-native string methods: use replacing() not replacingOccurrences(of:with:)."

```swift
// Before
Text(url.replacingOccurrences(of: "https://github.com/", with: ""))

// After
Text(url.replacing("https://github.com/", with: ""))
```

### 9. Force unwrap of URL (line 177)
**Rule:** swift.md -- "Avoid force unwraps (!) ... prefer if let, guard let, nil-coalescing."

```swift
// Before
Link(destination: URL(string: url) ?? URL(string: "https://github.com")!) {

// After
Link(destination: URL(string: url) ?? URL("https://github.com")) {
```
(Note: `URL(_ staticString:)` with a string literal is safe on macOS 15+ / Foundation.)

### 10. Computed properties returning `some View` instead of extracted subviews (lines 103, 170, 198, 211)
**Rule:** views.md -- "Strongly prefer to avoid breaking up view bodies using computed properties or methods that return some View. Extract them into separate View structs instead."

`boardContent`, `boardHeader`, `summaryBadge()`, `errorState()` should all be separate `View` structs. This is the most-repeated rule in the references.

### 11. Errors silently swallowed in `saveBoard()` (line 310)
**Rule:** swift.md -- "Flag instances where errors triggered by a user action are swallowed silently."

```swift
// Before
try? data.write(to: URL(fileURLWithPath: path), options: .atomic)

// After -- at minimum, surface to errorMessage
do {
    try data.write(to: URL(fileURLWithPath: path), options: .atomic)
} catch {
    await MainActor.run { errorMessage = "Save failed: \(error.localizedDescription)" }
}
```

---

## ContentView.swift

### 12. `ContentUnavailableView` should replace custom empty state (lines 61-80)
**Rule:** design.md -- "Strongly prefer to use ContentUnavailableView when data is missing or empty."

```swift
// Before
VStack(spacing: 16) {
    Image(systemName: "rectangle.on.rectangle.angled")
    ...
    Text("No project selected")
    ...
}

// After
ContentUnavailableView {
    Label("No project selected", systemImage: "rectangle.on.rectangle.angled")
} description: {
    Text("Open an mdkanban.md file to get started")
} actions: {
    Button("Open File...") { openFile() }
        .buttonStyle(.borderedProminent)
}
```

### 13. Duplicate `openFile()` in App and ContentView (ContentView line 84, App line 33)
The exact same `NSOpenPanel` logic is duplicated. Extract to a shared function or keep it only in one place.

### 14. `Task.detached` in `ProjectRow.loadCounts()` (line 134)
**Rule:** swift.md -- same as issue 7. Also, `MainActor.run` is used inside a detached task instead of just using a regular `Task` from a `@MainActor` context.

### 15. `font(.caption2)` usage (line 115)
**Rule:** design.md -- ".caption2 is extremely small, and is generally best avoided."

```swift
// Before
.font(.caption2)

// After
.font(.caption)
```

### 16. Sidebar/emptyState as computed properties (lines 23, 61)
**Rule:** views.md -- extract into separate View structs.

---

## ColumnView.swift

### 17. `AnyShapeStyle` usage (lines 31-32)
**Rule:** performance.md -- "Avoid AnyView unless absolutely required."

Same principle applies to type-erased styles. This can be simplified:

```swift
// Before
.strokeBorder(
    isTargeted ? AnyShapeStyle(sectionType.color.opacity(0.6)) : AnyShapeStyle(.tertiary.opacity(0.3)),
    lineWidth: isTargeted ? 2 : 0.5
)

// After -- use two overlays or a ternary on the color directly
.strokeBorder(
    isTargeted ? sectionType.color.opacity(0.6) : Color.secondary.opacity(0.15),
    lineWidth: isTargeted ? 2 : 0.5
)
```

### 18. `addTaskCard` is a computed property returning `some View` (line 106)
**Rule:** views.md -- extract into a separate View struct.

### 19. `font(.caption2)` usage (line 126)
**Rule:** design.md -- same as issue 15.

---

## TaskCardView.swift

### 20. `onTapGesture` without accessibility traits (lines 63-67)
**Rule:** accessibility.md -- "Never use onTapGesture() unless you specifically need tap location or tap count. If onTapGesture() must be used, make sure to add .accessibilityAddTraits(.isButton)."

The double-tap for edit and single-tap for select use `onTapGesture`. The single-tap should be a `Button`. The double-tap needs an accessibility trait at minimum.

```swift
// Before
.onTapGesture(count: 2) { onEdit(task) }
.onTapGesture(count: 1) { onSelect() }

// After -- wrap the card in a Button for single-tap, add accessibility for double-tap
Button(action: onSelect) {
    // card content
}
.buttonStyle(.plain)
.onTapGesture(count: 2) { onEdit(task) }
.accessibilityAction(.default) { onSelect() }
.accessibilityAction(named: "Edit") { onEdit(task) }
```

### 21. Icon-only buttons without text labels (lines 80-89)
**Rule:** accessibility.md -- "Buttons with image labels must always include text, even if the text is invisible."

```swift
// Before
Button(action: action) {
    Image(systemName: icon)
        ...
}

// After
Button(icon == "pencil" ? "Edit" : "Delete", systemImage: icon, action: action)
    .labelStyle(.iconOnly)
    ...
```

### 22. `cardButton` is a method returning `some View` (line 80)
**Rule:** views.md -- extract into a separate View struct.

---

## TaskEditorView.swift

### 23. `TextEditor` where `TextField(axis: .vertical)` would work (line 51)
**Rule:** views.md -- "Prefer using TextField with axis: .vertical to using TextEditor, because it allows placeholder text."

```swift
// Before
TextEditor(text: $editDescription)
    .font(.body.monospaced())
    .frame(minHeight: 120)

// After
TextField("Task description...", text: $editDescription, axis: .vertical)
    .font(.body.monospaced())
    .lineLimit(5...)
```

### 24. `font(.caption2)` usage (line 48)
**Rule:** design.md -- same as issue 15.

---

## FileWatcher.swift

### 25. Uses `DispatchQueue` instead of Swift concurrency (entire file)
**Rule:** swift.md -- "Never use Grand Central Dispatch. Always use modern Swift concurrency."

This is the most significant concurrency issue. The entire class uses `DispatchQueue`, `DispatchSource`, and `asyncAfter`. The `DispatchSource` for file system events has no direct Swift concurrency equivalent, so the `DispatchSource` itself is acceptable, but the debouncing and callbacks should use `Task`/`async` patterns. The `@unchecked Sendable` conformance masks potential data races on `suppress`, `source`, `fd`, and `debounceWork`.

This is a larger refactor -- converting to an actor would properly protect the mutable state:

```swift
// Sketch of actor-based approach
public actor FileWatcher {
    private let path: String
    private var source: DispatchSourceFileSystemObject?
    private var fd: Int32 = -1
    private var suppress = false
    private let onChange: @MainActor @Sendable () -> Void
    // ...
}
```

---

## Parser.swift

### 26. `replacingOccurrences(of:with:)` (line 135)
**Rule:** swift.md -- same as issue 8.

```swift
// Before
.replacingOccurrences(of: "_", with: " ")

// After
.replacing("_", with: " ")
```

---

## Summary (prioritized)

| Priority | Issue | File | Impact |
|----------|-------|------|--------|
| **P0 - Fix now** | #4 `Binding(get:set:)` in sheet body | BoardView.swift | Fragile binding; can silently show empty sheet |
| **P0 - Fix now** | #20 `onTapGesture` without accessibility | TaskCardView.swift | VoiceOver users cannot interact with cards |
| **P0 - Fix now** | #21 Icon-only buttons missing labels | TaskCardView.swift | VoiceOver reads nothing useful |
| **P1 - Fix soon** | #1, #3 `@Observable` missing `@MainActor` | Models.swift, ProjectStore.swift | Data races under strict concurrency |
| **P1 - Fix soon** | #25 GCD in FileWatcher | FileWatcher.swift | `@unchecked Sendable` hiding races |
| **P1 - Fix soon** | #11 Errors silently swallowed | BoardView.swift | User never knows save failed |
| **P1 - Fix soon** | #7, #14 `Task.detached` misuse | BoardView.swift, ContentView.swift | Unnecessary loss of actor context |
| **P2 - Improve** | #12 Custom empty state vs `ContentUnavailableView` | ContentView.swift | Not using standard macOS component |
| **P2 - Improve** | #23 `TextEditor` vs `TextField(axis: .vertical)` | TaskEditorView.swift | No placeholder text support |
| **P2 - Improve** | #6 `showsIndicators` vs `.scrollIndicators()` | BoardView.swift | Deprecated API parameter |
| **P2 - Improve** | #10, #16, #18, #22 Computed properties returning views | Multiple files | Performance: defeats SwiftUI diffing |
| **P3 - Cleanup** | #8, #26 `replacingOccurrences` | BoardView.swift, Parser.swift | Non-idiomatic Swift |
| **P3 - Cleanup** | #9 Force unwrap | BoardView.swift | Crash risk (theoretical) |
| **P3 - Cleanup** | #15, #19, #24 `caption2` font | Multiple files | Too small for comfortable reading |
| **P3 - Cleanup** | #2 Multiple types in one file | Models.swift | Code organization |
| **P3 - Cleanup** | #13 Duplicate `openFile()` | App + ContentView | DRY violation |
| **P3 - Cleanup** | #5 `GeometryReader` | BoardView.swift | Borderline; modern alternatives exist |
| **P3 - Cleanup** | #17 `AnyShapeStyle` | ColumnView.swift | Type erasure overhead |
