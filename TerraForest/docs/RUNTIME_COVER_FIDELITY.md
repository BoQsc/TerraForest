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
This fixture produced no child-order differences. The
[larger test below](#does-changing-pooled-child-order-affect-the-image)
reproduces that condition separately.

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

## Does changing pooled child order affect the image?

**The order change also occurred with two ordinary owners.** The
[original stress fixture](../tests/static_lod_cache.gd) saw reordering
during refill. The new comparison keeps each owner in its own rendered
view. It uses the same grid and one 24-step camera sweep to establish
residency, then repeats the 55-frame sequence of parent translation
and scaling, shadow changes, a placement rewrite, eviction, reuse and
refill. Keep one camera configuration fixed after initialization.
In the other, move and turn the camera and change the field of view
during the same focus sequence.

| Grid content | Control | Trial | Reversed creation order | Comparisons with a different child order |
|---|---:|---:|---:|---:|
| One test box per page | [220/220](../reports/checks/20261215T124907878360Z/run.json) | [220/220](../reports/checks/20261215T125058996176Z/run.json) | [220/220](../reports/checks/20261215T125121159412Z/run.json) | 528/660 |
| Sixteen textured grass clumps per page | [220/220](../reports/checks/20261215T125152485806Z/run.json) | [220/220](../reports/checks/20261215T125216486322Z/run.json) | [220/220](../reports/checks/20261215T125238031986Z/run.json) | 528/660 |

Each receipt covers both camera configurations and both 512 and
1,024 pages. Test hashes were `ac02aa1075c` and `be7f2e9a248`.
Both owners shared the mesh resources. The grass run used the actual
grass texture, near and far surfaces, wind, projection and distance
fade, with initial appearance settled. It raised the fixture's byte
allowance in proportion to its 16 instances per page. Page and upload
counts stayed fixed. No runtime setting changed.

All 24 sequences had five empty frames. The smaller grid had seven
partial refill frames and the larger had fifteen. On each sequence
all 45 frames starting with the return showed content different from
the empty view. Child order differed on 44 of these 45 frames.
Canonical snapshots at five checkpoints agreed.
By location, page transforms, mesh IDs, bounds, counts and shadow
modes matched throughout. **All 1,320 raw frame pairs matched,
including the 1,056 with reordering.** There were 880 trial pairs
and 440 unchanged controls. Each trial sequence exercised 72 fits
and 68 detail matches.

Inspection of the two control samples confirmed visible boxes and
textured grass patches. The grid separates groups deliberately.
Dense, overlapping species remain a separate check. Node order is distinct from
device submission order. Keep the existing retirement behavior unless
a visible, interaction or timing failure can be linked to it. Do not
sort or rebuild the scene tree just to make the child list identical.

## What still needs proof

The canonical placements agreed, as did batch snapshots at frames
0, 36, 46 and 95. The same ray hit the same plant with the same result
on all 96 frames of every run. Picking a resident plant still works
when its render pages are absent. This checks one target in an
in-memory world. It cannot certify save/reload, collision, navigation,
removal under edits or remote interaction.

Inspection of a [settled sample](../reports/checks/20261215T121621002116Z/run.json)
and the [first live frame](../reports/checks/20261215T123211156133Z/run.json) confirmed visible grass,
foliage and rocks against the neutral background. There is no rendered
terrain or town here. JPEGs support review only. Next compare dense
saved and apartment views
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

For the pooled-node check replace `--frame-births` with
`--stress-refill`. Add `--pool-grass` for the textured 16-instance
variant. Use the same control and order flags. One sample pair covers
each invocation. The [nine-batch repeat](../reports/checks/20261215T125307323196Z/run.json)
with the extended fixture still matched all 96 frames on the
synchronized clock.

The first clock replay [failed to parse](../reports/checks/20261215T121903687430Z/run.json)
until the two arrays had explicit types. An early [refill check](../reports/checks/20261215T122014215909Z/run.json)
kept mutable arrays as references. Saving byte copies before writing
the simulated clocks made the check independent. A subsequent
[admission refusal](../reports/checks/20261215T122047584332Z/run.json)
created no engine evidence. The nine runs above followed recovery.
The [full script compile](../reports/project_script_compilation/4148f10df1e5a2145bc6dc01ff944fc95568ccdcdea04793c8ee6c81994829c1/summary.archive.json)
passed on a private desktop with unchanged inputs.

Original AI-assisted observations from TerraForest fixtures and
rendering. New code uses 0BSD. No character, material or asset changes.
