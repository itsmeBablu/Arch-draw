import Foundation

/// A schematic, single-level 2D AutoCAD 2000 DXF in metres, not a BIM export.
public enum PlanDXF {
    public static func export(project: Project, levelID: UUID) throws -> Data {
        try project.validate()
        guard project.levels.contains(where: { $0.id == levelID }) else { throw ProjectError.invalid("Level no longer exists.") }
        let walls = project.walls(on: levelID)
        guard !walls.isEmpty else { throw ProjectError.invalid("Add walls to this level before exporting a plan.") }
        func number(_ value: Double) -> String { String(format: "%.8f", locale: Locale(identifier: "en_US_POSIX"), value) }
        var dxf = "0\nSECTION\n2\nHEADER\n9\n$ACADVER\n1\nAC1015\n9\n$INSUNITS\n70\n6\n9\n$MEASUREMENT\n70\n1\n0\nENDSEC\n"
        dxf += "0\nSECTION\n2\nTABLES\n0\nTABLE\n2\nLAYER\n5\n20\n70\n5\n"
        for (layer, color) in [("0", 7), ("WALLS", 7), ("DOORS", 3), ("WINDOWS", 5), ("FURNITURE", 6)] {
            dxf += "0\nLAYER\n2\n\(layer)\n70\n0\n62\n\(color)\n6\nCONTINUOUS\n"
        }
        dxf += "0\nENDTAB\n0\nENDSEC\n0\nSECTION\n2\nENTITIES\n"
        func line(_ a: PlanPoint, _ b: PlanPoint, layer: String) -> String {
            "0\nLINE\n8\n\(layer)\n10\n\(number(a.x))\n20\n\(number(a.y))\n30\n0.0\n11\n\(number(b.x))\n21\n\(number(b.y))\n31\n0.0\n"
        }
        for wall in walls {
            let dx = (wall.end.x - wall.start.x) / wall.length, dy = (wall.end.y - wall.start.y) / wall.length
            func point(_ distance: Double, _ side: Double = 0) -> PlanPoint {
                .init(x: wall.start.x + dx * distance - dy * side, y: wall.start.y + dy * distance + dx * side)
            }
            func rectangle(_ start: Double, _ end: Double) -> String {
                let half = wall.thickness / 2
                let corners = [point(start, half), point(end, half), point(end, -half), point(start, -half)]
                return corners.indices.map { line(corners[$0], corners[($0 + 1) % corners.count], layer: "WALLS") }.joined()
            }
            var previous = 0.0
            for opening in wall.openings.sorted(by: { $0.offset < $1.offset }) {
                let start = opening.offset - opening.width / 2, end = opening.offset + opening.width / 2
                if start > previous { dxf += rectangle(previous, start) }
                dxf += line(point(start), point(end), layer: opening.kind == .window ? "WINDOWS" : "DOORS")
                if opening.kind != .window {
                    // DXF ARC is counterclockwise in plan coordinates. Reverse the
                    // angle endpoints for a clockwise model swing; the geometry is
                    // identical even though the direction of the arc is not encoded.
                    let hinge = point(opening.hinge == .end ? end : start)
                    let swing = doorSwingArc(wall: wall, opening: opening, steps: 1)
                    if let closed = swing.first, let open = swing.last {
                        func angle(_ point: PlanPoint) -> Double {
                            let degrees = atan2(point.y - hinge.y, point.x - hinge.x) * 180 / .pi
                            return degrees < 0 ? degrees + 360 : degrees
                        }
                        let closedAngle = angle(closed), openAngle = angle(open)
                        let cross = (closed.x - hinge.x) * (open.y - hinge.y) - (closed.y - hinge.y) * (open.x - hinge.x)
                        let startAngle = cross >= 0 ? closedAngle : openAngle
                        let endAngle = cross >= 0 ? openAngle : closedAngle
                        dxf += line(hinge, open, layer: "DOORS")
                        dxf += "0\nARC\n8\nDOORS\n10\n\(number(hinge.x))\n20\n\(number(hinge.y))\n30\n0.0\n40\n\(number(opening.width))\n50\n\(number(startAngle))\n51\n\(number(endAngle))\n"
                    }
                }
                previous = end
            }
            if previous < wall.length { dxf += rectangle(previous, wall.length) }
        }
        for item in (project.furniture ?? []).filter({ $0.levelID == levelID }) {
            let corners = item.footprint
            for index in corners.indices {
                dxf += line(corners[index], corners[(index + 1) % corners.count], layer: "FURNITURE")
            }
        }
        dxf += "0\nENDSEC\n0\nEOF\n"
        return Data(dxf.utf8)
    }
}
