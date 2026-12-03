import XCTest
import SmartBAUCore

final class PublicAPITests: XCTestCase {
    func testIndependentClientCanConstructAndEditProject() throws {
        let wall = Wall(start: PlanPoint(x: 0, y: 0), end: PlanPoint(x: 4, y: 0))
        var history = ProjectHistory()
        try history.perform(.insertWall(wall))
        try history.perform(.addDoor(wall.id))
        let encoded = try ProjectCodec.encode(history.project)
        XCTAssertEqual(try ProjectCodec.decode(encoded).walls.first?.openings.count, 1)
    }
}
