import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

// All distances are metres, in a right-handed plan with y mapped to 3D z.
public struct PlanPoint: Codable, Equatable {
    public init(x: Double, y: Double) { self.x = x; self.y = y }
    public var x: Double
    public var y: Double
    public func distance(to other: Self) -> Double { hypot(other.x - x, other.y - y) }
}
public enum OpeningKind: String, Codable { case door, window }
public enum DoorHinge: String, Codable, CaseIterable { case start, end }
public enum DoorSwing: String, Codable, CaseIterable { case left, right }
public struct Opening: Codable, Identifiable, Equatable {
    public init(id: UUID = UUID(), kind: OpeningKind? = nil, storedSillHeight: Double? = nil, hinge: DoorHinge? = nil, swing: DoorSwing? = nil, offset: Double, width: Double = 0.9, height: Double = 2.1) {
        self.id = id; self.kind = kind; self.storedSillHeight = storedSillHeight; self.hinge = hinge; self.swing = swing
        self.offset = offset; self.width = width; self.height = height
    }
    public var id = UUID()
    public var kind: OpeningKind? = nil // nil is a door in version 1 files created before windows existed.
    public var storedSillHeight: Double? = nil
    public var hinge: DoorHinge? = nil
    public var swing: DoorSwing? = nil
    public var sillHeight: Double { kind == .window ? (storedSillHeight ?? 0.9) : 0 }
    public var offset: Double // Distance along the wall's centre line, measured to opening centre.
    public var width: Double = 0.9
    public var height: Double = 2.1
}
public struct Wall: Codable, Identifiable, Equatable {
    public init(id: UUID = UUID(), start: PlanPoint, end: PlanPoint, levelID: UUID? = nil, height: Double = 3.0, thickness: Double = 0.2, openings: [Opening] = []) {
        self.id = id; self.start = start; self.end = end; self.levelID = levelID
        self.height = height; self.thickness = thickness; self.openings = openings
    }
    public var id = UUID()
    public var start: PlanPoint
    public var end: PlanPoint
    public var levelID: UUID? = nil
    public var height: Double = 3.0
    public var thickness: Double = 0.2
    public var openings: [Opening] = []
    public var length: Double { start.distance(to: end) }
}
public struct Level: Codable, Equatable, Identifiable {
    public init(id: UUID, name: String, elevation: Double) { self.id = id; self.name = name; self.elevation = elevation }
    public static let groundID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    public var id: UUID
    public var name: String
    public var elevation: Double
    public static let ground = Level(id: groundID, name: "Ground floor", elevation: 0)
}
public struct RoomLabel: Codable, Equatable, Identifiable {
    public init(id: UUID, levelID: UUID, wallIDs: [UUID], name: String) { self.id = id; self.levelID = levelID; self.wallIDs = wallIDs; self.name = name }
    public var id: UUID
    public var levelID: UUID
    public var wallIDs: [UUID]
    public var name: String
}
public enum FurnitureKind: String, Codable, CaseIterable { case sofa, table, chair }
public struct Furniture: Codable, Identifiable, Equatable {
    public init(id: UUID, levelID: UUID, kind: FurnitureKind, position: PlanPoint, width: Double, depth: Double, rotation: Double) {
        self.id = id; self.levelID = levelID; self.kind = kind; self.position = position
        self.width = width; self.depth = depth; self.rotation = rotation
    }
    public var id: UUID
    public var levelID: UUID
    public var kind: FurnitureKind
    public var position: PlanPoint
    public var width: Double
    public var depth: Double
    public var rotation: Double // radians
    /// Rectangular schematic footprint in plan coordinates, not detailed furniture geometry.
    public var footprint: [PlanPoint] {
        let c = cos(rotation), s = sin(rotation)
        return [(-width / 2, -depth / 2), (width / 2, -depth / 2), (width / 2, depth / 2), (-width / 2, depth / 2)].map { x, y in
            PlanPoint(x: position.x + x * c - y * s, y: position.y + x * s + y * c)
        }
    }
    public static func make(_ kind: FurnitureKind, at point: PlanPoint, levelID: UUID) -> Furniture {
        let size: (Double, Double) = kind == .sofa ? (2, 0.9) : kind == .table ? (1.4, 0.8) : (0.5, 0.5)
        return Furniture(id: UUID(), levelID: levelID, kind: kind, position: point, width: size.0, depth: size.1, rotation: 0)
    }
}
public struct Project: Codable, Equatable {
    public init() {}
    public var id = UUID()
    public var formatVersion = 6
    public var name = "Untitled Project"
    public var walls: [Wall] = []
    // Missing values decode older files. The ground level has a fixed, reserved ID.
    public var additionalLevels: [Level]? = nil
    public var roomLabels: [RoomLabel]? = nil
    public var furniture: [Furniture]? = nil
    public var levels: [Level] { [Level.ground] + (additionalLevels ?? []) }
    public func walls(on levelID: UUID) -> [Wall] { walls.filter { ($0.levelID ?? Level.groundID) == levelID } }

    private enum CodingKeys: String, CodingKey { case id, formatVersion, name, walls, additionalLevels, roomLabels, furniture }
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        formatVersion = try container.decode(Int.self, forKey: .formatVersion)
        // Old formats have no project identity. It becomes durable on next save.
        if formatVersion < 6 { id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID() }
        else { id = try container.decode(UUID.self, forKey: .id) }
        name = try container.decode(String.self, forKey: .name)
        walls = try container.decode([Wall].self, forKey: .walls)
        additionalLevels = try container.decodeIfPresent([Level].self, forKey: .additionalLevels)
        roomLabels = try container.decodeIfPresent([RoomLabel].self, forKey: .roomLabels)
        furniture = try container.decodeIfPresent([Furniture].self, forKey: .furniture)
    }
}

public enum ProjectError: LocalizedError {
    case invalid(String)
    public var errorDescription: String? { if case let .invalid(message) = self { return message }; return nil }
}

public enum Operation: Codable {
    case insertWall(Wall)
    public static func addWall(_ start: PlanPoint, _ end: PlanPoint, levelID: UUID = Level.groundID) -> Self { .insertWall(Wall(start: start, end: end, levelID: levelID)) }
    public static func addDoor(_ wallID: UUID) -> Self { .insertOpening(wallID: wallID, openingID: UUID(), kind: nil) }
    public static func addWindow(_ wallID: UUID) -> Self { .insertOpening(wallID: wallID, openingID: UUID(), kind: .window) }
    case renameProject(String)
    case addLevel(Level)
    case updateLevel(Level)
    case deleteLevel(UUID)
    case renameRoom(RoomLabel)
    case addFurniture(Furniture)
    case updateFurniture(Furniture)
    case deleteFurniture(UUID)
    case updateWall(UUID, length: Double, height: Double, thickness: Double)
    case insertOpening(wallID: UUID, openingID: UUID, kind: OpeningKind?)
    case insertOpeningRecord(wallID: UUID, opening: Opening)
    case splitWall(wallID: UUID, distance: Double, newWallID: UUID)
    public static func splitWall(_ wallID: UUID, distance: Double) -> Self { .splitWall(wallID: wallID, distance: distance, newWallID: UUID()) }
    case setWallThickness(UUID, Double)
    case moveWall(UUID, dx: Double, dy: Double)
    case moveConnectedWall(UUID, dx: Double, dy: Double)
    case updateDoor(wallID: UUID, openingID: UUID, offset: Double, width: Double, height: Double)
    case configureOpening(wallID: UUID, openingID: UUID, offset: Double, width: Double, height: Double, sill: Double, hinge: DoorHinge, swing: DoorSwing)
    case deleteDoor(wallID: UUID, openingID: UUID)
    case deleteWall(UUID)

    public func apply(to project: inout Project) throws {
        switch self {
        case let .insertWall(wall):
            guard !project.walls.contains(where: { $0.id == wall.id }), wall.start.x.isFinite, wall.start.y.isFinite, wall.end.x.isFinite, wall.end.y.isFinite, wall.length >= 0.1 else { throw ProjectError.invalid("A wall must have a unique ID and be at least 0.1 m long.") }
            project.walls.append(wall)
        case let .renameProject(name):
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed.count <= 100 else { throw ProjectError.invalid("Enter a project name of at most 100 characters.") }
            project.name = trimmed
        case let .addFurniture(item):
            guard !(project.furniture ?? []).contains(where: { $0.id == item.id }) else { throw ProjectError.invalid("Furniture ID already exists.") }
            project.furniture = (project.furniture ?? []) + [item]
        case let .updateFurniture(item):
            guard let index = project.furniture?.firstIndex(where: { $0.id == item.id }) else { throw ProjectError.invalid("Furniture no longer exists.") }
            project.furniture?[index] = item
        case let .deleteFurniture(id):
            guard (project.furniture ?? []).contains(where: { $0.id == id }) else { throw ProjectError.invalid("Furniture no longer exists.") }
            project.furniture?.removeAll { $0.id == id }
        case let .addLevel(level):
            guard !project.levels.contains(where: { $0.id == level.id }), !level.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  level.elevation.isFinite, abs(level.elevation) <= 1000 else { throw ProjectError.invalid("Enter a unique level with a valid name and elevation.") }
            project.additionalLevels = (project.additionalLevels ?? []) + [level]
        case let .updateLevel(level):
            guard level.id != Level.groundID, let index = project.additionalLevels?.firstIndex(where: { $0.id == level.id }),
                  !level.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, level.name.count <= 100,
                  level.elevation.isFinite, abs(level.elevation) <= 1000 else { throw ProjectError.invalid("Enter a valid name and elevation for an existing level.") }
            project.additionalLevels?[index] = level
        case let .deleteLevel(id):
            guard id != Level.groundID, (project.additionalLevels ?? []).contains(where: { $0.id == id }) else { throw ProjectError.invalid("This level cannot be deleted.") }
            guard project.walls(on: id).isEmpty, !(project.furniture ?? []).contains(where: { $0.levelID == id }) else { throw ProjectError.invalid("Remove the walls and furniture from this level before deleting it.") }
            project.additionalLevels?.removeAll { $0.id == id }
            project.roomLabels?.removeAll { $0.levelID == id }
        case let .renameRoom(label):
            let name = label.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, name.count <= 100,
                  project.detectedRooms(on: label.levelID).contains(where: { Set($0.wallIDs) == Set(label.wallIDs) }) else {
                throw ProjectError.invalid("Select a closed room and enter a name of at most 100 characters.")
            }
            var labels = project.roomLabels ?? []
            if let index = labels.firstIndex(where: { $0.levelID == label.levelID && Set($0.wallIDs) == Set(label.wallIDs) }) {
                guard labels[index].id == label.id else { throw ProjectError.invalid("Room identity does not match the existing room.") }
                labels[index].name = name
            } else {
                guard !labels.contains(where: { $0.id == label.id }) else { throw ProjectError.invalid("Room ID already exists.") }
                labels.append(RoomLabel(id: label.id, levelID: label.levelID, wallIDs: label.wallIDs, name: name))
            }
            project.roomLabels = labels
        case let .updateWall(id, length, height, thickness):
            guard let index = project.walls.firstIndex(where: { $0.id == id }) else { throw ProjectError.invalid("Wall no longer exists.") }
            guard length.isFinite, height.isFinite, thickness.isFinite, length >= 0.1, height >= 0.2, thickness >= 0.05, length <= 1000, height <= 100, thickness <= 10 else { throw ProjectError.invalid("Enter valid positive dimensions within the supported range.") }
            let original = project.walls[index]
            var wall = original
            guard wall.openings.allSatisfy({ $0.offset + $0.width / 2 <= length && $0.height + $0.sillHeight <= height }) else { throw ProjectError.invalid("The wall must contain its opening.") }
            if length != wall.length {
                let scale = length / wall.length
                wall.end = PlanPoint(x: wall.start.x + (wall.end.x - wall.start.x) * scale, y: wall.start.y + (wall.end.y - wall.start.y) * scale)
            }
            wall.height = height; wall.thickness = thickness
            var candidate = project
            candidate.walls[index] = wall
            var affected: Set<Int> = [index]
            if wall.end != original.end {
                let level = original.levelID ?? Level.groundID
                for other in candidate.walls.indices where other != index {
                    let neighbour = project.walls[other]
                    guard (neighbour.levelID ?? Level.groundID) == level else { continue }
                    if neighbour.start == original.end {
                        candidate.walls[other].start = wall.end
                        let lengthChange = candidate.walls[other].length - neighbour.length
                        for opening in candidate.walls[other].openings.indices {
                            candidate.walls[other].openings[opening].offset += lengthChange
                        }
                        affected.insert(other)
                    } else if neighbour.end == original.end {
                        candidate.walls[other].end = wall.end
                        affected.insert(other)
                    }
                }
            }
            try candidate.validate()
            try rejectNewUnjoinedIntersections(before: project, after: candidate, affected: affected)
            project = candidate
        case let .insertOpening(wallID, openingID, kind):
            guard let index = project.walls.firstIndex(where: { $0.id == wallID }) else { throw ProjectError.invalid("Wall no longer exists.") }
            let wall = project.walls[index]
            let width = kind == .window ? 1.2 : 0.9
            let height = kind == .window ? 1.4 : 2.1
            let sill = kind == .window ? 0.9 : 0.0
            guard wall.height >= height + sill, !project.walls.flatMap(\.openings).contains(where: { $0.id == openingID }),
                  let offset = availableOpeningOffset(width: width, in: wall) else {
                throw ProjectError.invalid("There is not enough clear space on this wall for the opening.")
            }
            project.walls[index].openings.append(Opening(id: openingID, kind: kind, offset: offset, width: width, height: height))
        case let .insertOpeningRecord(wallID, opening):
            guard let index = project.walls.firstIndex(where: { $0.id == wallID }) else { throw ProjectError.invalid("Wall no longer exists.") }
            var candidate = project
            candidate.walls[index].openings.append(opening)
            try candidate.validate()
            project = candidate
        case let .splitWall(wallID, distance, newWallID):
            guard let index = project.walls.firstIndex(where: { $0.id == wallID }) else { throw ProjectError.invalid("Wall no longer exists.") }
            let wall = project.walls[index]
            guard distance.isFinite, distance >= 0.1, wall.length - distance >= 0.1,
                  !project.walls.contains(where: { $0.id == newWallID }) else {
                throw ProjectError.invalid("Both resulting walls must be at least 0.1 m long and have unique IDs.")
            }
            guard wall.openings.allSatisfy({
                $0.offset + $0.width / 2 <= distance + 1e-9 || $0.offset - $0.width / 2 >= distance - 1e-9
            }) else { throw ProjectError.invalid("Move the opening before splitting through it.") }
            let fraction = distance / wall.length
            let junction = PlanPoint(x: wall.start.x + (wall.end.x - wall.start.x) * fraction,
                                     y: wall.start.y + (wall.end.y - wall.start.y) * fraction)
            var first = wall; first.end = junction
            first.openings = wall.openings.filter { $0.offset + $0.width / 2 <= distance + 1e-9 }
            var second = wall; second.id = newWallID; second.start = junction
            second.openings = wall.openings.filter { $0.offset - $0.width / 2 >= distance - 1e-9 }.map { opening in
                var adjusted = opening; adjusted.offset -= distance; return adjusted
            }
            project.walls[index] = first
            project.walls.insert(second, at: index + 1)
            // A split leaves the boundary unchanged, so preserve associated room identity.
            if var labels = project.roomLabels {
                for i in labels.indices where labels[i].wallIDs.contains(wallID) {
                    labels[i].wallIDs.append(newWallID)
                }
                project.roomLabels = labels
            }
        case let .setWallThickness(id, thickness):
            guard let wall = project.walls.first(where: { $0.id == id }) else { throw ProjectError.invalid("Wall no longer exists.") }
            try Operation.updateWall(id, length: wall.length, height: wall.height, thickness: thickness).apply(to: &project)
        case let .moveWall(id, dx, dy):
            guard let index = project.walls.firstIndex(where: { $0.id == id }) else { throw ProjectError.invalid("Wall no longer exists.") }
            guard dx.isFinite, dy.isFinite else { throw ProjectError.invalid("Invalid movement.") }
            var wall = project.walls[index]
            wall.start.x += dx; wall.start.y += dy; wall.end.x += dx; wall.end.y += dy
            guard wall.start.x.isFinite, wall.start.y.isFinite, wall.end.x.isFinite, wall.end.y.isFinite else { throw ProjectError.invalid("Invalid movement.") }
            project.walls[index] = wall
        case let .moveConnectedWall(id, dx, dy):
            guard let selected = project.walls.first(where: { $0.id == id }), dx.isFinite, dy.isFinite else {
                throw ProjectError.invalid("Select an existing wall and enter a valid movement.")
            }
            let level = selected.levelID ?? Level.groundID
            func translated(_ point: PlanPoint) -> PlanPoint { .init(x: point.x + dx, y: point.y + dy) }
            var candidate = project
            var affected = Set<Int>()
            for index in candidate.walls.indices {
                let wall = candidate.walls[index]
                guard (wall.levelID ?? Level.groundID) == level else { continue }
                let moveStart = wall.id == id || wall.start == selected.start || wall.start == selected.end
                let moveEnd = wall.id == id || wall.end == selected.start || wall.end == selected.end
                guard moveStart || moveEnd else { continue }
                affected.insert(index)
                if moveStart { candidate.walls[index].start = translated(wall.start) }
                if moveEnd { candidate.walls[index].end = translated(wall.end) }
                // If only the start moved, measure openings from the fixed end.
                if moveStart && !moveEnd {
                    let lengthChange = candidate.walls[index].length - wall.length
                    for opening in candidate.walls[index].openings.indices {
                        candidate.walls[index].openings[opening].offset += lengthChange
                    }
                }
            }
            try candidate.validate()
            try rejectNewUnjoinedIntersections(before: project, after: candidate, affected: affected)
            project = candidate
        case let .updateDoor(wallID, openingID, offset, width, height):
            guard let index = project.walls.firstIndex(where: { $0.id == wallID }),
                  let openingIndex = project.walls[index].openings.firstIndex(where: { $0.id == openingID }) else {
                throw ProjectError.invalid("Opening no longer exists.")
            }
            let wall = project.walls[index]
            guard offset.isFinite, width.isFinite, height.isFinite, width >= 0.3, height >= 0.3,
                  height + wall.openings[openingIndex].sillHeight <= wall.height, offset - width / 2 >= 0, offset + width / 2 <= wall.length else {
                throw ProjectError.invalid("The opening must fit within the wall and be at least 0.3 m wide and high.")
            }
            guard wall.openings.filter({ $0.id != openingID }).allSatisfy({
                offset + width / 2 <= $0.offset - $0.width / 2 + 1e-9 || offset - width / 2 >= $0.offset + $0.width / 2 - 1e-9
            }) else { throw ProjectError.invalid("Openings cannot overlap.") }
            project.walls[index].openings[openingIndex].offset = offset
            project.walls[index].openings[openingIndex].width = width
            project.walls[index].openings[openingIndex].height = height
        case let .configureOpening(wallID, openingID, offset, width, height, sill, hinge, swing):
            guard let index = project.walls.firstIndex(where: { $0.id == wallID }),
                  let openingIndex = project.walls[index].openings.firstIndex(where: { $0.id == openingID }) else {
                throw ProjectError.invalid("Opening no longer exists.")
            }
            let wall = project.walls[index]
            let isWindow = wall.openings[openingIndex].kind == .window
            guard offset.isFinite, width.isFinite, height.isFinite, sill.isFinite, sill >= 0,
                  (isWindow || sill == 0), width >= 0.3, height >= 0.3, height + sill <= wall.height,
                  offset - width / 2 >= 0, offset + width / 2 <= wall.length else {
                throw ProjectError.invalid("The opening dimensions and sill must fit within the wall.")
            }
            guard wall.openings.filter({ $0.id != openingID }).allSatisfy({
                offset + width / 2 <= $0.offset - $0.width / 2 + 1e-9 || offset - width / 2 >= $0.offset + $0.width / 2 - 1e-9
            }) else { throw ProjectError.invalid("Openings cannot overlap.") }
            var opening = wall.openings[openingIndex]
            opening.offset = offset; opening.width = width; opening.height = height
            opening.storedSillHeight = isWindow ? sill : nil
            opening.hinge = isWindow ? nil : hinge; opening.swing = isWindow ? nil : swing
            project.walls[index].openings[openingIndex] = opening
        case let .deleteDoor(wallID, openingID):
            guard let index = project.walls.firstIndex(where: { $0.id == wallID }),
                  project.walls[index].openings.contains(where: { $0.id == openingID }) else {
                throw ProjectError.invalid("Opening no longer exists.")
            }
            project.walls[index].openings.removeAll { $0.id == openingID }
        case let .deleteWall(id):
            guard project.walls.contains(where: { $0.id == id }) else { throw ProjectError.invalid("Wall no longer exists.") }
            project.walls.removeAll { $0.id == id }
            project.roomLabels?.removeAll { $0.wallIDs.contains(id) }
        }
    }
}

public extension Project {
    func validate() throws {
        guard formatVersion == 6 else { throw ProjectError.invalid("Unsupported project version \(formatVersion).") }
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, name.count <= 100 else { throw ProjectError.invalid("The project name is invalid.") }
        var ids = Set<UUID>([id])
        for level in levels {
            guard ids.insert(level.id).inserted, !level.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, level.name.count <= 100,
                  level.elevation.isFinite, abs(level.elevation) <= 1000 else { throw ProjectError.invalid("The file contains an invalid level.") }
        }
        let levelIDs = Set(levels.map(\.id))
        for wall in walls {
            guard levelIDs.contains(wall.levelID ?? Level.groundID), ids.insert(wall.id).inserted, wall.start.x.isFinite, wall.start.y.isFinite, wall.end.x.isFinite, wall.end.y.isFinite, wall.length >= 0.1, wall.length <= 1000, wall.height.isFinite, wall.height >= 0.2, wall.height <= 100, wall.thickness.isFinite, wall.thickness >= 0.05, wall.thickness <= 10 else { throw ProjectError.invalid("The file contains an invalid wall.") }
            let sortedOpenings = wall.openings.sorted { $0.offset < $1.offset }
            var previousEnd = 0.0
            for opening in sortedOpenings {
                guard opening.offset - opening.width / 2 >= previousEnd - 1e-9 else { throw ProjectError.invalid("The file contains overlapping openings.") }
                guard ids.insert(opening.id).inserted, opening.width.isFinite, opening.height.isFinite, opening.offset.isFinite, opening.width > 0, opening.height > 0, opening.sillHeight.isFinite, opening.sillHeight >= 0,
                      (opening.kind == .window || opening.storedSillHeight == nil),
                      (opening.kind != .window || (opening.hinge == nil && opening.swing == nil)), opening.height + opening.sillHeight <= wall.height, opening.offset - opening.width / 2 >= 0, opening.offset + opening.width / 2 <= wall.length else { throw ProjectError.invalid("The file contains an invalid opening.") }
                previousEnd = opening.offset + opening.width / 2
            }
        }
        for item in furniture ?? [] {
            guard ids.insert(item.id).inserted, levelIDs.contains(item.levelID), item.position.x.isFinite, item.position.y.isFinite,
                  item.width.isFinite, item.depth.isFinite, item.rotation.isFinite,
                  item.width >= 0.1, item.width <= 100, item.depth >= 0.1, item.depth <= 100 else {
                throw ProjectError.invalid("The file contains invalid furniture.")
            }
        }
        var roomKeys = Set<String>()
        for room in roomLabels ?? [] {
            let key = room.levelID.uuidString + room.wallIDs.map(\.uuidString).sorted().joined(separator: ",")
            guard ids.insert(room.id).inserted, roomKeys.insert(key).inserted, levelIDs.contains(room.levelID),
                  !room.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, room.name.count <= 100,
                  room.wallIDs.count >= 3, Set(room.wallIDs).count == room.wallIDs.count,
                  room.wallIDs.allSatisfy({ id in walls.contains { $0.id == id && ($0.levelID ?? Level.groundID) == room.levelID } }) else {
                throw ProjectError.invalid("The file contains an invalid room label.")
            }
        }
    }
}

/// A 90-degree schematic swing for a hinged door, in plan coordinates.
public func doorSwingArc(wall: Wall, opening: Opening, steps: Int = 12) -> [PlanPoint] {
    guard opening.kind != .window, wall.length >= 0.1, opening.width > 0, steps > 0 else { return [] }
    let dx = (wall.end.x - wall.start.x) / wall.length, dy = (wall.end.y - wall.start.y) / wall.length
    let atStart = opening.hinge != .end
    let hingeOffset = opening.offset + (atStart ? -opening.width / 2 : opening.width / 2)
    let hinge = PlanPoint(x: wall.start.x + dx * hingeOffset, y: wall.start.y + dy * hingeOffset)
    let along = atStart ? 1.0 : -1.0
    let side = opening.swing == .right ? -1.0 : 1.0
    return (0...steps).map { i in
        let angle = Double(i) * .pi / (2 * Double(steps))
        let x = along * dx * cos(angle) - side * dy * sin(angle)
        let y = along * dy * cos(angle) + side * dx * sin(angle)
        return PlanPoint(x: hinge.x + opening.width * x, y: hinge.y + opening.width * y)
    }
}

/// Place the first opening centrally; later openings use the first available gap.
public func availableOpeningOffset(width: Double, in wall: Wall) -> Double? {
    guard width.isFinite, width > 0 else { return nil }
    let margin = 0.1
    let sorted = wall.openings.sorted { $0.offset < $1.offset }
    if sorted.isEmpty { return wall.length >= width + margin * 2 ? wall.length / 2 : nil }
    var start = margin
    for opening in sorted {
        let end = opening.offset - opening.width / 2
        if end - start >= width + margin - 1e-9 { return start + width / 2 }
        start = max(start, opening.offset + opening.width / 2 + margin)
    }
    return wall.length - margin - start >= width - 1e-9 ? start + width / 2 : nil
}

// Snap only to existing endpoints; a screen-space tolerance is converted to metres by the caller.
public func snappedEndpoint(_ point: PlanPoint, walls: [Wall], tolerance: Double) -> PlanPoint {
    endpointSnapCandidate(point, walls: walls, tolerance: tolerance) ?? point
}

/// Returns a candidate even when the pointer already exactly equals the endpoint.
public func endpointSnapCandidate(_ point: PlanPoint, walls: [Wall], tolerance: Double) -> PlanPoint? {
    guard tolerance.isFinite, tolerance > 0 else { return nil }
    let candidates = walls.flatMap { [$0.start, $0.end] }
    guard let nearest = candidates.min(by: { point.distance(to: $0) < point.distance(to: $1) }),
          point.distance(to: nearest) <= tolerance else { return nil }
    return nearest
}

/// Nearest grid intersection within the given plan-space tolerance.
public func gridSnapCandidate(_ point: PlanPoint, spacing: Double, tolerance: Double) -> PlanPoint? {
    guard point.x.isFinite, point.y.isFinite, spacing.isFinite, spacing > 0, tolerance.isFinite, tolerance > 0 else { return nil }
    let x = (point.x / spacing).rounded() * spacing
    let y = (point.y / spacing).rounded() * spacing
    guard x.isFinite, y.isFinite else { return nil }
    let candidate = PlanPoint(x: x, y: y)
    return point.distance(to: candidate) <= tolerance ? candidate : nil
}

/// An endpoint snap takes precedence over an orthogonal alignment.
public func drawingEndpoint(_ point: PlanPoint, from start: PlanPoint, walls: [Wall], tolerance: Double,
                            snapping: Bool, orthogonal: Bool, gridSpacing: Double? = nil) -> PlanPoint {
    if snapping, let candidate = endpointSnapCandidate(point, walls: walls, tolerance: tolerance) { return candidate }
    let gridPoint = snapping ? gridSpacing.flatMap { gridSnapCandidate(point, spacing: $0, tolerance: tolerance) } ?? point : point
    return orthogonal ? orthogonalSnap(gridPoint, from: start, tolerance: tolerance) : gridPoint
}

/// Align a point horizontally or vertically when close to either axis.
public func orthogonalSnap(_ point: PlanPoint, from start: PlanPoint, tolerance: Double) -> PlanPoint {
    guard tolerance.isFinite, tolerance > 0 else { return point }
    let dx = abs(point.x - start.x), dy = abs(point.y - start.y)
    if dy <= tolerance && dy <= dx { return PlanPoint(x: point.x, y: start.y) }
    if dx <= tolerance { return PlanPoint(x: start.x, y: point.y) }
    return point
}

/// Derived centre-line area for a bounded face of an exactly joined wall graph.
/// This is a plan aid, not a finished floor-area or construction measurement.
public struct DetectedRoom: Equatable {
    public var boundary: [PlanPoint]
    public var wallIDs: [UUID]
    public var area: Double
    public var labelPosition: PlanPoint
}

public extension Project {
    func detectedRooms(on levelID: UUID = Level.groundID) -> [DetectedRoom] {
        let walls = self.walls(on: levelID)
        // Never invent boundaries at crossings or T-junctions that have not been split.
        for i in walls.indices {
            for j in walls.indices where j > i {
                if hasUnjoinedIntersection(walls[i], walls[j]) { return [] }
            }
        }
        struct Vertex: Hashable {
            let x: Double
            let y: Double
            init(_ point: PlanPoint) { x = point.x; y = point.y }
            var point: PlanPoint { PlanPoint(x: x, y: y) }
        }
        struct Edge: Hashable {
            let index: Int
            let forward: Bool
            var twin: Edge { Edge(index: index, forward: !forward) }
        }
        func from(_ edge: Edge) -> Vertex { Vertex(edge.forward ? walls[edge.index].start : walls[edge.index].end) }
        func to(_ edge: Edge) -> Vertex { Vertex(edge.forward ? walls[edge.index].end : walls[edge.index].start) }
        var adjacency: [Vertex: [Edge]] = [:]
        for i in walls.indices {
            for edge in [Edge(index: i, forward: true), Edge(index: i, forward: false)] {
                adjacency[from(edge), default: []].append(edge)
            }
        }
        for vertex in Array(adjacency.keys) {
            adjacency[vertex]?.sort { a, b in
                let pa = to(a), pb = to(b)
                return atan2(pa.y - vertex.y, pa.x - vertex.x) < atan2(pb.y - vertex.y, pb.x - vertex.x)
            }
        }
        // Suppress components with open ends; they cannot unambiguously define closed rooms.
        var checked = Set<Int>(), invalidWalls = Set<Int>()
        for i in walls.indices where !checked.contains(i) {
            var pending = [i], component = Set<Int>(), hasOpenEnd = false
            while let next = pending.popLast() {
                guard checked.insert(next).inserted else { continue }
                component.insert(next)
                for vertex in [Vertex(walls[next].start), Vertex(walls[next].end)] {
                    let edges = adjacency[vertex] ?? []
                    if edges.count < 2 { hasOpenEnd = true }
                    pending.append(contentsOf: edges.map(\.index).filter { !checked.contains($0) })
                }
            }
            if hasOpenEnd { invalidWalls.formUnion(component) }
        }
        var visited = Set<Edge>(), rooms: [DetectedRoom] = []
        for i in walls.indices where !invalidWalls.contains(i) {
            for initial in [Edge(index: i, forward: true), Edge(index: i, forward: false)] where !visited.contains(initial) {
                var edge = initial, points: [PlanPoint] = [], boundaryIDs = Set<UUID>()
                var closed = false
                for _ in 0...(walls.count * 2) {
                    guard visited.insert(edge).inserted else { break }
                    points.append(from(edge).point); boundaryIDs.insert(walls[edge.index].id)
                    let destination = to(edge)
                    guard let outgoing = adjacency[destination], let reverseIndex = outgoing.firstIndex(of: edge.twin), !outgoing.isEmpty else { break }
                    edge = outgoing[(reverseIndex + outgoing.count - 1) % outgoing.count]
                    if edge == initial { closed = true; break }
                }
                guard closed, points.count >= 3, isSimplePolygon(points) else { continue }
                // Translate before applying the shoelace formula: multiplying large
                // world coordinates loses the small differences that define a room.
                let origin = points[0]
                var twiceArea = 0.0, cx = 0.0, cy = 0.0
                for index in points.indices {
                    let a = points[index], b = points[(index + 1) % points.count]
                    let ax = a.x - origin.x, ay = a.y - origin.y
                    let bx = b.x - origin.x, by = b.y - origin.y
                    let cross = ax * by - bx * ay
                    twiceArea += cross; cx += (ax + bx) * cross; cy += (ay + by) * cross
                }
                // The outer face has negative winding; only bounded faces are rooms.
                guard twiceArea > 0.000001 else { continue }
                rooms.append(DetectedRoom(boundary: points, wallIDs: boundaryIDs.sorted { $0.uuidString < $1.uuidString }, area: twiceArea / 2,
                                          labelPosition: PlanPoint(x: origin.x + cx / (3 * twiceArea), y: origin.y + cy / (3 * twiceArea))))
            }
        }
        // Holes and nested disconnected loops need a richer topology model. Avoid
        // reporting overlapping areas until holes can be represented correctly.
        func contains(_ point: PlanPoint, polygon: [PlanPoint]) -> Bool {
            var inside = false, previous = polygon.count - 1
            for i in polygon.indices {
                let a = polygon[i], b = polygon[previous]
                let cross = (b.x-a.x)*(point.y-a.y) - (b.y-a.y)*(point.x-a.x)
                if abs(cross) < 1e-9 && point.x >= min(a.x,b.x)-1e-9 && point.x <= max(a.x,b.x)+1e-9 && point.y >= min(a.y,b.y)-1e-9 && point.y <= max(a.y,b.y)+1e-9 { return false }
                if (a.y > point.y) != (b.y > point.y) && point.x < (b.x-a.x) * (point.y-a.y) / (b.y-a.y) + a.x { inside.toggle() }
                previous = i
            }
            return inside
        }
        return rooms.enumerated().filter { i, room in
            !rooms.enumerated().contains { j, other in
                i != j && (room.boundary.contains { contains($0, polygon: other.boundary) } || other.boundary.contains { contains($0, polygon: room.boundary) })
            }
        }.map(\.element)
    }
}

/// Existing ambiguous intersections may be repaired, but edits cannot add new ones.
private func rejectNewUnjoinedIntersections(before: Project, after: Project, affected: Set<Int>) throws {
    for i in after.walls.indices {
        for j in after.walls.indices where j > i && (affected.contains(i) || affected.contains(j)) {
            let a = after.walls[i], b = after.walls[j]
            guard (a.levelID ?? Level.groundID) == (b.levelID ?? Level.groundID) else { continue }
            if hasUnjoinedIntersection(a, b) && !hasUnjoinedIntersection(before.walls[i], before.walls[j]) {
                throw ProjectError.invalid("This edit would create an unsplit wall crossing or overlap.")
            }
        }
    }
}

/// Returns true for crossings, overlapping segments and unsplit T-junctions.
private func hasUnjoinedIntersection(_ first: Wall, _ second: Wall) -> Bool {
    let a = first.start, b = first.end, c = second.start, d = second.end
    func cross(_ p: PlanPoint, _ q: PlanPoint, _ r: PlanPoint) -> Double { (q.x-p.x)*(r.y-p.y) - (q.y-p.y)*(r.x-p.x) }
    func on(_ p: PlanPoint, _ q: PlanPoint, _ r: PlanPoint) -> Bool {
        r.x >= min(p.x,q.x)-1e-9 && r.x <= max(p.x,q.x)+1e-9 && r.y >= min(p.y,q.y)-1e-9 && r.y <= max(p.y,q.y)+1e-9
    }
    let shared = [a,b].first { $0 == c || $0 == d }
    let o1 = cross(a,b,c), o2 = cross(a,b,d), o3 = cross(c,d,a), o4 = cross(c,d,b)
    if let shared {
        // Collinear edges pointing in the same direction overlap, even at a shared end.
        if abs(o1) < 1e-9 && abs(o2) < 1e-9 {
            let p = a == shared ? b : a, q = c == shared ? d : c
            return (p.x-shared.x)*(q.x-shared.x) + (p.y-shared.y)*(q.y-shared.y) > 0
        }
        return false
    }
    if abs(o1) < 1e-9 && on(a,b,c) { return true }
    if abs(o2) < 1e-9 && on(a,b,d) { return true }
    if abs(o3) < 1e-9 && on(c,d,a) { return true }
    if abs(o4) < 1e-9 && on(c,d,b) { return true }
    return (o1 > 0) != (o2 > 0) && (o3 > 0) != (o4 > 0)
}

private func isSimplePolygon(_ points: [PlanPoint]) -> Bool {
    func orientation(_ a: PlanPoint, _ b: PlanPoint, _ c: PlanPoint) -> Double {
        (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
    }
    func onSegment(_ a: PlanPoint, _ b: PlanPoint, _ p: PlanPoint) -> Bool {
        p.x >= min(a.x, b.x) - 1e-9 && p.x <= max(a.x, b.x) + 1e-9 &&
        p.y >= min(a.y, b.y) - 1e-9 && p.y <= max(a.y, b.y) + 1e-9
    }
    func intersects(_ a: PlanPoint, _ b: PlanPoint, _ c: PlanPoint, _ d: PlanPoint) -> Bool {
        let o1 = orientation(a, b, c), o2 = orientation(a, b, d)
        let o3 = orientation(c, d, a), o4 = orientation(c, d, b)
        if abs(o1) < 1e-9 && onSegment(a, b, c) { return true }
        if abs(o2) < 1e-9 && onSegment(a, b, d) { return true }
        if abs(o3) < 1e-9 && onSegment(c, d, a) { return true }
        if abs(o4) < 1e-9 && onSegment(c, d, b) { return true }
        return (o1 > 0) != (o2 > 0) && (o3 > 0) != (o4 > 0)
    }
    for i in points.indices {
        for j in points.indices where j > i {
            if j == i + 1 || (i == 0 && j == points.count - 1) { continue }
            if intersects(points[i], points[(i + 1) % points.count], points[j], points[(j + 1) % points.count]) { return false }
        }
    }
    return true
}

/// The persistence boundary rejects unsupported versions and invalid data before use.
public enum ProjectCodec {
    public static func decode(_ data: Data) throws -> Project {
        try decodeWithMigration(data).project
    }
    /// Callers opening a user file should prompt for a save when migration occurred.
    public static func decodeWithMigration(_ data: Data) throws -> (project: Project, wasMigrated: Bool) {
        var project = try JSONDecoder().decode(Project.self, from: data)
        try rejectUnsupportedFields(in: data)
        let migrated = (1...5).contains(project.formatVersion)
        if migrated { project.formatVersion = 6 }
        try project.validate()
        return (project, migrated)
    }
    public static func encode(_ project: Project) throws -> Data {
        try project.validate()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(project)
    }

    /// Codable ignores unknown keys by default. Reject them so a subsequent
    /// export cannot silently erase data from a project produced elsewhere.
    private static func rejectUnsupportedFields(in data: Data) throws {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ProjectError.invalid("The project file must contain an object.")
        }
        func check(_ object: [String: Any], _ allowed: Set<String>, _ path: String) throws {
            let extra = Set(object.keys).subtracting(allowed).sorted()
            guard extra.isEmpty else { throw ProjectError.invalid("Unsupported project fields at \(path): \(extra.joined(separator: ", ")). The file was not opened.") }
        }
        func point(_ value: Any?, _ path: String) throws {
            if let object = value as? [String: Any] { try check(object, ["x", "y"], path) }
        }
        try check(root, ["id", "formatVersion", "name", "walls", "additionalLevels", "roomLabels", "furniture"], "project")
        for (index, wall) in (root["walls"] as? [[String: Any]] ?? []).enumerated() {
            let path = "walls[\(index)]"
            try check(wall, ["id", "start", "end", "levelID", "height", "thickness", "openings"], path)
            try point(wall["start"], "\(path).start")
            try point(wall["end"], "\(path).end")
            for (openingIndex, opening) in (wall["openings"] as? [[String: Any]] ?? []).enumerated() {
                try check(opening, ["id", "kind", "storedSillHeight", "hinge", "swing", "offset", "width", "height"], "\(path).openings[\(openingIndex)]")
            }
        }
        for (index, level) in (root["additionalLevels"] as? [[String: Any]] ?? []).enumerated() {
            try check(level, ["id", "name", "elevation"], "additionalLevels[\(index)]")
        }
        for (index, room) in (root["roomLabels"] as? [[String: Any]] ?? []).enumerated() {
            try check(room, ["id", "levelID", "wallIDs", "name"], "roomLabels[\(index)]")
        }
        for (index, item) in (root["furniture"] as? [[String: Any]] ?? []).enumerated() {
            let path = "furniture[\(index)]"
            try check(item, ["id", "levelID", "kind", "position", "width", "depth", "rotation"], path)
            try point(item["position"], "\(path).position")
        }
    }
}

/// A local crash-recovery draft. Explicit exports remain separate user-owned files.
public struct ProjectDraftStore {
    public init(url: URL) { self.url = url }
    public let url: URL
    public func load() throws -> Project? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try ProjectCodec.decode(Data(contentsOf: url))
    }
    public func save(_ project: Project) throws {
        let data = try ProjectCodec.encode(project)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}

/// Tracks recovery bytes and coordinates writes between cooperating sessions.
public struct ProjectDraftSession {
    public enum Conflict: LocalizedError {
        case changedExternally
        case writeInProgress
        public var errorDescription: String? {
            switch self {
            case .changedExternally: return "The recovery draft changed in another session."
            case .writeInProgress: return "Another session is saving the recovery draft."
            }
        }
    }
    public let url: URL
    public private(set) var recoveredProject: Project?
    private var expectedData: Data?

    public init(url: URL) throws {
        self.url = url
        let data = try Self.readIfPresent(url)
        self.expectedData = data
        self.recoveredProject = try data.map { try ProjectCodec.decode($0) }
    }
    public mutating func save(_ project: Project) throws {
        let data = try ProjectCodec.encode(project)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Lock a stable sidecar rather than the draft itself: atomic replacement
        // changes the draft's inode. Nonblocking avoids freezing the UI.
        let lockURL = url.appendingPathExtension("lock")
        let descriptor = open(lockURL.path, O_CREAT | O_RDWR, mode_t(0o600))
        guard descriptor >= 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        defer { close(descriptor) }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            if errno == EWOULDBLOCK || errno == EAGAIN { throw Conflict.writeInProgress }
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        defer { flock(descriptor, LOCK_UN) }
        guard try Self.readIfPresent(url) == expectedData else { throw Conflict.changedExternally }
        try data.write(to: url, options: .atomic)
        expectedData = data
    }
    private static func readIfPresent(_ url: URL) throws -> Data? {
        do { return try Data(contentsOf: url) }
        catch let error as NSError where error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoSuchFileError { return nil }
    }
}

/// Validated, transactional command execution shared by app and future adapters.
public struct ProjectHistory {
    public private(set) var project: Project
    private var undoStack: [Project] = []
    private var redoStack: [Project] = []
    /// Bounds the number of full project snapshots retained in each direction.
    public let historyLimit: Int
    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }
    public init(project: Project = Project(), historyLimit: Int = 100) {
        self.project = project
        self.historyLimit = max(0, historyLimit)
    }
    private mutating func recordUndo(_ snapshot: Project) {
        guard historyLimit > 0 else { return }
        undoStack.append(snapshot)
        if undoStack.count > historyLimit { undoStack.removeFirst(undoStack.count - historyLimit) }
    }
    public mutating func perform(_ operation: Operation) throws {
        var next = project
        try operation.apply(to: &next)
        try next.validate()
        guard next != project else { return }
        recordUndo(project)
        redoStack.removeAll()
        project = next
    }
    /// A whole proposal is validated before it is committed as one undo step.
    public mutating func performBatch(_ operations: [Operation]) throws {
        var next = project
        for operation in operations { try operation.apply(to: &next); try next.validate() }
        guard next != project else { return }
        recordUndo(project); redoStack.removeAll(); project = next
    }
    public mutating func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(project); project = previous
    }
    public mutating func redo() {
        guard let next = redoStack.popLast() else { return }
        recordUndo(project); project = next
    }
}

/// A compact, provider-neutral summary for targeted tools; no AI service is required.
public struct ProjectSummary: Codable, Equatable {
    public var wallCount: Int
    public var doorCount: Int
    public var windowCount: Int
    public var detectedRoomCount: Int
    public init(project: Project) {
        wallCount = project.walls.count
        let openings = project.walls.flatMap(\.openings)
        doorCount = openings.filter { $0.kind != .window }.count
        windowCount = openings.filter { $0.kind == .window }.count
        detectedRoomCount = project.levels.reduce(0) { $0 + project.detectedRooms(on: $1.id).count }
    }
}

/// Small deterministic tools for a future assistant or a local editor workflow.
public enum ProjectTools {
    public static func walls(on levelID: UUID, in project: Project) throws -> [Wall] {
        guard project.levels.contains(where: { $0.id == levelID }) else { throw ProjectError.invalid("Level no longer exists.") }
        return project.walls(on: levelID)
    }
    /// Resolve a saved label only while its wall set still describes one detected face.
    public static func walls(forRoomLabelID labelID: UUID, in project: Project) throws -> [Wall] {
        try project.validate()
        guard let label = project.roomLabels?.first(where: { $0.id == labelID }) else {
            throw ProjectError.invalid("Room label no longer exists.")
        }
        let matches = project.detectedRooms(on: label.levelID).filter { Set($0.wallIDs) == Set(label.wallIDs) }
        guard matches.count == 1, let room = matches.first else {
            throw ProjectError.invalid("The saved room no longer matches a detected face.")
        }
        let ids = Set(room.wallIDs)
        return project.walls(on: label.levelID).filter { ids.contains($0.id) }
    }
    /// Preview never changes the input. Applying the same proposal to the same
    /// starting project produces the same result because entity IDs are in commands.
    public static func preview(_ operations: [Operation], on project: Project) throws -> Project {
        try project.validate()
        var history = ProjectHistory(project: project)
        try history.performBatch(operations)
        return history.project
    }
}

/// A deliberately modest, single-room sample, not a complete or buildable house design.
public enum StudioHouseExample {
    public static func make() throws -> Project {
        var history = ProjectHistory()
        try history.perform(.renameProject("Studio House Example"))
        let corners = [PlanPoint(x: 0, y: 0), PlanPoint(x: 8, y: 0), PlanPoint(x: 8, y: 6), PlanPoint(x: 0, y: 6)]
        for i in corners.indices { try history.perform(.addWall(corners[i], corners[(i + 1) % corners.count])) }
        let walls = history.project.walls
        try history.perform(.addDoor(walls[0].id))
        try history.perform(.addWindow(walls[2].id))
        try history.perform(.addFurniture(Furniture.make(.sofa, at: PlanPoint(x: 2, y: 2), levelID: Level.groundID)))
        try history.perform(.addFurniture(Furniture.make(.table, at: PlanPoint(x: 5.2, y: 3.5), levelID: Level.groundID)))
        let room = try history.project.detectedRooms().first.unwrap(or: "The example room could not be detected.")
        try history.perform(.renameRoom(RoomLabel(id: UUID(), levelID: Level.groundID, wallIDs: room.wallIDs, name: "Studio")))
        return history.project
    }
}
private extension Optional {
    func unwrap(or message: String) throws -> Wrapped {
        guard let value = self else { throw ProjectError.invalid(message) }
        return value
    }
}

/// Small two-room illustration; dimensions are centre-line, not a finished design.
public enum TwoRoomHouseExample {
    public static func make() throws -> Project {
        var history = ProjectHistory()
        try history.perform(.renameProject("Two Room House Example"))
        let segments: [(PlanPoint, PlanPoint)] = [
            (.init(x: 0, y: 0), .init(x: 4, y: 0)), (.init(x: 4, y: 0), .init(x: 8, y: 0)),
            (.init(x: 8, y: 0), .init(x: 8, y: 6)), (.init(x: 8, y: 6), .init(x: 4, y: 6)),
            (.init(x: 4, y: 6), .init(x: 0, y: 6)), (.init(x: 0, y: 6), .init(x: 0, y: 0)),
            (.init(x: 4, y: 0), .init(x: 4, y: 6))
        ]
        for (start, end) in segments { try history.perform(.addWall(start, end)) }
        let walls = history.project.walls
        try history.perform(.addDoor(walls[0].id))
        try history.perform(.addDoor(walls[6].id))
        try history.perform(.addWindow(walls[3].id))
        try history.perform(.addFurniture(Furniture.make(.sofa, at: .init(x: 2, y: 1.3), levelID: Level.groundID)))
        try history.perform(.addFurniture(Furniture.make(.table, at: .init(x: 6, y: 4.7), levelID: Level.groundID)))
        let rooms = history.project.detectedRooms().sorted { $0.labelPosition.x < $1.labelPosition.x }
        guard rooms.count == 2 else { throw ProjectError.invalid("The example rooms could not be detected.") }
        for (index, room) in rooms.enumerated() {
            try history.perform(.renameRoom(RoomLabel(id: UUID(), levelID: Level.groundID, wallIDs: room.wallIDs, name: index == 0 ? "Living" : "Bedroom")))
        }
        return history.project
    }
}

/// Four named faces for exercising connected-room tools; not a habitable house design.
public enum FourRoomHouseExample {
    public static func make() throws -> Project {
        var history = ProjectHistory()
        try history.perform(.renameProject("Four Room House Example"))
        let xs = [0.0, 4.0, 8.0], ys = [0.0, 3.0, 6.0]
        for y in ys {
            for i in 0..<2 { try history.perform(.addWall(.init(x: xs[i], y: y), .init(x: xs[i+1], y: y))) }
        }
        for x in xs {
            for i in 0..<2 { try history.perform(.addWall(.init(x: x, y: ys[i]), .init(x: x, y: ys[i+1]))) }
        }
        let walls = history.project.walls
        // Exterior entrance and three interior doors make a connected circulation graph.
        for index in [0, 2, 3, 8] { try history.perform(.addDoor(walls[index].id)) }
        for index in [4, 5] { try history.perform(.addWindow(walls[index].id)) }
        try history.perform(.addFurniture(Furniture.make(.table, at: .init(x: 6, y: 1), levelID: Level.groundID)))
        let rooms = history.project.detectedRooms()
        guard rooms.count == 4 else { throw ProjectError.invalid("The four example rooms could not be detected.") }
        for room in rooms {
            let name: String
            if room.labelPosition.y < 3 { name = room.labelPosition.x < 4 ? "Living" : "Kitchen" }
            else { name = room.labelPosition.x < 4 ? "Bedroom" : "Bathroom" }
            try history.perform(.renameRoom(RoomLabel(id: UUID(), levelID: Level.groundID, wallIDs: room.wallIDs, name: name)))
        }
        return history.project
    }
}
