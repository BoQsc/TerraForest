# Responsive world entry

## Source project imports

The first autoload, [SourceImports](../addons/world_runtime/source_imports.gd),
runs before Godot loads the selected scene. This includes an editor binary
renamed to `TerraForest.exe`, both Steam entries and direct scene launches.
It skips exported games, editor and script tools, unattended checks, the
secondary local client and the separate pushed-revision multiplayer view.

On a cache miss the autoload temporarily occupies the startup scene's resource
path with an empty in-memory scene. Only the preparation screen starts. A worker
runs the same engine with `--headless --import` via the project process helper.
It checks the process result, log, import destinations and indexes, and rejects
source edits during the pass. One automatic restart reads the new UID, script
class and extension indexes. The original arguments preserve `--continue-last`.
If the next check still fails, the screen offers Retry instead of restarting in
a loop. Closing the game waits for its worker and cancels the handoff.

The checkout keeps one small success or failure fingerprint and a fixed import
log in `.godot/`. An unchanged failed import stays visible because Godot can
record a new source checksum even after failing to replace an old output.
The fingerprint covers the engine version, source and output names, sizes,
timestamps and the contents of the three indexes. Hidden and ignored source
directories and nested projects are excluded. Checks run once at startup.
Game code loads referenced assets on demand. Native builds,
custom art bakes, gameplay registration and the prefetch graph below have
their own workflows.

For a protected check run `res://tests/source_imports.gd` headless. A
protected source **game** launch with `-- --check-source-imports` enables
the normal check but stops after preparing new imports. The driver owns the
next process. An already current launch enters its requested scene. Add
`--continue-report` with `--continue-last` to report the selected world and
exit without opening it.

## World resource loading

The selector acknowledges Play before loading the game. One persistent
`world_session.gd` keeps the same window and presents the loading cover until
initialization completes. Duplicate Play requests are ignored. Generation's
94% handoff and elapsed time carry into loading rather than starting over.

`startup_resources.gd` loads only the requested dependency graph. Non-script
resources use Godot's threaded resource loader; GDScript dependency groups load
on the scene thread, yielding between groups with an 8 ms soft budget. A single
engine call is not preemptible. The index is built ahead of time, not by scanning
source files during loading. Resources stay referenced until their consumer
is constructed. No background thread instantiates the game or modifies its tree.

Regenerate the original 0BSD dependency index after changing literal `preload`
or quoted `extends` dependencies:

```text
python tools/build_startup_index.py
python tools/build_startup_index.py --check
```

Export checks freshness. Dynamic loads and external mod entry points retain their
existing behavior; this index is not a new mod restriction or a complete asset
manifest. Each root is limited to its own graph. Cycles are visited once.

The fixed built-in pickup mesh directory is included by the authoring index tool,
not discovered at runtime. Building texture arrays use lossless, precomputed RGB8
mip chains from `tools/bake_block_textures.gd`; export verifies source/output hashes
and rebuilds stale bundles. Original pixels, layer order, shader and UVs stay the
same, with the old source-image path retained when a bundle is absent. GPU array
creation remains on the owner thread. Menus yield between developer catalog groups
and finish before world input is enabled. No lazy first-click gameplay work is added.

World initialization yields between real setup stages, keeping the incomplete
world's processing disabled. The scene host and generation task explicitly wait
for `startup_complete`; palette setup finishes before deferred docking. Forest
assets build on a private, joined worker, with renderer/node attachment on the
owner thread. CLI review scenes without a session host retain synchronous setup.

Generation cancellation during resource preparation does not start a world and
does not replace its owning session's arguments. An active resource request is
consumed before cancellation returns. Native generation/publishing workers and
gameplay scheduling are otherwise unchanged. No frame-cap or power-mode change.

Rejected trials: threading the whole script graph leaked native RefCounted
objects; warming every individual GDScript also produced shutdown retention.
Retain grouped owner-thread script loading, not those trials. See the
[browser tracker](../issues/browser-responsiveness/README.md) for evidence and
remaining single-call costs. API reference: [Godot background loading](https://docs.godotengine.org/en/4.4/tutorials/io/background_loading.html).


First UI is independent of this gameplay dependency graph: the source launcher
paints before preparing files, and the browser loads only its selected built-in
UI design. Save metadata, thumbnail decoding and launch identity hashing stay on
workers. See the [first-UI measurements and limits](../issues/browser-responsiveness/README.md#first-visible-and-responsive-ui--2026-11-26).
