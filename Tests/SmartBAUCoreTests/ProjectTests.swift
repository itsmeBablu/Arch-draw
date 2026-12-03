import XCTest
@testable import SmartBAUCore

final class ProjectTests: XCTestCase {
    func testWallDoorResizeAndRoundTrip() throws {
        var project = Project()
        try Operation.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)).apply(to: &project)
        let id = try XCTUnwrap(project.walls.first?.id)
        try Operation.addDoor(id).apply(to: &project)
        XCTAssertThrowsError(try Operation.updateWall(id, length: 1, height: 2.7, thickness: 0.2).apply(to: &project))
        XCTAssertEqual(project.walls[0].length, 4, accuracy: 0.0001)
        try Operation.updateWall(id, length: 5, height: 3, thickness: 0.24).apply(to: &project)
        let restored = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(project))
        try restored.validate()
        XCTAssertEqual(restored, project)
    }
    func testDoorEditsAreValidatedAndRemovable() throws {
        var project = Project()
        try Operation.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)).apply(to: &project)
        let wallID = try XCTUnwrap(project.walls.first?.id)
        try Operation.addDoor(wallID).apply(to: &project)
        let doorID = try XCTUnwrap(project.walls.first?.openings.first?.id)
        try Operation.updateDoor(wallID: wallID, openingID: doorID, offset: 1, width: 1.2, height: 2).apply(to: &project)
        let before = project
        XCTAssertThrowsError(try Operation.updateDoor(wallID: wallID, openingID: doorID, offset: 0.1, width: 1.2, height: 2).apply(to: &project))
        XCTAssertEqual(project, before)
        try project.validate()
        try Operation.deleteDoor(wallID: wallID, openingID: doorID).apply(to: &project)
        XCTAssertTrue(project.walls[0].openings.isEmpty)
    }
    func testSnappingUsesClosestEndpointWithinTolerance() throws {
        let wall = Wall(start: .init(x: 0, y: 0), end: .init(x: 3, y: 0))
        XCTAssertEqual(snappedEndpoint(.init(x: 2.95, y: 0.02), walls: [wall], tolerance: 0.1), wall.end)
        let free = PlanPoint(x: 2.8, y: 0.2)
        XCTAssertEqual(snappedEndpoint(free, walls: [wall], tolerance: 0.1), free)
    }
    func testClosedLoopAreaAndOpenOrBranchedPlans() throws {
        var project = Project()
        let corners = [PlanPoint(x: 0, y: 0), PlanPoint(x: 4, y: 0), PlanPoint(x: 4, y: 3), PlanPoint(x: 0, y: 3)]
        for i in corners.indices { try Operation.addWall(corners[i], corners[(i + 1) % corners.count]).apply(to: &project) }
        XCTAssertEqual(project.detectedRooms().count, 1)
        XCTAssertEqual(try XCTUnwrap(project.detectedRooms().first).area, 12, accuracy: 0.0001)
        var open = project
        open.walls.removeLast()
        XCTAssertTrue(open.detectedRooms().isEmpty)
        try Operation.addWall(corners[0], PlanPoint(x: -1, y: 0)).apply(to: &project)
        XCTAssertTrue(project.detectedRooms().isEmpty)
    }
    func testCrossedLoopIsNotARoom() throws {
        var project = Project()
        let points = [PlanPoint(x: 0, y: 0), PlanPoint(x: 3, y: 3), PlanPoint(x: 0, y: 3), PlanPoint(x: 3, y: 0)]
        for i in points.indices { try Operation.addWall(points[i], points[(i + 1) % points.count]).apply(to: &project) }
        XCTAssertTrue(project.detectedRooms().isEmpty)
    }
    func testWindowFitsAboveSillAndRoundTrips() throws {
        var project = Project()
        try Operation.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)).apply(to: &project)
        let wallID = try XCTUnwrap(project.walls.first?.id)
        try Operation.addWindow(wallID).apply(to: &project)
        let opening = try XCTUnwrap(project.walls[0].openings.first)
        XCTAssertThrowsError(try Operation.updateDoor(wallID: wallID, openingID: opening.id, offset: 2, width: 1, height: 2.2).apply(to: &project))
        let decoded = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(project))
        try decoded.validate()
        XCTAssertEqual(decoded.walls[0].openings[0].kind, .window)
    }
    func testLegacyOpeningWithoutKindDecodesAsDoor() throws {
        let json = """
        {"id":"00000000-0000-0000-0000-000000000001","offset":1,"width":0.9,"height":2.1}
        """
        let opening = try JSONDecoder().decode(Opening.self, from: Data(json.utf8))
        XCTAssertNil(opening.kind)
        XCTAssertEqual(opening.sillHeight, 0)
    }
    func testSerializedCommandsReplayWithStableIdentifiers() throws {
        let create = Operation.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0))
        let command = try JSONDecoder().decode(Operation.self, from: JSONEncoder().encode(create))
        var first = ProjectHistory(), second = ProjectHistory()
        try first.perform(create); try second.perform(command)
        XCTAssertEqual(first.project, second.project)
        let id = try XCTUnwrap(first.project.walls.first?.id)
        let addDoor = Operation.addDoor(id)
        let restoredDoor = try JSONDecoder().decode(Operation.self, from: JSONEncoder().encode(addDoor))
        try first.perform(addDoor); try second.perform(restoredDoor)
        XCTAssertEqual(first.project, second.project)
    }
    func testHistoryRejectsInvalidEditsAndRestoresUndoRedo() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        let wallID = try XCTUnwrap(history.project.walls.first?.id)
        try history.perform(.setWallThickness(wallID, 0.24))
        let before = history.project
        XCTAssertThrowsError(try history.perform(.setWallThickness(wallID, -1)))
        XCTAssertEqual(history.project, before)
        try history.perform(.moveWall(wallID, dx: 1, dy: 2))
        XCTAssertEqual(history.project.walls[0].start, PlanPoint(x: 1, y: 2))
        history.undo(); XCTAssertEqual(history.project, before)
        history.redo(); XCTAssertEqual(history.project.walls[0].start, PlanPoint(x: 1, y: 2))
        history.undo()
        try history.perform(.setWallThickness(wallID, 0.3))
        XCTAssertFalse(history.canRedo)
        XCTAssertEqual(try ProjectCodec.decode(ProjectCodec.encode(history.project)), history.project)
    }
    func testLevelIsolationRoomNamingAndUndo() throws {
        var history = ProjectHistory()
        let upper = Level(id: UUID(), name: "Upper", elevation: 3)
        try history.perform(.addLevel(upper))
        let points = [PlanPoint(x: 0, y: 0), PlanPoint(x: 4, y: 0), PlanPoint(x: 4, y: 3), PlanPoint(x: 0, y: 3)]
        for level in [Level.groundID, upper.id] {
            for i in points.indices { try history.perform(.addWall(points[i], points[(i + 1) % points.count], levelID: level)) }
        }
        XCTAssertEqual(history.project.detectedRooms(on: upper.id).count, 1)
        XCTAssertEqual(history.project.detectedRooms(on: Level.groundID).count, 1)
        let room = try XCTUnwrap(history.project.detectedRooms(on: upper.id).first)
        let label = RoomLabel(id: UUID(), levelID: upper.id, wallIDs: room.wallIDs, name: "Bedroom")
        try history.perform(.renameRoom(label))
        XCTAssertEqual(history.project.roomLabels?.first?.name, "Bedroom")
        let reopened = try ProjectCodec.decode(ProjectCodec.encode(history.project))
        XCTAssertEqual(reopened.roomLabels?.first?.name, "Bedroom")
        history.undo(); XCTAssertTrue((history.project.roomLabels ?? []).isEmpty)
        history.redo(); XCTAssertEqual(history.project.roomLabels?.first?.id, label.id)
        try history.perform(.deleteWall(room.wallIDs[0]))
        XCTAssertTrue((history.project.roomLabels ?? []).isEmpty)
        history.undo(); XCTAssertEqual(history.project.roomLabels?.first?.id, label.id)
    }
    func testLegacyProjectMigratesToGroundFloor() throws {
        let legacy = """
        {"formatVersion":1,"name":"Legacy","walls":[{"id":"00000000-0000-0000-0000-000000000002","start":{"x":0,"y":0},"end":{"x":4,"y":0},"height":2.7,"thickness":0.2,"openings":[]}]}
        """
        let project = try ProjectCodec.decode(Data(legacy.utf8))
        XCTAssertEqual(project.formatVersion, 5)
        XCTAssertEqual(project.walls(on: Level.groundID).count, 1)
        XCTAssertEqual(try ProjectCodec.decode(ProjectCodec.encode(project)), project)
    }
    func testRejectsWallsOnUnknownLevels() throws {
        var history = ProjectHistory()
        XCTAssertThrowsError(try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 2, y: 0), levelID: UUID())))
        XCTAssertTrue(history.project.walls.isEmpty)
    }
    func testFurnitureEditsRoundTripAndUndo() throws {
        var history = ProjectHistory()
        let item = Furniture.make(.sofa, at: PlanPoint(x: 2, y: 1), levelID: Level.groundID)
        try history.perform(.addFurniture(item))
        var moved = item
        moved.position.x = 3; moved.rotation = .pi / 2
        try history.perform(.updateFurniture(moved))
        XCTAssertEqual(history.project.furniture?.first, moved)
        var invalid = moved; invalid.width = -1
        XCTAssertThrowsError(try history.perform(.updateFurniture(invalid)))
        XCTAssertEqual(history.project.furniture?.first, moved)
        let reopened = try ProjectCodec.decode(ProjectCodec.encode(history.project))
        XCTAssertEqual(reopened.furniture?.first, moved)
        history.undo(); XCTAssertEqual(history.project.furniture?.first, item)
        history.redo(); XCTAssertEqual(history.project.furniture?.first, moved)
        try history.perform(.deleteFurniture(item.id))
        XCTAssertTrue((history.project.furniture ?? []).isEmpty)
    }
    func testVersionTwoMigration() throws {
        let legacy = Data("{\"formatVersion\":2,\"name\":\"Legacy\",\"walls\":[]}".utf8)
        let project = try ProjectCodec.decode(legacy)
        XCTAssertEqual(project.formatVersion, 5)
        XCTAssertNil(project.furniture)
    }
    func testMultipleOpeningsPlacementValidationAndHistory() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 6, y: 0)))
        let wallID = try XCTUnwrap(history.project.walls.first?.id)
        try history.perform(.addDoor(wallID))
        try history.perform(.addWindow(wallID))
        try history.perform(.addWindow(wallID))
        let wall = try XCTUnwrap(history.project.walls.first)
        XCTAssertEqual(wall.openings.count, 3)
        let opening = wall.openings[1]
        let before = history.project
        XCTAssertThrowsError(try history.perform(.updateDoor(wallID: wallID, openingID: opening.id, offset: wall.openings[0].offset, width: 1.2, height: 1.2)))
        XCTAssertEqual(history.project, before)
        XCTAssertEqual(try ProjectCodec.decode(ProjectCodec.encode(before)), before)
        history.undo(); XCTAssertEqual(history.project.walls[0].openings.count, 2)
        history.redo(); XCTAssertEqual(history.project.walls[0].openings.count, 3)
    }
    func testOpeningsCannotOverlapOrExceedAvailableSpace() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 1.1, y: 0)))
        let id = try XCTUnwrap(history.project.walls.first?.id)
        try history.perform(.addDoor(id))
        XCTAssertThrowsError(try history.perform(.addWindow(id)))
        var corrupted = history.project
        var overlapping = corrupted.walls[0].openings[0]
        overlapping.id = UUID()
        corrupted.walls[0].openings.append(overlapping)
        XCTAssertThrowsError(try corrupted.validate())
    }
    func testVersionThreeMigration() throws {
        let legacy = Data("{\"formatVersion\":3,\"name\":\"Legacy\",\"walls\":[]}".utf8)
        let project = try ProjectCodec.decode(legacy)
        XCTAssertEqual(project.formatVersion, 5)
    }
    func testLevelEditAndDeletionProtectsContents() throws {
        var history = ProjectHistory()
        let level = Level(id: UUID(), name: "Upper", elevation: 3)
        try history.perform(.addLevel(level))
        let updated = Level(id: level.id, name: "First floor", elevation: 3.2)
        try history.perform(.updateLevel(updated))
        XCTAssertEqual(history.project.levels.last, updated)
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 3, y: 0), levelID: level.id))
        XCTAssertThrowsError(try history.perform(.deleteLevel(level.id)))
        let wallID = try XCTUnwrap(history.project.walls(on: level.id).first?.id)
        try history.perform(.deleteWall(wallID))
        let item = Furniture.make(.chair, at: .init(x: 0, y: 0), levelID: level.id)
        try history.perform(.addFurniture(item))
        XCTAssertThrowsError(try history.perform(.deleteLevel(level.id)))
        try history.perform(.deleteFurniture(item.id))
        try history.perform(.deleteLevel(level.id))
        XCTAssertFalse(history.project.levels.contains { $0.id == level.id })
        history.undo(); XCTAssertTrue(history.project.levels.contains { $0.id == level.id })
        XCTAssertThrowsError(try history.perform(.deleteLevel(Level.groundID)))
    }
    func testOrthogonalSnapDoesNotAlterFreeAngles() {
        let start = PlanPoint(x: 0, y: 0)
        XCTAssertEqual(orthogonalSnap(.init(x: 4, y: 0.05), from: start, tolerance: 0.1), .init(x: 4, y: 0))
        XCTAssertEqual(orthogonalSnap(.init(x: 0.04, y: 3), from: start, tolerance: 0.1), .init(x: 0, y: 3))
        let angled = PlanPoint(x: 2, y: 3)
        XCTAssertEqual(orthogonalSnap(angled, from: start, tolerance: 0.1), angled)
    }
    func testWebDrawingDefaultsAreAppliedToNewElements() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        let wall = try XCTUnwrap(history.project.walls.first)
        XCTAssertEqual(wall.height, 3.0)
        XCTAssertEqual(wall.thickness, 0.2)
        try history.perform(.addWindow(wall.id))
        let window = try XCTUnwrap(history.project.walls.first?.openings.first)
        XCTAssertEqual(window.width, 1.2)
        XCTAssertEqual(window.height, 1.4)
        XCTAssertEqual(window.sillHeight, 0.9)
    }
    func testWindowMustFitAboveSill() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        let id = try XCTUnwrap(history.project.walls.first?.id)
        try history.perform(.updateWall(id, length: 4, height: 2.2, thickness: 0.2))
        XCTAssertThrowsError(try history.perform(.addWindow(id)))
        XCTAssertTrue(history.project.walls[0].openings.isEmpty)
    }
    func testConfigureWindowSillIsAtomicAndUndoable() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        let id = try XCTUnwrap(history.project.walls.first?.id)
        try history.perform(.addWindow(id))
        let window = try XCTUnwrap(history.project.walls.first?.openings.first)
        try history.perform(.configureOpening(wallID: id, openingID: window.id, offset: 2, width: 1, height: 2, sill: 0.5, hinge: .start, swing: .left))
        let updated = try XCTUnwrap(history.project.walls.first?.openings.first)
        XCTAssertEqual(updated.sillHeight, 0.5)
        let saved = try ProjectCodec.decode(ProjectCodec.encode(history.project))
        XCTAssertEqual(saved.walls[0].openings[0].sillHeight, 0.5)
        XCTAssertThrowsError(try history.perform(.configureOpening(wallID: id, openingID: window.id, offset: 2, width: 1, height: 2, sill: 1.1, hinge: .start, swing: .left)))
        XCTAssertEqual(history.project.walls[0].openings[0], updated)
        history.undo(); XCTAssertEqual(history.project.walls[0].openings[0].sillHeight, 0.9)
        history.redo(); XCTAssertEqual(history.project.walls[0].openings[0].sillHeight, 0.5)
    }
    func testDoorSwingOrientationAndRoundTrip() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        let id = try XCTUnwrap(history.project.walls.first?.id)
        try history.perform(.addDoor(id))
        let door = try XCTUnwrap(history.project.walls.first?.openings.first)
        try history.perform(.configureOpening(wallID: id, openingID: door.id, offset: 2, width: 1, height: 2.1, sill: 0, hinge: .end, swing: .right))
        let wall = try XCTUnwrap(history.project.walls.first)
        let arc = doorSwingArc(wall: wall, opening: wall.openings[0])
        XCTAssertEqual(arc.count, 13)
        XCTAssertEqual(try XCTUnwrap(arc.first).x, 1.5, accuracy: 1e-8)
        XCTAssertEqual(try XCTUnwrap(arc.last).x, 2.5, accuracy: 1e-8)
        XCTAssertEqual(try XCTUnwrap(arc.last).y, -1, accuracy: 1e-8)
        XCTAssertEqual(try ProjectCodec.decode(ProjectCodec.encode(history.project)), history.project)
        XCTAssertThrowsError(try history.perform(.configureOpening(wallID: id, openingID: door.id, offset: 2, width: 1, height: 2.1, sill: 0.1, hinge: .end, swing: .right)))
    }
    func testVersionFourMigration() throws {
        let legacy = Data("{\"formatVersion\":4,\"name\":\"Legacy\",\"walls\":[]}".utf8)
        XCTAssertEqual(try ProjectCodec.decode(legacy).formatVersion, 5)
    }
    func testRecoveryDraftRoundTripAndInvalidSavePreservesPreviousData() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let draft = ProjectDraftStore(url: folder.appendingPathComponent("draft.json"))
        XCTAssertNil(try draft.load())
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        try draft.save(history.project)
        XCTAssertEqual(try draft.load(), history.project)
        var invalid = history.project
        invalid.formatVersion = 999
        XCTAssertThrowsError(try draft.save(invalid))
        XCTAssertEqual(try draft.load(), history.project)
    }
    func testInvalidRecoveryDraftFailsWithoutChangingFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("draft.json")
        let original = Data("not a project".utf8)
        try original.write(to: url)
        XCTAssertThrowsError(try ProjectDraftStore(url: url).load())
        XCTAssertEqual(try Data(contentsOf: url), original)
    }
    func testStudioHouseExampleAndSavedFile() throws {
        let project = try StudioHouseExample.make()
        try project.validate()
        XCTAssertEqual(project.name, "Studio House Example")
        XCTAssertEqual(project.walls.count, 4)
        XCTAssertEqual(project.detectedRooms().count, 1)
        XCTAssertEqual(try XCTUnwrap(project.detectedRooms().first).area, 48, accuracy: 1e-8)
        XCTAssertEqual(project.roomLabels?.first?.name, "Studio")
        XCTAssertEqual(ProjectSummary(project: project).doorCount, 1)
        XCTAssertEqual(ProjectSummary(project: project).windowCount, 1)
        XCTAssertEqual(project.furniture?.count, 2)
        XCTAssertEqual(try ProjectCodec.decode(ProjectCodec.encode(project)), project)
    }
    func testProjectToolPreviewAndAtomicBatch() throws {
        let initial = Project()
        let wallCommand = Operation.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0))
        let proposal = [Operation.renameProject("Proposed"), wallCommand]
        let preview = try ProjectTools.preview(proposal, on: initial)
        XCTAssertTrue(initial.walls.isEmpty)
        XCTAssertEqual(try ProjectTools.walls(on: Level.groundID, in: preview).count, 1)
        var history = ProjectHistory(project: initial)
        try history.performBatch(proposal)
        XCTAssertEqual(history.project, preview)
        history.undo(); XCTAssertEqual(history.project, initial)
        history.redo(); XCTAssertEqual(history.project, preview)
        let before = history.project
        XCTAssertThrowsError(try history.performBatch([.renameProject("Changed"), .setWallThickness(UUID(), 0.2)]))
        XCTAssertEqual(history.project, before)
        XCTAssertThrowsError(try ProjectTools.walls(on: UUID(), in: before))
    }
    func testSplitWallTransfersOpeningsAndSupportsUndoRedo() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 6, y: 0)))
        let wallID = try XCTUnwrap(history.project.walls.first?.id)
        try history.perform(.addDoor(wallID))
        let original = history.project
        let doorID = try XCTUnwrap(original.walls.first?.openings.first?.id)
        let command = Operation.splitWall(wallID, distance: 1.5)
        let decoded = try JSONDecoder().decode(Operation.self, from: JSONEncoder().encode(command))
        try history.perform(decoded)
        XCTAssertEqual(history.project.walls.count, 2)
        XCTAssertEqual(history.project.walls[0].id, wallID)
        XCTAssertEqual(history.project.walls[0].length, 1.5, accuracy: 1e-8)
        XCTAssertEqual(history.project.walls[1].length, 4.5, accuracy: 1e-8)
        XCTAssertEqual(history.project.walls[1].openings[0].id, doorID)
        XCTAssertEqual(history.project.walls[1].openings[0].offset, 1.5, accuracy: 1e-8)
        try history.project.validate()
        let split = history.project
        history.undo(); XCTAssertEqual(history.project, original)
        history.redo(); XCTAssertEqual(history.project, split)
    }
    func testSplitWallRejectsOpeningAndSmallSegmentsAtomically() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        let id = try XCTUnwrap(history.project.walls.first?.id)
        try history.perform(.addDoor(id))
        let before = history.project
        XCTAssertThrowsError(try history.perform(.splitWall(id, distance: 2)))
        XCTAssertThrowsError(try history.perform(.splitWall(id, distance: 0.05)))
        XCTAssertEqual(history.project, before)
    }
    func testSplittingNamedRoomPreservesLabelAndUndoRestoresIt() throws {
        var history = ProjectHistory(project: try StudioHouseExample.make())
        let before = history.project
        let wall = try XCTUnwrap(before.walls.last)
        try history.perform(.splitWall(wall.id, distance: wall.length / 2))
        let label = try XCTUnwrap(history.project.roomLabels?.first)
        XCTAssertEqual(label.id, before.roomLabels?.first?.id)
        XCTAssertEqual(label.name, "Studio")
        let room = try XCTUnwrap(history.project.detectedRooms().first)
        XCTAssertEqual(Set(label.wallIDs), Set(room.wallIDs))
        history.undo(); XCTAssertEqual(history.project, before)
    }
    func testAdjacentRoomsShareWallAndRetainSeparateNames() throws {
        var history = ProjectHistory()
        let segments: [(PlanPoint, PlanPoint)] = [
            (.init(x: 0, y: 0), .init(x: 4, y: 0)), (.init(x: 4, y: 0), .init(x: 8, y: 0)),
            (.init(x: 8, y: 0), .init(x: 8, y: 6)), (.init(x: 8, y: 6), .init(x: 4, y: 6)),
            (.init(x: 4, y: 6), .init(x: 0, y: 6)), (.init(x: 0, y: 6), .init(x: 0, y: 0)),
            (.init(x: 4, y: 0), .init(x: 4, y: 6))
        ]
        for (start, end) in segments.reversed() { try history.perform(.addWall(end, start)) }
        let rooms = history.project.detectedRooms().sorted { $0.labelPosition.x < $1.labelPosition.x }
        XCTAssertEqual(rooms.count, 2)
        XCTAssertEqual(rooms[0].area, 24, accuracy: 1e-8)
        XCTAssertEqual(rooms[1].area, 24, accuracy: 1e-8)
        XCTAssertEqual(Set(rooms[0].wallIDs).intersection(rooms[1].wallIDs).count, 1)
        let first = RoomLabel(id: UUID(), levelID: Level.groundID, wallIDs: rooms[0].wallIDs, name: "Living")
        let second = RoomLabel(id: UUID(), levelID: Level.groundID, wallIDs: rooms[1].wallIDs, name: "Bedroom")
        try history.perform(.renameRoom(first)); try history.perform(.renameRoom(second))
        XCTAssertEqual(try ProjectCodec.decode(ProjectCodec.encode(history.project)).roomLabels?.count, 2)
    }
    func testUnsplitJunctionSuppressesRoomAreas() throws {
        var project = Project()
        let p = [PlanPoint(x: 0, y: 0), PlanPoint(x: 8, y: 0), PlanPoint(x: 8, y: 6), PlanPoint(x: 0, y: 6)]
        for i in p.indices { try Operation.addWall(p[i], p[(i+1) % p.count]).apply(to: &project) }
        try Operation.addWall(.init(x: 4, y: 0), .init(x: 4, y: 6)).apply(to: &project)
        XCTAssertTrue(project.detectedRooms().isEmpty)
    }
    func testTwoRoomExampleAndNestedLoops() throws {
        let example = try TwoRoomHouseExample.make()
        XCTAssertEqual(example.detectedRooms().count, 2)
        XCTAssertEqual(Set((example.roomLabels ?? []).map(\.name)), Set(["Living", "Bedroom"]))
        XCTAssertEqual(ProjectSummary(project: example).doorCount, 2)
        XCTAssertEqual(try ProjectCodec.decode(ProjectCodec.encode(example)), example)
        var nested = Project()
        let outer = [PlanPoint(x: 0,y: 0), .init(x: 8,y: 0), .init(x: 8,y: 6), .init(x: 0,y: 6)]
        let inner = [PlanPoint(x: 2,y: 2), .init(x: 4,y: 2), .init(x: 4,y: 4), .init(x: 2,y: 4)]
        for polygon in [outer, inner] { for i in polygon.indices { try Operation.addWall(polygon[i], polygon[(i+1) % polygon.count]).apply(to: &nested) } }
        XCTAssertTrue(nested.detectedRooms().isEmpty)
    }
    func testInvalidFilesAndDegenerateWallsAreRejected() throws {
        var project = Project()
        XCTAssertThrowsError(try Operation.addWall(.init(x: 0, y: 0), .init(x: 0, y: 0)).apply(to: &project))
        project.formatVersion = 6
        XCTAssertThrowsError(try project.validate())
    }
}
