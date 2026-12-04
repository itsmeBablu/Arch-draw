import SwiftUI
import SmartBAUCore
import SmartBAUUI
import SceneKit

struct EditorView: View {
    @ObservedObject var store: ProjectStore
    @State private var tool: PlanTool = .draw
    @State private var zoom: CGFloat = 1
    @State private var zoomAtGestureStart: CGFloat?
    @State private var pan: CGSize = .zero
    @State private var panAtStart: CGSize = .zero
    @State private var canvasSize: CGSize = .zero
    @State private var snapping = true
    @State private var gridSnapping = false
    @State private var orthogonal = true
    @State private var show3D = false
    @State private var scene = makeScene(project: Project())
    @State private var activeLevelID = Level.groundID
    @State private var furnitureKind: FurnitureKind = .sofa
    @State private var selectedFurnitureID: UUID?
    @State private var selectedOpeningID: UUID?
    @State private var draggedFurnitureID: UUID?
    @State private var dragOffset: CGSize = .zero
    @State private var selectedRoomWallIDs: [UUID] = []
    @State private var inspectorExpanded = true
    @State private var addingLevel = false
    @State private var editingLevel = false
    @State private var deletingLevel = false
    @State private var renamingProject = false
    @State private var projectName = ""
    @State private var levelName = ""
    @State private var levelElevation = "3.0"
    @State private var importing = false
    @State private var importKind: ImportKind = .project
    @State private var scanTargetLevelID = Level.groundID
    @State private var scanProposal: BauScanPlanProposal?
    @State private var reviewingScan = false
    @State private var exporting = false
    @State private var exportSnapshot = Project()
    @State private var exportSessionID = UUID()
    @State private var exportingPDF = false
    @State private var pdfSnapshot = Data()
    @State private var exportingDXF = false
    @State private var dxfSnapshot = Data()
    @State private var ifcSnapshot = Data()
    @State private var ifcOmissions: [String] = []
    @State private var reviewingIFC = false
    @State private var exportingIFC = false
    @State private var exportingSchedule = false
    @State private var scheduleSnapshot = Data()
    @State private var scheduleFilename = "SmartBAU-Openings"
    @State private var pendingAction: PendingAction?
    @State private var confirmDiscard = false
    @State private var draftStart: CGPoint?
    @State private var draftEnd: CGPoint?
    @State private var draftSnapPoint: CGPoint?
    @State private var draftSnapLabel = "Endpoint"
    private var scale: CGFloat { 60 * zoom }
    private enum PlanTool: String, CaseIterable {
        case select = "Select", draw = "Wall", door = "Door", window = "Window", pan = "Pan", furnish = "Furnish"
        var symbol: String {
            switch self { case .select: return "cursorarrow"; case .draw: return "pencil.line"; case .door: return "door.left.hand.open"; case .window: return "window.vertical.closed"; case .pan: return "hand.draw"; case .furnish: return "sofa" }
        }
    }
    private enum PendingAction { case new, open, sample, twoRoomSample, fourRoomSample }
    private enum ImportKind { case project, bauScanPlan }

    init(store: ProjectStore) { self.store = store }

    var body: some View {
        GeometryReader { container in
        let isLandscapeWorkspace = container.size.width >= 800 && container.size.width > container.size.height
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Text("Architecture").font(.subheadline.weight(.semibold)).padding(.horizontal, 10)
                    Spacer()
                    Picker("View", selection: $show3D) { Text("2D").tag(false); Text("3D").tag(true) }.pickerStyle(.segmented).frame(width: 100, height: 44)
                }.padding(6).archFloatingSurface().padding(.horizontal, 10).padding(.top, 6)
                HStack {
                    Picker("Level", selection: $activeLevelID) {
                        ForEach(store.project.levels) { level in Text(level.name).tag(level.id) }
                    }.onChange(of: activeLevelID) { _, _ in
                        store.selectedID = nil; selectedRoomWallIDs = []; selectedFurnitureID = nil
                        draftStart = nil; draftEnd = nil; draftSnapPoint = nil
                    }
                    Menu {
                        Button("Add level") { levelName = "Level \(store.project.levels.count + 1)"; levelElevation = "3.0"; addingLevel = true }
                        if let level = store.project.levels.first(where: { $0.id == activeLevelID }), level.id != Level.groundID {
                            Button("Edit level") { levelName = level.name; levelElevation = String(level.elevation); editingLevel = true }
                            Button("Delete level", role: .destructive) { deletingLevel = true }
                        }
                    } label: { Label("Level actions", systemImage: "ellipsis.circle") }
                    Spacer()
                }.padding(.horizontal, 12).padding(.vertical, 4)
                if !show3D && tool == .furnish {
                    Picker("Furniture", selection: $furnitureKind) {
                        ForEach(FurnitureKind.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                    }.pickerStyle(.segmented).padding(.horizontal, 12)
                }
                if !show3D {
                    HStack {
                        Toggle("Snap", isOn: $snapping).toggleStyle(.button).frame(minHeight: 44)
                        Toggle("Ortho", isOn: $orthogonal).toggleStyle(.button).frame(minHeight: 44)
                        Spacer()
                        Button { zoom = max(0.35, zoom / 1.25) } label: { Label("Zoom out", systemImage: "minus.magnifyingglass").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }.labelStyle(.iconOnly)
                        Menu {
                            Button("Fit drawing", action: fitDrawing)
                            Button("Reset view") { zoom = 1; pan = .zero; panAtStart = .zero }
                            Toggle("10 cm grid snap", isOn: $gridSnapping)
                            Text("Grid snapping uses the Snap toggle.")
                        } label: { Label("View options", systemImage: "viewfinder").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }.labelStyle(.iconOnly)
                        Button { zoom = min(3, zoom * 1.25) } label: { Label("Zoom in", systemImage: "plus.magnifyingglass").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }.labelStyle(.iconOnly)
                    }.padding(6).archFloatingSurface(cornerRadius: 12).padding(.horizontal, 10).padding(.bottom, 6)
                }
                GeometryReader { geometry in
                    HStack(alignment: .top, spacing: 0) {
                        if isLandscapeWorkspace {
                            ScrollView(.vertical, showsIndicators: false) {
                                VStack(alignment: .leading, spacing: 4) { toolButtons }
                                    .padding(6).archFloatingSurface()
                            }.fixedSize(horizontal: true, vertical: false).padding(.leading, 10).padding(.trailing, 6)
                        }
                        if isLandscapeWorkspace && hasSelection {
                            drawingSurface
                            Divider()
                            ScrollView { inspectorContent }.frame(width: min(320, max(240, container.size.width * 0.32))).frame(maxHeight: .infinity, alignment: .top)
                        } else {
                            VStack(spacing: 0) {
                                drawingSurface
                                if hasSelection {
                                    HStack(spacing: 0) {
                                        Button { inspectorExpanded.toggle() } label: {
                                            HStack {
                                                Text("Properties").font(.subheadline.weight(.semibold))
                                                Spacer()
                                                Image(systemName: inspectorExpanded ? "chevron.down" : "chevron.up")
                                            }.padding(.horizontal, 12).frame(minHeight: 44).contentShape(Rectangle())
                                        }.buttonStyle(.plain)
                                            .accessibilityValue(inspectorExpanded ? "Expanded" : "Collapsed")
                                        Button {
                                            store.selectedID = nil; selectedFurnitureID = nil; selectedRoomWallIDs = []
                                        } label: {
                                            Image(systemName: "xmark").frame(width: 44, height: 44).contentShape(Rectangle())
                                        }.buttonStyle(.plain).accessibilityLabel("Clear selection")
                                    }
                                    if inspectorExpanded {
                                        ScrollView { inspectorContent }.frame(maxHeight: min(260, geometry.size.height * 0.45))
                                    }
                                }
                                else { inspectorContent }
                            }
                        }
                    }
                }
                if !isLandscapeWorkspace {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 4) { toolButtons }.padding(6)
                    }.archFloatingSurface().padding(.horizontal, 10).padding(.bottom, 6)
                }
            }
            .navigationTitle(store.project.name)
            .tint(Color("AccentColor"))
            .onChange(of: show3D) { _, visible in
                draftStart = nil; draftEnd = nil; draftSnapPoint = nil
                if visible { updateSceneGeometry(scene, project: store.project) }
            }
            .onChange(of: store.selectedID) { _, value in if value != nil { inspectorExpanded = true } }
            .onChange(of: selectedFurnitureID) { _, value in if value != nil { inspectorExpanded = true } }
            .onChange(of: selectedRoomWallIDs) { _, value in if !value.isEmpty { inspectorExpanded = true } }
            .onChange(of: store.project) { _, project in
                if show3D { updateSceneGeometry(scene, project: project) }
                if !project.levels.contains(where: { $0.id == activeLevelID }) { activeLevelID = Level.groundID }
                if selectedRoom == nil { selectedRoomWallIDs = [] }
                if selectedFurniture == nil { selectedFurnitureID = nil }
            }
            .confirmationDialog("Delete this empty level?", isPresented: $deletingLevel, titleVisibility: .visible) {
                Button("Delete level", role: .destructive) { store.perform(.deleteLevel(activeLevelID)) }
                Button("Cancel", role: .cancel) { }
            }
            .alert("Rename project", isPresented: $renamingProject) {
                TextField("Project name", text: $projectName)
                Button("Save") { store.perform(.renameProject(projectName)) }
                Button("Cancel", role: .cancel) { }
            } message: { Text("Enter a name for this project.") }
            .alert("Edit level", isPresented: $editingLevel) {
                TextField("Name", text: $levelName)
                TextField("Elevation in metres", text: $levelElevation)
                Button("Save") {
                    guard let elevation = Double(levelElevation) else { store.message = "Enter a numeric elevation in metres."; return }
                    store.perform(.updateLevel(Level(id: activeLevelID, name: levelName, elevation: elevation)))
                }
                Button("Cancel", role: .cancel) { }
            } message: { Text("Enter the level elevation relative to the ground floor.") }
            .alert("Add level", isPresented: $addingLevel) {
                TextField("Name", text: $levelName)
                TextField("Elevation in metres", text: $levelElevation)
                Button("Add") {
                    guard let elevation = Double(levelElevation) else { store.message = "Enter a numeric elevation in metres."; return }
                    let level = Level(id: UUID(), name: levelName, elevation: elevation)
                    store.perform(.addLevel(level))
                    if store.project.levels.contains(where: { $0.id == level.id }) { activeLevelID = level.id }
                }
                Button("Cancel", role: .cancel) { }
            } message: { Text("Enter the level elevation relative to the ground floor.") }
            .toolbar {
                ToolbarItemGroup {
                    Menu {
                        Button { request(.new) } label: { Label("New", systemImage: "doc.badge.plus") }
                        Button { projectName = store.project.name; renamingProject = true } label: { Label("Rename project", systemImage: "pencil") }
                        Button { request(.open) } label: { Label("Open", systemImage: "folder") }
                        Button {
                            importKind = .bauScanPlan; scanTargetLevelID = activeLevelID; importing = true
                        } label: { Label("Review Bau-Scan scan or plan", systemImage: "doc.text.magnifyingglass") }
                        Button { request(.sample) } label: { Label("Open studio example", systemImage: "house") }
                        Button { request(.twoRoomSample) } label: { Label("Open two-room example", systemImage: "house.and.flag") }
                        Button { request(.fourRoomSample) } label: { Label("Open four-room example", systemImage: "house") }
                        Button { exportSnapshot = store.project; exportSessionID = store.sessionID; exporting = true } label: { Label("Save As", systemImage: "square.and.arrow.down") }
                        Button {
                            do { pdfSnapshot = try PlanPDF.export(project: store.project, levelID: activeLevelID); exportingPDF = true }
                            catch { store.message = error.localizedDescription }
                        } label: { Label("Export plan PDF (1:100)", systemImage: "doc.richtext") }
                        Button {
                            do { dxfSnapshot = try PlanDXF.export(project: store.project, levelID: activeLevelID); exportingDXF = true }
                            catch { store.message = error.localizedDescription }
                        } label: { Label("Export 2D plan DXF", systemImage: "doc") }
                        Button {
                            do {
                                let preview = try IFCExport.preview(project: store.project)
                                ifcSnapshot = preview.data; ifcOmissions = preview.omissions; reviewingIFC = true
                            } catch { store.message = error.localizedDescription }
                        } label: { Label("Export IFC preview", systemImage: "cube.transparent") }
                        Button {
                            do { scheduleSnapshot = try OpeningSchedule.csv(project: store.project); scheduleFilename = "SmartBAU-Openings"; exportingSchedule = true }
                            catch { store.message = error.localizedDescription }
                        } label: { Label("Export opening schedule (CSV)", systemImage: "tablecells") }
                        Button {
                            do { scheduleSnapshot = try RoomSchedule.csv(project: store.project); scheduleFilename = "SmartBAU-Rooms"; exportingSchedule = true }
                            catch { store.message = error.localizedDescription }
                        } label: { Label("Export centre-line room schedule (CSV)", systemImage: "tablecells") }
                    } label: { Label("Project", systemImage: "ellipsis.circle") }
                    Button { store.undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }.disabled(!store.canUndo).keyboardShortcut("z", modifiers: .command)
                    Button { store.redo() } label: { Label("Redo", systemImage: "arrow.uturn.forward") }.disabled(!store.canRedo).keyboardShortcut("z", modifiers: [.command, .shift])
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: importKind == .project ? [.json] : [.json, .folder, .smartBAURoomScan]) { result in
                do {
                    let url = try result.get(); let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
                    switch importKind {
                    case .project:
                        let data = try Data(contentsOf: url)
                        let decoded = try ProjectCodec.decodeWithMigration(data)
                        store.replace(with: decoded.project); activeLevelID = Level.groundID; selectedRoomWallIDs = []
                        if decoded.wasMigrated {
                            store.markUnsaved()
                            store.message = "This older project was upgraded. Use Save As to preserve its new project identity."
                        }
                    case .bauScanPlan:
                        let data: Data
                        if url.pathExtension.lowercased() == "roomscan" {
                            var coordinationError: NSError?
                            var readResult: Result<Data, Error>?
                            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { coordinatedURL in
                                readResult = Result { try BauScanRoomPackage.readPlan(at: coordinatedURL) }
                            }
                            if let coordinationError { throw coordinationError }
                            guard let readResult else { throw ProjectError.invalid("Could not read the scan package.") }
                            data = try readResult.get()
                        } else {
                            data = try Data(contentsOf: url)
                        }
                        scanProposal = try BauScanPlanPreview.preview(planJSON: data, on: store.project, targetLevelID: scanTargetLevelID)
                        reviewingScan = true
                    }
                } catch { store.message = error.localizedDescription }
            }
            .fileExporter(isPresented: $exporting, document: ProjectDocument(project: exportSnapshot), contentType: .json, defaultFilename: "SmartBAU-Project") { result in
                switch result {
                case .success:
                    if !store.markSaved(exportSnapshot, sessionID: exportSessionID) {
                        store.message = "The exported file contains the previous project. Your current project was not marked as saved."
                    }
                case let .failure(error): store.message = error.localizedDescription
                }
            }
            .fileExporter(isPresented: $exportingPDF, document: PlanPDFDocument(data: pdfSnapshot), contentType: .pdf, defaultFilename: "SmartBAU-Plan") { result in
                if case let .failure(error) = result { store.message = error.localizedDescription }
            }
            .fileExporter(isPresented: $exportingDXF, document: PlanDXFDocument(data: dxfSnapshot), contentType: .smartBAUDXF, defaultFilename: "SmartBAU-Plan.dxf") { result in
                if case let .failure(error) = result { store.message = error.localizedDescription }
            }
            .fileExporter(isPresented: $exportingIFC, document: IFCPreviewDocument(data: ifcSnapshot), contentType: .smartBAUIFC, defaultFilename: "SmartBAU-Preview.ifc") { result in
                if case let .failure(error) = result { store.message = error.localizedDescription }
            }
            .fileExporter(isPresented: $exportingSchedule, document: OpeningScheduleDocument(data: scheduleSnapshot), contentType: .commaSeparatedText, defaultFilename: scheduleFilename) { result in
                if case let .failure(error) = result { store.message = error.localizedDescription }
            }
            .confirmationDialog("Discard unsaved changes?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Discard Changes", role: .destructive) { if let action = pendingAction { execute(action) }; pendingAction = nil }
                Button("Cancel", role: .cancel) { pendingAction = nil }
            } message: { Text("Save your project before continuing if you want to keep your changes.") }
            .confirmationDialog("Export experimental IFC preview?", isPresented: $reviewingIFC, titleVisibility: .visible) {
                Button("Export preview") { exportingIFC = true }
                Button("Cancel", role: .cancel) { }
            } message: { Text("Exports the selected project snapshot. Not for construction.\n\n" + ifcOmissions.joined(separator: "\n")) }
            .sheet(isPresented: $reviewingScan, onDismiss: { scanProposal = nil }) {
                if let proposal = scanProposal {
                    NavigationStack {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Source: \(proposal.sourceName)").font(.headline)
                                Text("Destination: \(proposal.targetLevelName)")
                                Text("Proposed: \(proposal.wallCount) walls, \(proposal.openingCount) hosted openings")
                                ScanProposalCanvas(proposal: proposal).frame(height: 220)
                                Text("Schematic: grey = existing walls on this level; dark = proposed walls; accent = proposed openings. Overlaps are not resolved automatically.")
                                    .font(.caption).foregroundStyle(.secondary)
                                Text("Review required").font(.headline)
                                ForEach(Array(proposal.warnings.enumerated()), id: \.offset) { _, warning in
                                    Text("• " + warning).font(.body)
                                }
                                Text("This preview does not correct scan geometry. Cancel to leave the project unchanged, or apply and inspect the result in the editor.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity, alignment: .leading).padding()
                        }
                        .navigationTitle("Review scan proposal")
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { reviewingScan = false } }
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Apply") {
                                    store.applyScan(proposal); selectedRoomWallIDs = []; selectedFurnitureID = nil; reviewingScan = false
                                }
                            }
                        }
                    }.frame(minWidth: 320, minHeight: 360)
                }
            }
            .alert("SmartBAU Arch", isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })) { Button("OK") { store.message = nil } } message: { Text(store.message ?? "") }
        }
        }
    }
    private var toolButtons: some View {
        ForEach(PlanTool.allCases, id: \.self) { item in
            ArchToolButton(item.rawValue, symbol: item.symbol, isSelected: tool == item, selectionColor: Color("Selection")) {
                tool = item; draftStart = nil; draftEnd = nil; draftSnapPoint = nil
            }.disabled(show3D)
        }
    }
    private var hasSelection: Bool { store.selectedWall != nil || selectedFurniture != nil || selectedRoom != nil }
    @ViewBuilder private var drawingSurface: some View {
        if show3D {
            SceneView(scene: scene, options: [.allowsCameraControl, .autoenablesDefaultLighting])
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else { plan }
    }
    @ViewBuilder private var inspectorContent: some View {
        if let wall = store.selectedWall {
            WallInspector(wall: wall, store: store, selectedOpeningID: $selectedOpeningID).id(wall.id)
        } else if let item = selectedFurniture {
            FurnitureInspector(item: item, store: store) { selectedFurnitureID = $0 }.id(item.id)
        } else if let room = selectedRoom {
            RoomInspector(room: room, levelID: activeLevelID, store: store).id(room.wallIDs.map(\.uuidString).joined())
        } else {
            Text(show3D ? "Drag to orbit • Pinch or scroll to zoom" : (tool == .draw ? "Draw a wall with touch or Apple Pencil • Endpoints snap nearby" : tool == .select ? "Tap to select • Drag furniture to move it" : tool == .furnish ? "Tap to place furniture" : tool == .door || tool == .window ? "Tap a wall to place an opening" : "Drag to move • Pinch to zoom"))
                .font(.caption).foregroundStyle(.secondary).padding(10)
        }
    }
    private func request(_ action: PendingAction) {
        if store.hasUnsavedChanges { pendingAction = action; confirmDiscard = true } else { execute(action) }
    }
    private func execute(_ action: PendingAction) {
        switch action {
        case .new: store.replace(with: Project()); activeLevelID = Level.groundID; selectedRoomWallIDs = []; draftStart = nil; draftEnd = nil; draftSnapPoint = nil
        case .open: importKind = .project; importing = true
        case .sample, .twoRoomSample, .fourRoomSample:
            do {
                let example: Project
                switch action {
                case .twoRoomSample: example = try TwoRoomHouseExample.make()
                case .fourRoomSample: example = try FourRoomHouseExample.make()
                default: example = try StudioHouseExample.make()
                }
                store.replace(with: example); store.markUnsaved(); activeLevelID = Level.groundID; selectedRoomWallIDs = []; selectedFurnitureID = nil
            } catch { store.message = error.localizedDescription }
        }
    }
    private var plan: some View {
        GeometryReader { geo in
            let origin = CGPoint(x: geo.size.width / 2 + pan.width, y: geo.size.height / 2 + pan.height)
            Canvas { context, size in
                let grid: CGFloat = scale
                var path = Path()
                for i in Int(floor(-origin.x / grid))...Int(ceil((size.width - origin.x) / grid)) { let x = origin.x + CGFloat(i) * grid; path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)) }
                for i in Int(floor(-origin.y / grid))...Int(ceil((size.height - origin.y) / grid)) { let y = origin.y + CGFloat(i) * grid; path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)) }
                context.stroke(path, with: .color(.gray.opacity(0.15)), lineWidth: 1)
                for room in store.project.detectedRooms(on: activeLevelID) {
                    var shape = Path()
                    if let first = room.boundary.first {
                        shape.move(to: screen(first, origin))
                        for point in room.boundary.dropFirst() { shape.addLine(to: screen(point, origin)) }
                        shape.closeSubpath()
                        context.fill(shape, with: .color(.teal.opacity(0.08)))
                        let name = store.project.roomLabels?.first(where: { $0.levelID == activeLevelID && Set($0.wallIDs) == Set(room.wallIDs) })?.name ?? "Room"
                        context.draw(Text(name + " · " + String(format: "%.2f m² (centre-line)", room.area)).font(.caption), at: screen(room.labelPosition, origin))
                    }
                }
                for wall in store.project.walls(on: activeLevelID) {
                    let a = screen(wall.start, origin); let b = screen(wall.end, origin)
                    var line = Path(); line.move(to: a); line.addLine(to: b)
                    context.stroke(line, with: .color(wall.id == store.selectedID ? .accentColor : .primary), style: StrokeStyle(lineWidth: max(4, wall.thickness * scale), lineCap: .butt))
                    for opening in wall.openings {
                        let dx = (b.x-a.x)/wall.length, dy = (b.y-a.y)/wall.length
                        let p = CGPoint(x: a.x + dx * (opening.offset-opening.width/2), y: a.y + dy * (opening.offset-opening.width/2))
                        let q = CGPoint(x: a.x + dx * (opening.offset+opening.width/2), y: a.y + dy * (opening.offset+opening.width/2))
                        var gap = Path(); gap.move(to: p); gap.addLine(to: q)
                        context.stroke(gap, with: .color(opening.id == selectedOpeningID && wall.id == store.selectedID ? .accentColor : (opening.kind == .window ? .cyan : .orange)), lineWidth: max(4, wall.thickness * scale))
                        if opening.kind != .window {
                            let arcPoints = doorSwingArc(wall: wall, opening: opening)
                            if let first = arcPoints.first, let last = arcPoints.last {
                                var arc = Path(); arc.move(to: screen(first, origin))
                                for point in arcPoints.dropFirst() { arc.addLine(to: screen(point, origin)) }
                                context.stroke(arc, with: .color(.orange), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                                let hinge = opening.hinge == .end ? q : p
                                var leaf = Path(); leaf.move(to: hinge); leaf.addLine(to: screen(last, origin))
                                context.stroke(leaf, with: .color(.orange), lineWidth: 2)
                            }
                        }
                    }
                    context.draw(Text(String(format: "%.2f m", wall.length)).font(.caption), at: CGPoint(x: (a.x+b.x)/2, y: (a.y+b.y)/2 - 16))
                }
                for original in (store.project.furniture ?? []).filter({ $0.levelID == activeLevelID }) {
                    var item = original
                    if item.id == draggedFurnitureID {
                        item.position.x += Double(dragOffset.width / scale)
                        item.position.y += Double(dragOffset.height / scale)
                    }
                    let points = furnitureCorners(item)
                    var shape = Path()
                    shape.move(to: screen(points[0], origin))
                    for point in points.dropFirst() { shape.addLine(to: screen(point, origin)) }
                    shape.closeSubpath()
                    context.fill(shape, with: .color(item.id == selectedFurnitureID ? Color("Selection") : .brown.opacity(0.25)))
                    context.stroke(shape, with: .color(item.id == selectedFurnitureID ? .accentColor : .brown), lineWidth: 2)
                    context.draw(Text(item.kind.rawValue.capitalized).font(.caption2), at: screen(item.position, origin))
                }
                if let a = draftStart, let b = draftEnd {
                    var line = Path(); line.move(to: a); line.addLine(to: b)
                    context.stroke(line, with: .color(.accentColor.opacity(0.8)), lineWidth: 4)
                    let metres = hypot(b.x - a.x, b.y - a.y) / scale
                    context.draw(Text(String(format: "%.2f m", Double(metres))).font(.caption.bold()).foregroundColor(.accentColor), at: CGPoint(x: (a.x+b.x)/2, y: (a.y+b.y)/2 - 18))
                }
                if let marker = draftSnapPoint {
                    let circle = Path(ellipseIn: CGRect(x: marker.x - 6, y: marker.y - 6, width: 12, height: 12))
                    context.fill(circle, with: .color(.accentColor))
                    context.draw(Text(draftSnapLabel).font(.caption2.weight(.semibold)).foregroundColor(.accentColor),
                                 at: CGPoint(x: marker.x, y: marker.y - 17))
                }
            }
            .background(Color.gray.opacity(0.05)).contentShape(Rectangle())
            .onAppear { canvasSize = geo.size }
            .onChange(of: geo.size) { _, value in canvasSize = value }
            .accessibilityLabel("Floor plan canvas")
            .accessibilityHint("Use the drawing tools and properties controls to edit the plan.")
            .gesture(DragGesture(minimumDistance: (tool == .select || tool == .furnish || tool == .door || tool == .window) ? 0 : 3).onChanged { value in
                switch tool {
                case .draw:
                    let start = snap(point(value.startLocation, origin))
                    let rawEnd = point(value.location, origin)
                    let end = snapEnd(rawEnd, start: start)
                    draftStart = screen(start, origin)
                    draftEnd = screen(end, origin)
                    let tolerance = Double(12 / scale)
                    let endpoint = snapping ? endpointSnapCandidate(rawEnd, walls: store.project.walls(on: activeLevelID), tolerance: tolerance) : nil
                    let grid = snapping && gridSnapping ? gridSnapCandidate(rawEnd, spacing: 0.1, tolerance: tolerance) : nil
                    let candidate = endpoint ?? (grid == end ? grid : nil)
                    draftSnapLabel = endpoint == nil ? "Grid" : "Endpoint"
                    draftSnapPoint = candidate.map { screen($0, origin) }
                case .pan:
                    pan = CGSize(width: panAtStart.width + value.translation.width, height: panAtStart.height + value.translation.height)
                case .select:
                    if draggedFurnitureID == nil {
                        let p = point(value.startLocation, origin)
                        draggedFurnitureID = (store.project.furniture ?? []).reversed().first(where: { $0.levelID == activeLevelID && contains(p, polygon: furnitureCorners($0)) })?.id
                    }
                    if draggedFurnitureID != nil { dragOffset = value.translation }
                case .furnish, .door, .window: break
                }
            }.onEnded { value in
                switch tool {
                case .draw:
                    let start = snap(point(value.startLocation, origin))
                    store.perform(.addWall(start, snapEnd(point(value.location, origin), start: start), levelID: activeLevelID))
                    draftStart = nil; draftEnd = nil; draftSnapPoint = nil
                case .select:
                    let p = point(value.startLocation, origin)
                    if let draggedID = draggedFurnitureID, var item = (store.project.furniture ?? []).first(where: { $0.id == draggedID }) {
                        selectedFurnitureID = draggedID; store.selectedID = nil; selectedRoomWallIDs = []
                        if hypot(value.translation.width, value.translation.height) >= 3 {
                            item.position.x += Double(value.translation.width / scale); item.position.y += Double(value.translation.height / scale)
                            store.perform(.updateFurniture(item))
                        }
                    } else {
                        selectedFurnitureID = nil
                        let walls = store.project.walls(on: activeLevelID)
                        let opening = uniqueOpeningHit(at: p, walls: walls, tolerance: Double(15 / scale))
                        selectedOpeningID = opening?.openingID
                        if opening != nil { inspectorExpanded = true }
                        store.selectedID = opening?.wallID ?? walls.reversed().first(where: { distance(p, to: $0) < Double(15 / scale) })?.id
                        selectedRoomWallIDs = store.selectedID == nil ? (store.project.detectedRooms(on: activeLevelID).first(where: { contains(p, polygon: $0.boundary) })?.wallIDs ?? []) : []
                    }
                    draggedFurnitureID = nil; dragOffset = .zero
                case .door, .window:
                    guard hypot(value.translation.width, value.translation.height) < 12 else { return }
                    let tap = point(value.location, origin)
                    guard let hit = uniqueWallHit(at: tap, walls: store.project.walls(on: activeLevelID), tolerance: Double(18 / scale)) else {
                        store.message = "Tap a single wall away from a junction to place an opening."; return
                    }
                    let kind: OpeningKind = tool == .door ? .door : .window
                    let operation = Operation.placeOpening(wallID: hit.wallID, kind: kind, offset: hit.offset)
                    if store.perform(operation) {
                        if case let .insertOpeningRecord(_, opening) = operation { selectedOpeningID = opening.id }
                        store.selectedID = hit.wallID; selectedFurnitureID = nil; selectedRoomWallIDs = []; tool = .select
                    }
                case .furnish:
                    let item = Furniture.make(furnitureKind, at: point(value.location, origin), levelID: activeLevelID)
                    store.perform(.addFurniture(item)); selectedFurnitureID = item.id; store.selectedID = nil; selectedRoomWallIDs = []; tool = .select
                case .pan: panAtStart = pan
                }
            })
            .simultaneousGesture(MagnificationGesture().onChanged { value in
                guard tool == .pan else { return }
                if zoomAtGestureStart == nil { zoomAtGestureStart = zoom }
                zoom = min(3, max(0.35, (zoomAtGestureStart ?? zoom) * value))
            }.onEnded { _ in zoomAtGestureStart = nil })
        }
    }
    private var selectedFurniture: Furniture? { (store.project.furniture ?? []).first { $0.id == selectedFurnitureID && $0.levelID == activeLevelID } }
    private func fitDrawing() {
        do {
            guard let fit = try PlanViewport.fit(project: store.project, levelID: activeLevelID,
                                                 width: Double(canvasSize.width), height: Double(canvasSize.height)) else { return }
            zoom = CGFloat(fit.zoom)
            pan = CGSize(width: CGFloat(fit.panX), height: CGFloat(fit.panY))
            panAtStart = pan
            if !fit.fullyFits { store.message = "The drawing exceeds the minimum zoom; it cannot fit entirely in the view." }
        } catch { store.message = error.localizedDescription }
    }
    private func furnitureCorners(_ item: Furniture) -> [PlanPoint] {
        item.footprint
    }
    private var selectedRoom: DetectedRoom? { store.project.detectedRooms(on: activeLevelID).first { Set($0.wallIDs) == Set(selectedRoomWallIDs) } }
    private func contains(_ point: PlanPoint, polygon: [PlanPoint]) -> Bool {
        guard polygon.count >= 3 else { return false }
        var inside = false
        var j = polygon.count - 1
        for i in polygon.indices {
            let a = polygon[i], b = polygon[j]
            if (a.y > point.y) != (b.y > point.y) && point.x < (b.x-a.x) * (point.y-a.y) / (b.y-a.y) + a.x { inside.toggle() }
            j = i
        }
        return inside
    }
    private func snap(_ p: PlanPoint) -> PlanPoint {
        guard snapping else { return p }
        let tolerance = Double(12 / scale)
        return endpointSnapCandidate(p, walls: store.project.walls(on: activeLevelID), tolerance: tolerance)
            ?? (gridSnapping ? gridSnapCandidate(p, spacing: 0.1, tolerance: tolerance) : nil) ?? p
    }
    private func snapEnd(_ point: PlanPoint, start: PlanPoint) -> PlanPoint {
        drawingEndpoint(point, from: start, walls: store.project.walls(on: activeLevelID),
                        tolerance: Double(12 / scale), snapping: snapping, orthogonal: orthogonal,
                        gridSpacing: gridSnapping ? 0.1 : nil)
    }
    private func screen(_ p: PlanPoint, _ origin: CGPoint) -> CGPoint { CGPoint(x: origin.x + p.x * scale, y: origin.y + p.y * scale) }
    private func point(_ p: CGPoint, _ origin: CGPoint) -> PlanPoint { PlanPoint(x: (p.x-origin.x)/scale, y: (p.y-origin.y)/scale) }
    private func distance(_ p: PlanPoint, to wall: Wall) -> Double {
        let dx = wall.end.x-wall.start.x, dy = wall.end.y-wall.start.y
        let t = max(0, min(1, ((p.x-wall.start.x)*dx + (p.y-wall.start.y)*dy)/(dx*dx+dy*dy)))
        return hypot(p.x-wall.start.x-t*dx, p.y-wall.start.y-t*dy)
    }
}

private struct ScanProposalCanvas: View {
    let proposal: BauScanPlanProposal
    var body: some View {
        Canvas { context, size in
            let walls: [Wall] = proposal.operations.compactMap { operation in
                if case let .insertWall(wall) = operation { return wall }; return nil
            }
            let points = (proposal.existingWalls + walls).flatMap { [$0.start, $0.end] }
            guard let minX = points.map(\.x).min(), let maxX = points.map(\.x).max(),
                  let minY = points.map(\.y).min(), let maxY = points.map(\.y).max() else { return }
            let spanX = max(maxX - minX, 0.2), spanY = max(maxY - minY, 0.2)
            guard spanX.isFinite, spanY.isFinite else { return }
            let scale = min(Double(max(size.width - 32, 1)) / spanX, Double(max(size.height - 32, 1)) / spanY)
            func point(_ p: PlanPoint) -> CGPoint {
                CGPoint(x: 16 + (p.x - minX) * scale, y: 16 + (p.y - minY) * scale)
            }
            for wall in proposal.existingWalls {
                var path = Path(); path.move(to: point(wall.start)); path.addLine(to: point(wall.end))
                context.stroke(path, with: .color(.secondary.opacity(0.55)), lineWidth: CGFloat(max(2, min(8, wall.thickness * scale))))
            }
            for wall in walls {
                var path = Path(); path.move(to: point(wall.start)); path.addLine(to: point(wall.end))
                context.stroke(path, with: .color(.primary), lineWidth: CGFloat(max(2, min(8, wall.thickness * scale))))
            }
            for operation in proposal.operations {
                guard case let .insertOpeningRecord(wallID, opening) = operation,
                      let wall = walls.first(where: { $0.id == wallID }) else { continue }
                let dx = (wall.end.x - wall.start.x) / wall.length, dy = (wall.end.y - wall.start.y) / wall.length
                func at(_ distance: Double) -> PlanPoint { .init(x: wall.start.x + dx * distance, y: wall.start.y + dy * distance) }
                var path = Path(); path.move(to: point(at(opening.offset - opening.width / 2)))
                path.addLine(to: point(at(opening.offset + opening.width / 2)))
                context.stroke(path, with: .color(.accentColor), lineWidth: 4)
            }
        }.accessibilityLabel("Schematic preview of existing walls and proposed scan walls and openings")
    }
}

struct FurnitureInspector: View {
    let item: Furniture
    @ObservedObject var store: ProjectStore
    let onDuplicate: (UUID) -> Void
    @State private var x = "", y = "", width = "", depth = "", angle = ""
    var body: some View {
        VStack(alignment: .leading) {
            Text(item.kind.rawValue.capitalized + " · metres and degrees").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], alignment: .leading, spacing: 8) {
                field("X", $x); field("Y", $y); field("Width", $width); field("Depth", $depth); field("Angle", $angle)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 8)], alignment: .leading, spacing: 8) {
                Button("Apply") {
                    guard let px = Double(x), let py = Double(y), let w = Double(width), let d = Double(depth), let a = Double(angle) else { store.message = "Enter numeric values using a decimal point."; return }
                    var updated = item
                    updated.position = PlanPoint(x: px, y: py); updated.width = w; updated.depth = d
                    if angle != String(item.rotation * 180 / .pi) { updated.rotation = a * .pi / 180 }
                    store.perform(.updateFurniture(updated))
                }
                Button("Duplicate") {
                    var copy = item
                    copy.id = UUID()
                    copy.position.x += item.width + 0.25
                    if store.perform(.addFurniture(copy)) { onDuplicate(copy.id) }
                }
                Button("Delete", role: .destructive) { store.perform(.deleteFurniture(item.id)) }
            }
            Text("Duplicates are offset; overlaps are not checked.").font(.caption).foregroundStyle(.secondary)
        }.padding(12).archFloatingSurface().padding(8).onAppear(perform: refresh).onChange(of: item) { _, _ in refresh() }
    }
    private func field(_ label: String, _ value: Binding<String>) -> some View {
        ArchLabeledField(label, text: value, maximumWidth: nil)
    }
    private func refresh() {
        x = String(item.position.x); y = String(item.position.y)
        width = String(item.width); depth = String(item.depth); angle = String(item.rotation * 180 / .pi)
    }
}

struct RoomInspector: View {
    let room: DetectedRoom
    let levelID: UUID
    @ObservedObject var store: ProjectStore
    @State private var name = ""
    private var label: RoomLabel? { store.project.roomLabels?.first { $0.levelID == levelID && Set($0.wallIDs) == Set(room.wallIDs) } }
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text("Room · \(String(format: "%.2f", room.area)) m² centre-line").font(.headline)
                TextField("Room name", text: $name).textFieldStyle(.roundedBorder)
            }
            Button("Rename") {
                store.perform(.renameRoom(RoomLabel(id: label?.id ?? UUID(), levelID: levelID, wallIDs: room.wallIDs, name: name)))
            }
        }.padding(12).archFloatingSurface().padding(8).onAppear { name = label?.name ?? "" }
    }
}

struct WallInspector: View {
    let wall: Wall
    @ObservedObject var store: ProjectStore
    @State private var length = ""
    @State private var height = ""
    @State private var thickness = ""
    @State private var splitDistance = ""
    @State private var moveX = "0"
    @State private var moveY = "0"
    @Binding var selectedOpeningID: UUID?
    init(wall: Wall, store: ProjectStore, selectedOpeningID: Binding<UUID?>) {
        self.wall = wall; self.store = store; self._selectedOpeningID = selectedOpeningID
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Wall properties · metres").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], alignment: .leading, spacing: 8) {
                field("Length", text: $length); field("Height", text: $height); field("Thickness", text: $thickness)
            }
            Button("Apply") {
                guard let l = Double(length), let h = Double(height), let t = Double(thickness) else { store.message = "Enter numeric dimensions using a decimal point."; return }
                store.perform(.updateWall(wall.id, length: l, height: h, thickness: t))
            }.frame(minHeight: 44)
            HStack {
                Button("Add door") { store.perform(.addDoor(wall.id)) }
                Button("Add window") { store.perform(.addWindow(wall.id)) }
            }
            HStack {
                Button("Split in half") { store.perform(.splitWall(wall.id, distance: wall.length / 2)) }
                Button("Delete wall", role: .destructive) { store.perform(.deleteWall(wall.id)) }
            }
            DisclosureGroup("Split at distance") {
                HStack {
                    field("From start · m", text: $splitDistance)
                    Button("Split") {
                        guard let distance = Double(splitDistance) else {
                            store.message = "Enter a numeric split distance in metres."; return
                        }
                        store.perform(.splitWall(wall.id, distance: distance))
                    }
                }
                Text("Both segments must be at least 0.1 m long; the split cannot pass through an opening.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            DisclosureGroup("Move joined wall") {
                HStack {
                    field("Δ X · m", text: $moveX)
                    field("Δ Y · m", text: $moveY)
                    Button("Move") {
                        guard let dx = Double(moveX), let dy = Double(moveY) else {
                            store.message = "Enter numeric movement distances using a decimal point."; return
                        }
                        store.perform(.moveConnectedWall(wall.id, dx: dx, dy: dy))
                    }
                }
                Text("Exactly joined endpoints on this level move with the wall.").font(.caption).foregroundStyle(.secondary)
            }
            if !wall.openings.isEmpty {
                Picker("Opening", selection: $selectedOpeningID) {
                    ForEach(Array(wall.openings.enumerated()), id: \.element.id) { index, opening in
                        Text("\(opening.kind == .window ? "Window" : "Door") \(index + 1)").tag(Optional(opening.id))
                    }
                }
                if let opening = wall.openings.first(where: { $0.id == selectedOpeningID }) {
                    DoorInspector(wallID: wall.id, opening: opening, store: store).id(opening.id)
                }
            }
        }.padding(12).archFloatingSurface().padding(8).onAppear { refresh(); if !wall.openings.contains(where: { $0.id == selectedOpeningID }) { selectedOpeningID = wall.openings.first?.id } }
            .onChange(of: wall) { old, new in
                refresh()
                if new.openings.count > old.openings.count { selectedOpeningID = new.openings.last?.id }
                else if !new.openings.contains(where: { $0.id == selectedOpeningID }) { selectedOpeningID = new.openings.first?.id }
            }
    }
    private func field(_ title: String, text: Binding<String>) -> some View { ArchLabeledField(title, text: text) }
    private func refresh() {
        length = String(wall.length); height = String(wall.height)
        thickness = String(wall.thickness); splitDistance = String(wall.length / 2)
    }
}

struct DoorInspector: View {
    let wallID: UUID
    let opening: Opening
    @ObservedObject var store: ProjectStore
    @State private var offset = ""
    @State private var width = ""
    @State private var height = ""
    @State private var sill = ""
    @State private var hinge: DoorHinge = .start
    @State private var swing: DoorSwing = .left

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(opening.kind == .window ? "Window" : "Door") · distance from wall start to centre, metres").font(.caption)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], alignment: .leading, spacing: 8) {
                field("Position", text: $offset)
                field("Width", text: $width)
                field("Height", text: $height)
            }
            Button("Apply") {
                guard let o = Double(offset), let w = Double(width), let h = Double(height), let sillValue = Double(sill) else {
                    store.message = "Enter numeric dimensions using a decimal point."; return
                }
                store.perform(.configureOpening(wallID: wallID, openingID: opening.id, offset: o, width: w, height: h, sill: opening.kind == .window ? sillValue : 0, hinge: hinge, swing: swing))
            }.frame(minHeight: 44)
            if opening.kind == .window {
                field("Sill height", text: $sill)
            } else {
                HStack {
                    Picker("Hinge", selection: $hinge) { Text("Start").tag(DoorHinge.start); Text("End").tag(DoorHinge.end) }
                    Picker("Swing", selection: $swing) { Text("Left").tag(DoorSwing.left); Text("Right").tag(DoorSwing.right) }
                }
            }
            Button(opening.kind == .window ? "Remove window" : "Remove door", role: .destructive) { store.perform(.deleteDoor(wallID: wallID, openingID: opening.id)) }
        }.onAppear(perform: refresh).onChange(of: opening) { _, _ in refresh() }
    }
    private func field(_ title: String, text: Binding<String>) -> some View {
        ArchLabeledField(title, text: text)
    }
    private func refresh() {
        offset = String(opening.offset)
        width = String(opening.width)
        height = String(opening.height)
        sill = String(opening.sillHeight)
        hinge = opening.hinge ?? .start; swing = opening.swing ?? .left
    }
}

/// Keep the scene and its camera node while replacing model-derived content.
/// Actual orbit preservation requires verification with SceneView on Apple OSes.
private func updateSceneGeometry(_ scene: SCNScene, project: Project) {
    let updated = makeScene(project: project)
    for node in scene.rootNode.childNodes where node.camera == nil { node.removeFromParentNode() }
    for node in updated.rootNode.childNodes where node.camera == nil { scene.rootNode.addChildNode(node) }
}

private func makeScene(project: Project) -> SCNScene {
    let scene = SCNScene(); scene.background.contents = PlatformColor.background
    let floor = SCNFloor(); floor.firstMaterial?.diffuse.contents = PlatformColor.floor
    scene.rootNode.addChildNode(SCNNode(geometry: floor))
    for wall in project.walls {
        let dx = (wall.end.x-wall.start.x)/wall.length, dz = (wall.end.y-wall.start.y)/wall.length
        let elevation = project.levels.first(where: { $0.id == (wall.levelID ?? Level.groundID) })?.elevation ?? 0
        func segment(_ from: Double, _ to: Double, _ bottom: Double, _ top: Double) {
            guard to > from, top > bottom else { return }
            let box = SCNBox(width: to-from, height: top-bottom, length: wall.thickness, chamferRadius: 0)
            box.firstMaterial?.diffuse.contents = PlatformColor.wall
            let node = SCNNode(geometry: box); let middle = (from+to)/2
            node.position = SCNVector3(Float(wall.start.x + dx*middle), Float(elevation + (bottom+top)/2), Float(wall.start.y + dz*middle))
            node.eulerAngles.y = Float(-atan2(dz, dx)); scene.rootNode.addChildNode(node)
        }
        for solid in WallGeometry.segments(for: wall) {
            segment(solid.start, solid.end, solid.bottom, solid.top)
        }
    }
    for item in project.furniture ?? [] {
        let elevation = project.levels.first(where: { $0.id == item.levelID })?.elevation ?? 0
        let height: Double = item.kind == .chair ? 0.8 : item.kind == .sofa ? 0.8 : 0.75
        let box = SCNBox(width: item.width, height: height, length: item.depth, chamferRadius: 0.03)
        box.firstMaterial?.diffuse.contents = PlatformColor.furniture
        let node = SCNNode(geometry: box)
        node.position = SCNVector3(Float(item.position.x), Float(elevation + height / 2), Float(item.position.y))
        node.eulerAngles.y = Float(-item.rotation)
        scene.rootNode.addChildNode(node)
    }
    let camera = SCNCamera(); camera.zFar = 5000
    let node = SCNNode(); node.camera = camera; node.position = SCNVector3(8, 10, 12)
    node.look(at: SCNVector3(0, 0, 0)); scene.rootNode.addChildNode(node)
    return scene
}
#if os(macOS)
import AppKit
private enum PlatformColor { static let background = NSColor.windowBackgroundColor; static let floor = NSColor.lightGray; static let wall = NSColor.systemTeal; static let furniture = NSColor.systemBrown }
#else
import UIKit
private enum PlatformColor { static let background = UIColor.systemBackground; static let floor = UIColor.lightGray; static let wall = UIColor.systemTeal; static let furniture = UIColor.systemBrown }
#endif
