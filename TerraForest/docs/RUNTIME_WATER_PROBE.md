<!-- SPDX-License-Identifier: CC0-1.0 -->
# How much water work does one edit create?

15 December 2026 · [Runtime plan](RUNTIME_FRAME_PLAN.md#b-local-terrain-and-water-edits) · [Edit contract](REAL_TIME_TERRAIN_AND_WATER_EDITING.md#what-counts-as-instant)

**Retain the local capacity experiment. Measure the actual shoreline
solver before extending it.** Quadrupling the connected area left the
first shallow solve's footprint unchanged. Reusing identical floor
calculations halved the time on two fills. All 60 paired experimental
fills still took more than one 61 FPS period. Digs had no eligible
calculations. No gameplay change has qualified.

## Two different workloads

In the [packaged 64 m cut](../reports/checks/20261125T163618831305Z/run.json)
the [transaction log](../reports/checks/20261125T163618831305Z/console.log)
shows 216.865 ms to the first matching result. Zero of nine changed
locations matched on draw two. All nine eventually matched, conserving
27,698,261,603 ml. Terrain staged at 55.430 ms and detailed water at
183.865 ms. This historical failure used 3,564 regions, 9,774 column
rooms, 8,322 storage groups and 589 water render packets.
Occupancy sampling took 34.310 ms, receiver discovery 39.770 ms,
the column solve 28.702 ms and detailed preparation 37.532 ms.
The timers include nested work. Do not add them or subtract the
synthetic gains below from that recording.

The [local edit owner](../addons/volumetric_water/native/water_local_edit.cpp)
already prepares the terrain contacts, solves on a private state and
builds the detailed output. Its [column solver](../addons/volumetric_water/native/water_column_portals.cpp)
already has regional structure. Our in-memory probe exercises
`settle_after_edit`, `begin_equilibrium(0, true)`, synchronous
`prepare` and `finish_equilibrium` on a fresh native water state. Time
these four operations together. Exclude fixture loading, contact
sampling, mesh construction, scene admission, upload and verification.
The synthetic cases took the [wide span path](../addons/volumetric_water/native/water_wide_spans.cpp).
The column and prism diagnostics report a shallow or initial footprint
and initial wet boundary survey respectively. A faster shallow solve
has no demonstrated effect on the packaged cut.

## Keep the brush fixed and grow the lake

Use a half-metre lattice, 4 m regions and a single wet layer. Extend
only the east side of a 96 × 96 m lake to 192 × 96 and 384 × 96 m.
Notify the same 64 × 8 × 64 m box after each terrain change. These
multipliers refer to connected area only. They do not test double or
quadruple active gameplay content.

- The dig lowers a 100 mm floor to zero, retaining 37,500 ml per
  edited cell. The fill raises a zero floor under 62,500 ml per cell.
  Both represent an initial water level 250 mm above the layer base.
- Fill profiles are flat at 100 mm, four repeating heights from 25 to
  175 mm in 50 mm steps, or 64 heights from 25 to 151 mm in 2 mm steps.
  The varied trials also add one ml to the first edited cell in both
  actions to exercise rounding.
- Across **264 solves**, each snapshot used 396 regions and 25,344
  wide cells. All 16,384 edited cells and 8,324 neighbours changed.
  No quantity changed beyond the 8 m collar. The net delta was zero.
  Each case matched its changed-cell digest at every lake size and
  restored all quantities from the resulting packet. In every paired
  comparison the two complete packet SHA-256 values matched. This
  covers one response in a sealed layer. It does not bound a breach,
  a newly accessible room or later propagation.

## Avoid repeated evaluations inside one solve

For the uniform fill the solver evaluates 16,384 cut entries at 39
trial water levels. Within one weight and layer, equal plain profiles
at the same trial level give the same capacity. Match all four floor
values bitwise, plus ceiling, cut and open-bottom state. Exclude solid
and terrain-contact profiles. Preserve the order of every addition.
Use existing list positions to refer to earlier evaluations. Retain
nothing across levels or jobs. An explicit test call limits the
experiment to one preparation on its calling thread.

The [first control](../reports/checks/20261215T102410940080Z/run.json)
used debug library `e97f710488b3`, four repetitions per action and area.
Each row below alternates pair order by blocks of three areas, for
four pairs per action per area. Times are medians in ms across the
12 observations per arm. Wins count faster matched trials. Compare
within a row only. There was substantial variation between runs.

| Reuse and fill profiles | Fill normal → trial | Fill wins | Calls avoided per fill out of 638,976 | Dig normal → trial | Dig wins |
|---|---:|---:|---:|---:|---:|
| [Adjacent, 1](../reports/checks/20261215T102700356086Z/run.json) | 37.725 → 18.170 | 12 | 638,937 | 14.795 → 16.277 | 4 |
| [Adjacent, 4](../reports/checks/20261215T102718159117Z/run.json) | 61.018 → 61.152 | 4 | 7,449 | 14.032 → 14.246 | 5 |
| [16 slots, 1](../reports/checks/20261215T102921925118Z/run.json) | 39.437 → 17.571 | 12 | 638,937 | 14.803 → 16.144 | 4 |
| [16 slots, 4](../reports/checks/20261215T102940029363Z/run.json) | 39.190 → 17.915 | 12 | 638,820 | 14.370 → 15.507 | 5 |
| [16 slots, 64](../reports/checks/20261215T103017311571Z/run.json) | 39.210 → 35.529 | 9 | 159,120 | 15.059 → 15.338 | 7 |

Adjacent reuse (`ecc0cae43de0`) fails on interleaved heights. The
bounded table (`25777f4245ec`) remembers up to the first 16 explicit
entries per list and evaluates other misses normally. The median
weight, volume and rounding phase fell from 27.260 to 6.488 ms with
one floor and from 27.362 to 6.694 ms with four. The respective worst
full solves were 22.527 and 21.489 ms. With 64 distinct profiles most
lookups still miss. The dig already counts air in bulk and avoided
zero calls. Do not impose a lookup pass on it.

## Collision, contact and volume controls

The [immediate cancellation check](../reports/checks/20261215T103258114806Z/run.json)
failed three assertions. The 46 m and 54 m targets lacked terrain
hits and the bucket setup was skipped. In the [separate control](../reports/checks/20261215T103609330077Z/run.json)
the same two targets initially missed. All four terrain rays hit
after **915 ms**. Cold water actions still went pending. Replacement,
expiry, inventory and unchanged world checks passed. This isolates a
test prerequisite. Keep the early failure visible. Do not add a
global wait to play or count the review flag as collision readiness.

The [original volume test](../reports/checks/20261215T103555583365Z/run.json)
reported 18 failures. Integrating a closed volume requires the buried
boundary too. Requesting the complete mesh left [one slope failure](../reports/checks/20261215T103730570164Z/run.json).
For the half-metre square with floor `y = x / 2`, volume in cubic
metres is `0.5 h²` up to 0.25 m, then `0.25 (h − 0.125)`. The
transition is 31,250 ml. The [eight cases](../reports/checks/20261215T103758984177Z/run.json)
passed including 31,250 and 62,500 ml on the slope, retaining 1 mm
height and 1% volume tolerances. This audits boundary geometry only.
[Contact](../reports/checks/20261215T103548062030Z/run.json),
[83 equilibrium checks](../reports/checks/20261215T103043394479Z/run.json)
and [76 scope checks](../reports/checks/20261215T103035673335Z/run.json)
passed on the ordinary path. The [archived project compile](../reports/project_script_compilation/2dcbdc228d31ecf4e4ab392fbacc94eacf59c3be6d0b8294c4d3bad98e206812/summary.archive.json)
compiled 1,946 scripts with unchanged inputs.

## Next decision

Record the branch, touched receivers, occupancy reads, copied bytes,
distinct profiles by weight and layer, and render packets **per real
transaction**. Compare dry, shallow, sealed, spill, interrupted and
64 m wet edits. Separate preparation, waiting and publication. If the
column path dominates, measure which unchanged contact and receiver
records survive an edit before adding any more caching. On a changed
boundary, revalidate connectivity and preserve exact spill ordering and
quantities. Drop speculative results on revision mismatch. Require the
[full edit checks](RUNTIME_FRAME_PLAN.md#b-local-terrain-and-water-edits)
and [gameplay gates](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
including play during edits before any promotion.

## Reproduce

Use the main checkout from `TerraForest`. The uncommitted wide modes
require the local [scope probe](../tests/water_equilibrium_scope.gd),
[lab binding](../addons/volumetric_water/native/water_equilibrium_job.cpp)
and wide span experiment. Reuse a matching debug signature. On changed
inputs only, reserve space before the incremental build.

```powershell
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from development_storage import admit; admit(report_bytes=524288,scratch_bytes=67108864,world_bytes=0)"
if ($LASTEXITCODE -ne 0) { throw 'Build allocation declined' }
py -3 -B tools/build_native.py --addon volumetric_water --target template_debug
```

```powershell
$probe = @('tools/run_godot_check.py', 'water_equilibrium_scope', '--headless', '--timeout', '150', '--require', 'WIDE_CAPACITY_CHECKS', '--', '--wide-capacity')
py -3 -B @probe
py -3 -B @probe --reuse-capacity
py -3 -B @probe --reuse-capacity --vary-capacity
py -3 -B @probe --capacity-table
py -3 -B @probe --capacity-table --vary-capacity
py -3 -B @probe --capacity-table --capacity-diverse
py -3 -B tools/run_godot_check.py water_contact_volume --headless --timeout 150 --require 'WATER_CONTACT_VOLUME failures=0' -- --water-log-only
py -3 -B tools/run_godot_check.py water_volume_scale --headless --timeout 150 --require 'WATER_VOLUME_SCALE failures=0' -- --water-log-only
py -3 -B tools/run_godot_check.py water_edit_cancellation --isolated-render --timeout 150 --require 'WATER_EDIT_CANCELLATION failures=0' -- --water-log-only --water-gameplay --water-bucket-review --gameplay-construction --no-zombies --wait-target-collision
```

Omit `--wait-target-collision` for the immediate cancellation control.
Read `WIDE_CAPACITY` rows in consecutive pairs within the same receipt.
Group by action and `reuse` for medians of `total_us`. Verify
`valid`, `scale` and `full_hash` for each pair first. The launcher
keeps [bounded logs](DEVELOPMENT_RETENTION.md#water-boundary-and-cancellation-checks-2026-12-15).
An [earlier admission](../reports/checks/20261215T103049136911Z/run.json)
declined the default 256 MiB forecast. No game launched on that attempt
and no allowance was raised.

Original AI-assisted analysis of TerraForest code and local checks.
No external implementations, data or assets were added.
