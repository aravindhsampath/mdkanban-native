import Foundation

public enum Parser {

    // MARK: - Parse

    public static func parse(_ content: String) -> KanbanBoard {
        let board = KanbanBoard()
        var currentSection: SectionType? = nil
        var currentTask: (title: String, descLines: [String])? = nil

        func flushTask() {
            guard let task = currentTask, let section = currentSection else { return }
            let desc = task.descLines.joined(separator: "\n")
            board[section].append(KanbanTask(title: task.title, description: desc))
            currentTask = nil
        }

        for line in content.components(separatedBy: "\n") {
            if line.hasPrefix("# ") && !line.hasPrefix("## ") {
                board.name = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            } else if let url = parseRepoURL(line) {
                board.repoURL = url
            } else if let section = parseSectionHeader(line) {
                flushTask()
                currentSection = section
            } else if line.hasPrefix("- "), currentSection != nil {
                flushTask()
                let title = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if !title.isEmpty {
                    currentTask = (title: title, descLines: [])
                }
            } else if currentTask != nil, line.hasPrefix("  ") {
                let descLine = String(line.dropFirst(2))
                currentTask!.descLines.append(descLine)
            } else if line.trimmingCharacters(in: .whitespaces).isEmpty {
                // blank line — cosmetic, ignored
            } else {
                // unrecognized line — skip silently
            }
        }
        flushTask()
        return board
    }

    // MARK: - Write

    public static func write(_ board: KanbanBoard) -> String {
        var lines: [String] = []

        lines.append("# \(board.name)")
        if let url = board.repoURL, !url.isEmpty {
            lines.append("")
            lines.append("Repository: \(url)")
        }

        for section in board.sections {
            lines.append("")
            lines.append("## \(section.type.displayName)")

            for task in section.tasks {
                lines.append("")
                lines.append("- \(task.title)")
                if !task.description.isEmpty {
                    for descLine in task.description.components(separatedBy: "\n") {
                        lines.append("  \(descLine)")
                    }
                }
            }
        }

        lines.append("")
        return lines.joined(separator: "\n")
    }

    // MARK: - Identity-preserving merge

    /// Re-parses content and preserves UUIDs for tasks that haven't changed.
    /// Prevents SwiftUI from tearing down unchanged card views on external reload.
    public static func mergePreservingIdentity(old: KanbanBoard, newContent: String) -> KanbanBoard {
        let parsed = parse(newContent)

        for sectionType in SectionType.allCases {
            let oldTasks = old[sectionType]
            var newTasks = parsed[sectionType]

            for i in newTasks.indices {
                // Match by same position + same content → preserve UUID
                if i < oldTasks.count,
                   oldTasks[i].title == newTasks[i].title,
                   oldTasks[i].description == newTasks[i].description {
                    newTasks[i] = KanbanTask(
                        id: oldTasks[i].id,
                        title: newTasks[i].title,
                        description: newTasks[i].description
                    )
                } else {
                    // Fallback: search old tasks for content match
                    if let match = oldTasks.first(where: {
                        $0.title == newTasks[i].title && $0.description == newTasks[i].description
                    }) {
                        newTasks[i] = KanbanTask(
                            id: match.id,
                            title: newTasks[i].title,
                            description: newTasks[i].description
                        )
                    }
                }
            }
            parsed[sectionType] = newTasks
        }

        return parsed
    }

    // MARK: - Private helpers

    private static func parseRepoURL(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let prefixes = ["Repository:", "Repo:"]
        for prefix in prefixes {
            if trimmed.hasPrefix(prefix) {
                let url = String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
                return url.isEmpty ? nil : url
            }
        }
        return nil
    }

    private static func parseSectionHeader(_ line: String) -> SectionType? {
        guard line.hasPrefix("## ") else { return nil }
        let header = String(line.dropFirst(3))
            .trimmingCharacters(in: .whitespaces)
            .uppercased()
            .replacingOccurrences(of: "_", with: " ")

        switch header {
        case "TODO": return .todo
        case "IN PROGRESS": return .inProgress
        case "DONE": return .done
        case "CANCELLED", "CANCELED": return .cancelled
        default: return nil
        }
    }
}
