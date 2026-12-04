import XCTest
@testable import SmartBAUCore
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

final class ProjectTests: XCTestCase {
    func testGridSnapAndEndpointPriority() {
        let point = PlanPoint(x: 0.96, y: -0.96)
        XCTAssertEqual(gridSnapCandidate(point, spacing: 0.1, tolerance: 0.06), PlanPoint(x: 1, y: -1))
        XCTAssertNil(gridSnapCandidate(point, spacing: 0.1, tolerance: 0.01))
        XCTAssertNil(gridSnapCandidate(point, spacing: 0, tolerance: 0.1))
        let end = PlanPoint(x: 0.96, y: -0.96)
        let wall = Wall(start: .init(x: 2, y: 2), end: end)
        XCTAssertEqual(drawingEndpoint(point, from: .init(x: 0, y: 0), walls: [wall], tolerance: 0.1, snapping: true, orthogonal: false, gridSpacing: 0.1), end)
        XCTAssertEqual(drawingEndpoint(point, from: .init(x: 0, y: 0), walls: [], tolerance: 0.1, snapping: true, orthogonal: false, gridSpacing: 0.1), PlanPoint(x: 1, y: -1))
        XCTAssertEqual(drawingEndpoint(point, from: .init(x: 0, y: 0), walls: [], tolerance: 0.1, snapping: false, orthogonal: false, gridSpacing: 0.1), point)
    }
    func testExactEndpointSnapTakesPrecedenceOverOrtho() {
        let endpoint = PlanPoint(x: 4, y: 0.05)
        let existing = Wall(start: .init(x: 4, y: 2), end: endpoint)
        let start = PlanPoint(x: 0, y: 0)
        XCTAssertEqual(endpointSnapCandidate(endpoint, walls: [existing], tolerance: 0.1), endpoint)
        XCTAssertEqual(drawingEndpoint(endpoint, from: start, walls: [existing], tolerance: 0.1, snapping: true, orthogonal: true), endpoint)
        XCTAssertEqual(drawingEndpoint(endpoint, from: start, walls: [existing], tolerance: 0.1, snapping: false, orthogonal: true), PlanPoint(x: 4, y: 0))
    }
    func testViewportFitsWallsAndFurnitureWithoutChangingProject() throws {
        var project = Project()
        try Operation.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)).apply(to: &project)
        let item = Furniture(id: UUID(), levelID: Level.groundID, kind: .table,
                             position: .init(x: 10, y: 2), width: 2, depth: 2, rotation: 0)
        try Operation.addFurniture(item).apply(to: &project)
        let before = project
        let fit = try XCTUnwrap(PlanViewport.fit(project: project, levelID: Level.groundID, width: 600, height: 400))
        XCTAssertTrue(fit.fullyFits)
        let left = 300 + fit.panX - 0.1 * 60 * fit.zoom
        let right = 300 + fit.panX + 11 * 60 * fit.zoom
        XCTAssertEqual(left, 20, accuracy: 1e-8)
        XCTAssertEqual(right, 580, accuracy: 1e-8)
        XCTAssertEqual(project, before)
        XCTAssertNil(try PlanViewport.fit(project: Project(), levelID: Level.groundID, width: 600, height: 400))
        XCTAssertNil(try PlanViewport.fit(project: project, levelID: Level.groundID, width: 20, height: 400))
        XCTAssertThrowsError(try PlanViewport.fit(project: project, levelID: UUID(), width: 600, height: 400))
    }
    func testViewportReportsWhenMinimumZoomCannotFit() throws {
        var project = Project()
        try Operation.addWall(.init(x: 0, y: 0), .init(x: 1000, y: 0)).apply(to: &project)
        let fit = try XCTUnwrap(PlanViewport.fit(project: project, levelID: Level.groundID, width: 400, height: 300))
        XCTAssertFalse(fit.fullyFits)
        XCTAssertEqual(fit.zoom, 0.35, accuracy: 1e-10)
    }
    func testPlanPDFFurnitureParticipatesInFitCheck() throws {
        var project = Project()
        try Operation.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)).apply(to: &project)
        var item = Furniture(id: UUID(), levelID: Level.groundID, kind: .table,
                             position: .init(x: 2, y: 2), width: 2, depth: 1, rotation: .pi / 4)
        try Operation.addFurniture(item).apply(to: &project)
        let text = try XCTUnwrap(String(data: PlanPDF.export(project: project, levelID: Level.groundID), encoding: .utf8))
        XCTAssertTrue(text.contains("% schematic furniture footprint"))
        item.position.x = 100
        try Operation.updateFurniture(item).apply(to: &project)
        XCTAssertThrowsError(try PlanPDF.export(project: project, levelID: Level.groundID))
    }
    func testRotatedFurnitureFootprintAndDXFLayers() throws {
        var project = Project()
        try Operation.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)).apply(to: &project)
        let item = Furniture(id: UUID(), levelID: Level.groundID, kind: .table,
                             position: .init(x: 5, y: 6), width: 2, depth: 1, rotation: .pi / 2)
        try Operation.addFurniture(item).apply(to: &project)
        let corners = item.footprint
        XCTAssertEqual(corners[0].x, 5.5, accuracy: 1e-10)
        XCTAssertEqual(corners[0].y, 5, accuracy: 1e-10)
        XCTAssertEqual(corners[2].x, 4.5, accuracy: 1e-10)
        XCTAssertEqual(corners[2].y, 7, accuracy: 1e-10)
        let text = try XCTUnwrap(String(data: PlanDXF.export(project: project, levelID: Level.groundID), encoding: .utf8))
        XCTAssertEqual(text.components(separatedBy: "0\nLINE\n8\nFURNITURE\n").count - 1, 4)
    }
    func testWallGeometryProducesOpeningAwareSegments() throws {
        var project = Project()
        let wall = Wall(start: .init(x: 0, y: 0), end: .init(x: 5, y: 0), height: 3, thickness: 0.2,
                        openings: [Opening(kind: .window, storedSillHeight: 0.8, offset: 3, width: 1, height: 1.2),
                                   Opening(kind: .door, offset: 0.75, width: 0.9, height: 2.1)])
        try Operation.insertWall(wall).apply(to: &project)
        let segments = WallGeometry.segments(for: wall)
        XCTAssertTrue(segments.contains(WallSolidSegment(start: 2.5, end: 3.5, bottom: 0, top: 0.8)))
        XCTAssertTrue(segments.contains(WallSolidSegment(start: 2.5, end: 3.5, bottom: 2, top: 3)))
        let volume = segments.reduce(0.0) { $0 + ($1.end - $1.start) * ($1.top - $1.bottom) * wall.thickness }
        let expectedVolume: Double = 2.382
        XCTAssertEqual(volume, expectedVolume, accuracy: 1e-10)
        XCTAssertEqual(WallGeometry.segments(for: Wall(start: .init(x: 0, y: 0), end: .init(x: 2, y: 0))), [WallSolidSegment(start: 0, end: 2, bottom: 0, top: 3)])
    }

    func testIFCEncodesSupplementaryUnicodeAsFullCodePoints() throws {
        var project = Project()
        try Operation.renameProject("Maison 🏠 Süd").apply(to: &project)
        try Operation.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)).apply(to: &project)
        let text = try XCTUnwrap(String(data: IFCExport.preview(project: project).data, encoding: .utf8))
        XCTAssertTrue(text.contains("\\X4\\0001F3E0\\X0\\"))
        XCTAssertFalse(text.contains("D83CDFe0".uppercased()))
    }
    func testRoomDoorProposalRequiresBoundaryAndFitsHost() throws {
        let project = try StudioHouseExample.make()
        let label = try XCTUnwrap(project.roomLabels?.first)
        let wall = try XCTUnwrap(project.walls.first(where: { $0.openings.isEmpty }))
        let openingID = UUID()
        let intent = ProjectIntent.addRoomDoor(roomLabelID: label.id, wallID: wall.id, openingID: openingID, offset: 2, width: 0.9, height: 2.1)
        let proposal = try ProjectProposal(intent: intent, project: project)
        var history = ProjectHistory(project: project)
        try proposal.apply(to: &history)
        let opening = try XCTUnwrap(history.project.walls.first(where: { $0.id == wall.id })?.openings.first)
        XCTAssertEqual(opening.id, openingID)
        XCTAssertEqual(opening.width, 0.9, accuracy: 1e-10)
        history.undo(); XCTAssertEqual(history.project, project)
        let tooWide = ProjectIntent.addRoomDoor(roomLabelID: label.id, wallID: wall.id, openingID: UUID(), offset: 2, width: 100, height: 2.1)
        XCTAssertThrowsError(try ProjectProposal(intent: tooWide, project: project))
        let wrongWall = ProjectIntent.addRoomDoor(roomLabelID: label.id, wallID: UUID(), openingID: UUID(), offset: 2, width: 0.9, height: 2.1)
        XCTAssertThrowsError(try ProjectProposal(intent: wrongWall, project: project))
    }
    func testRoomWallQueryRejectsStaleOrMissingRoom() throws {
        var project = try StudioHouseExample.make()
        let label = try XCTUnwrap(project.roomLabels?.first)
        let walls = try ProjectTools.walls(forRoomLabelID: label.id, in: project)
        XCTAssertEqual(Set(walls.map(\.id)), Set(label.wallIDs))
        XCTAssertThrowsError(try ProjectTools.walls(forRoomLabelID: UUID(), in: project))
        let wall = try XCTUnwrap(project.walls.first)
        try Operation.moveWall(wall.id, dx: 0.3, dy: 0.2).apply(to: &project)
        XCTAssertThrowsError(try ProjectTools.walls(forRoomLabelID: label.id, in: project))
    }
    func testWallThicknessIntentPreviewApplyUndoAndStaleGuard() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        let before = history.project
        let wall = try XCTUnwrap(before.walls.first)
        let intent = ProjectIntent.setWallThickness(wallID: wall.id, metres: 0.24)
        let encoded = try JSONEncoder().encode(intent)
        let decoded = try JSONDecoder().decode(ProjectIntent.self, from: encoded)
        let proposal = try ProjectProposal(intent: decoded, project: before)
        XCTAssertEqual(history.project, before)
        XCTAssertEqual(proposal.proposedProject.walls[0].thickness, 0.24, accuracy: 1e-10)
        try proposal.apply(to: &history)
        XCTAssertEqual(history.project, proposal.proposedProject)
        history.undo(); XCTAssertEqual(history.project, before)
        history.redo(); XCTAssertThrowsError(try proposal.apply(to: &history))
        XCTAssertThrowsError(try ProjectProposal(intent: .setWallThickness(wallID: wall.id, metres: -1), project: before))
        XCTAssertThrowsError(try ProjectProposal(intent: .setWallThickness(wallID: UUID(), metres: 0.24), project: before))
    }

    func testBoundedHistoryRetainsRecentEditsAndInvalidatesRedo() throws {
        var history = ProjectHistory(historyLimit: 2)
        try history.perform(.renameProject("First"))
        try history.perform(.renameProject("Second"))
        try history.perform(.renameProject("Third"))
        history.undo(); XCTAssertEqual(history.project.name, "Second")
        history.undo(); XCTAssertEqual(history.project.name, "First")
        XCTAssertFalse(history.canUndo)
        history.redo(); XCTAssertEqual(history.project.name, "Second")
        XCTAssertTrue(history.canRedo)
        XCTAssertThrowsError(try history.perform(.renameProject("")))
        XCTAssertTrue(history.canRedo)
        try history.perform(.renameProject("Replacement"))
        XCTAssertFalse(history.canRedo)
        history.undo(); XCTAssertEqual(history.project.name, "Second")
        history.redo(); XCTAssertEqual(history.project.name, "Replacement")
    }

    func testZeroHistoryLimitStillAppliesEditsWithoutUndo() throws {
        var history = ProjectHistory(historyLimit: 0)
        try history.performBatch([.renameProject("Changed"), .addWall(.init(x: 0, y: 0), .init(x: 2, y: 0))])
        XCTAssertEqual(history.project.name, "Changed")
        XCTAssertFalse(history.canUndo)
        history.undo(); XCTAssertEqual(history.project.walls.count, 1)
        XCTAssertFalse(history.canRedo)
    }

    func testInsertOpeningRecordIsValidatedAndAtomic() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 1, y: 0)))
        let wallID = history.project.walls[0].id
        var direct = history.project
        let before = direct
        let invalid = Opening(kind: .window, storedSillHeight: 0.9, offset: 0.5, width: 1.2, height: 1.4)
        XCTAssertThrowsError(try Operation.insertOpeningRecord(wallID: wallID, opening: invalid).apply(to: &direct))
        XCTAssertEqual(direct, before)
        let valid = Opening(kind: .window, storedSillHeight: 0.8, offset: 0.5, width: 0.6, height: 1.2)
        try history.perform(.insertOpeningRecord(wallID: wallID, opening: valid))
        XCTAssertEqual(history.project.walls[0].openings.first, valid)
        history.undo(); XCTAssertEqual(history.project, before)
    }
    func testBauScanRoomPackageReadsOnlyContainedPlan() throws {
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: temporary) }
        let package = temporary.appendingPathComponent("Synthetic.roomscan")
        try FileManager.default.createDirectory(at: package, withIntermediateDirectories: true)
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let fixture = try Data(contentsOf: root.appendingPathComponent("Tests/Fixtures/BauScanPlanSynthetic.json"))
        let plan = package.appendingPathComponent("plan.json")
        try fixture.write(to: plan)
        let result = try BauScanRoomPackage.readPlan(at: package)
        XCTAssertEqual(result, fixture)
        _ = try BauScanPlanPreview.preview(planJSON: result, on: Project(), targetLevelID: Level.groundID)
        XCTAssertEqual(try Data(contentsOf: plan), fixture)
        XCTAssertThrowsError(try BauScanRoomPackage.readPlan(at: temporary))
        try FileManager.default.removeItem(at: plan)
        XCTAssertThrowsError(try BauScanRoomPackage.readPlan(at: package))
        let outside = temporary.appendingPathComponent("outside.json")
        try fixture.write(to: outside)
        try FileManager.default.createSymbolicLink(at: plan, withDestinationURL: outside)
        XCTAssertThrowsError(try BauScanRoomPackage.readPlan(at: package))
        try FileManager.default.removeItem(at: plan)
        XCTAssertTrue(FileManager.default.createFile(atPath: plan.path, contents: nil))
        let handle = try FileHandle(forWritingTo: plan)
        try handle.truncate(atOffset: UInt64(BauScanRoomPackage.maximumPlanBytes + 1))
        try handle.close()
        XCTAssertThrowsError(try BauScanRoomPackage.readPlan(at: package))
    }

    func testBauScanPreviewTransformsAndAppliesAtomically() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Tests/Fixtures/BauScanPlanSynthetic.json"))
        var history = ProjectHistory()
        let level = Level(id: UUID(), name: "Upper", elevation: 3)
        try history.perform(.addLevel(level))
        let before = history.project
        let proposal = try BauScanPlanPreview.preview(planJSON: data, on: before, targetLevelID: level.id)
        XCTAssertEqual(history.project, before)
        XCTAssertEqual(proposal.sourceName, "Synthetic scan")
        XCTAssertEqual(proposal.targetLevelName, "Upper")
        XCTAssertEqual(proposal.wallCount, 1)
        XCTAssertEqual(proposal.openingCount, 1)
        let wall = try XCTUnwrap(proposal.proposedProject.walls.first)
        XCTAssertEqual(wall.start.x, 10, accuracy: 1e-8); XCTAssertEqual(wall.start.y, -20, accuracy: 1e-8)
        XCTAssertEqual(wall.end.x, 10, accuracy: 1e-8); XCTAssertEqual(wall.end.y, -24, accuracy: 1e-8)
        XCTAssertEqual(wall.levelID, level.id)
        let opening = try XCTUnwrap(wall.openings.first)
        XCTAssertEqual(opening.kind, .window); XCTAssertEqual(opening.offset, 2, accuracy: 1e-8)
        XCTAssertEqual(opening.sillHeight, 0.9, accuracy: 1e-8)
        XCTAssertTrue(proposal.warnings.contains { $0.contains("no imported host") })
        XCTAssertTrue(proposal.warnings.contains { $0.contains("unsupported kind") })
        try proposal.apply(to: &history)
        XCTAssertEqual(history.project, proposal.proposedProject)
        history.undo(); XCTAssertEqual(history.project, before)
        history.redo(); XCTAssertEqual(history.project, proposal.proposedProject)
        XCTAssertThrowsError(try proposal.apply(to: &history))
    }
    func testBauScanPreviewRejectsUnknownGeometryAndMissingLevel() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Tests/Fixtures/BauScanPlanSynthetic.json"))
        let project = Project()
        XCTAssertThrowsError(try BauScanPlanPreview.preview(planJSON: data, on: project, targetLevelID: UUID()))
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var walls = try XCTUnwrap(json["walls"] as? [[String: Any]])
        walls[0]["newGeometry"] = true; json["walls"] = walls
        let extended = try JSONSerialization.data(withJSONObject: json)
        XCTAssertThrowsError(try BauScanPlanPreview.preview(planJSON: extended, on: project, targetLevelID: Level.groundID))
        XCTAssertTrue(project.walls.isEmpty)
    }

    func testScanReviewIncludesOnlyExistingWallsOnDestinationLevel() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Tests/Fixtures/BauScanPlanSynthetic.json"))
        var project = Project()
        let upper = Level(id: UUID(), name: "Upper", elevation: 3)
        try Operation.addLevel(upper).apply(to: &project)
        let groundWall = Wall(start: .init(x: 0, y: 0), end: .init(x: 2, y: 0))
        let upperWall = Wall(start: .init(x: 0, y: 1), end: .init(x: 2, y: 1), levelID: upper.id)
        try Operation.insertWall(groundWall).apply(to: &project)
        try Operation.insertWall(upperWall).apply(to: &project)
        let ground = try BauScanPlanPreview.preview(planJSON: data, on: project, targetLevelID: Level.groundID)
        let upperPreview = try BauScanPlanPreview.preview(planJSON: data, on: project, targetLevelID: upper.id)
        XCTAssertEqual(ground.existingWalls.map(\.id), [groundWall.id])
        XCTAssertEqual(upperPreview.existingWalls.map(\.id), [upperWall.id])
    }
    func testIFCGeneratedIdentitiesRemainStableAcrossReexport() throws {
        let project = try TwoRoomHouseExample.make()
        let reopened = try ProjectCodec.decode(ProjectCodec.encode(project))
        let first = try IFCExport.preview(project: project)
        let second = try IFCExport.preview(project: reopened)
        XCTAssertEqual(first.data, second.data)
        XCTAssertEqual(first.omissions, second.omissions)
        var history = ProjectHistory(project: reopened)
        try history.perform(.renameProject("Renamed"))
        let changed = try IFCExport.preview(project: history.project)
        let before = try XCTUnwrap(String(data: first.data, encoding: .utf8))
        let after = try XCTUnwrap(String(data: changed.data, encoding: .utf8))
        let siteID = IFCGlobalID.encode(IFCGlobalID.derivedUUID(base: project.id, role: .site))
        let openingID = try XCTUnwrap(project.walls.flatMap(\.openings).first?.id)
        let voidID = IFCGlobalID.encode(IFCGlobalID.derivedUUID(base: openingID, role: .openingVoid))
        XCTAssertTrue(before.contains("IFCSITE('\(siteID)'")); XCTAssertTrue(after.contains("IFCSITE('\(siteID)'"))
        XCTAssertTrue(before.contains("IFCOPENINGELEMENT('\(voidID)'")); XCTAssertTrue(after.contains("IFCOPENINGELEMENT('\(voidID)'"))
    }
    func testIFCWallQuantitiesHaveStableIDsAndRejectCollisions() throws {
        var project = try StudioHouseExample.make()
        let wall = try XCTUnwrap(project.walls.first)
        let id = IFCGlobalID.derivedUUID(base: wall.id, role: .wallQuantities)
        let relation = IFCGlobalID.derivedUUID(base: wall.id, role: .wallQuantitiesRelationship)
        let first = try XCTUnwrap(String(data: IFCExport.preview(project: project).data, encoding: .utf8))
        let reopened = try ProjectCodec.decode(ProjectCodec.encode(project))
        let second = try XCTUnwrap(String(data: IFCExport.preview(project: reopened).data, encoding: .utf8))
        for value in [id, relation] {
            let encoded = IFCGlobalID.encode(value)
            XCTAssertTrue(first.contains(encoded)); XCTAssertTrue(second.contains(encoded))
        }
        project.walls.append(Wall(id: id, start: .init(x: 20, y: 0), end: .init(x: 21, y: 0)))
        XCTAssertThrowsError(try IFCExport.preview(project: project))
    }
    func testIFCGeneratedIdentityCollisionIsRejected() throws {
        let project = Project()
        let collision = IFCGlobalID.derivedUUID(base: project.id, role: .site)
        var history = ProjectHistory(project: project)
        try history.perform(.insertWall(Wall(id: collision, start: .init(x: 0, y: 0), end: .init(x: 4, y: 0))))
        XCTAssertThrowsError(try IFCExport.preview(project: history.project))
    }
    func testIFCGroundStoreyIdentityIsStableAndProjectScoped() throws {
        var first = ProjectHistory()
        try first.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        let project = first.project
        let ground = IFCGlobalID.groundStoreyUUID(projectID: project.id)
        let reopened = try ProjectCodec.decode(ProjectCodec.encode(project))
        XCTAssertEqual(IFCGlobalID.groundStoreyUUID(projectID: reopened.id), ground)
        let marker = "IFCBUILDINGSTOREY('\(IFCGlobalID.encode(ground))'"
        XCTAssertTrue(try XCTUnwrap(String(data: IFCExport.preview(project: project).data, encoding: .utf8)).contains(marker))
        XCTAssertTrue(try XCTUnwrap(String(data: IFCExport.preview(project: reopened).data, encoding: .utf8)).contains(marker))
        let other = Project()
        XCTAssertNotEqual(IFCGlobalID.groundStoreyUUID(projectID: other.id), ground)
        XCTAssertNotEqual(ground, project.id)
    }
    func testIFCGroundStoreyCollisionIsRejected() throws {
        let project = Project()
        let collision = IFCGlobalID.groundStoreyUUID(projectID: project.id)
        var history = ProjectHistory(project: project)
        try history.perform(.insertWall(Wall(id: collision, start: .init(x: 0, y: 0), end: .init(x: 4, y: 0))))
        XCTAssertThrowsError(try IFCExport.preview(project: history.project))
    }
    func testVersionFiveMigrationCreatesPersistentProjectIdentity() throws {
        let legacy = Data("{\"formatVersion\":5,\"name\":\"Legacy\",\"walls\":[]}".utf8)
        let result = try ProjectCodec.decodeWithMigration(legacy)
        XCTAssertTrue(result.wasMigrated)
        let migrated = result.project
        XCTAssertEqual(migrated.formatVersion, 6)
        let reopenedResult = try ProjectCodec.decodeWithMigration(ProjectCodec.encode(migrated))
        XCTAssertFalse(reopenedResult.wasMigrated)
        let reopened = reopenedResult.project
        XCTAssertEqual(reopened.id, migrated.id)
        XCTAssertEqual(reopened, migrated)
        XCTAssertNotEqual(Project().id, Project().id)
        let missingID = Data("{\"formatVersion\":6,\"name\":\"Invalid\",\"walls\":[]}".utf8)
        XCTAssertThrowsError(try ProjectCodec.decode(missingID))
        var collision = Project(); collision.id = Level.groundID
        XCTAssertThrowsError(try collision.validate())
    }
    func testCheckedInVersionFiveExamplesMigrateAndReopen() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for (name, roomCount) in [("StudioHouse", 1), ("TwoRoomHouse", 2)] {
            let url = root.appendingPathComponent("Examples/\(name).json")
            let original = try Data(contentsOf: url)
            let result = try ProjectCodec.decodeWithMigration(original)
            XCTAssertTrue(result.wasMigrated)
            XCTAssertEqual(result.project.detectedRooms().count, roomCount)
            let reopened = try ProjectCodec.decodeWithMigration(ProjectCodec.encode(result.project))
            XCTAssertFalse(reopened.wasMigrated)
            XCTAssertEqual(reopened.project, result.project)
            XCTAssertEqual(try Data(contentsOf: url), original)
        }
    }
    func testCheckedInFourRoomExampleReopens() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Examples/FourRoomHouse.json"))
        let result = try ProjectCodec.decodeWithMigration(data)
        XCTAssertFalse(result.wasMigrated)
        XCTAssertEqual(result.project.walls.count, 12)
        XCTAssertEqual(result.project.detectedRooms().count, 4)
        XCTAssertEqual(Set((result.project.roomLabels ?? []).map(\.name)), Set(["Living", "Kitchen", "Bedroom", "Bathroom"]))
        XCTAssertEqual(try ProjectCodec.decode(ProjectCodec.encode(result.project)), result.project)
    }
    func testIFCProjectIDPersistsAcrossExportsAndSaveReopen() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        let project = history.project
        let reopened = try ProjectCodec.decode(ProjectCodec.encode(project))
        let globalID = IFCGlobalID.encode(project.id)
        let first = try XCTUnwrap(String(data: IFCExport.preview(project: project).data, encoding: .utf8))
        let second = try XCTUnwrap(String(data: IFCExport.preview(project: reopened).data, encoding: .utf8))
        XCTAssertTrue(first.contains("IFCPROJECT('\(globalID)'"))
        XCTAssertTrue(second.contains("IFCPROJECT('\(globalID)'"))
    }
    func testIFCPreviewReportsOmissionsAndPreservesElementIDs() throws {
        let project = try TwoRoomHouseExample.make()
        let result = try IFCExport.preview(project: project)
        let text = try XCTUnwrap(String(data: result.data, encoding: .utf8))
        XCTAssertTrue(text.contains("FILE_SCHEMA(('IFC4'))"))
        XCTAssertTrue(text.contains(IFCGlobalID.encode(project.walls[0].id)))
        XCTAssertTrue(text.contains(IFCGlobalID.encode(try XCTUnwrap(project.walls[0].openings.first).id)))
        XCTAssertTrue(text.contains("IFCFURNITURE('\(IFCGlobalID.encode(try XCTUnwrap(project.furniture?.first).id))'"))
        XCTAssertTrue(result.omissions.contains { $0.contains("Furniture") })
        XCTAssertTrue(result.omissions.contains { $0.contains("Rooms") })
        XCTAssertTrue(result.omissions.contains { $0.contains("swing") })
        XCTAssertThrowsError(try IFCExport.preview(project: Project()))
    }
    func testIFCGlobalIDMatchesReferenceVectorsAndRoundTrips() throws {
        let vectors = [
            ("00000000-0000-0000-0000-000000000001", "0000000000000000000001"),
            ("00112233-4455-6677-8899-aabbccddeeff", "004I8pH5LcTuYPghlCtUx$"),
            ("ffffffff-ffff-ffff-ffff-ffffffffffff", "3$$$$$$$$$$$$$$$$$$$$$")
        ]
        for (text, encoded) in vectors {
            let id = try XCTUnwrap(UUID(uuidString: text))
            XCTAssertEqual(IFCGlobalID.encode(id), encoded)
            XCTAssertEqual(IFCGlobalID.decode(encoded), id)
        }
        XCTAssertNil(IFCGlobalID.decode("4$$$$$$$$$$$$$$$$$$$$$"))
        XCTAssertNil(IFCGlobalID.decode("000000000000000000000!"))
        XCTAssertNil(IFCGlobalID.decode("short"))
        for _ in 0..<100 { let id = UUID(); XCTAssertEqual(IFCGlobalID.decode(IFCGlobalID.encode(id)), id) }
    }
    func testPlanPDFIncludesDoorSwingAndChecksItsExtents() throws {
        let door = Opening(swing: .right, offset: 2, width: 0.9)
        let wall = Wall(start: .init(x: 0, y: 0), end: .init(x: 4, y: 0), openings: [door])
        var history = ProjectHistory()
        try history.perform(.insertWall(wall))
        let text = try XCTUnwrap(String(data: PlanPDF.export(project: history.project, levelID: Level.groundID), encoding: .utf8))
        XCTAssertEqual(text.components(separatedBy: "% schematic door swing").count - 1, 1)
        XCTAssertTrue(text.contains("[3 3] 0 d"))
        let item = Furniture(id: UUID(), levelID: Level.groundID, kind: .chair, position: .init(x: 2, y: 15.8), width: 0.2, depth: 0.2, rotation: 0)
        try history.perform(.addFurniture(item))
        // The wall and furniture fit, but the door swings beyond the sheet.
        var withoutSwing = history.project
        withoutSwing.walls[0].openings.removeAll()
        XCTAssertNoThrow(try PlanPDF.export(project: withoutSwing, levelID: Level.groundID))
        XCTAssertThrowsError(try PlanPDF.export(project: history.project, levelID: Level.groundID))
    }
    func testPlanPDFUsesDoorSwingForBothHingesAndSides() throws {
        for hinge in DoorHinge.allCases {
            for swing in DoorSwing.allCases {
                let door = Opening(hinge: hinge, swing: swing, offset: 2, width: 0.9)
                let wall = Wall(start: .init(x: 0, y: 0), end: .init(x: 3, y: 4), openings: [door])
                var history = ProjectHistory(); try history.perform(.insertWall(wall))
                let text = try XCTUnwrap(String(data: PlanPDF.export(project: history.project, levelID: Level.groundID), encoding: .utf8))
                XCTAssertEqual(text.components(separatedBy: "% schematic door swing").count - 1, 1)
            }
        }
    }
    func testPlanPDFIncludesDetectedRoomsWithAreaCaveat() throws {
        let project = try TwoRoomHouseExample.make()
        let text = try XCTUnwrap(String(data: PlanPDF.export(project: project, levelID: Level.groundID), encoding: .utf8))
        XCTAssertEqual(text.components(separatedBy: "% detected centre-line room label").count - 1, 2)
        XCTAssertTrue(text.contains("(Living) Tj"))
        XCTAssertTrue(text.contains("(Bedroom) Tj"))
        XCTAssertTrue(text.contains("(24.00 m2 centre-line) Tj"))
        XCTAssertTrue(text.contains("unsupported faces may be omitted"))
    }
    func testPlanPDFDisclosesRoomNameReplacementAndOmittedLabel() throws {
        var project = try StudioHouseExample.make()
        project.roomLabels?[0].name = "Sofa 🏠"
        let renamed = try XCTUnwrap(String(data: PlanPDF.export(project: project, levelID: Level.groundID), encoding: .utf8))
        XCTAssertTrue(renamed.contains("(Sofa ?) Tj"))
        XCTAssertTrue(renamed.contains("unsupported characters replaced"))
        // This U-shaped room has its polygon centroid in the exterior notch.
        var narrow = ProjectHistory()
        let p = [PlanPoint(x: 0, y: 0), .init(x: 3, y: 0), .init(x: 3, y: 3), .init(x: 2, y: 3), .init(x: 2, y: 1), .init(x: 1, y: 1), .init(x: 1, y: 3), .init(x: 0, y: 3)]
        try narrow.performBatch(p.indices.map { .addWall(p[$0], p[($0 + 1) % p.count]) })
        let omitted = try XCTUnwrap(String(data: PlanPDF.export(project: narrow.project, levelID: Level.groundID), encoding: .utf8))
        XCTAssertFalse(omitted.contains("% detected centre-line room label"))
        XCTAssertTrue(omitted.contains("labels may be omitted"))
    }
    func testPlanPDFMovesRoomLabelAwayFromCentralFurniture() throws {
        var history = ProjectHistory()
        let p = [PlanPoint(x: 0, y: 0), .init(x: 8, y: 0), .init(x: 8, y: 6), .init(x: 0, y: 6)]
        try history.performBatch(p.indices.map { .addWall(p[$0], p[($0 + 1) % p.count]) })
        try history.perform(.addFurniture(Furniture.make(.table, at: .init(x: 4, y: 3), levelID: Level.groundID)))
        let text = try XCTUnwrap(String(data: PlanPDF.export(project: history.project, levelID: Level.groundID), encoding: .utf8))
        let regex = try NSRegularExpression(pattern: #"% detected centre-line room label\nBT /F1 8 Tf ([0-9.]+) ([0-9.]+) Td"#)
        let match = try XCTUnwrap(regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)))
        let xRange = try XCTUnwrap(Range(match.range(at: 1), in: text))
        let yRange = try XCTUnwrap(Range(match.range(at: 2), in: text))
        let labelX = try XCTUnwrap(Double(text[xRange])) + 16 // half the conservative width of “Room”
        let labelY = try XCTUnwrap(Double(text[yRange]))
        let centroidX = 36 + 4.1 * PlanPDF.pointsPerMetre
        let centroidY = PlanPDF.pageHeight - 100 - 3.1 * PlanPDF.pointsPerMetre
        XCTAssertGreaterThan(hypot(labelX - centroidX, labelY - centroidY), 10)
        XCTAssertFalse(text.contains("labels may be omitted"))
    }
    func testPlanPDFOmitsRoomLabelWhenFurnitureCoversRoom() throws {
        var history = ProjectHistory()
        let p = [PlanPoint(x: 0, y: 0), .init(x: 8, y: 0), .init(x: 8, y: 6), .init(x: 0, y: 6)]
        try history.performBatch(p.indices.map { .addWall(p[$0], p[($0 + 1) % p.count]) })
        let obstacle = Furniture(id: UUID(), levelID: Level.groundID, kind: .table, position: .init(x: 4, y: 3), width: 7.5, depth: 5.5, rotation: 0)
        try history.perform(.addFurniture(obstacle))
        let text = try XCTUnwrap(String(data: PlanPDF.export(project: history.project, levelID: Level.groundID), encoding: .utf8))
        XCTAssertFalse(text.contains("% detected centre-line room label"))
        XCTAssertTrue(text.contains("labels may be omitted"))
    }
    func testUniqueWallHitProjectsAndRejectsJunctionTies() throws {
        let first = Wall(start: .init(x: 0, y: 0), end: .init(x: 4, y: 0))
        let second = Wall(start: .init(x: 4, y: 0), end: .init(x: 4, y: 3))
        let hit = try XCTUnwrap(uniqueWallHit(at: .init(x: 2, y: 0.1), walls: [first, second], tolerance: 0.2))
        XCTAssertEqual(hit.wallID, first.id)
        XCTAssertEqual(hit.offset, 2, accuracy: 1e-8)
        XCTAssertNil(uniqueWallHit(at: .init(x: 4, y: 0), walls: [first, second], tolerance: 0.2))
        XCTAssertNil(uniqueWallHit(at: .init(x: 2, y: 1), walls: [first], tolerance: 0.2))
        XCTAssertNil(uniqueWallHit(at: .init(x: 5, y: 0), walls: [first], tolerance: 2))
        let distant = Wall(start: .init(x: 1_000_000, y: 1_000_000), end: .init(x: 1_000_003, y: 1_000_004))
        let projected = try XCTUnwrap(uniqueWallHit(at: .init(x: 1_000_001.42, y: 1_000_002.06), walls: [distant], tolerance: 0.2))
        XCTAssertEqual(projected.offset, 2.5, accuracy: 1e-8)
        XCTAssertEqual(projected.distance, 0.1, accuracy: 1e-8)
    }
    func testOpeningHitSelectsOnlyHostedOpeningAndRejectsJunctions() throws {
        let door = Opening(offset: 1.2, width: 0.9)
        let window = Opening(kind: .window, offset: 3, width: 1.2, height: 1.4)
        let wall = Wall(start: .init(x: 0, y: 0), end: .init(x: 5, y: 0), openings: [door, window])
        let vertical = Wall(start: .init(x: 5, y: 0), end: .init(x: 5, y: 3))
        let hit = try XCTUnwrap(uniqueOpeningHit(at: .init(x: 3.1, y: 0.05), walls: [wall, vertical], tolerance: 0.2))
        XCTAssertEqual(hit.wallID, wall.id)
        XCTAssertEqual(hit.openingID, window.id)
        XCTAssertEqual(uniqueOpeningHit(at: .init(x: 1.2, y: 0), walls: [wall], tolerance: 0.2)?.openingID, door.id)
        XCTAssertNil(uniqueOpeningHit(at: .init(x: 2, y: 0), walls: [wall], tolerance: 0.2))
        XCTAssertNil(uniqueOpeningHit(at: .init(x: 5, y: 0), walls: [wall, vertical], tolerance: 0.2))
        XCTAssertNil(uniqueOpeningHit(at: .init(x: 3, y: 1), walls: [wall], tolerance: 0.2))
        // If imported records touch, a hit exactly at their shared edge is ambiguous.
        let touching = Wall(start: .init(x: 0, y: 0), end: .init(x: 3, y: 0), openings: [Opening(offset: 0.5, width: 1), Opening(offset: 1.5, width: 1)])
        XCTAssertNil(uniqueOpeningHit(at: .init(x: 1, y: 0), walls: [touching], tolerance: 0.2))
    }
    func testExplicitOpeningPlacementIsValidatedReplayableAndUndoable() throws {
        var history = ProjectHistory()
        let wall = Wall(start: .init(x: 0, y: 0), end: .init(x: 4, y: 0))
        try history.perform(.insertWall(wall))
        let proposal = Operation.placeOpening(wallID: wall.id, kind: .door, offset: 1)
        let replay = try JSONDecoder().decode(Operation.self, from: JSONEncoder().encode(proposal))
        let before = history.project
        try history.perform(replay)
        let opening = try XCTUnwrap(history.project.walls[0].openings.first)
        XCTAssertEqual(opening.offset, 1, accuracy: 1e-8)
        let after = history.project
        XCTAssertThrowsError(try history.perform(.placeOpening(wallID: wall.id, kind: .window, offset: 1)))
        XCTAssertThrowsError(try history.perform(.placeOpening(wallID: wall.id, kind: .door, offset: 0.1)))
        XCTAssertEqual(history.project, after)
        history.undo(); XCTAssertEqual(history.project, before)
        history.redo(); XCTAssertEqual(history.project, after)
    }
    func testPlanDXFContainsMetreUnitsAndHostedOpeningLayers() throws {
        let project = try TwoRoomHouseExample.make()
        let data = try PlanDXF.export(project: project, levelID: Level.groundID)
        let text = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(text.contains("9\n$INSUNITS\n70\n6\n"))
        XCTAssertTrue(text.contains("0\nLINE\n8\nDOORS\n"))
        XCTAssertTrue(text.contains("0\nARC\n8\nDOORS\n"))
        XCTAssertTrue(text.contains("0\nLINE\n8\nWINDOWS\n"))
        XCTAssertTrue(text.hasSuffix("0\nEOF\n"))
        XCTAssertThrowsError(try PlanDXF.export(project: project, levelID: UUID()))
        XCTAssertThrowsError(try PlanDXF.export(project: Project(), levelID: Level.groundID))
    }
    func testDXFDoorSwingArcsMatchModelForBothHingesAndSides() throws {
        for hinge in DoorHinge.allCases {
            for swing in DoorSwing.allCases {
                let opening = Opening(hinge: hinge, swing: swing, offset: 2, width: 0.9)
                let wall = Wall(start: .init(x: 100, y: -50), end: .init(x: 104, y: -47), openings: [opening])
                var history = ProjectHistory()
                try history.perform(.insertWall(wall))
                let text = try XCTUnwrap(String(data: PlanDXF.export(project: history.project, levelID: Level.groundID), encoding: .utf8))
                let marker = "0\nARC\n8\nDOORS\n"
                let after = try XCTUnwrap(text.components(separatedBy: marker).dropFirst().first)
                let tokens = after.components(separatedBy: "\n")
                var fields: [String: Double] = [:]
                for i in stride(from: 0, to: min(tokens.count - 1, 14), by: 2) { fields[tokens[i]] = Double(tokens[i + 1]) }
                let cx = try XCTUnwrap(fields["10"]), cy = try XCTUnwrap(fields["20"]), radius = try XCTUnwrap(fields["40"])
                let first = try XCTUnwrap(fields["50"]) * .pi / 180, last = try XCTUnwrap(fields["51"]) * .pi / 180
                XCTAssertEqual(radius, opening.width, accuracy: 1e-8)
                let arcEnds = [PlanPoint(x: cx + radius * cos(first), y: cy + radius * sin(first)), PlanPoint(x: cx + radius * cos(last), y: cy + radius * sin(last))]
                let expected = doorSwingArc(wall: wall, opening: opening, steps: 1)
                XCTAssertEqual(expected.count, 2)
                for endpoint in expected { XCTAssertTrue(arcEnds.contains { $0.distance(to: endpoint) < 1e-6 }) }
                let sweep = (last - first + 2 * .pi).truncatingRemainder(dividingBy: 2 * .pi)
                XCTAssertEqual(sweep, .pi / 2, accuracy: 1e-6)
            }
        }
    }
    func testSaveStateDoesNotMarkReplacementProjectSavedFromStaleExport() throws {
        let empty = Project()
        var state = ProjectSaveState(savedProject: empty)
        XCTAssertFalse(state.hasUnsavedChanges(empty))
        var firstHistory = ProjectHistory()
        try firstHistory.perform(.renameProject("First"))
        let first = firstHistory.project, firstSession = state.sessionID
        XCTAssertTrue(state.hasUnsavedChanges(first))
        state.replaceSession(savedProject: nil)
        XCTAssertTrue(state.hasUnsavedChanges(empty))
        XCTAssertFalse(state.markSaved(first, sessionID: firstSession))
        XCTAssertTrue(state.hasUnsavedChanges(empty))
        let current = state.sessionID
        XCTAssertTrue(state.markSaved(empty, sessionID: current))
        XCTAssertFalse(state.hasUnsavedChanges(empty))
        XCTAssertTrue(state.hasUnsavedChanges(first))
        state.markUnsaved()
        XCTAssertTrue(state.hasUnsavedChanges(empty))
    }
    func testRoomScheduleReportsCentreLineAreasAndCoverage() throws {
        let project = try TwoRoomHouseExample.make()
        let csv = try XCTUnwrap(String(data: RoomSchedule.csv(project: project), encoding: .utf8))
        XCTAssertTrue(csv.contains("Centre-line area (m2)"))
        XCTAssertTrue(csv.contains("\"Living\""))
        XCTAssertTrue(csv.contains("\"Bedroom\""))
        XCTAssertTrue(csv.contains("\"24.0\""))
        XCTAssertTrue(csv.contains("incomplete or unsupported geometry may be omitted"))
        XCTAssertTrue(csv.contains(try XCTUnwrap(project.roomLabels?.first?.id.uuidString)))
        let empty = try XCTUnwrap(String(data: RoomSchedule.csv(project: Project()), encoding: .utf8))
        XCTAssertTrue(empty.contains("No detected rooms"))
        XCTAssertTrue(empty.contains("may be omitted"))
    }
    func testRoomScheduleProtectsSpreadsheetFormulaNames() throws {
        var history = ProjectHistory(project: try StudioHouseExample.make())
        var label = try XCTUnwrap(history.project.roomLabels?.first)
        label.name = "=1+1"
        try history.perform(.renameRoom(label))
        let csv = try XCTUnwrap(String(data: RoomSchedule.csv(project: history.project), encoding: .utf8))
        XCTAssertTrue(csv.contains("\"'=1+1\""))
    }
    func testOpeningScheduleContainsHostedOpeningsAndEscapesLevelNames() throws {
        var history = ProjectHistory()
        let level = Level(id: UUID(), name: "Upper, \"Nord\"", elevation: 3)
        try history.perform(.addLevel(level))
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 5, y: 0), levelID: level.id))
        let wallID = history.project.walls[0].id
        try history.perform(.addWindow(wallID))
        let opening = try XCTUnwrap(history.project.walls[0].openings.first)
        let csv = try XCTUnwrap(String(data: OpeningSchedule.csv(project: history.project), encoding: .utf8))
        XCTAssertTrue(csv.contains("\"Upper, \"\"Nord\"\"\""))
        XCTAssertTrue(csv.contains(wallID.uuidString))
        XCTAssertTrue(csv.contains(opening.id.uuidString))
        XCTAssertTrue(csv.contains("\"Window\",\"2.5\",\"1.2\",\"1.4\",\"0.9\""))
        XCTAssertEqual(csv.components(separatedBy: "\r\n").count, 3)
        var invalid = history.project; invalid.formatVersion = 999
        XCTAssertThrowsError(try OpeningSchedule.csv(project: invalid))
    }
    func testOpeningScheduleProtectsSpreadsheetFormulaNames() throws {
        var history = ProjectHistory()
        let level = Level(id: UUID(), name: "=1+1", elevation: 3)
        try history.perform(.addLevel(level))
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0), levelID: level.id))
        try history.perform(.addDoor(history.project.walls[0].id))
        let csv = try XCTUnwrap(String(data: OpeningSchedule.csv(project: history.project), encoding: .utf8))
        XCTAssertTrue(csv.contains("\"'=1+1\""))
    }
    func testWallLengthEditCarriesJoinedEndpointAndOpening() throws {
        var history = ProjectHistory()
        let points = [PlanPoint(x: 0, y: 0), .init(x: 4, y: 0), .init(x: 4, y: 3), .init(x: 0, y: 3)]
        try history.performBatch(points.indices.map { .addWall(points[$0], points[($0 + 1) % points.count]) })
        let selected = history.project.walls[0].id, neighbour = history.project.walls[1].id
        try history.perform(.addDoor(neighbour))
        let room = try XCTUnwrap(history.project.detectedRooms().first)
        let label = RoomLabel(id: UUID(), levelID: Level.groundID, wallIDs: room.wallIDs, name: "Room")
        try history.perform(.renameRoom(label))
        let before = history.project
        let oldOpening = before.walls[1].openings[0]
        try history.perform(.updateWall(selected, length: 5, height: 3, thickness: 0.2))
        let after = history.project
        XCTAssertEqual(after.walls[0].end, after.walls[1].start)
        XCTAssertEqual(after.walls[1].openings[0].id, oldOpening.id)
        XCTAssertEqual(after.walls[1].openings[0].offset, oldOpening.offset + after.walls[1].length - before.walls[1].length, accuracy: 1e-8)
        XCTAssertEqual(try XCTUnwrap(after.detectedRooms().first).area, 13.5, accuracy: 1e-8)
        XCTAssertEqual(after.roomLabels?.first?.id, label.id)
        XCTAssertEqual(try ProjectCodec.decode(ProjectCodec.encode(after)), after)
        history.undo(); XCTAssertEqual(history.project, before)
        history.redo(); XCTAssertEqual(history.project, after)
    }
    func testWallLengthEditRejectsNewCrossingAtomically() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        try history.perform(.addWall(.init(x: 5, y: -1), .init(x: 5, y: 1)))
        let before = history.project
        XCTAssertThrowsError(try history.perform(.updateWall(before.walls[0].id, length: 6, height: 3, thickness: 0.2)))
        XCTAssertEqual(history.project, before)
    }
    func testWallLengthEditRejectsInvalidAdjacentOpening() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        try history.perform(.addWall(.init(x: 4, y: 0), .init(x: 0, y: 0.5)))
        try history.perform(.addDoor(history.project.walls[1].id))
        let before = history.project
        var direct = before
        XCTAssertThrowsError(try Operation.updateWall(before.walls[0].id, length: 0.1, height: 3, thickness: 0.2).apply(to: &direct))
        XCTAssertEqual(direct, before)
    }
    func testRecoverySessionDoesNotOverwriteWhileAnotherWriterHoldsLock() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("draft.json")
        var session = try ProjectDraftSession(url: url)
        let descriptor = open(url.appendingPathExtension("lock").path, O_CREAT | O_RDWR, mode_t(0o600))
        XCTAssertGreaterThanOrEqual(descriptor, 0)
        guard descriptor >= 0 else { return }
        defer { close(descriptor) }
        XCTAssertEqual(flock(descriptor, LOCK_EX | LOCK_NB), 0)
        XCTAssertThrowsError(try session.save(Project())) { error in
            guard case ProjectDraftSession.Conflict.writeInProgress = error else { return XCTFail("Expected a busy recovery lock: \(error)") }
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(flock(descriptor, LOCK_UN), 0)
        let project = Project()
        try session.save(project)
        XCTAssertEqual(try ProjectCodec.decode(Data(contentsOf: url)), project)
    }
    func testConnectedMoveRejectsNewCrossingWithoutLosingHistory() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        try history.perform(.addWall(.init(x: 2, y: 1), .init(x: 2, y: 3)))
        let wallID = history.project.walls[0].id
        let before = history.project
        XCTAssertThrowsError(try history.perform(.moveConnectedWall(wallID, dx: 0, dy: 2)))
        XCTAssertEqual(history.project, before)
        history.undo()
        XCTAssertEqual(history.project.walls.count, 1)
        history.redo()
        XCTAssertEqual(history.project, before)
    }
    func testConnectedMoveAllowsExistingCrossingsToBeRepaired() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        try history.perform(.addWall(.init(x: 2, y: -1), .init(x: 2, y: 1)))
        let wallID = history.project.walls[0].id
        try history.perform(.moveConnectedWall(wallID, dx: 0, dy: 0.2))
        XCTAssertEqual(history.project.walls[0].start.y, 0.2, accuracy: 1e-8)
        try history.perform(.moveConnectedWall(wallID, dx: 0, dy: 2))
        XCTAssertEqual(history.project.walls[0].start.y, 2.2, accuracy: 1e-8)
    }
    func testImportRejectsUnknownFieldsWithoutChangingSource() throws {
        let project = try StudioHouseExample.make()
        let encoded = try ProjectCodec.encode(project)
        var root = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        var walls = try XCTUnwrap(root["walls"] as? [[String: Any]])
        var openings = try XCTUnwrap(walls[0]["openings"] as? [[String: Any]])
        openings[0]["fireRating"] = "future metadata"
        walls[0]["openings"] = openings
        root["walls"] = walls
        let extended = try JSONSerialization.data(withJSONObject: root)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("project.json")
        try extended.write(to: url)
        XCTAssertThrowsError(try ProjectCodec.decode(Data(contentsOf: url))) { error in
            XCTAssertTrue(error.localizedDescription.contains("walls[0].openings[0]"))
            XCTAssertTrue(error.localizedDescription.contains("fireRating"))
        }
        XCTAssertThrowsError(try ProjectDraftSession(url: url))
        XCTAssertEqual(try Data(contentsOf: url), extended)
        var topLevel = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        topLevel["extra"] = true
        XCTAssertThrowsError(try ProjectCodec.decode(JSONSerialization.data(withJSONObject: topLevel)))
    }
    func testPlanPDFUsesFixedScaleAndRejectsOversize() throws {
        var history = ProjectHistory()
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        let wallID = try XCTUnwrap(history.project.walls.first?.id)
        try history.perform(.addDoor(wallID))
        let data = try PlanPDF.export(project: history.project, levelID: Level.groundID)
        let text = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(text.hasPrefix("%PDF-1.4"))
        XCTAssertTrue(text.contains("1:100 - print at actual size"))
        XCTAssertTrue(text.contains("(D) Tj"))
        let calibration = try XCTUnwrap(text.components(separatedBy: "% scale calibration: five metres\n").dropFirst().first)
        let line = try XCTUnwrap(calibration.split(separator: "\n").first)
        let tokens = line.split(separator: " ")
        XCTAssertGreaterThanOrEqual(tokens.count, 9)
        guard tokens.count >= 9 else { return }
        let start = try XCTUnwrap(Double(tokens[2])), end = try XCTUnwrap(Double(tokens[5]))
        XCTAssertEqual((end - start) * 25.4 / 72, 50, accuracy: 0.0001)
        XCTAssertEqual(PlanPDF.pointsPerMetre * 0.0254 / 72 * 100, 1, accuracy: 1e-12)
        XCTAssertThrowsError(try PlanPDF.export(project: history.project, levelID: UUID()))
        XCTAssertThrowsError(try PlanPDF.export(project: Project(), levelID: Level.groundID))
        try history.perform(.addWall(.init(x: 0, y: 1), .init(x: 100, y: 1)))
        XCTAssertThrowsError(try PlanPDF.export(project: history.project, levelID: Level.groundID))
    }
    func testPlanPDFNamesAreEscapedAndUnsupportedTextIsDisclosed() throws {
        var project = Project()
        project.name = "Haus (A) \\ Süd 🏠"
        let upper = Level(id: UUID(), name: "Upper (1)", elevation: 3)
        try Operation.addLevel(upper).apply(to: &project)
        try Operation.addWall(.init(x: 0, y: 0), .init(x: 3, y: 0), levelID: upper.id).apply(to: &project)
        let pdf = try PlanPDF.export(project: project, levelID: upper.id)
        let text = try XCTUnwrap(String(data: pdf, encoding: .utf8))
        XCTAssertTrue(text.contains("Project: Haus \\(A\\) \\\\ S\\374d ?"))
        XCTAssertTrue(text.contains("Floor plan: Upper \\(1\\)"))
        XCTAssertTrue(text.contains("unsupported characters replaced"))
        project.name = String(repeating: "W", count: 100)
        let longText = try XCTUnwrap(String(data: PlanPDF.export(project: project, levelID: upper.id), encoding: .utf8))
        XCTAssertTrue(longText.contains(String(repeating: "W", count: 55) + "..."))
        XCTAssertTrue(longText.contains("Names shortened"))
    }
    func testConnectedWallMoveKeepsRoomAndHostedOpeningUndoable() throws {
        var history = ProjectHistory()
        let points = [PlanPoint(x: 0, y: 0), .init(x: 4, y: 0), .init(x: 4, y: 3), .init(x: 0, y: 3)]
        try history.performBatch(points.indices.map { .addWall(points[$0], points[($0 + 1) % points.count]) })
        let movedID = history.project.walls[2].id
        let adjacentID = history.project.walls[3].id
        try history.perform(.addDoor(adjacentID))
        let before = history.project
        let opening = try XCTUnwrap(before.walls[3].openings.first)
        try history.perform(.moveConnectedWall(movedID, dx: 0, dy: 1))
        let after = history.project
        XCTAssertEqual(after.walls[1].end, .init(x: 4, y: 4))
        XCTAssertEqual(after.walls[3].start, .init(x: 0, y: 4))
        XCTAssertEqual(after.walls[3].openings[0].id, opening.id)
        XCTAssertEqual(after.walls[3].openings[0].offset, opening.offset + 1, accuracy: 1e-8)
        XCTAssertEqual(try XCTUnwrap(after.detectedRooms().first).area, 16, accuracy: 1e-8)
        XCTAssertEqual(try ProjectCodec.decode(ProjectCodec.encode(after)), after)
        history.undo(); XCTAssertEqual(history.project, before)
        history.redo(); XCTAssertEqual(history.project, after)
        XCTAssertThrowsError(try history.perform(.moveConnectedWall(movedID, dx: 0, dy: -3.8)))
        XCTAssertEqual(history.project, after)
    }
    func testConnectedMoveDoesNotAffectOtherLevelsOrPartiallyApply() throws {
        var history = ProjectHistory()
        let upper = Level(id: UUID(), name: "Upper", elevation: 3)
        try history.perform(.addLevel(upper))
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 4, y: 0)))
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 0, y: 3)))
        try history.perform(.addWall(.init(x: 0, y: 0), .init(x: 0, y: 3), levelID: upper.id))
        let wallID = history.project.walls[0].id
        let upperWall = history.project.walls[2]
        try history.perform(.moveConnectedWall(wallID, dx: 0, dy: 1))
        XCTAssertEqual(history.project.walls[2], upperWall)
        var direct = history.project
        let before = direct
        XCTAssertThrowsError(try Operation.moveConnectedWall(wallID, dx: 0, dy: 2).apply(to: &direct))
        XCTAssertEqual(direct, before)
    }
    func testRoomAreaSurvivesLargeCoordinateTranslationAndRoundTrip() throws {
        let origin = 1_000_000_000.0
        let points = [PlanPoint(x: origin, y: origin), PlanPoint(x: origin + 4, y: origin),
                      PlanPoint(x: origin + 4, y: origin + 3), PlanPoint(x: origin, y: origin + 3)]
        var history = ProjectHistory()
        try history.performBatch(points.indices.map { .addWall(points[$0], points[($0 + 1) % points.count]) })
        let saved = try ProjectCodec.decode(ProjectCodec.encode(history.project))
        let room = try XCTUnwrap(saved.detectedRooms().first)
        XCTAssertEqual(saved.detectedRooms().count, 1)
        XCTAssertEqual(room.area, 12, accuracy: 0.0001)
        XCTAssertEqual(room.labelPosition.x, origin + 2, accuracy: 0.0001)
        XCTAssertEqual(room.labelPosition.y, origin + 1.5, accuracy: 0.0001)
        history.undo()
        XCTAssertTrue(history.project.walls.isEmpty)
        history.redo()
        XCTAssertEqual(history.project, saved)
    }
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
        let initial = Project()
        var first = ProjectHistory(project: initial), second = ProjectHistory(project: initial)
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
        XCTAssertEqual(project.formatVersion, 6)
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
        XCTAssertEqual(project.formatVersion, 6)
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
        XCTAssertEqual(project.formatVersion, 6)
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
        XCTAssertEqual(try ProjectCodec.decode(legacy).formatVersion, 6)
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
    func testRecoverySessionPreservesInterveningChanges() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("draft.json")
        var first = try ProjectDraftSession(url: url)
        var second = try ProjectDraftSession(url: url)
        XCTAssertNil(first.recoveredProject)
        var history = ProjectHistory()
        try history.perform(.renameProject("First"))
        try first.save(history.project)
        let original = try Data(contentsOf: url)
        try history.perform(.renameProject("Second"))
        XCTAssertThrowsError(try second.save(history.project)) { XCTAssertTrue($0 is ProjectDraftSession.Conflict) }
        XCTAssertEqual(try Data(contentsOf: url), original)
        try first.save(history.project)
        var third = try ProjectDraftSession(url: url)
        XCTAssertEqual(third.recoveredProject, history.project)
        try FileManager.default.removeItem(at: url)
        XCTAssertThrowsError(try third.save(history.project)) { XCTAssertTrue($0 is ProjectDraftSession.Conflict) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }
    func testRecoverySessionRejectsDamagedDraftWithoutModifyingIt() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("draft.json")
        let bytes = Data("damaged".utf8)
        try bytes.write(to: url)
        XCTAssertThrowsError(try ProjectDraftSession(url: url))
        XCTAssertEqual(try Data(contentsOf: url), bytes)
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
    func testFourRoomHouseExampleCanReopenAndExport() throws {
        let project = try FourRoomHouseExample.make()
        let rooms = project.detectedRooms()
        XCTAssertEqual(project.walls.count, 12)
        XCTAssertEqual(rooms.count, 4)
        XCTAssertTrue(rooms.allSatisfy { abs($0.area - 12) < 1e-8 })
        XCTAssertEqual(Set((project.roomLabels ?? []).map(\.name)), Set(["Living", "Kitchen", "Bedroom", "Bathroom"]))
        XCTAssertEqual(ProjectSummary(project: project).doorCount, 4)
        XCTAssertEqual(ProjectSummary(project: project).windowCount, 2)
        XCTAssertEqual(try ProjectCodec.decode(ProjectCodec.encode(project)), project)
        XCTAssertNoThrow(try PlanPDF.export(project: project, levelID: Level.groundID))
        XCTAssertNoThrow(try PlanDXF.export(project: project, levelID: Level.groundID))
    }
    func testInvalidFilesAndDegenerateWallsAreRejected() throws {
        var project = Project()
        XCTAssertThrowsError(try Operation.addWall(.init(x: 0, y: 0), .init(x: 0, y: 0)).apply(to: &project))
        project.formatVersion = 7
        XCTAssertThrowsError(try project.validate())
    }
}
