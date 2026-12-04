# SmartBAU Arch — continuation and priorities

Last reviewed against `main` at `f1e72f2` on 2026-12-04, before the handoff-only commit. Recheck the branch, working tree, and latest commits before starting; this document is a handoff, not proof that future code is still unchanged.

## Goal and product direction

The combined original and new brief, verified web-to-native port map, architecture decisions, device wireframes and M1–M6 milestones are in [docs/PORT_MAP_AND_ARCHITECTURE.md](docs/PORT_MAP_AND_ARCHITECTURE.md).

Build SmartBAU Arch as a native Swift architectural planning app for iPhone, iPad with Apple Pencil, and Mac. It should eventually support drawing and editing a complete house from scratch, synchronized 2D and 3D views, furnishing, project files and future Bau-Scan / dWalkScan integration. Use a Revit-inspired architectural tool workflow and a compact Figma-inspired canvas-first interface, while respecting the actual Bau-Scan iOS design language. Continue autonomously in verified increments as requested; **the app is not finished**.

The longer-term goal is standalone, offline BIM authoring from drawing or scan import through editable multi-storey models, coordinated plans, sections and elevations, schedules, sheets and exchange exports. Provide a project browser and properties inspector appropriate to each device. Completion requires cross-platform local project files; reviewed, correctable Bau-Scan imports; tested try-bau interchange; connected-wall edits that update relationships and views as one undoable operation; scaled PDF sheets; and IFC verified in an independent BIM viewer. These are goals, not current capabilities.

Ordered delivery: (A) establish and run the Apple baseline and validate the included example; (B) deliver named offline documents, accurate joined-wall and opening editing, room detection, coordinated 3D and scaled PDF for one floor; (C) add fixture-verified scan import and web interchange, multi-storey modeling and architectural elements; (D) complete sections, elevations, schedules, sheets, exchange exports and device-specific polish. Keep current work in the workspace or a feature branch.

User preferences: continue work without asking routine implementation questions; preserve user changes; keep the engine and reusable UI components in separate packages; create useful project skills; show file paths and relevant lines; give visual references as work progresses and clearly label illustrations versus real device screenshots. When work resumes, the user requests pushing each tested commit to `itsmeBablu/Arch-draw` main. Check the remote head and preserve other work; report the confirmed push result.

## Current implementation and proof

- Compact wall-thickness and explicit room-door intents support validated preview, explicit caller approval and stale-project rejection; other assistant skills and a review UI are still open. See `PROGRESS.md`.

- `Packages/SmartBAUCore`: pure Swift model, geometry (including opening-aware 3D wall segments, unique wall hit tests and 2D viewport fitting), validated Codable operations, project history (100 undo steps by default), JSON codec, draft storage, limited project queries and sample plans. Snapshot count is bounded, not its memory in bytes. Project file format is version 6 with a persistent project ID; versions 1–5 migrate on import and require saving to retain their new ID. Coordinates and dimensions are metres.
- `Packages/SmartBAUUI`: reusable SwiftUI tool button and labelled field. Its SwiftUI code is conditional and is not type-checked on Linux.
- `SmartBAUArch`: SwiftUI app, editor, store and asset catalog. Both iOS and macOS Xcode targets reference the two local packages. The editor code includes straight walls, dimension editing, split walls, doors and windows with basic properties, drawing tools, level controls, simple furniture, selection, 2D/3D views, undo/redo, export/import and a local recovery draft. These UI flows are implemented but **not verified on Apple platforms**.
- Room detection supports exact endpoint-joined wall faces and shared partitions. It suppresses areas for unsplit crossings, open-ended components and nested loops. Areas are centre-line approximations, not net floor areas or engineering measurements.
- Room area and centroid calculations use a local origin to reduce cancellation for plans far from the world origin; this does not remove all floating-point limitations.
- The core has a limited connected-wall move for exact same-level endpoint joins, with atomic validation and undo. A numeric inspector control is implemented but not Apple-tested; it is not an intersection or constraint solver.
- `Examples/StudioHouse.json`, `Examples/TwoRoomHouse.json` and `Examples/FourRoomHouse.json` are validated limited demonstrations, not complete houses. The four-room example has named faces but no kitchen or bathroom fixtures. Images in `previews/` are generated illustrations or PDF renders, not screenshots from the app.
- Last recorded check: Swift 6.0.3 on Linux, **96 tests passed**. The SwiftUI / SceneKit targets, Xcode project package integration, device UI, actual Pencil input and 3D rendering have not been built or run on Apple platforms.
- On 2026-12-04, the IFC reference and export check, Apple-source syntax parse and `git diff --check` passed on Linux. Syntax parsing is not an Apple build. Include untracked files shown by `git status` in any checkpoint rather than relying only on `git diff --stat`.
- `BauScanPlanPreview` converts a restricted neutral `plan.json` into a reviewable, atomic proposal for an explicitly selected level, including the Y-axis reflection. It warns on omitted metadata and unsafe or unsupported openings. A schematic-only review sheet and import action are implemented but not Apple-tested; existing destination-level walls are shown, but pre-apply correction is unavailable. A `.roomscan` directory reader extracts only the plan and has synthetic tests; verify the document picker and file coordination on Apple platforms and test real scans. `.housescan` reading, shared-wall reconciliation and multi-storey import remain open. The only checked-in plan fixture is synthetic.
- Experimental IFC4 preview exports levels, straight walls, semantic voids, schematic door/window panels and furniture boxes, with nominal wall length, width and height quantities (not construction takeoffs). IfcOpenShell checked attributes, geometry volumes, IDs, containment, supplementary-Unicode project names and furniture position/rotation on two-room and rotated multi-level cases. Ground-storey, site, building, void and relationship IDs derive deterministically from model IDs and collisions cancel export; older preview exports used shared or random IDs. Omitted or schematic content is shown in a review dialog; independent BIM viewer, Apple UI, full conformance and richer data remain open.
- IFC GlobalId conversion maps model UUIDs to 22-character IFC identifiers; 1,000 random vectors matched IfcOpenShell. [That Open's documentation](https://docs.thatopen.com/Tutorials/Components/Core/IfcLoader) describes converting IFC to its separate Fragments binary format; evaluate an offline native-compatible path and verify actual output before claiming `.frag` support.
- `Tests/Fixtures/IFC4HostedDoor.ifc` is an independently generated reference, not an app export. `Tools/check_ifc_reference.py` uses optional IfcOpenShell to check schema attributes, wall/void/fill relationships and cutout volume; this reference fixture has no separate door geometry and does not establish full IFC conformance.
- A basic single-level 2D DXF uses metre units and wall, door, window and schematic furniture layers, including 90° door swing arcs and leaves. `ezdxf` audited the two-room example and a rotated furniture footprint without errors or fixes; AutoCAD and Apple UI verification, trimmed joins and richer entities remain open. Direct DWG and That Open `.frag` are not implemented.
- Save-state tracking uses a session ID so a delayed Save As completion cannot mark a replacement project as saved; this is not yet a full file-associated document lifecycle and the Apple flow is unverified.
- An all-level door/window CSV schedule exports IDs, offsets and dimensions in metres. The example was parsed independently; the Apple export UI and richer schedules remain unverified or unfinished.
- A separate detected-room CSV reports centre-line areas and a coverage caveat; it is not a net-area schedule or a complete room census. The two-room example was independently parsed; the Apple export action is unverified.
- Numeric wall-length edits now carry exact same-level endpoint joins, validate hosted openings and reject new unsplit crossings atomically. Adjacent walls may rotate; full constraints and Apple editor verification remain open.
- Project import rejects unrecognized fields, including nested element fields, so they cannot silently disappear on export. Unknown data is reported, not preserved or imported; forward-compatible interchange remains open.
- A basic single-level A4 landscape 1:100 schematic PDF export covers walls, openings, schematic 90° door swings, detected room labels/centre-line areas and rectangular furniture footprints, identifies the project and level, includes a 50 mm calibration bar and rejects oversized plans. Its basic font supports common Latin-1 characters but replaces unsupported name characters and truncates long names with a visible notice. Poppler opened the example and extracted the updated title correctly; Unicode font support remains open. Actual printing, detailed furniture, dimensions, more capable label placement and collision handling, complete room coverage, configurable sheets and Apple export verification remain open.
- Recovery sessions use a nonblocking advisory sidecar lock to coordinate their compare-and-save operations and preserve a draft changed by another cooperating session. External writers and older versions that ignore the lock can still race. Native per-document recovery and Apple-platform verification remain open.
- `.agents/skills/smartbau-architectural-editing/SKILL.md` is a repository-local development skill. `ProjectTools` contains runtime building blocks for future AI tools; there is no chatbot or provider integration.

## First ten actions when work resumes

1. Read this file, `README.md`, `PROGRESS.md` and `.agents/skills/smartbau-architectural-editing/SKILL.md`; inspect the current Git status and remote head before changing anything.
2. On a Mac with Xcode 15 or newer, build and run `SmartBAUArch-iOS` on iPhone and iPad simulators and `SmartBAUArch-macOS` on Mac. Fix build and package integration errors; record Xcode/SDK versions.
3. Capture **real** iPhone and iPad screenshots from the running app and share them for design feedback. The SVGs in `previews/` are illustrations, not screenshots.
4. Exercise the new orientation-aware layout, floating surfaces, reduced-transparency fallback, collapsible inspector, Dynamic Type and VoiceOver; compare with `docs/RESPONSIVE_REFERENCE.md` and the live SmartBAU design.
5. Verify Pencil/touch/pointer drawing, endpoint and 10 cm grid snaps, Ortho precedence, marker feedback, fit view and cancellation on devices.
6. Validate wall split, precise property edits, openings, furniture duplication, undo/redo and retained 3D camera; fix any issues while preserving the single model.
7. Replace the single recovery-draft / Save As prototype with a safe file-associated, multi-document lifecycle, conflict handling and migration tests.
8. Test `.roomscan` import using real user-provided data, add review correction, and investigate multi-storey `.housescan` without losing source data.
9. Open IFC and DXF exports in independent BIM/CAD viewers and test printed PDF scale. Implement genuine DWG and That Open `.frag` only with suitable technology and independent verification; never rename another format.
10. Continue the M1–M6 roadmap, update `PROGRESS.md`, `DECISIONS.md` and the local skill, run relevant tests, and push each tested commit to the target `main` as authorized.

## Priority 0 — establish a working Apple build

- [ ] On a Mac, open `SmartBAUArch.xcodeproj` with Xcode 15 or newer; select **SmartBAUArch-iOS**, build and run on an iPhone simulator, then iPad simulator, and select **SmartBAUArch-macOS** to build and run on Mac. Choose a development team for physical devices.
- [ ] Fix any project/package linking, compiler, asset-catalog, API availability, signing or runtime errors. Record exact Xcode/SDK/device versions and results. Do not equate source parsing or Linux tests with an Apple build.
- [ ] Verify and capture **real screenshots** for iPhone, iPad and Mac only after running the app; label generated mockups separately.
- [ ] Exercise: draw and snap walls; split walls; select and edit dimensions; insert and edit multiple openings, swing and sill; switch 2D/3D; orbit; undo/redo; save/open; sample plans; relaunch recovery; verify Dynamic Type, VoiceOver, dark/high-contrast appearance, Pencil, touch, pointer and keyboard.
- [ ] Check draft failure handling and multiwindow behavior, unsaved warnings, and that recovery never overwrites a damaged file. Verify accessibility and performance on real devices.

## Priority 1 — finish the first usable vertical slice

- [ ] Replace the one-draft/export workflow with a safe document lifecycle: explicit document identity, save/reopen, multi-document handling, conflict/error recovery and sharing. Keep version migration tested.
- [ ] Verify the retained-scene 3D camera behavior on Apple platforms, validate SceneKit geometry and picking, and keep 2D/3D in sync without losing edits.
- [ ] Evolve the initial shared floating-surface styling and orientation-aware tool rail and inspector toward the SmartBAU web and Bau-Scan designs; see `docs/RESPONSIVE_REFERENCE.md` for current-source evidence and the cloud-browser limitation. Verify Liquid Glass/fallback and reduced transparency on supported Apple OS versions. Make iPhone controls compact and accessible, iPad inspector/Apple Pencil drawing practical, and Mac sidebar/inspector, pointer and shortcuts natural. Ensure inspector fields and toolbars fit small screens and accessibility sizes.
- [ ] Improve wall joins, wall and opening selection, precise editing, snapping feedback, and input cancellation. Editable inspector fields now avoid fixed decimal rounding; verify input, display and no-op edits on Apple devices. Verify door swing and window sill in both views.
- [ ] Extend the initial scaled vector PDF beyond schematic walls, openings and furniture with dimensions, annotations and configurable sheets; verify actual-size printing and the Apple export workflow. Preserve camera and active view during routine edits.
- [ ] Create meaningful integration and regression tests around editing, serialization, undo/redo, recovery and examples. Ensure failed operations and proposals never partially mutate a project.

## Priority 2 — architectural modeling

- [ ] Port or independently implement tested behaviors from the web drawing engine: intersections and T-junction splitting, curved walls, opening placement, room faces, room names/areas, stable identities and usable wall joins. Do not silently guess closed rooms; label centre-line versus net areas clearly.
- [ ] Support reliable levels/floors, slabs, ceilings, stairs, roofs, fixtures and outdoor elements with validated model operations, selection, properties, 2D/3D views and undo. Add a useful catalog and lights with editable properties.
- [ ] Expand house examples only as the underlying model supports them: a realistic multiroom house with kitchen, bathroom and circulation, clearly marked as a software demonstration unless professionally validated. Test that saved examples reopen and render consistently.
- [ ] Define and test a versioned interchange with the web app and Bau-Scan / dWalkScan after inspecting their real formats. Web drawing data uses millimetres and has different opening records; native uses metres. Preserve unknown data or report unsupported features instead of silently dropping them.
- [ ] Add a scan review and correction step before committing editable elements, including explicit storey assignment and multiroom fixtures; assess LiDAR capture only on supported devices.
- [ ] Add interior-boundary net area with documented measurement rules, richer room/door/window schedules, coordinated sections and elevations, annotations, view scales and sheets. Extend the initial IFC and DXF previews; evaluate direct DWG only with a viable licensed implementation and label every format accurately.
- [ ] Investigate That Open Engine's `.frag` format using its actual specification and fixtures, then implement and independently verify a genuine exporter. The user also wants AutoCAD compatibility: implement DXF and evaluate genuine direct DWG, never rename one format as another. Keep unsupported formats visibly unavailable.
- [ ] Profile rendering, room detection and memory on real devices. Profile the 100-step bounded snapshot history on large plans and consider byte budgets or inverse commands. Reassess SceneKit versus newer frameworks based on actual requirements and supported OS versions.

## Priority 3 — future animation and assistant

- [ ] Add a time-based presentation layer for visual object motion, lighting and illustrative airflow. Only describe engineering simulation as physically accurate when a validated calculation model exists.
- [ ] Build provider-neutral, scoped project queries and compact, explicitly versioned command schemas. Add proposal → human review → atomic apply for consequential changes, with undo and validation; do not send the whole project or source code to a model for each request.
- [ ] Expand repository and runtime skills as capabilities are implemented. Keep AI optional and do not hard-wire a paid provider.

## Reference repositories

- Native target: <https://github.com/itsmeBablu/Arch-draw>.
- SmartBau web: <https://github.com/try-bau/SmartBau> (private), inspected at `b5d5a41`; earlier reference <https://github.com/itsmeBablu/try-bau> was inspected at `ba1e297`. The live desktop shell was inspected at <https://try-bau.vercel.app/>, but the cloud browser viewport showed a WebGL error and mobile was not visually verified. See `docs/RESPONSIVE_REFERENCE.md`.
- Bau-Scan iOS: <https://github.com/itsmeBablu/bau-scan>, inspected through the connected account at `f9ea6a1`. It is private. Its `.roomscan` packages contain neutral `plan.json`; `.housescan` includes `house.json` and source structure data. `FloorPlan` uses metres, a room transform and plan Y = -RoomPlan Z, while Arch's plan Y maps to +3D Z. RoomPlan-derived wall thickness is a display estimate, and shared house walls cannot safely be deduplicated by room-wall ID alone. The reference design system uses adaptive yellow/charcoal assets and 44-point touch targets; Arch has not ported all navigation or UI.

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

> Continue building SmartBAU Arch in <https://github.com/itsmeBablu/Arch-draw>. First read `NEXT_STEPS.md`, `README.md`, `PROGRESS.md`, `docs/RESPONSIVE_REFERENCE.md`, and `.agents/skills/smartbau-architectural-editing/SKILL.md`; inspect Git status and the latest remote `main` before editing. The goal is a complete native Swift architectural planning app for iPhone, iPad with Apple Pencil, and Mac, with one validated project model, separate core and reusable UI packages, a Revit-inspired workflow, SmartBAU web-style responsive layout, and Bau-Scan’s Apple-native Liquid Glass design. The app is not finished and has not been built or run on Apple platforms. Inspect the private <https://github.com/try-bau/SmartBau> and <https://github.com/itsmeBablu/bau-scan> repositories if accessible; if not, report the missing access and continue independently. Start with the highest-priority work the environment can verify, and use Xcode on a Mac to build, run and fix the iPhone, iPad and Mac targets as soon as possible. Capture real device/simulator screenshots when available; label all mockups separately. Keep the roadmap, progress, decisions and skill current; run meaningful tests, report results honestly, and push each tested commit to `main` on <https://github.com/itsmeBablu/Arch-draw>. Deliver genuine IFC, AutoCAD-compatible DXF, PDF and, when feasible and independently verified, actual DWG and That Open Engine `.frag`; do not mislabel formats. Continue autonomously until I ask you to stop.

## Independent DXF door check

`ezdxf` 1.4.5 audited 16 translated/rotated wall cases covering both hinges and swing sides, and verified the exported arc and leaf positions. Reproduce with the optional `ezdxf` Python dependency:

```sh
swiftc Packages/SmartBAUCore/Sources/SmartBAUCore/*.swift Tools/GenerateDXFChecks.swift -o /tmp/smartbau-dxf-check
/tmp/smartbau-dxf-check /tmp/smartbau-dxf-cases
python3 Tools/check_dxf_export.py /tmp/smartbau-dxf-cases
```

These parser checks do not replace testing AutoCAD or the Apple export UI.

The PDF uses conservative candidate placement around room centroids and tests projected bounds against walls, furniture, door swings and earlier labels. It can omit otherwise placeable labels, does not cover every annotation, and is not a guarantee of clash-free output.

To regenerate and inspect the schematic example PDF with a Swift toolchain and Poppler:

```sh
swiftc Packages/SmartBAUCore/Sources/SmartBAUCore/*.swift Tools/GeneratePlanPDF.swift -o /tmp/smartbau-pdf
/tmp/smartbau-pdf Examples/TwoRoomHouse.json /tmp/smartbau-plan.pdf
pdfinfo /tmp/smartbau-plan.pdf
pdftotext -layout /tmp/smartbau-plan.pdf -
```

The plan toolbar includes initial Door/Window tap tools backed by a unique wall projection and a validated opening-record operation. Junction ties and misses are rejected; Apple build, Pencil/touch handling, tap tolerance and UI selection remain unverified.

The Select tool includes an initial opening-span hit test and highlights the selected opening; ambiguous touching spans are rejected. The SwiftUI interaction, accessibility and Apple Pencil behavior remain unverified.
