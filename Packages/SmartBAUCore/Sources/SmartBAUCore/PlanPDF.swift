import Foundation

/// A deliberately limited vector plan: one level, A4 landscape, 1:100.
/// Printed dimensions are only to scale when the viewer prints at actual size.
public enum PlanPDF {
    public static let scale = 100.0
    public static let pointsPerMetre = 72.0 / 0.0254 / scale
    public static let pageWidth = 841.8898
    public static let pageHeight = 595.2756

    public static func export(project: Project, levelID: UUID) throws -> Data {
        try project.validate()
        guard let level = project.levels.first(where: { $0.id == levelID }) else { throw ProjectError.invalid("Level no longer exists.") }
        let walls = project.walls(on: levelID)
        guard !walls.isEmpty else { throw ProjectError.invalid("Add walls to this level before exporting a plan.") }
        let furniture = (project.furniture ?? []).filter { $0.levelID == levelID }
        let swingPoints = walls.flatMap { wall in
            wall.openings.filter { $0.kind != .window }.flatMap { doorSwingArc(wall: wall, opening: $0, steps: 24) }
        }
        let points = furniture.flatMap(\.footprint) + swingPoints
        // Include wall thickness, furniture and the rendered swing polylines. Never rescale to fit.
        let minX = min(walls.map { min($0.start.x, $0.end.x) - $0.thickness / 2 }.min()!, points.map(\.x).min() ?? .infinity)
        let maxX = max(walls.map { max($0.start.x, $0.end.x) + $0.thickness / 2 }.max()!, points.map(\.x).max() ?? -.infinity)
        let minY = min(walls.map { min($0.start.y, $0.end.y) - $0.thickness / 2 }.min()!, points.map(\.y).min() ?? .infinity)
        let maxY = max(walls.map { max($0.start.y, $0.end.y) + $0.thickness / 2 }.max()!, points.map(\.y).max() ?? -.infinity)
        let margin = 36.0, topSpace = 100.0
        guard (maxX - minX) * pointsPerMetre <= pageWidth - 2 * margin,
              (maxY - minY) * pointsPerMetre <= pageHeight - margin - topSpace else {
            throw ProjectError.invalid("This level does not fit on A4 landscape at 1:100.")
        }
        func number(_ value: Double) -> String { String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), value) }
        func x(_ value: Double) -> Double { margin + (value - minX) * pointsPerMetre }
        func y(_ value: Double) -> Double { pageHeight - topSpace - (value - minY) * pointsPerMetre }
        // Helvetica with WinAnsiEncoding supports ASCII and Latin-1 printable
        // characters. Disclose replacement or shortening of other names.
        func sheetName(_ name: String, limit: Int = 55) -> (String, Bool) {
            let scalars = Array(name.unicodeScalars)
            // Even wide Helvetica characters must fit the available header width.
            let clipped = scalars.prefix(limit)
            var changed = scalars.count > clipped.count
            var result = ""
            for scalar in clipped {
                if (160...255).contains(scalar.value) {
                    result += String(format: "\\%03o", scalar.value)
                    continue
                }
                guard (32...126).contains(scalar.value) else { result += "?"; changed = true; continue }
                let character = String(scalar)
                if character == "(" || character == ")" || character == "\\" { result += "\\" }
                result += character
            }
            if scalars.count > clipped.count { result += "..." }
            return (result, changed)
        }
        let projectName = sheetName(project.name), levelName = sheetName(level.name)
        let detectedRooms = project.detectedRooms(on: levelID)
        var roomLabels: [(text: String, area: String, nameX: Double, areaX: Double, y: Double)] = []
        var changedRoomName = false, omittedRoomLabel = false
        func pointInPolygon(_ point: PlanPoint, _ polygon: [PlanPoint]) -> Bool {
            guard polygon.count >= 3 else { return false }
            var inside = false, previous = polygon.count - 1
            for i in polygon.indices {
                let a = polygon[i], b = polygon[previous]
                if (a.y > point.y) != (b.y > point.y) && point.x < (b.x-a.x) * (point.y-a.y) / (b.y-a.y) + a.x { inside.toggle() }
                previous = i
            }
            return inside
        }
        struct Box {
            var minX: Double; var minY: Double; var maxX: Double; var maxY: Double
            func intersects(_ other: Box) -> Bool {
                minX <= other.maxX && maxX >= other.minX && minY <= other.maxY && maxY >= other.minY
            }
        }
        func boxForSegment(_ a: PlanPoint, _ b: PlanPoint, padding: Double) -> Box {
            Box(minX: min(x(a.x), x(b.x)) - padding, minY: min(y(a.y), y(b.y)) - padding,
                maxX: max(x(a.x), x(b.x)) + padding, maxY: max(y(a.y), y(b.y)) + padding)
        }
        // Conservative axis-aligned bounds may omit a viable placement, especially
        // for angled walls; that is preferable to labelling over the drawing.
        var obstacles: [Box] = walls.map { boxForSegment($0.start, $0.end, padding: $0.thickness * pointsPerMetre / 2 + 2) }
        for item in furniture {
            let vertices = item.footprint
            if !vertices.isEmpty {
                obstacles.append(Box(minX: vertices.map { x($0.x) }.min()! - 2, minY: vertices.map { y($0.y) }.min()! - 2,
                                     maxX: vertices.map { x($0.x) }.max()! + 2, maxY: vertices.map { y($0.y) }.max()! + 2))
            }
        }
        for wall in walls {
            for opening in wall.openings where opening.kind != .window {
                let arc = doorSwingArc(wall: wall, opening: opening, steps: 24)
                guard arc.count > 1 else { continue }
                for i in 1..<arc.count { obstacles.append(boxForSegment(arc[i-1], arc[i], padding: 2)) }
                let along = (opening.offset + (opening.hinge == .end ? opening.width / 2 : -opening.width / 2)) / wall.length
                let hinge = PlanPoint(x: wall.start.x + (wall.end.x-wall.start.x) * along, y: wall.start.y + (wall.end.y-wall.start.y) * along)
                obstacles.append(boxForSegment(hinge, arc[arc.count - 1], padding: 2))
            }
        }
        var placed: [Box] = []
        // WinAnsi Helvetica glyph widths in 1/1000 em for the fixed area suffix.
        func areaTextWidth(_ area: String) -> Double {
            area.unicodeScalars.reduce(0.0) { total, scalar in
                let widths: [Unicode.Scalar: Double] = [" ": 278, ".": 278, "m": 833, "c": 500, "e": 556, "n": 556, "t": 278, "r": 333, "-": 333, "l": 222, "i": 222]
                return total + (widths[scalar] ?? 556) * 7 / 1000
            }
        }
        for room in detectedRooms {
            let raw = (project.roomLabels ?? []).first { $0.levelID == levelID && Set($0.wallIDs) == Set(room.wallIDs) }?.name ?? "Room"
            let name = sheetName(raw, limit: 24)
            changedRoomName = changedRoomName || name.1
            let area = String(format: "%.2f m2 centre-line", locale: Locale(identifier: "en_US_POSIX"), room.area)
            let count = min(raw.unicodeScalars.count, 24) + (raw.unicodeScalars.count > 24 ? 3 : 0)
            let nameWidth = Double(count) * 8 // Helvetica's glyphs are no wider than one em.
            let areaWidth = areaTextWidth(area)
            let labelWidth = max(nameWidth, areaWidth) + 4
            let cx = x(room.labelPosition.x), cy = y(room.labelPosition.y)
            let offsets: [Double] = [0, -14, 14, -28, 28, -42, 42, -56, 56, -70, 70]
            var placement: (Double, Double, Box)?
            search: for oy in offsets {
                for ox in offsets {
                    let px = cx + ox, py = cy + oy
                    let box = Box(minX: px - labelWidth / 2, minY: py - 13, maxX: px + labelWidth / 2, maxY: py + 9)
                    guard box.minX >= margin, box.maxX <= pageWidth - margin, box.minY >= margin, box.maxY <= pageHeight - topSpace else { continue }
                    let corners = [(box.minX,box.minY),(box.maxX,box.minY),(box.maxX,box.maxY),(box.minX,box.maxY)]
                    guard corners.allSatisfy({ pointInPolygon(PlanPoint(x: minX + ($0.0 - margin) / pointsPerMetre, y: minY + (pageHeight - topSpace - $0.1) / pointsPerMetre), room.boundary) }),
                          !obstacles.contains(where: { $0.intersects(box) }), !placed.contains(where: { $0.intersects(box) }) else { continue }
                    placement = (px, py, box); break search
                }
            }
            guard let (px, py, box) = placement else { omittedRoomLabel = true; continue }
            placed.append(box)
            roomLabels.append((name.0, area, px - nameWidth / 2, px - areaWidth / 2, py))
        }
        var commands = "0 0 0 RG 0 0 0 rg\nBT /F1 13 Tf 36 566 Td (Project: \(projectName.0)) Tj ET\n"
        commands += "BT /F1 11 Tf 36 550 Td (Floor plan: \(levelName.0)) Tj ET\n"
        commands += "BT /F1 9 Tf 36 537 Td (A4 landscape - 1:100 - print at actual size) Tj ET\n"
        commands += "BT /F1 8 Tf 36 526 Td (Schematic: walls, door swings, windows and furniture; D = door, W = window) Tj ET\n"
        commands += "BT /F1 8 Tf 36 514 Td (Room areas use centre-lines; unsupported faces may be omitted) Tj ET\n"
        if projectName.1 || levelName.1 || changedRoomName || omittedRoomLabel {
            commands += "BT /F1 8 Tf 36 504 Td (Names shortened or unsupported characters replaced; labels may be omitted) Tj ET\n"
        }
        for wall in walls {
            let dx = (wall.end.x - wall.start.x) / wall.length
            let dy = (wall.end.y - wall.start.y) / wall.length
            func point(_ distance: Double) -> (Double, Double) {
                (x(wall.start.x + dx * distance), y(wall.start.y + dy * distance))
            }
            func line(_ start: Double, _ end: Double, width: Double) -> String {
                let a = point(start), b = point(end)
                return "\(number(width)) w \(number(a.0)) \(number(a.1)) m \(number(b.0)) \(number(b.1)) l S\n"
            }
            var previous = 0.0
            for opening in wall.openings.sorted(by: { $0.offset < $1.offset }) {
                let start = opening.offset - opening.width / 2, end = opening.offset + opening.width / 2
                if start > previous { commands += line(previous, start, width: wall.thickness * pointsPerMetre) }
                if opening.kind == .window { commands += line(start, end, width: 0.6) }
                else {
                    let arc = doorSwingArc(wall: wall, opening: opening, steps: 24)
                    if let first = arc.first, let last = arc.last {
                        let hinge = point(opening.hinge == .end ? end : start)
                        commands += "% schematic door swing\n0.6 w [3 3] 0 d \(number(x(first.x))) \(number(y(first.y))) m "
                        for vertex in arc.dropFirst() { commands += "\(number(x(vertex.x))) \(number(y(vertex.y))) l " }
                        commands += "S [] 0 d\n0.8 w \(number(hinge.0)) \(number(hinge.1)) m \(number(x(last.x))) \(number(y(last.y))) l S\n"
                    }
                }
                let midpoint = point(opening.offset)
                let mark = opening.kind == .window ? "W" : "D"
                commands += "BT /F1 7 Tf \(number(midpoint.0 + 2)) \(number(midpoint.1 + 3)) Td (\(mark)) Tj ET\n"
                previous = end
            }
            if previous < wall.length { commands += line(previous, wall.length, width: wall.thickness * pointsPerMetre) }
        }
        for item in furniture {
            let corners = item.footprint
            guard let first = corners.first else { continue }
            commands += "% schematic furniture footprint\n0.6 w \(number(x(first.x))) \(number(y(first.y))) m "
            for corner in corners.dropFirst() { commands += "\(number(x(corner.x))) \(number(y(corner.y))) l " }
            commands += "h S\n"
        }
        for label in roomLabels {
            commands += "% detected centre-line room label\nBT /F1 8 Tf \(number(label.nameX)) \(number(label.y)) Td (\(label.text)) Tj ET\n"
            commands += "BT /F1 7 Tf \(number(label.areaX)) \(number(label.y - 10)) Td (\(label.area)) Tj ET\n"
        }
        // Five one-metre intervals give a 50 mm print calibration at 1:100.
        // Keep the bar in the bottom margin, outside the permitted plan bounds.
        let barX = 620.0, barY = 20.0
        commands += "% scale calibration: five metres\n"
        commands += "0.8 w \(number(barX)) \(number(barY)) m \(number(barX + 5 * pointsPerMetre)) \(number(barY)) l S\n"
        for metre in 0...5 {
            let tick = barX + Double(metre) * pointsPerMetre
            commands += "0.8 w \(number(tick)) \(number(barY - 3)) m \(number(tick)) \(number(barY + 3)) l S\n"
        }
        commands += "BT /F1 6 Tf \(number(barX)) 27 Td (5 m = 50 mm at 1:100) Tj ET\n"
        let stream = Data(commands.utf8)
        let objects = [
            "<< /Type /Catalog /Pages 2 0 R >>",
            "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 \(number(pageWidth)) \(number(pageHeight))] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
            "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>",
            "<< /Length \(stream.count) >>\nstream\n\(commands)endstream"
        ]
        var pdf = Data("%PDF-1.4\n".utf8), offsets: [Int] = []
        for (index, object) in objects.enumerated() {
            offsets.append(pdf.count)
            pdf.append(Data("\(index + 1) 0 obj\n\(object)\nendobj\n".utf8))
        }
        let xref = pdf.count
        pdf.append(Data("xref\n0 \(objects.count + 1)\n0000000000 65535 f \n".utf8))
        for offset in offsets { pdf.append(Data(String(format: "%010d 00000 n \n", offset).utf8)) }
        pdf.append(Data("trailer\n<< /Size \(objects.count + 1) /Root 1 0 R >>\nstartxref\n\(xref)\n%%EOF\n".utf8))
        return pdf
    }
}
