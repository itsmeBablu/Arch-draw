---
name: smartbau-architectural-editing
description: Extend SmartBAU Arch model, editing operations, or project tools while preserving validated, undoable behavior and consistency between renderers.
---

# SmartBAU architectural editing

Read `README.md`, `Packages/SmartBAUCore/Sources/SmartBAUCore/Model.swift`, and the affected editor code before changing a project feature. Preserve existing workspace edits. The core stores metres, uses stable IDs and `ProjectHistory` as the validated mutation boundary. Add typed operations rather than mutating the model from views. Preview proposals with `ProjectTools.preview`, and apply batches through `performBatch` when one undo step is appropriate. Treat room detection as limited to exact, split wall junctions and centre-line area; nested loops, open-ended components and unsplit crossings are unsupported; do not claim engineering-grade results.

When changing persisted data, update the schema version, migrations, tests and fixture compatibility. Check that the 2D and 3D representations use the same project data. Add focused tests for validation, rollback, undo and save/reopen where applicable. Run `swift test` for core changes and parse Swift UI sources if Apple SDKs are unavailable; explicitly distinguish syntax checks from an Xcode build or device test. Update README limitations when behavior changes.
