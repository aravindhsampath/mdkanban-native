# MDKanban — Native macOS Kanban App

## Context

A markdown file (`mdkanban.md`) is the database. A native macOS app reads, displays, and writes it. The app runs forever, manages multiple projects, and watches files for external changes (coding agents updating tasks). Zero web tech. Zero dependencies. Minimal code. Must feel instant.

---

## Part 1: `mdkanban.md` File Format

```markdown
# Project Name

Repository: https://github.com/user/repo

## TODO

- Task title here
  Description on indented lines (2 spaces)
  can span multiple lines.

- Another task with no description

## IN PROGRESS

- Working on something
  Some progress notes

## DONE

- Completed task

## CANCELLED

- Dropped task
  Why it was cancelled
```

### Rules

**Parsing** (lenient):
- `# ` → project name
- `Repository: <url>` → repo link (optional)
- `## TODO` / `## IN PROGRESS` / `## DONE` / `## CANCELLED` → sections (case-insensitive, also accepts `IN_PROGRESS`)
- `- ` at column 0 → task title
- 2+ space indented lines after a task → description
- Blank lines → ignored
- Missing sections → empty

**Serialization** (strict canonical):
- Section order: TODO → IN PROGRESS → DONE → CANCELLED
- One blank line between sections, one between tasks with descriptions
- No trailing whitespace, file ends with `\n`

**That's it.** No IDs, no tags, no priorities, no metadata. Title + description per task. Four columns. Project name.

---

## Part 2: macOS App

### Stack

| | Choice | Why |
|-|--------|-----|
| Min target | **macOS 15 (Sequoia)** | Has `@Observable`, `Transferable`, `NavigationSplitView` |
| Tahoe (26) | `if #available` | Liquid Glass auto-applies on recompile; new drag APIs used conditionally |
| UI | SwiftUI | Standard controls get Liquid Glass free on Tahoe |
| Compiler | Swift 6.2 / Xcode 26 | Language features are compiler-level, not OS-gated |
| State | `@Observable` | No third-party state management |
| Projects | `UserDefaults` | Just a list of paths — no JSON file needed |
| File watch | `DispatchSource` | Kernel-level, no polling |
| Dependencies | **Zero** | Pure Apple frameworks |

### Architecture — 9 files

```
MDKanban/
├── MDKanbanApp.swift      # @main, WindowGroup, environment setup
├── Models.swift           # SectionType, KanbanTask, KanbanSection, KanbanBoard
├── Parser.swift           # parse() + write(), ~100 lines
├── FileWatcher.swift      # DispatchSource wrapper, ~70 lines
├── ProjectStore.swift     # UserDefaults-backed project list, ~25 lines
├── ContentView.swift      # NavigationSplitView + sidebar
├── BoardView.swift        # 4 columns, file loading, watcher management
├── ColumnView.swift       # Header + card list + drop target + add button
├── TaskCardView.swift     # Draggable card + edit sheet
└── Tests/
    └── ParserTests.swift  # The only automated tests needed
```

### Data Model

```swift
enum SectionType: Int, Codable, CaseIterable {
    case todo, inProgress, done, cancelled
}

struct KanbanTask: Identifiable, Equatable, Codable, Transferable {
    let id: UUID
    var title: String
    var description: String
}

struct KanbanSection: Identifiable, Equatable {
    let type: SectionType
    var tasks: [KanbanTask]
    var id: SectionType { type }
}

@Observable class KanbanBoard {
    var name: String
    var repoURL: String?
    var sections: [KanbanSection]  // always 4, canonical order

    subscript(_ type: SectionType) -> [KanbanTask] {
        get { sections.first { $0.type == type }?.tasks ?? [] }
        set { if let i = sections.firstIndex(where: { $0.type == type }) { sections[i].tasks = newValue } }
    }
}
```

Key decisions:
- `sections` is an **ordered array**, not a dictionary. No sorting on render.
- `Equatable` on `KanbanTask` and `KanbanSection` — SwiftUI diffs efficiently, skips unchanged views.
- Subscript `board[.todo]` for ergonomic access.

---

## Performance Architecture

### 1. Stable Identity Across Reloads

**Problem**: mdkanban.md has no task IDs. Every file re-parse generates new UUIDs → SwiftUI tears down and rebuilds every card → visual flicker, lost scroll position.

**Solution**: On reload, diff old board vs new parsed board. Match tasks by (section, position, title) and **preserve UUIDs** for unchanged tasks. Only new/moved tasks get fresh UUIDs. This gives SwiftUI stable `Identifiable` values across external reloads.

```swift
// In Parser or BoardView:
func mergePreservingIdentity(old: KanbanBoard, new: KanbanBoard) -> KanbanBoard {
    // For each section, match tasks by title+description
    // Preserve UUID where content matches, assign new UUID otherwise
    // ~15 lines
}
```

Cost: O(n) per section, negligible. Benefit: zero unnecessary view rebuilds on external file change.

### 2. Background File I/O

**All disk access off main thread.** The main thread never blocks on I/O.

```
User drags task
  → main thread: mutate board model instantly (UI updates at 120fps)
  → background: Parser.write(board) → Data.write(atomic) → suppress watcher
  
File changed externally
  → background: read file → parse → mergePreservingIdentity
  → main thread: swap board (single @Observable update, SwiftUI diffs)
```

Use a single serial `DispatchQueue` for all file operations per project. Prevents concurrent read/write races without locks.

### 3. Write Coalescing

Rapid mutations (drag multiple tasks, batch edits) shouldn't hammer disk. Coalesce writes with a 50ms debounce — only the final state hits disk. Implemented with `DispatchWorkItem` cancellation on the file I/O queue. Same pattern as the watcher debounce.

### 4. Content-Hash Skip

On file watcher trigger, read the file and compare a quick hash (e.g., `content.hashValue` or byte count + first/last 64 bytes) against the last-known state. If unchanged (e.g., the watcher fired spuriously, or our own suppressed write leaked), skip the parse entirely. Avoids unnecessary work on false positives.

### 5. Lazy Project Loading

Only the **selected project** is fully loaded (parsed board + active watcher). Other projects in the sidebar are just `(name, path)` from `UserDefaults`. On project switch:
1. Stop watcher on old project
2. Check file mod date — if unchanged since last load, restore cached board (no re-parse)
3. If changed, background parse + merge identity + swap

### 6. View Efficiency

- `LazyVStack` in each column — only visible cards are rendered
- `Equatable` conformance on task/section → SwiftUI skips unchanged view bodies
- Cards use `.drawingGroup()` if profiling shows compositing overhead (unlikely with <100 cards, but free to add)
- `.id(task.id)` on cards — stable identity enables smooth `.animation(.spring())` on reorder

### 7. Memory

- One `KanbanBoard` in memory per recently-viewed project (small LRU, say last 3)
- Evict boards for projects not viewed in 5+ minutes
- A typical mdkanban.md (50 tasks) parses to ~5KB of model objects. Even 100 projects cached = 500KB. Not a real concern, but discipline matters.

### 8. Undo

String stack of serialized file contents. Capped at 50 entries. On `⌘Z`: pop stack → write to file → re-parse (reuses the same background write path). On mutation: push current content before applying change. ~20 lines. No `UndoManager` overhead — it's just strings.

---

## File Watcher

- `DispatchSource.makeFileSystemObjectSource` watching `.write | .delete | .rename`
- **Inode handling**: Atomic writes (write tmp → rename) swap inodes. On `.delete`/`.rename` event: close old fd, reopen file, recreate DispatchSource. Without this, the watcher silently dies after the first external atomic write.
- 200ms debounce via `DispatchWorkItem` cancellation
- Suppress flag during app-initiated writes (set before write, clear after 300ms)
- Only the selected project is actively watched

---

## Drag & Drop

```swift
// macOS 15 baseline
.draggable(task) // on TaskCardView
.dropDestination(for: KanbanTask.self) { tasks, location in
    // match by UUID, move from source section to target
}

// macOS 26 enhanced (if available)
if #available(macOS 26, *) {
    // Use dragContainer + DragConfiguration for richer drag visuals
}
```

Tasks matched by UUID on drop (not object identity — Transferable decodes a copy). Same handler for cross-column moves and within-column reorder.

---

## UI

```
┌──────────────────────────────────────────────────────────────┐
│  MDKanban                                              🔍    │
├─────────────┬────────────────────────────────────────────────┤
│             │                                                │
│ PROJECTS    │  TODO (3)     IN PROGRESS (1)   DONE (5)  ... │
│             │  ┌────────┐   ┌────────┐       ┌────────┐     │
│ ● my-app   │  │ Task 1 │   │ Task 4 │       │ Task 6 │     │
│ ● api-srv  │  │ desc.. │   │ desc.. │       └────────┘     │
│ ● website  │  └────────┘   └────────┘       ┌────────┐     │
│             │  ┌────────┐                    │ Task 7 │     │
│ ──────────  │  │ Task 2 │                    └────────┘     │
│ + Add       │  └────────┘                                    │
│             │  + Add         + Add            + Add          │
└─────────────┴────────────────────────────────────────────────┘
```

- **Sidebar**: Translucent on Sequoia, Liquid Glass on Tahoe (automatic). Project list + "+" (NSOpenPanel).
- **Columns**: 280pt fixed width, `ScrollView(.horizontal)`, `LazyVStack` per column.
- **Cards**: `.background(.regularMaterial)`, rounded corners, `.headline` title, `.caption` description (2 lines max).
- **Colors**: blue (TODO), orange (IN PROGRESS), green (DONE), gray (CANCELLED).
- **Dark mode**: Automatic via semantic colors.
- **Animations**: `.spring()` on card move/reorder — works because task IDs are stable.

### Interactions

| Action | How |
|--------|-----|
| Add project | Sidebar "+" → NSOpenPanel → `UserDefaults` |
| Remove project | Right-click → Remove (from list, not disk) |
| Add task | "+" at column bottom → inline TextField, Enter saves |
| Edit task | Double-click → sheet with TextField + TextEditor |
| Delete task | Right-click → Delete (with confirmation) |
| Move task | Drag between columns |
| Reorder | Drag within column |
| Reload | Automatic on file change / ⌘R manual |

### Keyboard Shortcuts

⌘N new task, ⌘O open project, ⌘R reload, ⌘Z undo, Escape close editor.

### Free Native Features (one line each)

- `NSDocumentController.shared.noteNewRecentDocumentURL(url)` → File > Open Recent
- Register `UTType` for `mdkanban.md` in Info.plist → double-click opens MDKanban

---

## Phases

### Phase 1: Parser (TDD)
**Models.swift, Parser.swift, ParserTests.swift**

Write tests first. ~100 lines for parser + writer + identity merge. Line-by-line `hasPrefix` classifier. Tests: round-trip, empty file, missing sections, multi-line descriptions, unicode, malformed input, identity preservation across re-parse.

### Phase 2: App Shell
**MDKanbanApp.swift, ProjectStore.swift, ContentView.swift**

Xcode project. `com.aravindh.mdkanban`, macOS 15+, non-sandboxed. `UserDefaults`-backed project list. `NavigationSplitView` with sidebar + board.

### Phase 3: Board UI
**BoardView.swift, ColumnView.swift, TaskCardView.swift**

Select project → background parse → render 4 columns with cards. Empty states. `LazyVStack` + `Equatable` for efficient rendering.

### Phase 4: Interactions
**TaskCardView.swift (update), ColumnView.swift (update)**

Drag/drop (baseline `.draggable`/`.dropDestination`, Tahoe `dragContainer` via `if #available`). Edit sheet. Inline add. Delete. Mutations update model on main thread, coalesced writes on background queue.

### Phase 5: File Watching
**FileWatcher.swift, BoardView.swift (update)**

DispatchSource with fd reopen on rename/delete. 200ms debounce. Write suppression. Content-hash skip on false positives. Background parse → identity merge → main thread swap.

### Phase 6: Polish
Keyboard shortcuts, undo stack, `.spring()` animations, window restoration, error states, UTType registration, LRU cache for recently-viewed projects.

---

## Performance Budget

| Metric | Target |
|--------|--------|
| Cold launch → board visible | < 200ms |
| Drag/drop → UI update | < 16ms (one frame at 60fps) |
| Drag/drop → file written | < 100ms (background, coalesced) |
| External file change → UI update | < 300ms (200ms debounce + parse + swap) |
| Idle CPU | 0% (kernel events, no polling) |
| Idle RAM | < 15MB |
| Per-project memory | ~5KB model + ~2KB view state |

## Verification

- `swift test` — parser round-trips correctly, identity merge preserves UUIDs
- Drag TODO→DONE → `cat mdkanban.md` confirms move
- Edit in terminal → app reloads within 500ms, no flicker
- Profile with Instruments: zero main-thread file I/O, zero unnecessary view updates
- 100+ tasks scroll at 120fps, idle CPU 0%, RAM <15MB
