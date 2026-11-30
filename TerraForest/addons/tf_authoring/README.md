# Native-backed authoring

An independent addon extends authoring_session.gd and publishes its real editor.tool object. NativeBlockWorld owns document mutation/history, validation/snapshots and capture_prefab; the UI has no cell traversal/generation engine. The event-driven workspace previews the exact same native snapshot and, when available, the world material catalog. Coordinates are0..31 for this small scene proof; native history remains2MiB/128 steps. Edits, undo and redo are actual actor/revision-aware domain methods, directly usable by the existing command dispatcher. The local UI is a trusted author, not remote authentication.

Authored data is optional package state, retained when the tool is absent. Native documents and preview nodes have explicit package/view ownership. Preview draws on demand and canonical documents have no process loop. New original code0BSD. This is a small scene authoring proof, not a full world editor or a new terrain generator.
