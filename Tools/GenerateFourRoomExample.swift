import Foundation

/// Generates the checked-in modeling demonstration; output is not construction-ready.
@main enum GenerateFourRoomExample {
    static func main() throws {
        guard CommandLine.arguments.count == 2 else { throw ProjectError.invalid("Pass an output JSON path.") }
        let data = try ProjectCodec.encode(FourRoomHouseExample.make())
        try data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]), options: .atomic)
        let project = try ProjectCodec.decode(data)
        print("Validated \(project.walls.count) walls and \(project.detectedRooms().count) rooms")
    }
}
