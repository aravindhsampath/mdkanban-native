import CoreTransferable
import Foundation
import SwiftUI

// MARK: - SectionType

public enum SectionType: Int, Codable, CaseIterable, Sendable {
    case todo, inProgress, done, cancelled

    public var displayName: String {
        switch self {
        case .todo: "TODO"
        case .inProgress: "IN PROGRESS"
        case .done: "DONE"
        case .cancelled: "CANCELLED"
        }
    }

    public var color: Color {
        switch self {
        case .todo: .blue
        case .inProgress: .orange
        case .done: .green
        case .cancelled: .gray
        }
    }
}

// MARK: - KanbanTask

public struct KanbanTask: Identifiable, Equatable, Codable, Sendable, Transferable {
    public let id: UUID
    public var title: String
    public var description: String

    public init(id: UUID = UUID(), title: String, description: String = "") {
        self.id = id
        self.title = title
        self.description = description
    }

    public static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json)
    }
}

// MARK: - KanbanSection

public struct KanbanSection: Identifiable, Equatable, Sendable {
    public let type: SectionType
    public var tasks: [KanbanTask]
    public var id: SectionType { type }

    public init(type: SectionType, tasks: [KanbanTask] = []) {
        self.type = type
        self.tasks = tasks
    }
}

// MARK: - KanbanBoard

@Observable
public final class KanbanBoard: @unchecked Sendable {
    public var name: String
    public var repoURL: String?
    public var sections: [KanbanSection]

    public init(name: String = "", repoURL: String? = nil, sections: [KanbanSection]? = nil) {
        self.name = name
        self.repoURL = repoURL
        self.sections = sections ?? SectionType.allCases.map { KanbanSection(type: $0) }
    }

    public subscript(_ type: SectionType) -> [KanbanTask] {
        get { sections.first { $0.type == type }?.tasks ?? [] }
        set {
            if let i = sections.firstIndex(where: { $0.type == type }) {
                sections[i].tasks = newValue
            }
        }
    }

    /// Snapshot of all sections for equality comparison / undo
    public var snapshot: [KanbanSection] { sections }
}
