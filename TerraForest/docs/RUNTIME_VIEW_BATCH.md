<!-- SPDX-License-Identifier: CC0-1.0 -->
# Can a shared transform batch reduce work between physics and drawing?

15 December 2026 · [Runtime design](RUNTIME_FRAME_PLAN.md#c-simulation-independent-of-character-art) · [Earlier movement replay](RUNTIME_TICK_TRIALS.md)

**Keep the ordinary hierarchy. Keep a separate consumer available
for testing.** A native batch carried changes from a simulation owner
to a visual child with a fixed offset. The test preserved every sampled
movement and contact result, and reduced the number of derived writes
at two ticks per presentation. It did not consistently improve the cost
of moving and publishing the bodies together. The largest single-step
comparison changed direction with test order.

## First check the opportunity in real frames

A consumer that already writes once per step can combine writes only
when more than one step completes before a draw. Count one opportunity
per tick for a continuously changing value. For each draw with `n`
steps there are at most `max(0, n - 1)` redundant intermediate
opportunities if only the final value matters. An idle draw contributes
zero. This calculation does not count repeated identical values or
multiple writes inside the same step. It predicts neither saved
milliseconds nor changes to later frames.

| Recorded diagnostic | Frames | Ticks | Extra step boundaries | Late with 0 or 1 tick / all late |
|---|---:|---:|---:|---:|
| [Saved movement and return](../reports/checks/20261215T131304932397Z/run.json) | 1,612 | 1,917 | 311 (16.22%) | 1,068 / 1,378 |
| Same run, four turns | 2,080 | 1,921 | 55 (2.86%) | 522 / 577 |
| Same run, combined | 3,692 | 3,838 | 366 (9.54%) | 1,590 / 1,955 |
| [Earlier saved sprint](../reports/checks/20261214T161802667382Z/run.json) | 2,017 | 1,804 | 40 (2.22%) | 439 / 477 |
| [Earlier apartments](../reports/checks/20261214T162513828686Z/run.json) | 3,347 | 1,804 | 4 (0.22%) | 36 / 37 |

The first run used the [observer-off walking control](RUNTIME_DRAW_COSTS.md#comparable-work-different-instruments).
The last two used a different save, earlier sources and detailed tick
instrumentation. The single-step path matters even when catch-up
creates expensive peaks. Do not design around an assumed two ticks
per frame. At 100 draws and 60 steps per second most draws should
have no more than one step.

## The prototype

A debug-only 0BSD class in the local shared runtime accepts a source
node, a top-level visual child and an authored transform. No mesh
name, animation clip, character class, player ID or network format
enters that class. Only the explicit tests create it. The scene
owner controls attachment and teardown.

- At each fixed step, sample registered sources in native code.
  Validate the current owner, child, exclusive writer and live
  object identities. Compare all 12 transform components bitwise.
  Queue an index once, replace its pending value on further changes
  and cancel it if the source returns to the presented pose.
- At each display boundary, visit the queued indices, recheck both
  ends and consume only the latest valid sample. The queue is bounded
  by the registered slots, with a test limit of 4,096. A generation
  identifies each binding. Releasing a binding invalidates its queued
  value, even if a different child immediately takes that slot.
- This adapter **still scans the occupied range on each tick**.
  It stores the latest derived transform and the last published value.
  It lacks a producer-supplied list of changed IDs and the two
  authoritative poses needed to support interpolation. It reports
  stale work and rejects publication. A gameplay adapter would also
  need a synchronous fallback and an explicit handoff back to the
  original hierarchy.

The [lifetime fixture](../reports/checks/20261215T133211136706Z/run.json)
passed 13 checks. It exercised an unchanged value, nested nonuniform
parent scale, reversal back to the published value, two changes,
same-slot replacement, a box replaced by a sphere, a long teleport
and return. Four stale cases were rejected, covering a moved source,
another writer, a freed visual and a retiring owner. No pending index
remained. This test used ordinary nodes independently of any actor art.

## Contact, transform and animation results

The [stair workload](RUNTIME_TICK_TRIALS.md#separating-the-body-from-its-representation)
retains one physical owner, live gravity, floor checks and ordered
slide contacts at 60 Hz. Each run lasted 420 ticks with identical
inputs per workload. The headless test samples the world matrices of
every view root, skeleton and mesh instance at every designated
presentation boundary. It reads physics and ordered contacts **on
every tick**, including the ones between two presentation samples.

| Bodies | Samples per boundary | Boundary count | Native input samples | Derived writes | Motion SHA-256 prefix | View SHA-256 prefix |
|---|---:|---:|---:|---:|---|---|
| 12 | 504 | 420 | 5,040 | 3,969 | `b6695b2e7f29` | `06747ec7eafd` |
| 24 | 1,008 | 420 | 10,080 | 8,803 | `acbd5da3d169` | `65e10988070a` |
| 48 | 2,016 | 420 | 20,160 | 17,079 | `74282423d46f` | `a07677e4d5a0` |
| 48 | 2,016 | 210 | 20,160 | 8,557 | `74282423d46f` | `6be712a4554d` |

The [reader](../tools/analyze_view_batch.py) requires full SHA-256
equality of movement, commands, state and sampled world transforms,
plus equality of the 420 per-tick digest prefixes, contact and step
counts and source, engine and binary identities. At 48 bodies the
switch to two ticks per boundary reduced derived writes by 8,522.
The batch observed 3,057 already-presented samples and replaced 8,546
pending values in that replay. The one-tick run had 3,081 unchanged
samples. Script and native controls agreed on the exact write counts
where both were run. The ordinary hierarchy's internal writes were
not counted. The different world hashes across strides cover different
sample times. Compare hashes within the same stride only.

The [animated reference](../reports/checks/20261215T133518388096Z/run.json)
and [animated batch](../reports/checks/20261215T133538582445Z/run.json)
also agreed on a separate 12-body test. The 5,040 active animation
samples included 425 peer contacts. The native adapter made 3,867
writes. Motion hash `db52b902439b`, clip time and bone transforms
`5b53443585c9`, and sampled visual-root and skeleton world transforms
`493caae664f5` matched. The test does not cover every gameplay
callback between those samples. Keep the [earlier bare-collider
disagreement](RUNTIME_TICK_TRIALS.md#separating-the-body-from-its-representation)
open.

## Does the batch improve the frame?

The timing sums each movement call and the complete consumer cost for
that tick. Include the native sampling cost even on ticks with no
presentation. Hashing, test input generation, engine work outside
the calls and rendering are excluded. Compare mean, nearest-rank p95
and worst tick in **microseconds**. A and B label the ordinary and
native paths. S is the earlier GDScript loop. Links are in run order
within each row. Each process used the same test and native binaries
for this matrix.

| Bodies / ticks per boundary | Order | A mean / p95 / max | B mean / p95 / max | B publish mean | S mean / p95 / max |
|---|---|---:|---:|---:|---:|
| 12 / 1 | [B](../reports/checks/20261215T133644636294Z/run.json) [A](../reports/checks/20261215T133840477092Z/run.json) | 532 / 791 / 5,152 | 455 / 705 / 1,766 | 127 | — |
| 24 / 1 | [A](../reports/checks/20261215T133919505003Z/run.json) [B](../reports/checks/20261215T133944364202Z/run.json) | 1,116 / 1,644 / 11,091 | 1,301 / 2,489 / 8,839 | 299 | — |
| 48 / 1 | [A](../reports/checks/20261215T133259710410Z/run.json) [B](../reports/checks/20261215T133314367404Z/run.json) [S](../reports/checks/20261215T133337795084Z/run.json) | 2,143 / 3,129 / 5,102 | 2,213 / 3,762 / 7,012 | 523 | 2,000 / 3,204 / 5,000 |
| 48 / 1 | [S](../reports/checks/20261215T134009563013Z/run.json) [B](../reports/checks/20261215T134033138866Z/run.json) [A](../reports/checks/20261215T134056641720Z/run.json) | 2,279 / 3,215 / 4,328 | 2,191 / 3,043 / 8,807 | 555 | 2,022 / 2,920 / 5,663 |
| 48 / 2 | [B](../reports/checks/20261215T133408849766Z/run.json) [A](../reports/checks/20261215T133431861457Z/run.json) [S](../reports/checks/20261215T133455229716Z/run.json) | 2,187 / 3,141 / 8,891 | 1,986 / 3,730 / 7,891 | 272 | 1,705 / 2,350 / 4,518 |
| 48 / 2 | [A](../reports/checks/20261215T134122190796Z/run.json) [B](../reports/checks/20261215T134146667570Z/run.json) | 2,190 / 3,026 / 4,880 | 1,764 / 2,530 / 4,249 | 275 | — |

At one tick per boundary, 12 bodies improved in one pair. At 24 the
mean and p95 worsened. At 48 the mean moved in opposite directions and
both peaks worsened. S spent 506 and 499 µs on publication versus 523
and 555 µs in B. S trusts the object references and does less validation.
Moving just the loop to C++ does not establish a saving.

At two ticks per boundary, B improved both means against A. Sum adjacent
ticks before evaluating a simulated display deadline. Boundary p95 moved
from 6,868 to 7,113 µs in the first comparison and from 5,680 to 4,644
in the second. The corresponding peak pairs were 11,484 to 10,114 and
9,272 to 8,011 µs. **Keep the reduced work and the conflicting tails.**
Actual presentation rate, engine scheduling and contacts can differ.
These tests cannot qualify gameplay FPS.

## Moving images with replacement content

The [isolated 1080p run](../reports/checks/20261215T134308620254Z/run.json)
used two animated scene instances and an independent visual hierarchy
whose mesh changed from a box to a sphere and back. The actor scenes
were unchanged. Scripted positions, rotations and animation cursors
controlled the input. The first 12 draws warmed each path. The next
36 draws ran a repeating 1, 0, 2, 1, 1, 0 update pattern. This exercises
zero-step presentation and reversal of the mesh replacement without
using draw time as the simulation clock.

Across the original, repeated original and native runs, all 36 full
frame byte hashes and root transform hashes agreed. Each replay showed
24 distinct images. The combined raw image digest began `aea8dafe9253`.
The native counters include the warmup, with 126 samples, 73 writes,
35 unchanged values, 18 replacements and zero invalid bindings.
The retained frame 9 and 20 preview pairs were also byte-identical.
Visual inspection confirmed separate moving figures, the box and
sphere and their shadows. The full-frame check used the raw bytes
before JPEG encoding. The previews are part of the receipt-owned
walking-actor test logs and may move to their verified archive.
This is engineering evidence for this scene. It leaves live gameplay,
camera changes, player review and interpolation open.

## Decision for the shared runtime

1. **Keep the ordinary hierarchy as the integration path.** A visual
   consumer must explicitly declare when its pose is needed. A gameplay
   read, attachment, hit test, event or physics query that depends on a
   pose needs it before that read. A consumer that changes its local
   transform cannot use the fixed-offset trial. Detecting a conflicting
   write after the fact alone would leave a stale pose.
2. **Measure change at the integration owner.** The current adapter
   traverses every source, including unchanged ones. The next test
   should record the changed ID at the existing native owner and
   preserve tick, generation, previous and current pose. Compare
   owner work plus delivery to the existing single-step time. Count
   writes that can be removed within a step and the cost of updating
   descendant transforms. Leave animation events, live collision,
   save and network authority in their original order.
3. **Test what reaches the display and the network independently.**
   Exercise idle, wake, a moving parent, interpolation, reload, guest
   join and reconnect. Verify the [existing shared data owner](RUNTIME_EXTENSION_DESIGN.md)
   can switch resource sets and unload an addon without losing its
   state or accepting a late pose from an older generation. No
   per-model protocol or per-entity GDScript update is needed for
   this design. Do not equate the local mesh replacement with a live
   package lifecycle or network test.
4. **Return to both full routes** only if a candidate improves the
   single-step case and catch-up without moving work to later frames.
   Keep the [full return criteria](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
   and the separate [renderer workload](RUNTIME_DRAW_COSTS.md) in scope.

The same debug runtime passed the independent [eight-variant package
test](../reports/checks/20261215T134714460086Z/run.json) with 896 bytes
and the [per-peer publication fixture](../reports/checks/20261215T134840314684Z/run.json)
with 83,520 calls and 159,102 bodies across those calls. Both ran
headless in private sessions. Neither test sends the presentation
fixture through a connected session.

## Reproduce

From `TerraForest`, compare the retained diagnostics without running
the game. The [reader](../tools/analyze_view_batch.py) follows verified
log archives. Reuse the run IDs in each table row for the other pairs.
The image and lifecycle tests perform their own assertions in the engine.

```powershell
py -3 -B tools/analyze_view_batch.py reports/checks/20261215T133259710410Z reports/checks/20261215T133314367404Z reports/checks/20261215T133337795084Z
py -3 -B tools/analyze_view_batch.py reports/checks/20261215T133518388096Z reports/checks/20261215T133538582445Z
py -3 -B tools/analyze_view_batch.py --cadence reports/checks/20261215T131304932397Z reports/checks/20261214T161802667382Z reports/checks/20261214T162513828686Z
Push-Location tools
py -3 -B -m unittest test_analyze_view_batch test_analyze_replication_selection test_retained_artifacts
Pop-Location
```

New runs require the uncommitted debug-only class
`addons/tf_runtime/engine/view_batch_lab.cpp`, its registration,
`tests/zombie_pressure.gd` switches and local launcher and retention
support. Use the existing matching debug binary. If a rebuild is
needed, check for conflicting work first and budget the incremental
build before starting it.

```powershell
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from development_storage import admit; admit(report_bytes=2*2**20,scratch_bytes=64*2**20,world_bytes=0)"
if ($LASTEXITCODE -ne 0) { exit 1 }
py -3 -B tools/build_native.py --addon tf_runtime --target template_debug
```

The measured runtime DLL hash began `702e87012d5f93`. The timing
fixture hash began `642cd7ea1ee4`. Adding the image check changed
the script hash to `aa56d4afcc9b`. Repeat both sides together
whenever the inputs change. Run the following sequentially on
a quiet machine and require a successful private desktop receipt
for each invocation. Require isolated rendering for the image check.

```powershell
$steps = @('zombie_pressure','--headless','--timeout','120','--require','CROWD_STEPS checks=','--','--lab-exclusive-runtime','--lab-runtime-watch','--crowd-steps','--view-batch-lab')
py -3 -B tools/run_godot_check.py @steps --view-variant=lifecycle
$expected = '--expect-step-trace=74282423d46f4e7a29cb9d3694ecd0d38ad68b55113446b91083a2d62e8b0cff'
foreach ($mode in 'reference','native','script') {
    py -3 -B tools/run_godot_check.py @steps "--view-variant=$mode" --motor-load=4 $expected
}
foreach ($mode in 'native','reference') {
    py -3 -B tools/run_godot_check.py @steps "--view-variant=$mode" --crowd-animated
}
py -3 -B tools/run_godot_check.py zombie_pressure --isolated-render --timeout 160 --require "VIEW_RENDER_DONE checks=" -- --lab-exclusive-runtime --lab-runtime-watch --crowd-fps --view-batch-images
```

For 210 two-step boundaries add `--view-pair` to the motor test.
Reverse the order for the second pass. For the 12 and 24 body
cases use load 1 and 2 and the corresponding [motion hash](RUNTIME_TICK_TRIALS.md#reproduce).
The archived [script compilation check](../reports/project_script_compilation/831027a25344f06384b4d2e727c23bd30f21dc5c46e770cc2c666845a2658eef/summary.archive.json)
covered 1,947 scripts. Follow the [storage limits](DEVELOPMENT_RETENTION.md#native-view-batch-checks-2026-12-15).

Original AI-assisted design and measurements from TerraForest fixtures.
No new third-party dependencies, content or changes to gameplay settings.
