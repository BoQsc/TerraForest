# Terrain crossing building surfaces

- **Reopened 2026-12-15** for the Blackridge weigh house. No gameplay fix yet.
- The 2026-10-30 approval covers the earlier correction in `86fd2511` and
  `79d38271`. The new lower workings still need review.
- Symptom: Soil appears through building floors, narrow stairs or loading aprons
  even though the old foundation/support checks passed.

## Blackridge weigh house

The player's 2026-12-15 view looks across the timber deck toward the rails,
with the sump on the right. Triangular patches of earth show through the
near boards. The screenshot's seed, save history and build are unknown.
The original is in the player report, outside the asset tree (PNG SHA-256
`0e84e18742da83239de396461d1516c7591ed7a67c65382138a65a888319fe99`).

[The arched drives and deck](../../addons/world_runtime/native/blackridge.cpp)
put the excavation floor and the tops of the upper-quarter plates at local
Y = 0. [Exploration publication](../../addons/exploration/generation.gd)
checks the original station. The [lower prefab](../../addons/exploration/coal_mine.gd)
goes straight to placement after the tunnel cuts in both new generation and
the [owner-confirmed upgrade](../../addons/world_runtime/location_reset_live.gd).
[The mine test](../../tests/coal_mine.gd) checks the tunnel centre lines, the
station and successful timber placement. It misses the lower deck surface.

### Reproduction

Use the in-memory `coal_mine` fixture through its upper and lower excavation
packets. Seed 1703, generator 29, origin (536, 139, 445), turn 3, lower
timbers from `95f9dc5b`. Sample `Blackridge.lower_prefab` with
`terrain_surface_samples` through band 0. Select exposed probes at local
Y = −0.02 m within X [−12, −7) and Z [20, 29). Compare interpolated density
with the step-1 terrain triangles at the same X/Z.

* **72 of 266 probes failed across 15 cells.** At (564.999, 138.98, 457.001)
  the density was −0.00576. Eight terrain triangles touching the probes were
  exactly level with the planks. One has vertices (564.5, 139, 452.5),
  (565.5, 139, 453.5) and (564.5, 139, 453.5). No sampled terrain was
  higher than the deck.
* In memory only, applying `terrain_surface_clearance` to the 40 deck-layer
  cells at Y = −1 after excavation produced ten cuts, zero failed deck probes
  and zero matching coplanar triangles. The full lower band still failed at
  (586.001, 139.98, 460.999) on a separate frame. Review its intended contact
  before cutting around supports. No save, renderer or gameplay change.

Local [mesh and density results](../../reports/checks/20261215T153647147320Z/console.log)
and [receipt with native hashes](../../reports/checks/20261215T153647147320Z/run.json)
used a temporary headless probe on `953b1afc` with local binaries. The first
reservation exceeded the reports budget before launch (`20261215T153416675794Z`).
The log-only runs used the mine allowance and private desktops. The earlier
density run was `20261215T153537478962Z`. No moving-camera check yet.

### Required coverage

Require every generated addition to declare its exposed surfaces and intended
embedded supports. Apply bounded clearance after excavation and require
validation of the final field for the same geometry, transform and revision
before publication. Exercise fresh generation and explicit upgrades in the
shared gate, including all rotations, the jump gap, dry bypass and sump.
Verify rendered edges in motion, collision and traversal after reopening.
Keep ordinary saves and player placement unchanged.

## Earlier cause and correction

The old checks proved support below cells and air above rooms, leaving exposed
surfaces untested. Sloping approach ends could continue their grade beneath level
aprons; material ordering could also refill excavation. Narrow subtractive masks
clipped air density to their side edges, raising the interpolated zero surface.
A separate regression found that an attachment envelope could hide an elevated
block footprint.

The mandatory [terrain/building contract](../../docs/TERRAIN_BUILDING_CONTRACT.md)
centralizes soil height, surveys, level approach ends, ordered excavation and
native shape-derived subtractive clearance. Actual native block footprints must
reach the foundation band. Before publication, the same production validator
checks support, room air and density below exposed tops, including paving. Export
requires source and isolated release checks plus the current building catalog.
Player block placement remains free; opening a save never regrades it.

## Images

[Current and historical civic images](../civic-buildings/README.md) retain the
warehouse apron and trader approach before correction alongside final full-world
views. These are distinct review builds; the images are not pixel-aligned A/B
performance evidence. Captions, source runs and hashes are recorded there.

## Verification

[Retained engineering evidence](../../docs/evidence/terrain_building_contract/README.md)
includes rejected quarter-metre offsets, the narrow-mask reproduction, 30 native
contract checks in debug and release, and 64 catalog checks covering 46 buildings
and six sidewalk sets across seeds 1703 and 42. Existing approved large-house
geometry passes 56 checks. Full-world approval evidence is linked from the
[civic final review](../../docs/CIVIC_FINAL_REVIEW.md).

## Reproduce / future enforcement

From TerraForest: `python tools/check_building_standards.py --godot <engine>`.
Normal `tools/export_pack.py` runs this gate automatically. Generate a new civic
review world with `python tools/review_civic_world.py --create`; do not overwrite
an existing player save. A failed, stale, missing, oversized or timed-out scan
must refuse publication and report its coordinate.

Finite probes cannot prove every slope or LOD continuously. Reopen this same
issue for any recurrence, retaining the seed, exact prefab revision, coordinate,
view, native build hashes and a small failing density/shape fixture. Require that
fixture in the shared gate and a rendered/traversal rerun before claiming closure.
User visual acceptance and general frame pacing remain separate review items.
