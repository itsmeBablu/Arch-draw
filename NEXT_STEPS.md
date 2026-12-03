# SmartBAU Arch — continuation and priorities

Last reviewed against `main` at `004ba8c` on 2026-12-03. Recheck the branch, working tree, and latest commits before starting; this document is a handoff, not proof that future code is still unchanged.

## Goal and product direction

Build SmartBAU Arch as a native Swift architectural planning app for iPhone, iPad with Apple Pencil, and Mac. It should eventually support drawing and editing a complete house from scratch, synchronized 2D and 3D views, furnishing, project files and future Bau-Scan / dWalkScan integration. Use a Revit-inspired architectural tool workflow and a compact Figma-inspired canvas-first interface, while respecting the actual Bau-Scan iOS design language. Continue implementing in verified increments; **the app is not finished**.

User preferences: continue work without asking routine implementation questions; preserve user changes; keep the engine and reusable UI components in separate packages; create useful project skills; show file paths and relevant lines; give visual references as work progresses and clearly label illustrations versus real device screenshots. The user asked for changes to be pushed to `main` in `itsmeBablu/Arch-draw` when authorized and possible.

## Current implementation and proof

- `Packages/SmartBAUCore`: pure Swift model, geometry, validated Codable operations, project history, JSON codec, draft storage, limited project queries and sample plans. Project file format is version 5; versions 1–4 migrate on import. Coordinates and dimensions are metres.
- `Packages/SmartBAUUI`: reusable SwiftUI tool button and labelled field. Its SwiftUI code is conditional and is not type-checked on Linux.
- `SmartBAUArch`: SwiftUI app, editor, store and asset catalog. Both iOS and macOS Xcode targets reference the two local packages. The editor code includes straight walls, dimension editing, split walls, doors and windows with basic properties, drawing tools, level controls, simple furniture, selection, 2D/3D views, undo/redo, export/import and a local recovery draft. These UI flows are implemented but **not verified on Apple platforms**.
- Room detection supports exact endpoint-joined wall faces and shared partitions. It suppresses areas for unsplit crossings, open-ended components and nested loops. Areas are centre-line approximations, not net floor areas or engineering measurements.
- `Examples/StudioHouse.json` and `Examples/TwoRoomHouse.json` are validated limited demonstrations, not complete houses. Images in `previews/` are generated illustrations, not screenshots from the app.
- Last recorded check: Swift 6.0.3 on Linux, **36 tests passed**. The SwiftUI / SceneKit targets, Xcode project package integration, device UI, actual Pencil input and 3D rendering have not been built or run on Apple platforms.
- `.agents/skills/smartbau-architectural-editing/SKILL.md` is a repository-local development skill. `ProjectTools` contains runtime building blocks for future AI tools; there is no chatbot or provider integration.

## Priority 0 — establish a working Apple build

- [ ] On a Mac, open `SmartBAUArch.xcodeproj` with Xcode 15 or newer; select **SmartBAUArch-iOS**, build and run on an iPhone simulator, then iPad simulator, and select **SmartBAUArch-macOS** to build and run on Mac. Choose a development team for physical devices.
- [ ] Fix any project/package linking, compiler, asset-catalog, API availability, signing or runtime errors. Record exact Xcode/SDK/device versions and results. Do not equate source parsing or Linux tests with an Apple build.
- [ ] Verify and capture **real screenshots** for iPhone, iPad and Mac only after running the app; label generated mockups separately.
- [ ] Exercise: draw and snap walls; split walls; select and edit dimensions; insert and edit multiple openings, swing and sill; switch 2D/3D; orbit; undo/redo; save/open; sample plans; relaunch recovery; verify Dynamic Type, VoiceOver, dark/high-contrast appearance, Pencil, touch, pointer and keyboard.
- [ ] Check draft failure handling and multiwindow behavior, unsaved warnings, and that recovery never overwrites a damaged file. Verify accessibility and performance on real devices.

## Priority 1 — finish the first usable vertical slice

- [ ] Replace the one-draft/export workflow with a safe document lifecycle: explicit document identity, save/reopen, multi-document handling, conflict/error recovery and sharing. Keep version migration tested.
- [ ] Preserve the 3D camera when the scene updates, validate SceneKit geometry and picking, and keep 2D/3D in sync without losing edits.
- [ ] Make iPhone controls compact and accessible, iPad inspector/Apple Pencil drawing practical, and Mac sidebar/inspector, pointer and shortcuts natural. Ensure inspector fields and toolbars fit small screens and accessibility sizes.
- [ ] Improve wall joins, wall and opening selection, precise editing, snapping feedback, and input cancellation. Verify door swing and window sill in both views.
- [ ] Create meaningful integration and regression tests around editing, serialization, undo/redo, recovery and examples. Ensure failed operations and proposals never partially mutate a project.

## Priority 2 — architectural modeling

- [ ] Port or independently implement tested behaviors from the web drawing engine: intersections and T-junction splitting, curved walls, opening placement, room faces, room names/areas, stable identities and usable wall joins. Do not silently guess closed rooms; label centre-line versus net areas clearly.
- [ ] Support reliable levels/floors, slabs, ceilings, stairs, roofs, fixtures and outdoor elements with validated model operations, selection, properties, 2D/3D views and undo. Add a useful catalog and lights with editable properties.
- [ ] Expand house examples only as the underlying model supports them: a realistic multiroom house with kitchen, bathroom and circulation, clearly marked as a software demonstration unless professionally validated. Test that saved examples reopen and render consistently.
- [ ] Define and test a versioned interchange with the web app and Bau-Scan / dWalkScan after inspecting their real formats. Web drawing data uses millimetres and has different opening records; native uses metres. Preserve unknown data or report unsupported features instead of silently dropping them.
- [ ] Profile rendering, room detection and memory on real devices. Limit or improve snapshot-based undo for large plans. Reassess SceneKit versus newer frameworks based on actual requirements and supported OS versions.

## Priority 3 — future animation and assistant

- [ ] Add a time-based presentation layer for visual object motion, lighting and illustrative airflow. Only describe engineering simulation as physically accurate when a validated calculation model exists.
- [ ] Build provider-neutral, scoped project queries and compact, explicitly versioned command schemas. Add proposal → human review → atomic apply for consequential changes, with undo and validation; do not send the whole project or source code to a model for each request.
- [ ] Expand repository and runtime skills as capabilities are implemented. Keep AI optional and do not hard-wire a paid provider.

## Reference repositories

- Native target: <https://github.com/itsmeBablu/Arch-draw>.
- SmartBau web: <https://github.com/itsmeBablu/try-bau>, inspected at `ba1e297`. It is private; another account must be granted access. It contains React/TypeScript, Three.js, a millimetre-based drawing engine and a richer room-face implementation. Reuse verified behavior and tests, not assumptions.
- Bau-Scan iOS: <https://github.com/itsmeBablu/bau-scan>, inspected at `f9ea6a1`. It is private; another account must be granted access. Its design system uses adaptive yellow/charcoal assets and 44-point touch targets. Arch copied selected color assets but has not ported all navigation or UI.

## Commands

From the repository root:

```sh
swift test
swift build --package-path Packages/SmartBAUCore
swift build --package-path Packages/SmartBAUUI
open SmartBAUArch.xcodeproj
```

On Linux, UI package code guarded by `canImport(SwiftUI)` is excluded; a successful build therefore does **not** validate UI controls. Use the platform test commands and actual Xcode destinations available in the new environment. Avoid claiming results not actually observed.

## Prompt for a new account

Copy and paste:

> Continue building SmartBAU Arch in <https://github.com/itsmeBablu/Arch-draw>. First read `NEXT_STEPS.md`, `README.md`, and the repository-local architectural-editing skill; inspect the current Git status and latest code rather than assuming this handoff is current. My goal is a complete native Swift architectural planning app for iPhone, iPad with Apple Pencil and Mac, using a Revit-like modeling workflow and a compact Figma-inspired UI consistent with Bau-Scan. Keep the core engine and reusable UI components in separate packages, use a single validated project model, and continue autonomously in tested increments. Inspect the private `itsmeBablu/try-bau` web repository for verified functionality and `itsmeBablu/bau-scan` for the iOS design if this account has access; if not, say what access is missing and continue independently. Start with the highest-priority task that the environment can actually verify. Build and test the Swift core, fix failures, and use Xcode/device tests when available. Do not claim the Apple app works until it has been built and run. Give me progress updates with changed files and line links, and show visual references regularly, clearly distinguishing real screenshots from mockups. Keep the roadmap and skills current, and push to `main` when authorized and available.
