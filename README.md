# SmartBAU Arch — first milestone

For the prioritized backlog and a prompt for continuing in another account, see [NEXT_STEPS.md](NEXT_STEPS.md).

A native SwiftUI architectural editor prototype for iPhone, iPad and Mac. This is an initial implementation, not a verified release: the core package builds and tests on Linux, but Apple SDKs are unavailable here. The target repository was empty. The `itsmeBablu/try-bau` web repository was inspected at revision `ba1e297`; this native prototype is independent and is not yet compatible with the web project format.

## Run on a Mac

Requirements: Xcode 15 or newer and the iOS 17 / macOS 14 SDKs. In Terminal, from this directory:

```sh
open SmartBAUArch.xcodeproj
```

Select the shared iOS or macOS app scheme and a simulator or Mac destination, then build and run. For a physical device, select your development team in Signing & Capabilities. Run the independent model tests with `swift test`. The checked-in Xcode project contains separate iOS and macOS app targets.

Draw by dragging in 2D; switch to Select and tap a wall to edit its dimensions, add a door or window, edit its dimensions and position, or delete it. Use Pan to move the plan and pinch or use the zoom controls to change scale. Snap joins nearby endpoints and Ortho aligns nearly horizontal or vertical walls. Drag furniture in Select mode to move it. Switch to 3D and drag to orbit. Save As exports JSON; Open imports it. Undo/redo apply to edits during the current session. New and Open ask before discarding unsaved changes.

## What exists and limits

The code provides an empty project, straight wall drawing and length labels, wall selection and numeric dimensions, multiple editable door and window openings per wall, approximate centre-line areas for exactly joined closed wall faces, including shared partitions, a 3D wall representation with an actual opening, undo/redo snapshots, JSON export/import, and a compact wall inspector. The core model and command paths have Linux unit-test coverage; the UI and 3D paths have **not** been built or exercised on Apple platforms. They need device testing and any necessary compatibility fixes.

The 2D canvas supports pan, pinch and button zoom, endpoint snapping and near-axis alignment. Multiselect, Pencil-specific behavior and parametric connected-wall joins are not yet implemented. Door hinge and swing and window sill height are editable in the wall inspector. The 2D door leaf and arc are schematic; openings are selected through the wall inspector and are not independently selectable on the canvas. Area is measured to wall centre lines, is not net floor area, and closed wall faces with shared partitions are detected when every junction is split at exactly matching endpoints. Detection suppresses areas on a level with an unsplit crossing, and excludes open-ended components and nested loops; it is not a full room topology engine. The app maintains a single local recovery draft in Application Support and restores it on launch; explicit Save As and Open remain separate. An unreadable draft is preserved and automatic draft writes are disabled for that session. There is no document association or native document-based editing. New and Open warn before discarding unexported changes. 3D orbit is provided by SceneKit and its camera resets when the scene rebuilds. Level editing and simple furniture placeholders are present, but project sharing and a full multi-floor building model are not yet implemented.

## Architecture and roadmap

`Packages/SmartBAUCore/Sources/SmartBAUCore/Model.swift` contains stable UUIDs, metre-based plan coordinates, versioned Codable data and validated operations. `ProjectHistory` applies Codable operations to a copy, validates before committing, and keeps undo/redo snapshots; the SwiftUI `ProjectStore` publishes that state. `ProjectCodec` provides validated JSON persistence, and `ProjectSummary` is a small local query. Commands carry stable IDs for replay. The current synthesized command JSON is experimental and needs an explicitly versioned wire schema before long-term logs or external integrations. Both renderers read the same authoritative model. The same operations can later sit behind a provider-independent assistant adapter, with targeted read-only queries and proposed operation review; no AI provider or chatbot is included. `ProjectDocument` handles JSON serialization; unsupported versions are rejected, and explicit migration functions should be added before introducing a new version. Snapshot history is simple but should become bounded or command-inverse based for large projects.

SwiftUI Canvas supplies the 2D drawing surface and the editor uses SwiftUI gestures intended for touch, Apple Pencil and pointer input; device behavior remains unverified. Canvas does not by itself promise a particular GPU implementation. SceneKit renders the basic 3D scene using Apple's rendering stack and supports camera controls; it is useful for a prototype but future rendering requirements and framework lifecycle should be reassessed. Neither renderer is the source of truth. Scene geometry is regenerated from the model and does not perform structural or engineering calculations. The current compact toolbar is shared across devices; responsive inspectors, touch gestures, pointer affordances and broader keyboard navigation need further work.

1. **Stabilize this slice:** build on Apple devices, fix compatibility, add document lifecycle and unsaved-change handling, pan/zoom, snapping, opening editing, accessibility, and more tests.
2. **Architectural editing:** wall joins and constraints, rooms/areas, floors, doors/windows, objects and materials, precise selection and richer 2D/3D editing; define a versioned dWalkScan interchange after its actual format is available.
3. **Animation and simulation:** introduce a time-based presentation layer for visual motion, lighting and illustrative airflow. Physically accurate simulations require separate validated models and must be clearly labelled.
4. **Assistant:** add small project summaries and scoped queries, deterministic validated operations, preview and user approval for consequential edits, and replaceable provider adapters. Do not send the whole project by default.

## Verification and remaining architecture

On Linux with Swift 6.0.3, `swift build` succeeded and `swift test` passed 36 tests covering wall and opening validation, persistence, snapping, simple room areas, command replay and undo/redo. These tests do not compile SwiftUI, SceneKit or either Apple app target. Xcode 15 or newer is required to build those targets and verify device behavior.

The separate `Packages/SmartBAUCore` package groups model, geometry, codec, operations, history, and a summary query. `Packages/SmartBAUUI` provides reusable SwiftUI controls. Both Xcode app targets link these local packages; rendering and app state depend on the core, while the core has no Apple UI dependency. The root package is a test workspace for the two local packages. SceneKit renders the same walls and openings read by Canvas. Canvas is a system drawing abstraction, not a promise of direct Metal control; SceneKit uses Apple's graphics stack. Performance and the longer-term 3D framework choice require profiling on target hardware.

The editor uses a bottom inspector in narrow windows and a side inspector for selected items in windows at least 800 points wide. A dedicated iPhone bottom sheet and full Mac sidebar are not yet implemented. Pencil-specific interaction, pointer hover, richer shortcuts, independent opening selection, and device adaptation remain work. Simple detected room loops can have persistent names keyed by their wall IDs. They remain derived centre-line areas rather than a full room topology model. `moveWall` currently moves a wall alone and does not maintain connected joins. Structured command replay works on the same initial state; proposal review, scoped room/level queries, an AI provider protocol and durable versioned command logs are future work. Any assistant should propose validated operations, allow human review for consequential changes, and use only targeted context; no AI provider is coupled to core.

Animation should be a separate presentation layer driven by project objects and time; visual airflow is illustrative unless a separately validated engineering model is added. File version 5 is validated, versions 1 through 4 are migrated on import, and unsupported versions are rejected. A future schema change needs explicit version-to-version migration and fixtures before release.

The current editor also contains level creation, editing and empty-level deletion, level selection and basic sofa, table, and chair placeholders, with numeric position, size, and rotation editing. The same model feeds both 2D and 3D. They do not yet have detailed furniture geometry, collision handling, or a full catalog. New Apple UI code is syntax-parsed on Linux only; actual device layout, interactions, and 3D rendering remain unverified. Device images under `previews/` are illustrations, not simulator screenshots.

## Relationship to SmartBau web

The web project is a React/TypeScript application using Three.js, Zustand, and a shared `@smartbau/drawing-engine`. Its drawing engine defines levels, walls, doors and windows in millimetres. It also contains a room-face geometry implementation and a component catalog. These are useful sources for porting behaviors and fixtures; the TypeScript, React state and Three.js code cannot be directly linked as native Swift code. The web DocumentService is partly migrated and documents transaction grouping without atomic rollback, while the native prototype applies operations transactionally to a copy. Do not treat either representation as interchangeable yet.

New native walls and openings use the web drawing defaults converted to metres: 3 m height, 0.2 m thickness, 0.9 × 2.1 m doors, and 1.2 × 1.4 m windows with 0.9 m sill. Existing saved dimensions are preserved. The web also contains separate BIM concept defaults, which differ for some categories; these are not silently substituted for drawing defaults. Native stores metres, the web drawing model uses millimetres, and opening ownership and metadata differ. A tested, explicitly versioned mapping with fixture coverage is required before importing or exporting web projects. Native room detection supports exactly joined shared-wall faces but does not yet handle the web engine’s unsplit intersections, gap bridging, or curved walls.

## Bau-Scan design alignment

The Bau-Scan iOS repository was inspected at revision `f9ea6a1`. Arch uses its adaptive AccentColor, Brand and Selection color assets and adopts its 44-point minimum for drawing tool buttons and rounded control styling. These values preserve its light, dark and high-contrast variants. The design direction retains a canvas-first architectural editor; the current UI is not a full port of Bau-Scan navigation or its shared design-system module. Visual appearance, contrast, Dynamic Type and Pencil interaction still require testing with the Apple targets.

The recovery draft is a single shared in-process project, not a document library or an iCloud sync system. It is written atomically after model changes and uses the same validated codec as exports. Failure to read an existing draft preserves the original and disables draft writes for the session; export remains available. The Apple app integration has not been run on a device.

## Example house and project tools

Use **Project → Open example house** to create a fresh sample, or import `Examples/StudioHouse.json`. It is one 8 × 6 m studio with one door, one window and simple furniture. Its 48 m² is measured to wall centre lines; it is a software example, not a complete house or construction-ready plan. The preview in `previews/studio-house-plan.png` is generated from the saved model, not an iOS screenshot. The app action needs Apple-platform testing.

`ProjectTools.walls` provides a targeted level query, and `ProjectTools.preview` validates a proposal without changing the source. `ProjectHistory.performBatch` validates all operations before committing them as one undoable change. These deterministic building blocks are not a live chatbot or a complete assistant tool protocol. The repository-local `.agents/skills/smartbau-architectural-editing/SKILL.md` describes how future coding agents should extend the model and verify changes; it is separate from the app's runtime tools.

The wall inspector can split a wall at its midpoint. The operation retains opening IDs and positions, preserves room labels when the boundary is unchanged, and rejects splits through openings; it is undoable. This does not yet create a full parametric wall-join or partition system.

Use **Project → Open two-room example** or import `Examples/TwoRoomHouse.json` to inspect a small two-room demonstration. Both 24 m² values are centre-line areas. This example omits many spaces and systems required for a real house. `previews/two-room-house-plan.png` is a model-generated reference, not a simulator screenshot.

The core and UI packages each have their own `Package.swift` and can be built independently. On Linux, SwiftUI is unavailable, so the UI package builds only its conditional empty module; its controls and the Xcode package integration must be compiled and tested on Apple platforms.
