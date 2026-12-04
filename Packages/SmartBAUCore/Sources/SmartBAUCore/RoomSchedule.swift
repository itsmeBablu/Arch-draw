import Foundation

/// Detected centre-line faces only; not net floor areas or a complete room census.
public enum RoomSchedule {
    public static func csv(project: Project) throws -> Data {
        try project.validate()
        var rows = [["Level", "Level ID", "Room name", "Room label ID", "Centre-line area (m2)", "Boundary wall IDs", "Coverage"]]
        let caveat = "Detected faces only; incomplete or unsupported geometry may be omitted"
        for level in project.levels {
            let rooms = project.detectedRooms(on: level.id).sorted {
                $0.wallIDs.map(\.uuidString).joined() < $1.wallIDs.map(\.uuidString).joined()
            }
            if rooms.isEmpty {
                rows.append([level.name, level.id.uuidString, "No detected rooms", "", "", "", caveat])
            }
            for room in rooms {
                let label = (project.roomLabels ?? []).first { $0.levelID == level.id && Set($0.wallIDs) == Set(room.wallIDs) }
                rows.append([level.name, level.id.uuidString, label?.name ?? "Unnamed", label?.id.uuidString ?? "",
                             String(room.area), room.wallIDs.map(\.uuidString).joined(separator: ";"), caveat])
            }
        }
        return ScheduleCSV.encode(rows, untrustedColumns: [0, 2])
    }
}
