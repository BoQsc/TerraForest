# Rowboat addon

Copy this folder into `addons/` beside `tf_runtime` and `tf_vehicles`. Normal
project discovery exposes **Rowboat** in the existing vehicle catalog/developer
spawn menu. No edit to a core list or API reference is needed. New native runtime
code requires restart; this script/data package can then activate live.

Edit `rowboat.tscn` in Godot and tune `rowboat.json` for a new vehicle. Give a
redistributed variant its own manifest and vehicle IDs; keep saved IDs stable.
`boat_adapter.gd` is the small API-2 connection. Its actual methods and the shared
native solver appear automatically in the generated API reference.

In gameplay, W/S paddle, A/D steer and E uses the ordinary vehicle seat/exit path.
The body also accepts bounded `set_drive()` input without reading local devices.
Its eight native hull samples use the owning world's water/collision queries.
Missing data holds motion until those providers return. Godot owns one physical
body; there is no second position integrator, global clock or custom network path.

Use the existing world's `packages.activate("example.boats")` or
`packages.disable("example.boats")`. The generic vehicle service defers removal
while occupied, moving, in authority publication, or awaiting its normal state
checkpoint. Retry at a later safe boundary after parking; it never deletes the
record to force removal. Idle bodies/rendering disappear, independent kinds stay
loaded, and native fleet bytes retain identity, pose, paint and name. Re-enable
and ordinary pool admission reconstructs those records. Hard dependents disable
first and restore their own optional state when reactivated.

The JSON/scene are original CC0-1.0 authoring assets; original code is 0BSD.
`provenance.json` records the source and dedication. No third-party assets were
imported. This is a deliberately small functional example, not a finished sailing
game, hydrodynamics simulator, network transport or performance certification.

For a downloaded prepared package, ZIP this whole `addon_boats` folder (including
its manifest, relative scenes/scripts/data and license/provenance), then use the
session menu Addons page. Browse selects a local ZIP and computes its hash; HTTPS
requires the publisher's expected SHA-256. Trust the code before installation.
The package ID must be absent from the host; an existing source/bundled copy is
read-only to the installer and is not overwritten. Installed peers live together
in the writable addons root.

Park and leave the boat before disabling or removing it. Disabling retains its
files; removal deletes only verified installer-owned files. Both retain saved
boat/dependent records. Reinstall the compatible package with the same IDs to
restore its identity, pose, name, paint and dependent selection. Altered files or
metadata refuse removal and report why. The real UI/world and separate-process
proofs are recorded in `docs/ADDON_MIGRATION_TRACKER.md`. This example qualifies
prepared scene/script/JSON assets; arbitrary imported-asset ZIPs need preparation
and separate portability checks.
