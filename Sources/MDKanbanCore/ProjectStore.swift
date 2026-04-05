import Foundation

// MARK: - ProjectEntry

public struct ProjectEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var path: String

    public init(id: UUID = UUID(), name: String, path: String) {
        self.id = id
        self.name = name
        self.path = path
    }
}

// MARK: - ProjectStore

@Observable
public final class ProjectStore: @unchecked Sendable {
    public private(set) var projects: [ProjectEntry] = []

    private static let key = "mdkanban.projects"

    public init() {
        load()
    }

    public func addProject(url: URL) {
        let content = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        let board = Parser.parse(content)
        let name = board.name.isEmpty ? url.deletingLastPathComponent().lastPathComponent : board.name
        let entry = ProjectEntry(name: name, path: url.path(percentEncoded: false))

        guard !projects.contains(where: { $0.path == entry.path }) else { return }
        projects.append(entry)
        save()
    }

    public func removeProject(id: UUID) {
        projects.removeAll { $0.id == id }
        save()
    }

    public func updateName(id: UUID, name: String) {
        if let i = projects.firstIndex(where: { $0.id == id }) {
            projects[i].name = name
            save()
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: Self.key),
              let decoded = try? JSONDecoder().decode([ProjectEntry].self, from: data) else { return }
        projects = decoded
    }

    private func save() {
        if let data = try? JSONEncoder().encode(projects) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
