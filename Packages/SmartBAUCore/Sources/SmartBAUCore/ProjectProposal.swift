import Foundation

/// A compact, explicit intent. IDs must be selected by the caller; this layer
/// does not infer a wall from ambiguous natural language or contact a service.
public enum ProjectIntent: Codable {
    case setWallThickness(wallID: UUID, metres: Double)
}

/// Reviewable deterministic changes tied to the exact project used for preview.
public struct ProjectProposal {
    public let intent: ProjectIntent
    public let operations: [Operation]
    public let proposedProject: Project
    private let baseProject: Project

    public init(intent: ProjectIntent, project: Project) throws {
        try project.validate()
        let operations: [Operation]
        switch intent {
        case let .setWallThickness(wallID, metres):
            guard let wall = project.walls.first(where: { $0.id == wallID }) else {
                throw ProjectError.invalid("Wall no longer exists.")
            }
            operations = [.updateWall(wallID, length: wall.length, height: wall.height, thickness: metres)]
        }
        self.intent = intent
        self.operations = operations
        self.baseProject = project
        self.proposedProject = try ProjectTools.preview(operations, on: project)
    }

    /// The caller must obtain approval before invoking this method.
    public func apply(to history: inout ProjectHistory) throws {
        guard history.project == baseProject else {
            throw ProjectError.invalid("The project changed after review; create a new proposal.")
        }
        try history.performBatch(operations)
    }
}
