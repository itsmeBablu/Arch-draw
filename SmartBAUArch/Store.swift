import SwiftUI
import SmartBAUCore
import UniformTypeIdentifiers

extension UTType {
    static let smartBAUProject = UTType(exportedAs: "com.smartbau.arch.project", conformingTo: .json)
    static let smartBAUDXF = UTType(filenameExtension: "dxf", conformingTo: .data) ?? .data
    static let smartBAUIFC = UTType(filenameExtension: "ifc", conformingTo: .data) ?? .data
    static let smartBAURoomScan = UTType(filenameExtension: "roomscan", conformingTo: .package) ?? .package
}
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

struct PlanPDFDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw ProjectError.invalid("Could not read the PDF.") }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct OpeningScheduleDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw ProjectError.invalid("Could not read the schedule.") }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct PlanDXFDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.smartBAUDXF] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw ProjectError.invalid("Could not read the DXF.") }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct IFCPreviewDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.smartBAUIFC] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw ProjectError.invalid("Could not read the IFC.") }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

@MainActor final class ProjectStore: ObservableObject {
    @Published private(set) var project = Project()
    @Published var selectedID: UUID?
    @Published var message: String?
    private var saveState = ProjectSaveState()
    var sessionID: UUID { saveState.sessionID }
    var hasUnsavedChanges: Bool { saveState.hasUnsavedChanges(project) }
    private var history = ProjectHistory()
    private var draftSession: ProjectDraftSession?
    private var draftWritesAllowed = true
    init() {
        saveState = ProjectSaveState(savedProject: project)
        history = ProjectHistory(project: project)
        do {
            let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let draft = try ProjectDraftSession(url: root.appendingPathComponent("SmartBAUArch", isDirectory: true).appendingPathComponent("Recovery.json"))
            draftSession = draft
            if let recovered = draft.recoveredProject {
                project = recovered
                history = ProjectHistory(project: recovered)
                saveState.markUnsaved()
                // A recovered draft is not assumed to be exported to a user-selected file.
            }
        } catch {
            // Preserve a draft we could not read. A new session may still export manually.
            draftWritesAllowed = false
            message = "The recovery draft could not be opened. It was preserved; use Save As for your current work. " + error.localizedDescription
        }
    }
    private func persistDraft() {
        guard draftWritesAllowed, var draft = draftSession else { return }
        do { try draft.save(project); draftSession = draft }
        catch ProjectDraftSession.Conflict.changedExternally {
            draftWritesAllowed = false
            message = "The recovery draft changed in another session and was preserved. Use Save As to protect your current work."
        }
        catch ProjectDraftSession.Conflict.writeInProgress {
            message = "Another session is saving the recovery draft. Use Save As to protect your work; recovery will retry after your next edit."
        }
        catch { message = "Could not save the recovery draft. Use Save As to protect your work. " + error.localizedDescription }
    }
    var selectedWall: Wall? { project.walls.first { $0.id == selectedID } }
    var canUndo: Bool { history.canUndo }
    var canRedo: Bool { history.canRedo }
    @discardableResult func perform(_ operation: Operation) -> Bool {
        do {
            try history.perform(operation)
            project = history.project
            persistDraft()
            if let selectedID, !project.walls.contains(where: { $0.id == selectedID }) { self.selectedID = nil }
            return true
        } catch { message = error.localizedDescription; return false }
    }
    func applyScan(_ proposal: BauScanPlanProposal) {
        do {
            try proposal.apply(to: &history)
            project = history.project
            selectedID = nil
            persistDraft()
        } catch { message = error.localizedDescription }
    }
    func undo() { history.undo(); project = history.project; selectedID = nil; persistDraft() }
    func redo() { history.redo(); project = history.project; selectedID = nil; persistDraft() }
    func markSaved(_ snapshot: Project, sessionID: UUID) -> Bool { saveState.markSaved(snapshot, sessionID: sessionID) }
    func markUnsaved() { saveState.markUnsaved() }
    func replace(with project: Project) { self.project = project; saveState.replaceSession(savedProject: project); selectedID = nil; history = ProjectHistory(project: project); persistDraft() }
}
