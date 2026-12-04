# Architecture

See [the maintained architecture and data flow](PORT_MAP_AND_ARCHITECTURE.md#architecture-and-data-flow), [device interaction direction](PORT_MAP_AND_ARCHITECTURE.md#device-interaction-direction), and [decisions](../DECISIONS.md). The present core is one Foundation-only Swift package; reusable SwiftUI controls are a separate package. Splitting it into more modules is a future decision, not a description of today's package structure. Both Apple renderers are written but not compiled or run in this environment.
