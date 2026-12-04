import Foundation

/// A reviewable proposal for the neutral `plan.json` in a Bau-Scan room package.
/// No source data is modified, and application is rejected if the project changed.
public struct BauScanPlanProposal {
    public let proposedProject: Project
    public let operations: [Operation]
    public let warnings: [String]
    public let sourceName: String
    public let targetLevelName: String
    public let existingWalls: [Wall]
    public var wallCount: Int { operations.reduce(0) { count, operation in if case .insertWall = operation { return count + 1 }; return count } }
    public var openingCount: Int { operations.reduce(0) { count, operation in if case .insertOpeningRecord = operation { return count + 1 }; return count } }
    private let baseProject: Project

    fileprivate init(base: Project, proposed: Project, operations: [Operation], warnings: [String], sourceName: String, targetLevel: Level) {
        baseProject = base; proposedProject = proposed; self.operations = operations; self.warnings = warnings
        self.sourceName = sourceName; targetLevelName = targetLevel.name
        existingWalls = base.walls.filter { ($0.levelID ?? Level.groundID) == targetLevel.id }
    }
    public func apply(to history: inout ProjectHistory) throws {
        guard history.project == baseProject else { throw ProjectError.invalid("The project changed after scan review; create a new preview.") }
        try history.performBatch(operations)
    }
}

/// Implements a narrow subset of Bau-Scan's neutral FloorPlan as inspected at
/// f9ea6a1. It is not a .roomscan/.housescan package reader or a LiDAR capture.
public enum BauScanPlanPreview {
    private struct Segment: Decodable { let start: PlanPoint; let end: PlanPoint }
    private struct Transform: Decodable { let translation: PlanPoint; let rotation: Double }
    private struct SourceWall: Decodable { let id: UUID; let segment: Segment; let height: Double; let thickness: Double }
    private struct SourceOpening: Decodable {
        let id: UUID; let kind: String; let wallID: UUID?; let center: PlanPoint
        let width: Double; let height: Double; let sillHeight: Double; let angle: Double
    }
    private struct SourcePlan: Decodable {
        let id: UUID; let name: String; let story: Int; let transform: Transform
        let walls: [SourceWall]; let openings: [SourceOpening]
    }

    public static func preview(planJSON: Data, on project: Project, targetLevelID: UUID) throws -> BauScanPlanProposal {
        try project.validate()
        guard let targetLevel = project.levels.first(where: { $0.id == targetLevelID }) else { throw ProjectError.invalid("Choose an existing destination level.") }
        try rejectUnknownGeometryFields(planJSON)
        let source = try JSONDecoder().decode(SourcePlan.self, from: planJSON)
        guard !source.walls.isEmpty, source.transform.rotation.isFinite,
              source.transform.translation.x.isFinite, source.transform.translation.y.isFinite else {
            throw ProjectError.invalid("The scan plan has no walls or has an invalid transform.")
        }
        let c = cos(source.transform.rotation), s = sin(source.transform.rotation)
        func convert(_ point: PlanPoint) -> PlanPoint {
            // Bau-Scan's plan Y is -RoomPlan Z; Arch's plan Y is +3D Z.
            .init(x: c * point.x - s * point.y + source.transform.translation.x,
                  y: -(s * point.x + c * point.y + source.transform.translation.y))
        }
        var operations: [Operation] = source.walls.map { wall in
            .insertWall(Wall(id: wall.id, start: convert(wall.segment.start), end: convert(wall.segment.end),
                             levelID: targetLevelID, height: wall.height, thickness: wall.thickness))
        }
        var proposed = try ProjectTools.preview(operations, on: project)
        var warnings = [
            "Review all scan geometry and the selected destination level; source story \(source.story) is not assigned automatically.",
            "Only walls and supported hosted doors/windows are proposed. Room names, floor outlines, furniture, confidence and other scan metadata are not imported.",
            "Wall gaps, overlaps and unsplit junctions are not corrected; room detection may be incomplete.",
            "Bau-Scan wall thickness is a display estimate, not a measured construction thickness."
        ]
        for item in source.openings {
            guard item.kind == "door" || item.kind == "window" else { warnings.append("Opening \(item.id) has unsupported kind \(item.kind) and was omitted."); continue }
            guard let host = item.wallID, source.walls.contains(where: { $0.id == host }),
                  let wall = proposed.walls.first(where: { $0.id == host }) else {
                warnings.append("Opening \(item.id) has no imported host wall and was omitted."); continue
            }
            guard item.center.x.isFinite, item.center.y.isFinite, item.angle.isFinite,
                  item.width.isFinite, item.height.isFinite, item.sillHeight.isFinite else {
                warnings.append("Opening \(item.id) has invalid geometry and was omitted."); continue
            }
            let center = convert(item.center)
            let dx = (wall.end.x - wall.start.x) / wall.length, dy = (wall.end.y - wall.start.y) / wall.length
            let px = center.x - wall.start.x, py = center.y - wall.start.y
            let offset = px * dx + py * dy
            let deviation = abs(px * dy - py * dx)
            let angle = -(item.angle + source.transform.rotation)
            let alignment = abs(cos(angle) * dx + sin(angle) * dy)
            guard deviation <= 0.02, alignment >= cos(5 * .pi / 180), item.kind != "door" || item.sillHeight == 0 else {
                warnings.append("Opening \(item.id) is misaligned or has an unsupported door sill and was omitted."); continue
            }
            let record = Opening(id: item.id, kind: item.kind == "window" ? .window : .door,
                                 storedSillHeight: item.kind == "window" ? item.sillHeight : nil,
                                 offset: offset, width: item.width, height: item.height)
            let operation = Operation.insertOpeningRecord(wallID: host, opening: record)
            do { proposed = try ProjectTools.preview([operation], on: proposed); operations.append(operation) }
            catch { warnings.append("Opening \(item.id) could not be represented and was omitted: \(error.localizedDescription)") }
        }
        return BauScanPlanProposal(base: project, proposed: proposed, operations: operations, warnings: warnings,
                                   sourceName: source.name, targetLevel: targetLevel)
    }

    private static func rejectUnknownGeometryFields(_ data: Data) throws {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw ProjectError.invalid("The scan plan must be a JSON object.") }
        func check(_ object: [String: Any], _ allowed: Set<String>, _ path: String) throws {
            let unknown = Set(object.keys).subtracting(allowed).sorted()
            guard unknown.isEmpty else { throw ProjectError.invalid("Unsupported scan fields at \(path): \(unknown.joined(separator: ", ")).") }
        }
        func point(_ value: Any?, _ path: String) throws { if let object = value as? [String: Any] { try check(object, ["x", "y"], path) } }
        try check(root, ["id", "name", "label", "story", "transform", "walls", "openings", "objects", "floorPolygon", "ceilingHeight", "floorOutlineSource", "floorSlabThickness", "sourceCaptureID"], "plan")
        if let transform = root["transform"] as? [String: Any] {
            try check(transform, ["translation", "rotation"], "transform")
            try point(transform["translation"], "transform.translation")
        }
        for (index, wall) in (root["walls"] as? [[String: Any]] ?? []).enumerated() {
            let path = "walls[\(index)]"
            try check(wall, ["id", "segment", "height", "thickness", "confidence"], path)
            if let segment = wall["segment"] as? [String: Any] {
                try check(segment, ["start", "end"], "\(path).segment")
                try point(segment["start"], "\(path).segment.start"); try point(segment["end"], "\(path).segment.end")
            }
        }
        for (index, opening) in (root["openings"] as? [[String: Any]] ?? []).enumerated() {
            let path = "openings[\(index)]"
            try check(opening, ["id", "kind", "wallID", "center", "width", "height", "sillHeight", "angle", "confidence"], path)
            try point(opening["center"], "\(path).center")
        }
    }
}
