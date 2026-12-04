import Foundation

@main enum GenerateDXFChecks {
    static func main() throws {
        let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let directions: [(Double, Double)] = [(4, 0), (-4, 0), (3, 4), (0, -4)]
        var fixtures: [[String: Any]] = []
        for (directionIndex, direction) in directions.enumerated() {
            for hinge in DoorHinge.allCases {
                for swing in DoorSwing.allCases {
                    let start = PlanPoint(x: 103.5, y: -78.25)
                    let end = PlanPoint(x: start.x + direction.0, y: start.y + direction.1)
                    let door = Opening(hinge: hinge, swing: swing, offset: 2, width: 0.9)
                    let wall = Wall(start: start, end: end, openings: [door])
                    var history = ProjectHistory()
                    try history.perform(.insertWall(wall))
                    let name = "door-\(directionIndex)-\(hinge.rawValue)-\(swing.rawValue).dxf"
                    try PlanDXF.export(project: history.project, levelID: Level.groundID).write(to: root.appendingPathComponent(name))
                    fixtures.append(["file": name, "start": [start.x, start.y], "end": [end.x, end.y], "offset": door.offset, "width": door.width, "hinge": hinge.rawValue, "swing": swing.rawValue])
                }
            }
        }
        try JSONSerialization.data(withJSONObject: fixtures, options: [.prettyPrinted, .sortedKeys]).write(to: root.appendingPathComponent("fixtures.json"))
        print("Wrote \(fixtures.count) DXF examples")
    }
}
