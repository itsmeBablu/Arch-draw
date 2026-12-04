import Foundation

public struct IFCExportResult {
    public let data: Data
    public let omissions: [String]
}

/// Experimental IFC4 export of straight walls, hosted openings and schematic furniture. Callers must
/// present every omission to the user before saving or sharing this output.
public enum IFCExport {
    public static func preview(project: Project) throws -> IFCExportResult {
        try project.validate()
        guard !project.walls.isEmpty else { throw ProjectError.invalid("Add walls before exporting IFC.") }
        let groundID = IFCGlobalID.groundStoreyUUID(projectID: project.id)
        var modelIDs: Set<UUID> = [project.id]
        for level in project.additionalLevels ?? [] { modelIDs.insert(level.id) }
        for wall in project.walls {
            modelIDs.insert(wall.id)
            for opening in wall.openings { modelIDs.insert(opening.id) }
        }
        for room in project.roomLabels ?? [] { modelIDs.insert(room.id) }
        for item in project.furniture ?? [] { modelIDs.insert(item.id) }
        guard !modelIDs.contains(groundID) else { throw ProjectError.invalid("The project contains an IFC ground-storey identifier collision; export was cancelled.") }
        var omissions: [String] = []
        if !(project.furniture ?? []).isEmpty { omissions.append("Furniture is exported as schematic boxes without detailed materials or geometry.") }
        omissions.append("Rooms, room names and derived room areas are not exported.")
        if project.walls.flatMap(\.openings).contains(where: { $0.kind != .window }) {
            omissions.append("Door hinge and swing are not exported; doors are schematic closed panels.")
        }
        if project.walls.flatMap(\.openings).contains(where: { $0.kind == .window }) {
            omissions.append("Window frames and detailed glazing are not exported; windows are schematic panels.")
        }
        omissions.append("Wall joins, materials and construction details are not exported.")
        omissions.append("Wall quantities are nominal straight-wall dimensions, not construction takeoffs.")

        var entities: [String] = []
        func add(_ value: String) -> String { entities.append(value); return "#\(entities.count)" }
        var emittedIDs: Set<UUID> = []
        var identityCollision = false
        func guid(_ value: UUID) -> String {
            if !emittedIDs.insert(value).inserted { identityCollision = true }
            return "'\(IFCGlobalID.encode(value))'"
        }
        func derived(_ base: UUID, _ role: IFCIdentityRole) -> String {
            let id = IFCGlobalID.derivedUUID(base: base, role: role)
            if modelIDs.contains(id) || id == groundID { identityCollision = true }
            return guid(id)
        }
        func text(_ value: String) -> String {
            // STEP X2 encodes BMP code points, while X4 encodes supplementary
            // code points as full 32-bit values rather than UTF-16 surrogates.
            let encoded = value.unicodeScalars.map { scalar in
                scalar.value <= 0xFFFF
                    ? "\\X2\\\(String(format: "%04X", scalar.value))\\X0\\"
                    : "\\X4\\\(String(format: "%08X", scalar.value))\\X0\\"
            }.joined()
            return "'\(encoded)'"
        }
        func num(_ value: Double) -> String { String(format: "%.9f", locale: Locale(identifier: "en_US_POSIX"), value) }
        func point(_ x: Double, _ y: Double, _ z: Double) -> String { add("IFCCARTESIANPOINT((\(num(x)),\(num(y)),\(num(z))))") }
        func direction(_ x: Double, _ y: Double, _ z: Double) -> String { add("IFCDIRECTION((\(num(x)),\(num(y)),\(num(z))))") }
        let origin = point(0, 0, 0), up = direction(0, 0, 1), east = direction(1, 0, 0)
        let world = add("IFCAXIS2PLACEMENT3D(\(origin),\(up),\(east))")
        let context = add("IFCGEOMETRICREPRESENTATIONCONTEXT($,'Model',3,0.00001,\(world),$)")
        let body = add("IFCGEOMETRICREPRESENTATIONSUBCONTEXT('Body','Model',*,*,*,*,\(context),$,.MODEL_VIEW.,$)")
        let metre = add("IFCSIUNIT(*,.LENGTHUNIT.,$,.METRE.)")
        let square = add("IFCSIUNIT(*,.AREAUNIT.,$,.SQUARE_METRE.)")
        let cubic = add("IFCSIUNIT(*,.VOLUMEUNIT.,$,.CUBIC_METRE.)")
        let units = add("IFCUNITASSIGNMENT((\(metre),\(square),\(cubic)))")
        let projectID = add("IFCPROJECT(\(guid(project.id)),$,\(text(project.name)),$,$,$,$,(\(context)),\(units))")
        let site = add("IFCSITE(\(derived(project.id, .site)),$,'Site',$,$,$,$,$,$,$,$,$,$,$)")
        let building = add("IFCBUILDING(\(derived(project.id, .building)),$,'Building',$,$,$,$,$,$,$,$,$)")
        _ = add("IFCRELAGGREGATES(\(derived(project.id, .projectSite)),$,$,$,\(projectID),(\(site)))")
        _ = add("IFCRELAGGREGATES(\(derived(project.id, .siteBuilding)),$,$,$,\(site),(\(building)))")

        func placement(parent: String?, x: Double, y: Double, z: Double, dx: Double = 1, dy: Double = 0) -> String {
            let p = point(x, y, z), axis = direction(dx, dy, 0)
            let transform = add("IFCAXIS2PLACEMENT3D(\(p),\(up),\(axis))")
            return add("IFCLOCALPLACEMENT(\(parent ?? "$"),\(transform))")
        }
        func box(length: Double, thickness: Double, height: Double, y: Double, x: Double = 0) -> String {
            let vertices = "((\(num(x)),\(num(y))),(\(num(x)),\(num(y + thickness))),(\(num(x + length)),\(num(y + thickness))),(\(num(x + length)),\(num(y))),(\(num(x)),\(num(y))))"
            let list = add("IFCCARTESIANPOINTLIST2D(\(vertices))")
            let curve = add("IFCINDEXEDPOLYCURVE(\(list),$,.F.)")
            let profile = add("IFCARBITRARYCLOSEDPROFILEDEF(.AREA.,$,\(curve))")
            let solid = add("IFCEXTRUDEDAREASOLID(\(profile),\(world),\(up),\(num(height)))")
            let shape = add("IFCSHAPEREPRESENTATION(\(body),'Body','SweptSolid',(\(solid)))")
            return add("IFCPRODUCTDEFINITIONSHAPE($,$,(\(shape)))")
        }
        var storeys: [String] = []
        for level in project.levels {
            let ifcLevelID = level.id == Level.groundID ? groundID : level.id
            let storey = add("IFCBUILDINGSTOREY(\(guid(ifcLevelID)),$,\(text(level.name)),$,$,$,$,$,.ELEMENT.,\(num(level.elevation)))")
            storeys.append(storey)
            var contained: [String] = []
            for wall in project.walls(on: level.id) {
                let dx = (wall.end.x - wall.start.x) / wall.length, dy = (wall.end.y - wall.start.y) / wall.length
                let location = placement(parent: nil, x: wall.start.x, y: wall.start.y, z: level.elevation, dx: dx, dy: dy)
                let geometry = box(length: wall.length, thickness: wall.thickness, height: wall.height, y: -wall.thickness / 2)
                let ifcWall = add("IFCWALL(\(guid(wall.id)),$,'Wall',$,$,\(location),\(geometry),$,$)")
                contained.append(ifcWall)
                let wallLength = add("IFCQUANTITYLENGTH('Length',$,$,\(num(wall.length)),$)")
                let wallWidth = add("IFCQUANTITYLENGTH('Width',$,$,\(num(wall.thickness)),$)")
                let wallHeight = add("IFCQUANTITYLENGTH('Height',$,$,\(num(wall.height)),$)")
                let quantities = add("IFCELEMENTQUANTITY(\(derived(wall.id, .wallQuantities)),$,'Qto_WallBaseQuantities',$,$,(\(wallLength),\(wallWidth),\(wallHeight)))")
                _ = add("IFCRELDEFINESBYPROPERTIES(\(derived(wall.id, .wallQuantitiesRelationship)),$,$,$,(\(ifcWall)),\(quantities))")
                for opening in wall.openings {
                    let start = opening.offset - opening.width / 2
                    let voidLocation = placement(parent: location, x: start, y: 0, z: opening.sillHeight)
                    let voidGeometry = box(length: opening.width, thickness: wall.thickness + 0.2, height: opening.height, y: -wall.thickness / 2 - 0.1)
                    let void = add("IFCOPENINGELEMENT(\(derived(opening.id, .openingVoid)),$,'Opening',$,$,\(voidLocation),\(voidGeometry),$,.OPENING.)")
                    _ = add("IFCRELVOIDSELEMENT(\(derived(opening.id, .voidRelationship)),$,$,$,\(ifcWall),\(void))")
                    let fillLocation = placement(parent: location, x: start, y: 0, z: opening.sillHeight)
                    let fillGeometry = box(length: opening.width, thickness: 0.04, height: opening.height, y: -0.02)
                    let type = opening.kind == .window ? "IFCWINDOW" : "IFCDOOR"
                    let fill = add("\(type)(\(guid(opening.id)),$,'\(opening.kind == .window ? "Window" : "Door")',$,$,\(fillLocation),\(fillGeometry),$,\(num(opening.height)),\(num(opening.width)),$,$,$)")
                    _ = add("IFCRELFILLSELEMENT(\(derived(opening.id, .fillingRelationship)),$,$,$,\(void),\(fill))")
                    contained.append(fill)
                }
            }
            for item in (project.furniture ?? []).filter({ $0.levelID == level.id }) {
                let height = item.kind == .table ? 0.75 : 0.8
                let location = placement(parent: nil, x: item.position.x, y: item.position.y, z: level.elevation,
                                         dx: cos(item.rotation), dy: sin(item.rotation))
                let geometry = box(length: item.width, thickness: item.depth, height: height, y: -item.depth / 2, x: -item.width / 2)
                let furniture = add("IFCFURNITURE(\(guid(item.id)),$,\(text(item.kind.rawValue.capitalized)),$,\(text(item.kind.rawValue)),\(location),\(geometry),$,.NOTDEFINED.)")
                contained.append(furniture)
            }
            if !contained.isEmpty { _ = add("IFCRELCONTAINEDINSPATIALSTRUCTURE(\(derived(ifcLevelID, .storeyContents)),$,$,$,(\(contained.joined(separator: ","))),\(storey))") }
        }
        _ = add("IFCRELAGGREGATES(\(derived(project.id, .buildingStoreys)),$,$,$,\(building),(\(storeys.joined(separator: ","))))")
        guard !identityCollision else { throw ProjectError.invalid("The project contains an IFC identifier collision; export was cancelled.") }
        let lines = entities.enumerated().map { "#\($0.offset + 1)=\($0.element);" }.joined(separator: "\n")
        let content = "ISO-10303-21;\nHEADER;\nFILE_DESCRIPTION(('ViewDefinition[DesignTransferView]'),'2;1');\nFILE_NAME('SmartBAU.ifc','',(''),(''),'SmartBAU Arch','SmartBAU Arch','');\nFILE_SCHEMA(('IFC4'));\nENDSEC;\nDATA;\n\(lines)\nENDSEC;\nEND-ISO-10303-21;\n"
        return IFCExportResult(data: Data(content.utf8), omissions: omissions)
    }
}
