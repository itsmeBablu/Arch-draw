import SwiftUI
import SmartBAUCore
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
    private var draftStore: ProjectDraftStore?
    private var draftWritesAllowed = true
    init() {
        do {
            let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let draft = ProjectDraftStore(url: root.appendingPathComponent("SmartBAUArch", isDirectory: true).appendingPathComponent("Recovery.json"))
            draftStore = draft
            if let recovered = try draft.load() {
                project = recovered
                history = ProjectHistory(project: recovered)
                // A recovered draft is not assumed to be exported to a user-selected file.
            }
        } catch {
            // Preserve a draft we could not read. A new session may still export manually.
            draftWritesAllowed = false
            message = "The recovery draft could not be opened. It was preserved; use Save As for your current work. " + error.localizedDescription
        }
    }
    private func persistDraft() {
        guard draftWritesAllowed, let draftStore else { return }
        do { try draftStore.save(project) }
        catch { message = "Could not save the recovery draft. Use Save As to protect your work. " + error.localizedDescription }
    }
    var selectedWall: Wall? { project.walls.first { $0.id == selectedID } }
    var canUndo: Bool { history.canUndo }
    var canRedo: Bool { history.canRedo }
    func perform(_ operation: Operation) {
        do {
            try history.perform(operation)
            project = history.project
            persistDraft()
            if let selectedID, !project.walls.contains(where: { $0.id == selectedID }) { self.selectedID = nil }
        } catch { message = error.localizedDescription }
    }
    func undo() { history.undo(); project = history.project; selectedID = nil; persistDraft() }
    func redo() { history.redo(); project = history.project; selectedID = nil; persistDraft() }
    func markSaved(_ snapshot: Project) { savedProject = snapshot }
    func markUnsaved() { savedProject = Project() }
    func replace(with project: Project) { self.project = project; savedProject = project; selectedID = nil; history = ProjectHistory(project: project); persistDraft() }
}
