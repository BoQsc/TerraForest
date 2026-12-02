# Native-backed authoring

An independent addon extends `authoring_session.gd` and publishes its actual
`editor.tool` object. Sources come from the host's current prefab catalog and
active `prefab.source` providers. `NativeAuthoringDocument` owns complete detached
prefabs, signed local coordinates/pivots, metadata, attachments and one compound
block/model journal. Native history remains 2 MiB / 128 steps; saved session state
is bounded to 1 MiB. The old 0–31 blank-document state reader remains supported.

Open a prefab or structural POI, or capture a fully resident bounded world
selection. Select, move, rotate, copy or erase blocks and static models, add
registered object definitions and undo/redo complete edits. The preview derives
from native canonical geometry with on-demand rendering and native picking;
it creates no preview physics colliders. Scripts coordinate UI and providers,
with no cell traversal/generation engine or idle document loop.

Save variant creates a new stable-ID `NativeBlockPrefab` through the verified
personal library; the original stays intact. The host refreshes the normal
catalog and uses the existing placement/inventory transaction. Reflected methods
and native bindings are the automatic API/reference inputs, with no second
manually maintained method schema. Actor/revision-aware commands use bounded
value-only packets; the local UI is a trusted author, not remote authentication.

Draft state is retained with the world when the tool is disabled or absent.
Unavailable model definitions refuse mutations while preserving the original
bytes; restored providers make the document editable again. Native documents,
views and subscriptions follow package ownership. Live inventories, actors,
cave/road generation and the complete world-editor program remain outside M02.
New original code is 0BSD. See `docs/BUILDING_WORKSHOP_MILESTONE.md` for measured
scope, regression evidence and pre-existing limitations.

M03 export is an owned, cancelable runtime job over selected saved variants. Choose Export addon, select original designs, enter package identity/version and a new destination, and confirm CC0 design rights. The generated folder, ZIP and digest use the existing shared content provider and Addons installer. The initial exporter admits original New scene designs; inherited designs with unresolved redistribution rights refuse before writing. Referenced model packages remain dependencies.

The shared content catalog enables export; the scene workshop itself retains its existing runtime dependency. Provider and command reference comes from actual scripts/native bindings. No per-pack API inventory is maintained. Qualification is tracked in `docs/BUILDING_ADDON_MILESTONE.md`; uncommitted M03 work is not a completed milestone.
