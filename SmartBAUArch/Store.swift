import SwiftUI
import UniformTypeIdentifiers

extension UTType { static let smartBAUProject = UTType(exportedAs: "com.smartbau.arch.project", conformingTo: .json) }
struct ProjectDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var project: Project
    init(project: Project = Project()) { self.project = project }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw ProjectError.invalid("Could not read the project file.") }
        project = try ProjectCodec.decode(data)
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        return FileWrapper(regularFileWithContents: try ProjectCodec.encode(project))
    }
}

@MainActor final class ProjectStore: ObservableObject {
    @Published private(set) var project = Project()
    @Published var selectedID: UUID?
    @Published var message: String?
    private var savedProject = Project()
    var hasUnsavedChanges: Bool { project != savedProject }
    private var history = ProjectHistory()
    var selectedWall: Wall? { project.walls.first { $0.id == selectedID } }
    var canUndo: Bool { history.canUndo }
    var canRedo: Bool { history.canRedo }
    func perform(_ operation: Operation) {
        do {
            try history.perform(operation)
            project = history.project
            if let selectedID, !project.walls.contains(where: { $0.id == selectedID }) { self.selectedID = nil }
        } catch { message = error.localizedDescription }
    }
    func undo() { history.undo(); project = history.project; selectedID = nil }
    func redo() { history.redo(); project = history.project; selectedID = nil }
    func markSaved(_ snapshot: Project) { savedProject = snapshot }
    func replace(with project: Project) { self.project = project; savedProject = project; selectedID = nil; history = ProjectHistory(project: project) }
}
