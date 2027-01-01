# Generated object render catalog

This directory is a bounded compiler cache, not editable source. The enabled
editor service, normal launcher and export preparation automatically create
`current.json` and the selected content-addressed `objects_<sha256>.res` here.
Only the selected exact artifact and receipt are added to exports by
`render_bake_export.gd`; editor imports and Git ignore generated outputs.

Authoritative models, materials, texture references and pack manifests remain
under `../packs/`. Their existing CC0-1.0 grants and provenance also apply to
their prepared derivatives. The compiler code is original 0BSD work using the
project's existing native merge and Godot LOD processing; existing tool and
linked-library notices remain applicable.
Embedded generated shader text retains the renderer's 0BSD code grant.

The receipt identifies source hashes, compiler/engine/native versions, output
hash and prior output. A bake is admitted only after complete serialization and
readback verification plus a final input-identity check. Current and previous
receipt-owned outputs remain ready, each at most 32 MiB; only verified older
regenerable outputs may retire. An explicit `<artifact>.retain` pin preserves
rejected diagnostic artifacts until their documented evidence is cold-retained.
An incomplete compiler lock is retained for inspection; a lock with a recorded
dead process can be recovered. No world save is stored or retired here.

## Shared external resources

The launcher and editor both run the compiler in a dedicated process.
It loads private mesh definitions and reuses their external dependencies
within that process. The self-contained artifact therefore stores a shared
atlas once. The existing 32 MiB cap and all source checks still apply.

On 2 January 2027 the complete 138-model catalog used 67 ordinary albedo
references. Loading every dependency privately created 67 textures and
failed publication in all three cold runs. Sharing reduced that count to
39. The two cold outputs measured 11,113,249 and 11,113,252 bytes, with
4.48 and 4.51 seconds from preparation through publication. Peak engine
static memory fell from 527 to 144 MiB. The compiler runs before gameplay.

Use the protected `render_bake` check to compare the stored geometry, LODs,
materials and atlas pixels with the source compiler and verify warm reuse.
