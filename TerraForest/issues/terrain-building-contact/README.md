# Terrain crossing building surfaces

## Vertical surface ownership

The current local rule is incomplete. In an X/Z column, the terrain planner
should reserve the air immediately above each exposed building surface.
It can reuse a lower reservation only when that reservation reaches the
upper surface and covers its required air. For excavated space the
opening is defined by its actual floor, width, end caps, slope and roof.
An elevated landing can border that air. A beam buried above the opening
must leave the rock undisturbed. These choices belong to the initial
earthworks plan, before any terrain samples exist.

**Local experiment only.** The 15 December recordings used the
disabled layer planner. The game and its saved-world rules are unchanged
by this report. The local build and test scripts remain experimental.

The isolated fixture covered seven geometry cases and 2,816
shape, mount and heading combinations. An eight-board row lies at the
soil datum. A second row six metres below it, a straight wall, an arch
and an inclined arch each reproduce an omission in the current planner.
The three wall cases repeat with soil one metre higher. The tests query the
known upper row without the opening filter and clip full-detail terrain
triangles to the board footprint at the occupied level. A separate probe
checks the intervening rock. The shape sweep checks plan coverage.
These fixtures create no saved world. No load or frame callback runs the
planner and no changes to Manage World are part of the trial.

### Trials and counterexamples

* `20261215T205132704799Z` reproduced the four initial field failures.
  The first full run `20261215T205251296422Z` changed six surveyed
  districts. It added 20 commands and 2,031 verification probes at the
  coal mine. Median CPU cycles for planning, baking and verification
  together rose 36.4%. This version failed the cost gate.
* `20261215T205658241088Z` removed most of those queries but still
  changed the districts. Its height diagnostic also picked the surface
  of the mountain 117 m above the underground test. Restricting the
  diagnostic to the board level fixed the measurement.
* `20261215T205829625628Z` restored identical terrain in all eight
  surveyed district cases. It exposed a bad test assumption. The three
  level-soil rim fixtures failed density, yet meshing had already moved
  the triangles below the boards. Keep these as density tests. In
  `20261215T210008258055Z` raising the soil one metre demonstrated
  actual mesh intersections too. The lower drive also released some
  claims on the upper drive. Never use a lower opening to drop a
  contact at another drive's floor.

### Isolated native experiment on 2026-12-15

The source hash starts with `8dc9be66e84f` and the debug comparison
extension with `af33704d071d`. Only the test extension defines
`TF_CONTACT_LAYERS_TRIAL`. Surveyed plans pass the actual foundation
grade. A higher bed is redundant if the existing air reaches that
foundation's prepared soil or already covers the requested interval.
The search for a raised rim uses the tunnel projection and the clipped
3D capsule. It leaves the existing bed intact even if another opening
crosses below it. A top entirely above an existing bed inside the
projection can meet the roof. This is a distinction between ground
and overburden, with no asset name, settlement ID or coordinate in the
planner. Contact runs are compiled before the terrain bake.

The first comparison (`20261215T210338921940Z`)
uses two identical controls and five alternating pairs per input. The
stacked deck had 62.5 mm of minimum separation at full detail. For straight,
arched and sloping walls with raised ground, peak terrain changed from
583, 531 and 608 mm above the boards to 165, 507 and 271 mm below them.
At seed 1703 the earlier frame failure at (586.001, 139.98, 460.999)
reproduced. Four beam ends had 20 triangle contacts within 20 mm of the
top, none exactly coplanar. The trial had zero. The test rechecks every
previously selected opening sample with the old selector on the new field.
Two other caves selected zero contacts on both sides, so byte equality
there cannot prove that every surface was covered.

Sixteen of 17 terrain comparisons had identical density and material bytes.
The exception was the coal mine, with four changed pages, 50 to 54 commands
and 410 to 446 verification probes. The plan retained 8,336 extra engine
bytes. Peak engine memory across the comparison was 125,009,773 bytes.
These are live byte measurements. They do not measure total native heap
allocation counts. The first run's 40 m crossing used more CPU cycles
in all five pairs despite identical packets by count and size and
byte-identical terrain. Most of the difference was in the unchanged bake.

For the collision comparison (`20261215T210447251410Z`)
one of 15 mine chunks changed, adding 112 triangles, 2,912 upload bytes and
4,032 retained engine bytes. The counts of physics bodies and shapes
matched. The median paired streaming difference was +2.27 ms per 15-chunk
batch against 8.59 ms of absolute control variation. Floor heights and
movement checks matched for all 440 positions at the deck and crossings.
The frame ends are included in tile production. Movement probes use the
deck and bridge routes. For the isolated render (`20261215T210605761794Z`)
the two mine cameras look directly at the altered frames.

The repeat (`20261215T210723995488Z`)
matched all 17 field comparisons. The 40 m crossing's paired difference
fell to +0.78 million cycles against 5.75 million of control variation.
Mine planning alone used fewer cycles in all ten pairs across both runs.
The median paired savings were 0.78 and 0.76 million cycles. The complete
city case on seed 1703 used more cycles in eight of ten pairs, with most
of the difference in the unchanged bake.

The fixed replay (`20261215T211026050995Z`)
used a fixed input for both versions. The 26 crossing and 490
city commands were byte-identical across implementations. Each timed
row plans five times then bakes the first baseline's buffers once.
The eight alternating pairs gave a median paired planning change of
−30 µs per crossing and +69 µs per city district, inside the unchanged
control spreads of 32 and 1,121 µs per plan. The identical city bake
changed by −1,059 µs against 10,309 µs of control variation. The earlier
city bake slowdown did not repeat. Both versions retained the same
engine bytes in each replay and matched all 40 and 222 pages respectively.

The two mine camera GPU medians moved by −12.5 and +28.5 microseconds
against 99.5 and 325.5 microseconds of control variation. Draw counts
matched in all six views. The two mine views submitted 112 additional
primitives each. This is measured extra work even though the timing
differences at the frames were small. The final bridge camera also had
a noisy GPU result with three increases in six pairs. The evidence does
not qualify this change for normal play. Revisit how the four rim cells
meet the arched roof before increasing the excavated volume there.
Keep the current trial available for the independent frame and floor
regressions. No load-time benchmark or whole-world guarantee is implied.

With the two retained recordings available locally, read the results
from the TerraForest directory without starting a game.

```powershell
py -3 -B tools/analyze_terrain_contact.py reports/checks/20261215T210447251410Z reports/checks/20261215T210605761794Z
```

## Earlier site investigations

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
