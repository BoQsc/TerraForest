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
