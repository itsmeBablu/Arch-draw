import Foundation

/// A unique wall hit and its projected centre-line position, in metres.
public struct WallHit: Equatable {
    public let wallID: UUID
    public let offset: Double
    public let distance: Double
}

/// Returns nil for misses or ties, so a junction cannot silently choose a host.
public func uniqueWallHit(at point: PlanPoint, walls: [Wall], tolerance: Double) -> WallHit? {
    guard point.x.isFinite, point.y.isFinite, tolerance.isFinite, tolerance > 0 else { return nil }
    var candidates: [WallHit] = []
    for wall in walls {
        let dx = wall.end.x - wall.start.x, dy = wall.end.y - wall.start.y
        let length = hypot(dx, dy)
        guard length.isFinite, length >= 0.1 else { continue }
        let ux = dx / length, uy = dy / length
        let offset = (point.x - wall.start.x) * ux + (point.y - wall.start.y) * uy
        guard offset >= 0, offset <= length else { continue }
        let distance = hypot(point.x - (wall.start.x + ux * offset), point.y - (wall.start.y + uy * offset))
        if distance.isFinite && distance <= tolerance { candidates.append(WallHit(wallID: wall.id, offset: offset, distance: distance)) }
    }
    candidates.sort { $0.distance < $1.distance }
    guard let first = candidates.first else { return nil }
    if candidates.count > 1 && abs(candidates[1].distance - first.distance) <= 1e-8 { return nil }
    return first
}

public extension Operation {
    /// Constructs a replayable placement; the stored opening includes its stable ID and dimensions.
    static func placeOpening(wallID: UUID, kind: OpeningKind, offset: Double) -> Self {
        let width = kind == .window ? 1.2 : 0.9
        let height = kind == .window ? 1.4 : 2.1
        return .insertOpeningRecord(wallID: wallID, opening: Opening(kind: kind, offset: offset, width: width, height: height))
    }
}
