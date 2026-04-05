import Testing
@testable import MDKanbanCore

@Suite("Parser")
struct ParserTests {

    // MARK: - Round-trip

    @Test func roundTrip() {
        let input = """
        # My Project

        Repository: https://github.com/user/repo

        ## TODO

        - First task
          A description here
          spanning two lines

        - Second task

        ## IN PROGRESS

        - Active work
          Notes on progress

        ## DONE

        - Finished item

        ## CANCELLED

        - Dropped item
          Was not needed
        """
        let board = Parser.parse(input)
        let output = Parser.write(board)
        let reparsed = Parser.parse(output)

        #expect(reparsed.name == board.name)
        #expect(reparsed.repoURL == board.repoURL)
        for sectionType in SectionType.allCases {
            let original = board[sectionType]
            let round = reparsed[sectionType]
            #expect(original.count == round.count, "Section \(sectionType.displayName) count mismatch")
            for (a, b) in zip(original, round) {
                #expect(a.title == b.title)
                #expect(a.description == b.description)
            }
        }
    }

    // MARK: - Project name & repo

    @Test func parsesProjectName() {
        let board = Parser.parse("# My Cool Project\n")
        #expect(board.name == "My Cool Project")
    }

    @Test func parsesRepoURL() {
        let board = Parser.parse("# P\nRepository: https://github.com/a/b\n")
        #expect(board.repoURL == "https://github.com/a/b")
    }

    @Test func parsesRepoShortPrefix() {
        let board = Parser.parse("# P\nRepo: https://github.com/a/b\n")
        #expect(board.repoURL == "https://github.com/a/b")
    }

    @Test func noRepoURL() {
        let board = Parser.parse("# P\n## TODO\n- task\n")
        #expect(board.repoURL == nil)
    }

    // MARK: - Sections

    @Test func emptySectionsWhenMissing() {
        let board = Parser.parse("# P\n")
        for section in SectionType.allCases {
            #expect(board[section].isEmpty, "\(section.displayName) should be empty")
        }
    }

    @Test func parsesPartialSections() {
        let input = "# P\n## DONE\n- a task\n"
        let board = Parser.parse(input)
        #expect(board[.done].count == 1)
        #expect(board[.todo].isEmpty)
        #expect(board[.inProgress].isEmpty)
        #expect(board[.cancelled].isEmpty)
    }

    @Test func sectionOrderInOutputIsCanonical() {
        // Input has sections in reverse order
        let input = """
        # P

        ## CANCELLED

        - c

        ## DONE

        - d

        ## IN PROGRESS

        - ip

        ## TODO

        - t
        """
        let board = Parser.parse(input)
        let output = Parser.write(board)
        let lines = output.components(separatedBy: "\n")
        let sectionLines = lines.filter { $0.hasPrefix("## ") }
        #expect(sectionLines == ["## TODO", "## IN PROGRESS", "## DONE", "## CANCELLED"])
    }

    @Test func caseInsensitiveSections() {
        let input = "# P\n## todo\n- a\n## In Progress\n- b\n## Done\n- c\n## cancelled\n- d\n"
        let board = Parser.parse(input)
        #expect(board[.todo].count == 1)
        #expect(board[.inProgress].count == 1)
        #expect(board[.done].count == 1)
        #expect(board[.cancelled].count == 1)
    }

    @Test func underscoreSeparator() {
        let input = "# P\n## IN_PROGRESS\n- task\n"
        let board = Parser.parse(input)
        #expect(board[.inProgress].count == 1)
    }

    @Test func americanSpelling() {
        let input = "# P\n## CANCELED\n- task\n"
        let board = Parser.parse(input)
        #expect(board[.cancelled].count == 1)
    }

    // MARK: - Tasks

    @Test func taskWithNoDescription() {
        let board = Parser.parse("# P\n## TODO\n- Just a title\n")
        #expect(board[.todo].first?.title == "Just a title")
        #expect(board[.todo].first?.description == "")
    }

    @Test func taskWithDescription() {
        let input = "# P\n## TODO\n- Title\n  Line one\n  Line two\n"
        let board = Parser.parse(input)
        let task = board[.todo].first!
        #expect(task.title == "Title")
        #expect(task.description == "Line one\nLine two")
    }

    @Test func multipleTasks() {
        let input = "# P\n## TODO\n- A\n- B\n- C\n"
        let board = Parser.parse(input)
        #expect(board[.todo].count == 3)
        #expect(board[.todo].map(\.title) == ["A", "B", "C"])
    }

    @Test func emptyTitleSkipped() {
        let input = "# P\n## TODO\n- \n- Real task\n"
        let board = Parser.parse(input)
        #expect(board[.todo].count == 1)
        #expect(board[.todo].first?.title == "Real task")
    }

    // MARK: - Unicode

    @Test func unicodeTitlesAndDescriptions() {
        let input = "# 我的项目\n## TODO\n- タスク一\n  描述 🚀\n"
        let board = Parser.parse(input)
        #expect(board.name == "我的项目")
        #expect(board[.todo].first?.title == "タスク一")
        #expect(board[.todo].first?.description == "描述 🚀")
    }

    // MARK: - Malformed input

    @Test func emptyInput() {
        let board = Parser.parse("")
        #expect(board.name == "")
        for section in SectionType.allCases {
            #expect(board[section].isEmpty)
        }
    }

    @Test func garbageInput() {
        let board = Parser.parse("random\nlines\nof\ntext\n")
        #expect(board.name == "")
        for section in SectionType.allCases {
            #expect(board[section].isEmpty)
        }
    }

    @Test func taskBeforeAnySection() {
        // Tasks outside sections are ignored
        let board = Parser.parse("# P\n- orphan task\n## TODO\n- real task\n")
        #expect(board[.todo].count == 1)
        #expect(board[.todo].first?.title == "real task")
    }

    // MARK: - Serialization

    @Test func writeEmptyBoard() {
        let board = KanbanBoard(name: "Empty")
        let output = Parser.write(board)
        #expect(output.contains("# Empty"))
        #expect(output.contains("## TODO"))
        #expect(output.contains("## CANCELLED"))
    }

    @Test func writePreservesDescription() {
        let board = KanbanBoard(name: "P")
        board[.todo] = [KanbanTask(title: "T", description: "Line 1\nLine 2")]
        let output = Parser.write(board)
        #expect(output.contains("- T"))
        #expect(output.contains("  Line 1"))
        #expect(output.contains("  Line 2"))
    }

    // MARK: - Identity merge

    @Test func mergePreservesUUIDs() {
        let content = "# P\n## TODO\n- Task A\n- Task B\n## IN PROGRESS\n## DONE\n## CANCELLED\n"
        let old = Parser.parse(content)
        let oldIDs = old[.todo].map(\.id)

        let merged = Parser.mergePreservingIdentity(old: old, newContent: content)
        let mergedIDs = merged[.todo].map(\.id)

        #expect(oldIDs == mergedIDs, "UUIDs should be preserved for identical content")
    }

    @Test func mergeAssignsNewIDForNewTask() {
        let oldContent = "# P\n## TODO\n- Task A\n## IN PROGRESS\n## DONE\n## CANCELLED\n"
        let newContent = "# P\n## TODO\n- Task A\n- Task B\n## IN PROGRESS\n## DONE\n## CANCELLED\n"
        let old = Parser.parse(oldContent)
        let oldID = old[.todo].first!.id

        let merged = Parser.mergePreservingIdentity(old: old, newContent: newContent)
        #expect(merged[.todo].count == 2)
        #expect(merged[.todo][0].id == oldID, "Existing task UUID preserved")
    }

    @Test func mergeHandlesReorderedTasks() {
        let oldContent = "# P\n## TODO\n- A\n- B\n## IN PROGRESS\n## DONE\n## CANCELLED\n"
        let newContent = "# P\n## TODO\n- B\n- A\n## IN PROGRESS\n## DONE\n## CANCELLED\n"
        let old = Parser.parse(oldContent)
        let idA = old[.todo][0].id
        let idB = old[.todo][1].id

        let merged = Parser.mergePreservingIdentity(old: old, newContent: newContent)
        // B moved to position 0, A to position 1 — both should keep their original UUIDs
        #expect(merged[.todo][0].id == idB)
        #expect(merged[.todo][1].id == idA)
    }
}
