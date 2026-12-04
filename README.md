<h1 align="center">SmartBAU Arch</h1>

<p align="center">
  <strong>Native architectural planning for iPhone, iPad and Mac</strong><br>
  A canvas-first editor inspired by Revit workflows and the Bau-Scan design language.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Status-Prototype-facc15.svg?style=flat-square&labelColor=111110" alt="Prototype">
  <img src="https://img.shields.io/badge/iOS-17%2B-blue.svg?style=flat-square" alt="iOS 17 or newer">
  <img src="https://img.shields.io/badge/macOS-14%2B-blue.svg?style=flat-square" alt="macOS 14 or newer">
  <img src="https://img.shields.io/badge/Core-Swift-facc15.svg?style=flat-square&labelColor=111110" alt="Swift core">
</p>

---

SmartBAU Arch is a native SwiftUI architectural editor prototype with a shared project model, 2D and 3D views, and early drawing exports. It is **not a verified release**: the core builds and tests on Linux, but the Apple app targets have not yet been built or run. See [NEXT_STEPS.md](NEXT_STEPS.md) for the ordered backlog and continuation instructions.

The design follows Bau-Scan's yellow and charcoal direction while pursuing a compact, canvas-first authoring workflow. The native project is independent of the SmartBau web format; scan and web interchange are not yet implemented.

---

## Feature status

| Capability | Current state | Verification and limits |
|---|---|---|
| Project model and undo | Implemented | Validated Swift core; local JSON version 6; Linux-tested |
| 2D editing and joined-wall moves | Prototype | Straight walls and hosted openings; Apple interactions unverified |
| Levels and furniture | Prototype | Levels and simple placeholders; no complete catalog |
| Room detection and schedules | Limited | Exact split junctions; centre-line areas, not net areas |
| 3D view | Prototype | SceneKit reads the shared model; Apple rendering unverified |
| PDF, DXF and IFC | Experimental | Schematic exports with omissions; Apple export UI unverified |
| Bau-Scan plan import | Prototype | `.roomscan` / extracted `plan.json` review flow; synthetic fixture; Apple UI and real scans unverified |
| Web interchange, DWG and `.frag` | Planned | Not implemented or independently verified |

<p align="center">
  <img src="previews/two-room-house-plan.png" alt="Generated two-room plan illustration" width="720">
  <br><em>Generated model illustration, not an app or device screenshot.</em>
</p>

---

## Run on a Mac

Requirements: Xcode 15 or newer and the iOS 17 / macOS 14 SDKs. In Terminal, from this directory:

```sh
open SmartBAUArch.xcodeproj
```

In Xcode, select **SmartBAUArch-iOS**, choose an iPhone simulator, then Product → Build (⌘B) and Product → Run (⌘R). Repeat with an iPad simulator. Select **SmartBAUArch-macOS**, choose My Mac, then build and run. For a physical iPhone or iPad, connect the device and select a development team under Signing & Capabilities before choosing that destination. Exercise drawing, editing, 2D/3D, undo and save/reopen on each destination. Run the independent model tests from Terminal with `swift test`; the Xcode project does not currently have a dedicated app UI test target. These steps are instructions, not results from an Apple build. The checked-in project contains separate iOS and macOS app targets.

Draw by dragging in 2D; use the Door or Window tool and tap a wall to place an opening, or switch to Select and tap a wall to edit its dimensions and openings. Direct placement rejects ambiguous wall junctions and invalid or overlapping openings. Use Pan to move the plan and pinch or use the zoom controls to change scale. Snap joins nearby endpoints and Ortho aligns nearly horizontal or vertical walls. Drag furniture in Select mode to move it. Switch to 3D and drag to orbit. Save As exports JSON; Open imports it. Undo/redo apply to edits during the current session. New and Open ask before discarding unsaved changes.

## What exists and limits

The code provides an empty project, straight wall drawing and length labels, wall selection and numeric dimensions, multiple editable door and window openings per wall, approximate centre-line areas for exactly joined closed wall faces, including shared partitions, a 3D wall representation with an actual opening, undo/redo snapshots, JSON export/import, and a compact wall inspector. The core model and command paths have Linux unit-test coverage; the UI and 3D paths have **not** been built or exercised on Apple platforms. They need device testing and any necessary compatibility fixes.

The 2D canvas supports pan, pinch and button zoom, endpoint snapping, optional 10 cm grid snapping and near-axis alignment. Grid snapping is enabled in the view menu and follows the main Snap toggle. A visual endpoint or grid marker appears while drawing when that snap determines the endpoint; Apple interaction remains unverified. A view menu offers reset and active-level fit, with a warning when the minimum zoom cannot fit all geometry; this UI needs Apple verification. The wall inspector offers a split at the midpoint or a numeric distance from the start; this control is not Apple-tested. Multiselect, Pencil-specific behavior and parametric connected-wall joins are not yet implemented. Door hinge and swing and window sill height are editable in the wall inspector. The 2D door leaf and arc are schematic; openings can be selected by tapping their span or through the wall inspector; swing-arc hit testing is not implemented. Area is measured to wall centre lines, is not net floor area, and closed wall faces with shared partitions are detected when every junction is split at exactly matching endpoints. Detection suppresses areas on a level with an unsplit crossing, and excludes open-ended components and nested loops; it is not a full room topology engine. The app maintains a single local recovery draft in Application Support and restores it on launch; explicit Save As and Open remain separate. An unreadable draft is preserved and automatic draft writes are disabled for that session. There is no document association or native document-based editing. New and Open warn before discarding unexported changes. 3D orbit is provided by SceneKit. The code now retains the scene and camera node when model geometry changes, but orbit preservation and view switching need Apple-platform verification. Level editing and simple furniture placeholders are present, but project sharing and a full multi-floor building model are not yet implemented.

Room area and label centroids use coordinates relative to the room boundary to reduce cancellation for plans far from the origin. Extremely large coordinates and the remaining floating-point and topology limitations still require care; these areas are not engineering measurements.

Project → Export plan PDF generates a single-level, schematic vector plan on A4 landscape at 1:100. Print at actual size to retain scale; the five-metre calibration bar should measure 50 mm on paper. The sheet identifies the project and floor and shows walls, openings, schematic 90° door swings, rectangular furniture footprints and detected room names with centre-line areas. Detection may omit rooms, and these are not net areas. Label placement conservatively avoids walls, swing lines, furniture and other room labels; it can omit labels and does not guarantee a clash-free sheet. Detailed furniture geometry, dimensions and configurable sheets are omitted. The current basic PDF font supports common Latin-1 characters but replaces unsupported name characters with `?` and shortens long names; the sheet flags either change. Plans that do not fit are rejected instead of being silently rescaled. The export is not a construction drawing. Its PDF was opened and rendered with Poppler on Linux; `previews/two-room-pdf-render.png` is a PDF rendering, not an app screenshot; actual printing and the Apple export control have not yet been tested.

Project → Export 2D plan DXF produces a schematic AutoCAD 2000 DXF for the active level, in metres, with separate wall, door, window and furniture layers. Walls and furniture are schematic rectangular outlines and openings have straight markers, and doors also have schematic 90° leaves and arcs honoring hinge and swing; joins can overlap. It omits detailed furniture geometry, room labels, dimensions and 3D BIM data. Independent `ezdxf` checks found no errors or repairs for 16 door configurations, verifying arc and leaf geometry across hinge/swing directions and rotated walls; previous checks covered the two-room example and a rotated furniture footprint. AutoCAD and the Apple export action have not been tested. Direct DWG and That Open Engine `.frag` exports are not implemented.

Project → Export IFC preview generates an experimental IFC4 model of levels, straight walls, voids, schematic door/window panels and furniture boxes. Walls include nominal centre-line length, thickness and height quantities; these are not construction takeoffs. Furniture uses the model's position, width, depth and rotation, with fixed placeholder heights matching the 3D prototype; it has no detailed geometry or materials. Project, wall, non-ground level, door/window and furniture IDs map from the native model. The ground-storey, site, building, void and relationship IDs are derived deterministically from the project or element IDs; collisions cancel the export. Older experimental exports used shared or random IDs for these generated objects and will differ on re-export. A review dialog lists omitted or schematic details, including rooms, wall joins, materials, construction details, door swing and window detailing. The result is not construction-ready. IfcOpenShell checked attributes, geometry, relationships, furniture placement, repeated-export IDs and a supplementary-Unicode project name; a separate BIM viewer, full IFC conformance and Apple export flow remain unverified.

Project → Export opening schedule produces UTF-8 CSV for all levels, with wall and opening IDs, door/window type, offset from the wall start, width, height and sill height in metres. Level names that could be interpreted as spreadsheet formulas are prefixed with an apostrophe in the exported CSV. It does not include room quantities, types, material or hardware details. The Apple export control has not been built or run.

Project → Export centre-line room schedule lists detected faces, their saved room label IDs where available, boundary wall IDs and centre-line areas in square metres. These are not net areas; unsupported or incomplete geometry may be omitted, and the CSV repeats this coverage warning. A level with no detected faces receives a status row rather than a zero area. Room and level names that could be interpreted as spreadsheet formulas are prefixed with an apostrophe. The Apple export control has not been built or run.

Project → Review Bau-Scan scan or plan accepts an extracted neutral `plan.json` or a `.roomscan` directory package, using the active level as the destination. Only the package's plan is read; capture assets are omitted. The proposal follows the schema inspected in Bau-Scan at `f9ea6a1`, transforms walls and supported hosted doors/windows, reflects the differing plan Y axes and lists omitted or unsuitable data. Applying it is one undoable edit and rejects a stale review. The review shows a schematic of proposed walls and existing walls on the destination level, counts and warnings; visual correction before applying is not yet available. It does not read `.housescan` packages, reconcile overlaps or import floor outlines, names, confidence or furniture. Only a synthetic fixture has been tested; the Apple picker, UI and real scans remain unverified.

The wall inspector includes a numeric Move joined wall control backed by an undoable `moveConnectedWall` operation for exactly matching endpoints on the same level. Adjacent walls follow the moved endpoints and openings remain measured from the stationary endpoint when the wall start moves; an invalid result or newly introduced unsplit crossing or overlap is rejected. Existing unsplit intersections can still be edited for repair. It does not solve intersections, constraints or general wall joins, and the control has not yet been verified on Apple platforms.

Changing a wall's length moves its end and carries other walls joined exactly at that endpoint on the same level; adjacent walls may rotate as a result. Hosted openings remain measured from each adjacent wall's stationary end. Invalid geometry, openings that no longer fit and newly introduced unsplit crossings are rejected as one undoable edit. This limited behavior is not a general constraint solver and has not been verified in the Apple editor.

## Architecture and roadmap

`Packages/SmartBAUCore/Sources/SmartBAUCore/Model.swift` contains stable UUIDs, metre-based plan coordinates, versioned Codable data and validated operations. `ProjectHistory` applies Codable operations to a copy, validates before committing, and keeps undo/redo snapshots; the SwiftUI `ProjectStore` publishes that state. `ProjectCodec` provides validated JSON persistence, and `ProjectSummary` is a small local query. Commands carry stable IDs for replay. The current synthesized command JSON is experimental and needs an explicitly versioned wire schema before long-term logs or external integrations. Both renderers read the same authoritative model. The same operations can later sit behind a provider-independent assistant adapter, with targeted read-only queries and proposed operation review; no AI provider or chatbot is included. `ProjectDocument` handles JSON serialization; unsupported versions are rejected, and explicit migration functions should be added before introducing a new version. Snapshot history retains the most recent 100 undo steps by default; each full snapshot grows with the project, so large-project memory and command-inverse history still require profiling.

SwiftUI Canvas supplies the 2D drawing surface and the editor uses SwiftUI gestures intended for touch, Apple Pencil and pointer input; device behavior remains unverified. Canvas does not by itself promise a particular GPU implementation. SceneKit renders the basic 3D scene using Apple's rendering stack and supports camera controls; it is useful for a prototype but future rendering requirements and framework lifecycle should be reassessed. Neither renderer is the source of truth. Scene geometry is regenerated from the model and does not perform structural or engineering calculations. The compact toolbar changes to a vertical rail in sufficiently wide landscape windows and sits below the canvas in portrait or narrow windows; the controls share the same state and are disabled in 3D. Responsive inspectors, touch gestures, pointer affordances and broader keyboard navigation need further work.

1. **Stabilize this slice:** build on Apple devices, fix compatibility, add document lifecycle and unsaved-change handling, pan/zoom, snapping, opening editing, accessibility, and more tests.
2. **Architectural editing:** wall joins and constraints, rooms/areas, floors, doors/windows, objects and materials, precise selection and richer 2D/3D editing; define a versioned dWalkScan interchange after its actual format is available.
3. **Animation and simulation:** introduce a time-based presentation layer for visual motion, lighting and illustrative airflow. Physically accurate simulations require separate validated models and must be clearly labelled.
4. **Assistant:** add small project summaries and scoped queries, deterministic validated operations, preview and user approval for consequential edits, and replaceable provider adapters. Do not send the whole project by default.

## Verification and remaining architecture

On Linux with Swift 6.0.3, `swift test` passed 91 tests covering wall and opening validation, persistence, snapping, simple room areas, command replay, undo/redo and a synthetic Bau-Scan plan preview. These tests do not compile SwiftUI, SceneKit or either Apple app target. Xcode 15 or newer is required to build those targets and verify device behavior.

The separate `Packages/SmartBAUCore` package groups model, geometry, codec, operations, history, and a summary query. `Packages/SmartBAUUI` provides reusable SwiftUI controls. Both Xcode app targets link these local packages; rendering and app state depend on the core, while the core has no Apple UI dependency. The root package is a test workspace for the two local packages. SceneKit uses core-derived wall-solid segments for walls and openings; Canvas reads the same model. Canvas is a system drawing abstraction, not a promise of direct Metal control; SceneKit uses Apple's graphics stack. Performance and the longer-term 3D framework choice require profiling on target hardware.

The editor uses a bottom inspector in narrow windows and a side inspector for selected items in windows at least 800 points wide. A dedicated iPhone bottom sheet and full Mac sidebar are not yet implemented. Pencil-specific interaction, pointer hover, richer shortcuts, opening swing-arc picking, and device adaptation remain work. Simple detected room loops can have persistent names keyed by their wall IDs. They remain derived centre-line areas rather than a full room topology model. `moveWall` currently moves a wall alone and does not maintain connected joins. Structured command replay works on the same initial state; scoped queries and reviewed atomic proposals exist in the core. A general AI provider protocol and durable versioned command logs are future work. Any assistant should propose validated operations, allow human review for consequential changes, and use only targeted context; no AI provider is coupled to core.

Animation should be a separate presentation layer driven by project objects and time; visual airflow is illustrative unless a separately validated engineering model is added. File version 6 adds a persistent project ID; versions 1 through 5 migrate on import, and unsupported versions are rejected. Older app versions that support only version 5 cannot open version 6 files. A migrated file receives a new ID each time it is opened until it is saved in version 6. The app marks migrated imports unsaved and asks the user to Save As; that Apple flow remains unverified. A future schema change needs explicit version-to-version migration and fixtures before release.

The current editor also contains level creation, editing and empty-level deletion, level selection and basic sofa, table, and chair placeholders, with numeric position, size, and rotation editing. The same model feeds both 2D and 3D. They do not yet have detailed furniture geometry, collision handling, or a full catalog. New Apple UI code is syntax-parsed on Linux only; actual device layout, interactions, and 3D rendering remain unverified. Device images under `previews/` are illustrations, not simulator screenshots.

## Relationship to SmartBau web

The web project is a React/TypeScript application using Three.js, Zustand, and a shared `@smartbau/drawing-engine`. Its drawing engine defines levels, walls, doors and windows in millimetres. It also contains a room-face geometry implementation and a component catalog. These are useful sources for porting behaviors and fixtures; the TypeScript, React state and Three.js code cannot be directly linked as native Swift code. The web DocumentService is partly migrated and documents transaction grouping without atomic rollback, while the native prototype applies operations transactionally to a copy. Do not treat either representation as interchangeable yet.

New native walls and openings use the web drawing defaults converted to metres: 3 m height, 0.2 m thickness, 0.9 × 2.1 m doors, and 1.2 × 1.4 m windows with 0.9 m sill. Existing saved dimensions are preserved. The web also contains separate BIM concept defaults, which differ for some categories; these are not silently substituted for drawing defaults. Native stores metres, the web drawing model uses millimetres, and opening ownership and metadata differ. A tested, explicitly versioned mapping with fixture coverage is required before importing or exporting web projects. Native room detection supports exactly joined shared-wall faces but does not yet handle the web engine’s unsplit intersections, gap bridging, or curved walls.

## Bau-Scan design alignment

The Bau-Scan iOS repository was inspected at revision `f9ea6a1`. Arch uses its adaptive AccentColor, Brand and Selection color assets and adopts its 44-point minimum for drawing tool buttons and rounded control styling. These values preserve its light, dark and high-contrast variants. The design direction retains a canvas-first architectural editor; the current UI is not a full port of Bau-Scan navigation or its shared design-system module. Visual appearance, contrast, Dynamic Type and Pencil interaction still require testing with the Apple targets.

The recovery draft is a single shared in-process project, not a document library or an iCloud sync system. It is written atomically after model changes and uses the same validated codec as exports. The codec rejects unrecognized project fields rather than silently dropping them on a later save; the original file is left intact. Failure to read an existing draft preserves the original and disables draft writes for the session; export remains available. Cooperating recovery sessions use a nonblocking advisory sidecar lock around comparison and save, and stop writing if the draft changed or was removed since their last read or save. This does not coordinate external tools or older versions that ignore the lock; native per-document recovery remains to be implemented. The Apple app integration has not been run on a device.

## Example house and project tools

Use **Project → Open example house** to create a fresh sample, or import `Examples/StudioHouse.json`. It is one 8 × 6 m studio with one door, one window and simple furniture. Its 48 m² is measured to wall centre lines; it is a software example, not a complete house or construction-ready plan. The preview in `previews/studio-house-plan.png` is generated from the saved model, not an iOS screenshot. The app action needs Apple-platform testing.

`ProjectTools.walls` provides a targeted level query, and `ProjectTools.preview` validates a proposal without changing the source. `ProjectHistory.performBatch` validates all operations before committing them as one undoable change. These deterministic building blocks are not a live chatbot or a complete assistant tool protocol. The repository-local `.agents/skills/smartbau-architectural-editing/SKILL.md` describes how future coding agents should extend the model and verify changes; it is separate from the app's runtime tools.

The wall inspector can split a wall at its midpoint. The operation retains opening IDs and positions, preserves room labels when the boundary is unchanged, and rejects splits through openings; it is undoable. This does not yet create a full parametric wall-join or partition system.

Use **Project → Open two-room example** or import `Examples/TwoRoomHouse.json` to inspect a small two-room demonstration. Both 24 m² values are centre-line areas. This example omits many spaces and systems required for a real house. `previews/two-room-house-plan.png` is a model-generated reference, not a simulator screenshot.

Use **Project → Open four-room example** or import `Examples/FourRoomHouse.json` for four labelled 12 m² centre-line faces, four doors, two windows and a table placeholder. Kitchen and bathroom names do not imply fixtures or services; this is a schematic model, not a construction-ready house. [`previews/four-room-pdf-render.png`](previews/four-room-pdf-render.png) is a rendered PDF reference, not an app screenshot.


The core and UI packages each have their own `Package.swift` and can be built independently. On Linux, SwiftUI is unavailable, so the UI package builds only its conditional empty module; its controls and the Xcode package integration must be compiled and tested on Apple platforms.

The [port map and architecture](docs/PORT_MAP_AND_ARCHITECTURE.md) combines the native-app brief with verified reference-repository observations and the M1–M6 roadmap.

See [PROGRESS.md](PROGRESS.md), [DECISIONS.md](DECISIONS.md), [BLOCKERS.md](BLOCKERS.md), and [ROADMAP.md](ROADMAP.md) for current status and open work.

The [proposed glass design direction](previews/smartbau-glass-direction.svg) is an illustration, not a screenshot or a claim that the complete layout is implemented. The current tool and snap bars use a shared adaptive surface, with a vertical tool rail in wide windows; Apple appearance and accessibility remain unverified.

The [responsive reference notes](docs/RESPONSIVE_REFERENCE.md) distinguish the live desktop shell from source-inspected mobile rules and the cloud browser’s WebGL limitation.
