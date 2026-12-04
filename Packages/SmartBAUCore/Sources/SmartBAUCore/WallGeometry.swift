import Foundation

/// A rectangular part of a straight wall in wall-local metres.
public struct WallSolidSegment: Equatable {
    public let start: Double
    public let end: Double
    public let bottom: Double
    public let top: Double
    public init(start: Double, end: Double, bottom: Double, top: Double) {
        self.start = start; self.end = end; self.bottom = bottom; self.top = top
    }
}

/// Derived wall parts for rendering; input must come from a validated project.
/// Joined-wall trimming and detailed opening frames are deliberately not modeled.
public enum WallGeometry {
    public static func segments(for wall: Wall) -> [WallSolidSegment] {
        var result: [WallSolidSegment] = []
        func append(_ start: Double, _ end: Double, _ bottom: Double, _ top: Double) {
            if end > start && top > bottom {
                result.append(WallSolidSegment(start: start, end: end, bottom: bottom, top: top))
            }
        }
        var cursor = 0.0
        for opening in wall.openings.sorted(by: { $0.offset < $1.offset }) {
            let start = opening.offset - opening.width / 2
            let end = opening.offset + opening.width / 2
            append(cursor, start, 0, wall.height)
            append(start, end, 0, opening.sillHeight)
            append(start, end, opening.sillHeight + opening.height, wall.height)
            cursor = end
        }
        append(cursor, wall.length, 0, wall.height)
        return result
    }
}
