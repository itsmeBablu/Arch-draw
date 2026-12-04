import Foundation

/// A model-derived opening schedule. Dimensions and offsets are in metres.
public enum OpeningSchedule {
    public static func csv(project: Project) throws -> Data {
        try project.validate()
        var rows = [["Level", "Level ID", "Wall ID", "Opening ID", "Kind", "Offset from wall start (m)", "Width (m)", "Height (m)", "Sill height (m)"]]
        for level in project.levels {
            for wall in project.walls(on: level.id) {
                for opening in wall.openings.sorted(by: {
                    $0.offset == $1.offset ? $0.id.uuidString < $1.id.uuidString : $0.offset < $1.offset
                }) {
                    rows.append([level.name, level.id.uuidString, wall.id.uuidString, opening.id.uuidString,
                                 opening.kind == .window ? "Window" : "Door", String(opening.offset),
                                 String(opening.width), String(opening.height), String(opening.sillHeight)])
                }
            }
        }
        return ScheduleCSV.encode(rows, untrustedColumns: [0])
    }
}

enum ScheduleCSV {
    static func encode(_ rows: [[String]], untrustedColumns: Set<Int>) -> Data {
        func cell(_ value: String, untrusted: Bool) -> String {
            // Spreadsheet applications can interpret quoted cells as formulas.
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            let protected = untrusted && trimmed.first.map { "=+-@".contains($0) } == true ? "'" + value : value
            return "\"" + protected.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        let text = rows.enumerated().map { rowIndex, row in
            row.enumerated().map { cell($0.element, untrusted: rowIndex > 0 && untrustedColumns.contains($0.offset)) }.joined(separator: ",")
        }.joined(separator: "\r\n") + "\r\n"
        return Data(text.utf8)
    }
}
