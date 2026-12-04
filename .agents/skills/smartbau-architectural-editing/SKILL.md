---
name: smartbau-architectural-editing
description: Extend SmartBAU Arch model, editing operations, or project tools while preserving validated, undoable behavior and consistency between renderers.
---

# SmartBAU architectural editing

Read `README.md`, `Packages/SmartBAUCore/Sources/SmartBAUCore/Model.swift`, and the affected editor code before changing a project feature. Preserve existing workspace edits. The core stores metres, uses stable IDs and `ProjectHistory` as the validated mutation boundary. Add typed operations rather than mutating the model from views. Preview proposals with `ProjectTools.preview`, and apply batches through `performBatch` when one undo step is appropriate. Treat room detection as limited to exact, split wall junctions and centre-line area; nested loops, open-ended components and unsplit crossings are unsupported; do not claim engineering-grade results.

When changing persisted data, update the schema version, migrations, tests and fixture compatibility. Check that the 2D and 3D representations use the same project data. Add focused tests for validation, rollback, undo and save/reopen where applicable. Run `swift test` for core changes and parse Swift UI sources if Apple SDKs are unavailable; explicitly distinguish syntax checks from an Xcode build or device test. Update README limitations when behavior changes.

Project format 6 persists a project UUID. Legacy formats 1–5 acquire an ID on migration, which only becomes durable after saving; the Apple import path marks migrated projects unsaved. Preserve that identity through edits and save/reopen and validate it against entity IDs.

`BauScanPlanPreview` follows the neutral FloorPlan inspected at Bau-Scan `f9ea6a1`, reflects its Y axis, requires an explicit destination level and applies a reviewed proposal only to the same unchanged project. The schematic review UI includes existing destination-level walls but is unverified on Apple platforms. Preserve warnings, reject unknown geometry fields and do not infer missing hosts. `BauScanRoomPackage` reads only a bounded neutral plan from a `.roomscan` directory; Apple picker behavior and real-scan compatibility are unverified, and `.housescan` is unsupported.

For geometric calculations, test translation as well as shape: plans can be far from the origin. Compute polygon area and centroid relative to a local origin to avoid cancellation, but do not describe this as solving all floating-point or topology limitations.

`moveConnectedWall` moves exact same-level endpoint joins only. Preserve hosted openings relative to the stationary end of a reshaped wall, reject newly introduced unsplit crossings or overlaps atomically, and do not claim it solves existing unsplit intersections or geometric constraints.

Numeric length edits also carry exact same-level joins at the moved endpoint; adjacent walls may rotate. Validate hosted openings and reject newly introduced crossings atomically, including for direct `Operation.apply` callers.

Recovery sessions use an advisory sidecar lock around byte comparison and atomic save. This coordinates cooperating sessions only, not external writers or older versions. Preserve unreadable and externally changed drafts, keep the UI nonblocking, and test conflict handling when modifying recovery.

`ProjectCodec` rejects unknown JSON fields to avoid silently discarding them. When adding persisted fields, update its supported-field checks along with the schema, migrations and compatibility tests; preserve source files on import errors.

The initial PDF export is a schematic A4 1:100 vector plan with a five-metre, 50 mm calibration bar and rectangular furniture footprints. Include furniture and rendered door-swing vertices in fit checks. Door leaves and schematic 90° swing polylines derive from the shared model. Keep its scale fixed, reject drawings that do not fit, identify omitted content, and verify generated PDFs with an independent reader. Detected room names and centre-line areas are included where conservative candidate bounds fit inside a face and avoid walls, furniture, swing geometry and earlier room labels; preserve incomplete-detection and omission notices. These bounds are not comprehensive clash detection; do not imply net area or full room coverage. The sheet displays project, level and room names using a built-in font with basic Latin-1 support; preserve the visible disclosure for replaced or shortened characters until genuine Unicode font support is implemented. Apple export UI and actual-size printing still require platform testing.

The opening and detected-room CSV schedules are derived from the validated model. The latter reports centre-line areas, never implies a complete room census, and identifies missing detections explicitly. Quote CSV fields and protect user-provided text that spreadsheet software might interpret as a formula; document any changes made to exported text.

The initial 2D DXF is schematic, uses metre units and separate wall/door/window/furniture layers, and does not provide trimmed joins or BIM entities. Furniture footprints are schematic rectangles using shared model geometry. Door swing uses a 90° ARC and leaf line; preserve hinge/swing orientation and verify all combinations with `Tools/check_dxf_export.py` and its generator. Keep formats accurately labelled and validate with an independent DXF parser; AutoCAD and Apple export verification remain necessary.

Save completion belongs to an editing session and exported snapshot. Do not mark a replacement project as saved when an older asynchronous export finishes; recovered drafts must remain unsaved until explicitly exported.

`IFCGlobalID` maps model UUIDs to IFC's identifier alphabet. The experimental IFC preview supports straight walls, nominal wall length/width/height quantities, schematic hosted openings and furniture boxes and must report omissions. Wall quantities are not construction takeoffs. Verify spatial containment, host/void/fill relationships, furniture position/rotation, coordinate units, geometry and stable identities with an independent IFC reader; Apple UI, independent BIM viewer and full IFC conformance remain unverified. That Open Fragments is a distinct format and must not be a renamed IFC file.

The model's reserved ground-level UUID is shared by all projects, so IFC uses the stable project-scoped `groundStoreyUUID` mapping. Site, building, void and relationship IDs also use fixed role-based mappings; collisions cancel export. Preserve the role values and mappings for future exports and verify uniqueness with an independent reader.

History retains at most 100 undo snapshots by default (configurable for core clients); preserve transactional failure and redo invalidation semantics. The cap bounds snapshot count, not memory per snapshot; profile large projects.

`ProjectProposal` is an explicit-ID, validated preview for wall-thickness and room-door intents. Applying requires caller approval and an unchanged base project; do not infer targets or treat this as a complete AI interface.

Room-scoped wall queries resolve a saved room label only when its wall IDs still match exactly one currently detected face; never infer a stale boundary.

IFC STEP strings must preserve supplementary Unicode scalars using X4 rather than UTF-16 surrogate pairs in X2; check round trips with an independent IFC reader.

`WallGeometry.segments(for:)` derives rectangular 3D wall pieces from a validated wall, including opening sills and headers. Preserve model units and opening cutouts; it does not trim wall joins or model frames.

`PlanViewport.fit` computes nonpersistent screen pan and zoom using the active level’s wall extents and furniture footprints. Preserve fixed model coordinates, report when minimum zoom cannot fit, and test far-away/oversized plans.

Endpoint snapping takes precedence over optional grid and Ortho, including an exact match; use `endpointSnapCandidate` to distinguish a match from no candidate.

Direct door/window placement uses `uniqueWallHit` and `Operation.placeOpening`. Reject ambiguous junction ties and invalid placement through the validated operation; do not silently pick a wall. Test hit projection, replay, overlap and undo before changing this path. Apple gesture behavior is unverified.

Opening selection uses `uniqueOpeningHit`, which requires a unique host and unambiguous hosted span. Preserve rejection of touching-span ambiguity; swing-arc picking is not yet supported.

The four-room example is a schematic test fixture: room names do not imply kitchen or bathroom fixtures, services, regulatory compliance or construction readiness. Keep the saved fixture and generated model independently round-trip tested.
