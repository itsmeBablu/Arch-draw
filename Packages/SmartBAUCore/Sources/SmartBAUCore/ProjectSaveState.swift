import Foundation

/// Tracks saved snapshots for one editing session without owning the live model.
public struct ProjectSaveState {
    public private(set) var sessionID = UUID()
    private var savedSnapshot: Project?

    public init(savedProject: Project? = nil) { savedSnapshot = savedProject }
    public func hasUnsavedChanges(_ project: Project) -> Bool { savedSnapshot != project }
    public mutating func replaceSession(savedProject: Project?) {
        sessionID = UUID()
        savedSnapshot = savedProject
    }
    public mutating func markUnsaved() { savedSnapshot = nil }
    /// A delayed export cannot mark a replacement project as saved.
    @discardableResult public mutating func markSaved(_ snapshot: Project, sessionID: UUID) -> Bool {
        guard self.sessionID == sessionID else { return false }
        savedSnapshot = snapshot
        return true
    }
}
