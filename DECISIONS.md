# Decisions

- **Native macOS target alongside iOS.** Reason: support native menus, shortcuts and windows. Alternative: Catalyst for more shared platform behavior. Both require an actual Apple build and UX evaluation.
- **One pure-Swift core and one reusable UI package initially.** Reason: a coherent validated model and fewer premature package boundaries. Alternative: immediately split every domain into separate packages; reconsider when dependencies and tests justify it.
- **Canvas and SceneKit prototypes.** Reason: native APIs allow a small shared-model slice. Alternatives: RealityKit or custom Metal; compare on real devices, capability and lifecycle before committing. Canvas is not a guarantee of direct GPU control.
- **Per-project presentation styles.** Reason: the latest brief explicitly requests them. Alternative: per-user preferences; future work may add a user override, but persisted project styles need a tested schema migration and must not alter geometry.
- **Explicit IDs for deterministic proposals.** Reason: avoid guessing an element from ambiguous language; validate preview, require caller approval and reject stale applications. Alternative: infer targets automatically; deferred until an interface can resolve ambiguity and review it.
- **Retain 100 undo snapshots by default.** Reason: bound snapshot count while preserving atomic undo. Alternative: unbounded snapshots or inverse commands; profile memory, since snapshot sizes still vary with project size.
- **DXF for the current AutoCAD-compatible preview; no renamed DWG or `.frag`.** Reason: format fidelity and transparent limitations. Alternative: a licensed/compatible genuine writer once independently verified.

- **DXF door swing uses a true 90° ARC and leaf line.** Reason: preserve the model’s hinge/swing in an AutoCAD-compatible 2D schematic. The opening marker remains on the door layer; frames and arbitrary opening angles remain future work.

- **PDF door swings use the shared model geometry as 24-segment polylines.** Reason: keep the schematic preview consistent with the editor and include the actual rendered arc in fixed-scale page-fit checks. Actual-size printing and Apple rendering still require verification.

- **PDF room labels report detected centre-line faces only.** Reason: show useful derived areas without claiming net-area or complete topology coverage. A conservative bounded search can move labels inside a face to avoid walls, furniture, swing geometry and other room labels; it omits labels with a disclosure when it cannot find a candidate. Full annotation collision handling remains open.

- **Direct opening tools require a unique wall hit.** Reason: do not silently select a host at an exactly ambiguous junction. Explicit placements use the existing validated opening-record operation and preserve the generated ID in the command.

- **Opening selection uses the hosted span and a unique wall hit.** Reason: allow direct editing while avoiding ambiguous junction or touching-opening selection. Swing-arc picking is deferred.

- **The four-room house is a schematic fixture.** Room names demonstrate labels and connectivity, not fixtures, services, code compliance or construction readiness. Keep its saved file and generated model under round-trip tests.
