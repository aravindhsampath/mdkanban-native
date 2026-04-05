# MDKanban Native

Repository: https://github.com/aravindh/mdkanban-native

## TODO

- Add app icon
  Design a minimal kanban board icon using SF Symbols

- Spotlight integration
  Register as Quick Look generator for mdkanban.md files

## IN PROGRESS

- Core implementation
  Building the native macOS app with SwiftUI

## DONE

- File format spec
  Defined the mdkanban.md format with parsing and serialization rules

- Parser with TDD
  24 tests covering round-trip, edge cases, unicode, malformed input

- File watcher
  DispatchSource-based with inode reopen and debounce

## CANCELLED

- Electrobun implementation
  Was bloated and messy, replaced with native Swift
