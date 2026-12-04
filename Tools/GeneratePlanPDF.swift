import Foundation
@main enum GeneratePlanPDF {
    static func main() throws {
        let input = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
        let project = try ProjectCodec.decode(input)
        try PlanPDF.export(project: project, levelID: Level.groundID).write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
    }
}
