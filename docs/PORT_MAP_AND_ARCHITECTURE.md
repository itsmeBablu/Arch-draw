# SmartBAU Arch — port map and architecture

Reviewed 2026-12-04. This combines the native-app brief with `NEXT_STEPS.md`; the user asked to keep implementing rather than pause after the initial report. M1 means the first usable vertical slice, not a claim that it is complete.

## Reference evidence

The user also identified the current private repository `try-bau/SmartBau`; its responsive source was inspected at `b5d5a41` as documented in [RESPONSIVE_REFERENCE.md](RESPONSIVE_REFERENCE.md). The historical source links below remain tied to their inspected revisions.

The connected account could read the private repositories. At try-bau `ba1e297`, its [README](https://github.com/itsmeBablu/try-bau/blob/ba1e297c6e665755c045a807425df10bde9ab268/README.md) describes React/TypeScript, Three.js, Zustand, a drawing-engine package, web-ifc parsing and That Open packages available for fragment workflows. It describes a primary local IFC loading path; package presence alone does not establish a working `.frag` export. The [drawing-engine README](https://github.com/itsmeBablu/try-bau/blob/ba1e297c6e665755c045a807425df10bde9ab268/packages/drawing-engine/README.md) describes shapes, layers, modification tools, layout model, BIM defaults, component catalog and design tokens. Its [room-face worker](https://github.com/itsmeBablu/try-bau/blob/ba1e297c6e665755c045a807425df10bde9ab268/apps/web/lib/geometryWorkers/roomFaces.ts) explicitly treats topology as derived and does not mutate authored wall/separator rows. A [space interaction policy](https://github.com/itsmeBablu/try-bau/blob/ba1e297c6e665755c045a807425df10bde9ab268/apps/web/lib/viewerSpaceInteraction.ts) says an enclosed room may have only one space. These source observations do not verify runtime behavior, export fidelity, or every feature in the web product.

At bau-scan `f9ea6a1`, its README describes yellow/charcoal styling and EN/DE units; its inspected neutral `FloorPlan` and room/house package types informed the prototype scan reader. The design assets incorporated into Arch have adaptive variants. No source inspection or synthetic fixture substitutes for a real scan or Apple-device test.

## Port map

| Verified web feature or source | Native equivalent | Approach | Priority |
|---|---|---|---|
| Drawing engine: layout walls, shapes and modify modules | Straight walls, editing, validation and undo | Adapt geometry/rules to metres and Swift; validate independently | M1, expand M2 |
| Wall-hosted openings and stable host IDs (wall-system source) | Door/window records associated with walls | Adapt host and fit rules; verify behavior against fixtures | M1 |
| Three.js viewer and 2D drafting (README) | Canvas plan and SceneKit prototype reading one model | Rebuild native interaction and rendering; verify on Apple hardware | M1 |
| Derived room faces (worker) | Centre-line room detection and labels | Adapt topology concepts; current native detector has stricter limitations | M2 |
| Drawing-engine component catalog | Native furniture catalog | Rebuild typed offline catalog; current placeholders are limited | M3 |
| BIM defaults and design tokens | Native defaults and reusable UI tokens | Adapt verified values, reconcile with Bau-Scan family styling | M1/M3 |
| web-ifc loading and README-described IFC export | IFC interchange | Rebuild or use compatible library; native export is experimental, import absent | M4 |
| That Open packages available for fragment workflows | Genuine `.frag` interchange | Investigate an offline-compatible implementation and independently verify; not implemented | M4 |
| Web UI/state and browser local file loading | Native document lifecycle and platform controls | Rebuild for Files, iCloud, multiple windows and platform gestures | M1 |

Additional native needs include Pencil and touch cancellation, precision drawing, pointer and keyboard behavior, accessibility, offline documents, migrations, safe save/conflict recovery and device testing. These are native requirements, not claims about missing web features.

## Architecture and data flow

Current dependency direction: `SmartBAUCore` (Foundation-only model, geometry, codec, commands, history and queries) ← app store and derived plan/scene rendering; `SmartBAUUI` provides reusable SwiftUI controls ← app. The root package exercises the core on Linux. On Linux, SwiftUI-guarded UI code is excluded and is not validated. Split model, geometry, editing and catalog into additional packages only when clear boundaries justify the cost. Future assistant adapters must depend on scoped core queries and validated proposed commands; rendering never owns project truth.

A native macOS target is preferred for menus, shortcuts and multiwindow behavior; Catalyst would reduce platform-specific code but needs evaluation for Mac interaction and windowing. The existing project has separate native iOS and macOS targets, but neither has been built or run here. `DocumentGroup` or an equivalent native document architecture is planned, not implemented. Project format 6 persists identity; schema changes require migration tests and backwards-compatibility decisions.

2D currently uses SwiftUI Canvas, an abstraction that does not promise direct Metal control. SceneKit builds a basic 3D scene from the model. Neither is a validated performance solution: implement shared derived geometry, picking, incremental updates and level-of-detail based on profiling before promising large-plan targets. RealityKit and custom Metal may be evaluated against actual feature and maintenance needs. Renderer styles should be view preferences, never changes to architectural geometry; the project/user storage decision and accessibility behavior remain open.

## Device interaction direction

```text
iPhone:  [compact context actions]  [2D/3D]
         [            canvas              ]
         [bottom tools / property sheet   ]
iPad:    [floating tools] [canvas] [collapsible inspector]
Mac:     [project sidebar] [canvas] [inspector]
         [native menus and keyboard shortcuts]
```

These are design targets, not screenshots or claims of implementation. The current compact shared toolbar and narrow/wide inspector are prototypes. Pencil hover/squeeze, multiwindow documents, 44-point touch targets throughout, pointer/keyboard access, VoiceOver and Dynamic Type require implementation and device verification. Smart contexts should expose the most likely four to six actions; a command palette and broader selection tools are future work.

## Combined milestones

- **M1:** Empty project, straight wall drawing with live length, wall properties, hosted opening, synchronized 2D/3D, undo/redo, save/reopen and adaptive context controls; run on iPhone, iPad and Mac. Current pieces are prototypes, and native document lifecycle is unfinished.
- **M2:** Rooms, levels, reliable junctions, snap guides, dimensions and multi-selection. Centre-line room areas are not net measurements.
- **M3:** Floors, ceilings, stairs, roofs, typed catalog, fixtures, lights and outdoors.
- **M4:** Presentation styles, sheets and verified scan/web interchange and exchange formats; genuinely implement DWG and That Open Fragments only if viable, never relabel another format.
- **M5:** Illustrative animation and visual airflow. Do not call it engineering simulation without a validated model.
- **M6:** Provider-neutral AI proposals and targeted tools, with user review and atomic undoable edits; future disciplines follow.

Exact current status, testing commands and Apple build steps are in `NEXT_STEPS.md` and `README.md`. Unknowns include real Apple runtime behavior, actual scan compatibility, interoperability in external BIM/CAD tools, and full project-scale performance.
