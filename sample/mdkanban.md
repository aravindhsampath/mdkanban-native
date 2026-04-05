# MDKanban Native

Repository: https://github.com/aravindh/mdkanban-native

## TODO

- Add app icon
  Design a minimal kanban board icon, possibly using
  SF Symbols as a starting point

- Spotlight integration
  Register as Quick Look generator for mdkanban.md files

- Menu bar widget
  Show a compact task count in the macOS menu bar

## IN PROGRESS

- Core SwiftUI implementation
  Building the native macOS app with NavigationSplitView,
  drag-and-drop columns, and file watching

- Write documentation
  Cover the mdkanban.md file format spec and
  how coding agents should read/write it

## DONE

- File format specification
  Defined the mdkanban.md format with four sections,
  lenient parsing, and strict canonical serialization

- Markdown parser with TDD
  24 tests covering round-trip fidelity, unicode,
  edge cases, and malformed input handling

- File watcher implementation
  DispatchSource-based with inode reopen on atomic
  writes, 200ms debounce, and write suppression

- Identity-preserving reload
  Stable UUIDs across external file changes so
  SwiftUI does not tear down unchanged card views

- Undo support
  String-based undo stack capped at 50 entries,
  restores previous board state on Cmd+Z

## CANCELLED

- Electrobun desktop app
  Was bloated and resource-heavy, replaced with
  a native Swift implementation targeting zero dependencies
