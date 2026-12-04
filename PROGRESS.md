# Progress

Reviewed 2026-12-04. The user requested autonomous continued development; recheck Git status and tests when resuming. The next ten actions and a copyable prompt are in `NEXT_STEPS.md`.

## 2026-12-04 — Four-room example

- Added a generated and checked-in four-room example with twelve wall segments, four labelled 12 m² centre-line faces, four doors, two windows and a table placeholder. Kitchen and bathroom are names only; fixtures and services are not modelled. This is a schematic example, not a construction-ready house.
- The model and saved fixture round-trip through the codec, and PDF and DXF generation are covered by core tests. Poppler opened and rendered the PDF; `previews/four-room-pdf-render.png` is a PDF rendering, not an app screenshot. `swift test` passed 96 tests on Linux (Swift 6.0.3). The example menu remains unverified on Apple platforms.

## 2026-12-04 — Opening selection

- A core hit test selects an opening span only on a unique nearest host wall and rejects touching-edge ambiguity. `swift test` passed 94 tests on Linux (Swift 6.0.3).
- The plan selects the opening and expands the wall inspector when its span is tapped; swing-arc hit testing is not implemented. This SwiftUI path is syntax-parsed only, not compiled or run on Apple platforms.

## 2026-12-04 — Direct opening placement

- A core wall hit test projects a plan point to a unique wall and rejects junction ties. Explicit door/window placement uses the existing serialized opening-record operation, validates boundaries and overlap, and is undoable/replayable. `swift test` passed 93 tests on Linux (Swift 6.0.3).
- Door and Window tools are wired into the SwiftUI plan toolbar; tapping a wall places the opening and selects the host wall. The UI is syntax-parsed only, not compiled or tested on Apple platforms. Gesture cancellation, Pencil behavior, tap tolerance and inspector focus need device verification.

## 2026-12-04 — PDF label placement

- Room labels search conservative candidates within detected room faces, avoiding projected wall, furniture, door swing and previously placed label bounds; a visible notice remains when no candidate fits. This is a conservative approximation and does not guarantee clash-free placement for every annotation. `swift test` passed 91 tests on Linux (Swift 6.0.3), including relocation and omission cases.
- Poppler opened, text-extracted and rendered the two-room example. The checked-in `previews/two-room-pdf-render.png` is a PDF rendering, not an app screenshot. Apple UI and actual printing are still unverified.

## 2026-12-04 — PDF room labels

- The fixed-scale PDF includes detected room names and centre-line areas, with a coverage warning and a disclosure when a label is omitted or text is changed. At that checkpoint, concave faces with exterior centroids were omitted and collision avoidance was not yet implemented; see the later placement entry above. `swift test` passed 89 tests on Linux (Swift 6.0.3).
- Poppler opened the two-room PDF, extracted both names and areas and rendered the result. `previews/two-room-pdf-render.png` is a PDF rendering, not an Apple app screenshot; Fontconfig reported unwritable cache directories. Printing and Apple UI remain unverified.

## 2026-12-04 — PDF door swing geometry

- The fixed-scale PDF draws a 24-segment 90° door swing and a leaf matching the model hinge/swing; fit checks include the rendered arc vertices. Tests cover orientations and rejection when the swing exceeds the sheet. `swift test` passed 87 tests on Linux (Swift 6.0.3).
- Poppler `pdfinfo`, `pdftotext` and `pdftoppm` opened, read and rendered the two-room example. `previews/two-room-pdf-render.png` is a rendered PDF, not an Apple app screenshot; Fontconfig reported that its cache directories were unwritable. Actual-size printing, Apple export UI and detailed architectural drawing remain unverified.

## 2026-12-04 — DXF door swing geometry

- DXF door entities now include a schematic 90° arc and leaf matching the core hinge and swing, in addition to the opening marker. `swift test` passed 85 tests on Linux (Swift 6.0.3).
- `Tools/GenerateDXFChecks.swift` and `Tools/check_dxf_export.py` generated and independently audited 16 translated and rotated cases with `ezdxf` 1.4.5; arc endpoints, radius, sweep, leaf, units and parser audit passed. AutoCAD, the Apple export flow and visual rendering remain unverified. PDF and IFC door representations are unchanged.

## Done and verified

- Foundation-only core, model validation, history, migrations, save/load, editing operations, geometry and synthetic scan review: 94 Swift tests pass on Linux with Swift 6.0.3. See `NEXT_STEPS.md` for limits.
- Separate core/UI packages build on Linux, although conditional SwiftUI content is excluded. PDF, DXF and experimental IFC outputs have had limited independent-reader checks as documented in the README; ezdxf verified a rotated furniture footprint and Poppler opened the furniture-bearing PDF; IfcOpenShell checked nominal wall dimensions on the two-room example and a supplementary-Unicode project name.
- Optional 10 cm grid snapping is core-tested and the control is written but not Apple-tested. Endpoint snapping takes precedence over grid and Ortho even when the pointer is exactly on an endpoint; the core is regression tested. A visual endpoint/grid marker during drawing is written but Apple interaction and accessibility remain unverified.
- The active-level viewport fit calculation is tested for wall and furniture bounds and zoom limits; its menu is written but not Apple-tested.
- Opening-aware wall-solid segments are derived in the core and tested for door/window cutouts; SceneKit now consumes them, but its rendering is unverified.
- Compact Codable wall-thickness and explicitly located room-door intents can be validated and previewed, then applied as one undoable edit only against the unchanged base project. A room-scoped wall query rejects labels that no longer match a detected face. No provider, language model, review UI or automatic approval is included.
- Reference inspection, [port map](docs/PORT_MAP.md), [architecture](docs/ARCHITECTURE.md), [roadmap](ROADMAP.md), [decisions](DECISIONS.md) and [blockers](BLOCKERS.md) are recorded.

## Written, not compiled

- A reusable floating surface chooses Liquid Glass on iOS/macOS 26 with a regular-material fallback and an opaque reduced-transparency treatment. The tool and snap bars and existing inspectors use it; wide landscape windows show a vertical tool rail and bounded side inspector, while portrait or narrow windows place horizontal controls and a scrollable, button-collapsible inspector below the canvas. The 2D tools are disabled in 3D, and zoom buttons have 44-point minimum frames. Appearance and accessibility have not been verified on Apple platforms. `previews/smartbau-glass-direction.svg` and `previews/iphone-ipad-glass-proposal.svg` are proposed design illustrations, not screenshots or claims that the full layouts exist.

- Editable wall, opening and furniture dimensions retain full numeric precision instead of rounding untouched values, use adaptive field grids and request a numeric/punctuation keyboard on iOS; the furniture inspector includes an offset duplicate action without overlap checking; this UI change is syntax-parsed but requires Apple testing.
- The numeric wall-split inspector is written and syntax-parsed; its existing core split behavior has focused Linux tests, but the control has not been run on Apple platforms.
- The project menu includes a rename action and the title follows the project name; this Apple UI path is unverified.
- The 3D view retains its scene and camera node while replacing model-derived geometry; orbit preservation and view switching are unverified.
- SwiftUI, SceneKit and Apple app targets are **written, not compiled or run** here. Device layouts, Apple Pencil, accessibility, file pickers, 3D rendering and Xcode package integration remain unverified. Linux parsing is not an Apple build.

## Remaining

- Build and run the actual iPhone, iPad and native Mac targets, fix errors, exercise M1 end to end and capture real screenshots.
- Implement the native document lifecycle and complete adaptive tools and accessibility; validate real scan packages and interoperability.
- Complete per-project styles, richer architecture, sheets, DWG/Fragments and the remaining M2–M6 roadmap. Additional AI-ready intents, richer room-scoped queries, deterministic skills and a reviewed UI remain open.
- The complete product goal is not done. See [NEXT_STEPS.md](NEXT_STEPS.md) for the next ordered tasks and [BLOCKERS.md](BLOCKERS.md) for environment limits.
