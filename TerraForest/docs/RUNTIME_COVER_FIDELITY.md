<!-- SPDX-License-Identifier: CC0-1.0 -->
# Does the same ground cover appear and respond?

15 December 2026 · [Rendering and interaction requirements](RUNTIME_FRAME_PLAN.md#preserve-presentation-and-play) · [Native experiment and route results](RUNTIME_COVER_ADMISSION.md)

**Keep the experiment local.** A reference and a candidate using
ordered admission and detail reuse produced identical raw pixels on
384 of 384 comparisons with settled or synchronized fade times. In
live time the first three frames differed even with the ordinary
renderer on both sides. Retain the live failures. They leave the timing
of appearance in normal gameplay open.

## What was compared

Two private 1920 × 1080 views of the same flat test fixture render in
the same engine frame. Both use the real [cover owner](../addons/world_ecosystem/ground_cover.gd),
nine batches, a shadow-casting sun and the same shader wind time. A
[synthetic surface provider](../tests/ground_cover_stream.gd) answers
terrain queries. The nine adjacent cells are prepared in memory.
The lab drives focus and material inputs explicitly, with streamed
occlusion off. It leaves the ordinary world's startup and limits alone.

After 28 initial frames the camera moves, turns and changes the field
of view between 75° and 46°. Frames 32–39 move the view 1,200 m along
each horizontal axis. All render pages leave. At frame 40 the camera
returns. Pending work lasts 17 sampled frames. Both views regain all
207 pages and drain their queues. The cells remain logically resident
throughout. The test exercises render eviction, not world retirement.

Each cell in the table gives exact matches out of 96 **raw** readbacks.
A is the ordinary owner. B sets the two lab flags on the other owner's
nine batches. The reversed test gives B the viewport created first.

| Clock | A against A | A against B | Reversed creation order |
|---|---:|---:|---:|
| Fully settled | [96](../reports/checks/20261215T123056414090Z/run.json) | [96](../reports/checks/20261215T123111206808Z/run.json) | [96](../reports/checks/20261215T123126112166Z/run.json) |
| First visible frame at a shared 60 Hz clock | [96](../reports/checks/20261215T122904690070Z/run.json) | [96](../reports/checks/20261215T123025744485Z/run.json) | [96](../reports/checks/20261215T123041088040Z/run.json) |
| Live millisecond timestamps | [93](../reports/checks/20261215T123140936717Z/run.json) | [93](../reports/checks/20261215T123156151897Z/run.json) | [93](../reports/checks/20261215T123211156133Z/run.json) |

All nine final runs used test hash `f10bfc927bf` and structures debug
hash `68abdaf8d984`, with desktop isolation and render isolation
confirmed in the receipts. The reference image changed 88 times per
run. The experimental side reported 396 selections that fit and 234
detail matches. Neither control side requested the trial. Every check
compared page positions, bounds, counts, shadow flags and queue progress.
The fixture produced no child-order differences. The earlier
[larger stress case](RUNTIME_COVER_ADMISSION.md) still requires review.

### What varied during the fade

[Native upload](../addons/structures/native/static_streaming.cpp)
records the engine millisecond time when an identity first appears.
The [shader](../addons/world_ecosystem/filtered_grass.gdshader) uses
that value to fade the plant in. Separate owners can cross a clock
boundary in the same frame. The final live comparisons found differing
timestamps on 4,837, 3,411 and 5,069 of 9,214 records respectively.
The largest differences rounded to 1, 1 and 2 ms. All other fields
matched at the end. Only frames 0, 1 and 2 differed in those runs.
An [earlier reversed run](../reports/checks/20261215T121741221607Z/run.json)
matched 92 of 96. Do not turn three frames into an allowed tolerance.

In the synchronized test, read the uploads before drawing. Require
the same pages on the same frame. Save a separate byte copy of each
side's original payload. On refill require **all 16 original floats**
on that side to match its first upload, including the native timestamp.
Then give the two views the same first-appearance time per page in
field 12, preserving the original simulated age on refill. All other
fields must match across owners. This compared 9,214 initial records
and 9,214 returns per run. It uses a test clock solely in the two
isolated views. Readbacks and test uploads disqualify these runs from
performance measurement.

### What still needs proof

The canonical placements agreed, as did batch snapshots at frames
0, 36, 46 and 95. The same ray hit the same plant with the same result
on all 96 frames of every run. Picking a resident plant still works
when its render pages are absent. This checks one target in an
in-memory world. It cannot certify save/reload, collision, navigation,
removal under edits or remote interaction.

Inspection of a [settled sample](../reports/checks/20261215T121621002116Z/run.json)
and the [first live frame](../reports/checks/20261215T123211156133Z/run.json) confirmed visible grass,
foliage and rocks against the neutral background. There is no rendered
terrain or town here. JPEGs support review only. Next compare the larger
reordering case during refill, then dense saved and apartment views
during real movement, including interaction, removals, restored state,
real-time fades and human motion review. Keep all [performance gates](FRAME_HEADROOM.md#delivery-order-and-return-criteria).

## Reproduce

From `TerraForest`, use the retained **uncommitted** lab changes to
[the fixture](../tests/ground_cover_reuse.gd) and the debug structures
library built for the [native trials](RUNTIME_COVER_ADMISSION.md#reproduce).
The ordinary game and a clean checkout do not enable these controls.
Run one combination at a time on Windows. The base command compares
two unchanged views with settled fades.

```powershell
$test = @('tools/run_godot_check.py','ground_cover_reuse','--isolated-render',
    '--timeout','150','--require','COVER_FIDELITY_DONE failures=0','--','--cover-fidelity')
py -3 -B @test --frame-births --fidelity-trial --swap-views
$comparison = $LASTEXITCODE
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from maintain_homestead_captures import maintain; r=maintain(apply=True,only_family='ground_cover_reuse'); print(len(r['manifests']),r['reclaimed_bytes'])"
Write-Output "Comparison exit $comparison"
```

Omit `--swap-views` for the first order. Also omit `--fidelity-trial`
for the ordinary control. Omit `--frame-births` for settled fades or
replace it with `--live-births` for real timestamps. The live checks
failed strict equality. Keep their exit codes separate from successful
retention. Follow the [capture lifecycle](DEVELOPMENT_RETENTION.md#ground-cover-fidelity-checks-2026-12-15).

The first clock replay [failed to parse](../reports/checks/20261215T121903687430Z/run.json)
until the two arrays had explicit types. An early [refill check](../reports/checks/20261215T122014215909Z/run.json)
kept mutable arrays as references. Saving byte copies before writing
the simulated clocks made the check independent. A subsequent
[admission refusal](../reports/checks/20261215T122047584332Z/run.json)
created no engine evidence. The nine runs above followed recovery.
The [full script compile](../reports/project_script_compilation/d809ab9baf543963fed4fa39df03924ba5c2e52263c88604d8e971359ebb15a4/run.json)
passed on a private desktop with unchanged inputs.

Original AI-assisted observations from TerraForest fixtures and
rendering. New code uses 0BSD. No character, material or asset changes.
