# Hollow Yew · Regional integration

**29 December 2026 · Historical isolated generation checks**

The [development decision](DEVELOPMENT.md) and [installed checks](PLAY.md#installed-development-world)
supersede the activation status in these earlier trials.

In the expedition recipe with seed 1703 and generator 35, the planner selects
a roadside cemetery at (1767, 50, 1010), rotation 3. Map point 7200 sits at
the front gate (1784, 50, 1011). Candidate 12 needs 2.5784 m of cut and
1.7589 m of fill. Both repeat plans retain the other 52 buildings, all 6,322
previous grade commands and the existing roads and markers byte for byte.
The initial site added one lot, 59 earthworks and one marker. The region still has
17 mineral deposits. Mineral positions and the surrounding ecology need
a separate review.

At this stage the local integration was disabled in the main checkout.
The normal game has no enabled cemetery and no modified installed binaries
from this experiment. No player save or Last World selection changed.

### Entrance banks

#### The complete entrance, including the road

**29 December 2026 · Private world generation · Review pending**

A gate-only test missed a second defect. The player reached the meadow
but [stalled while climbing from the road](../../../reports/yew_banks/20261229T125107524648Z/results.json).
The signed field lost 0.96 m in half a metre. Moving sideways found two
narrow dips. Neither gave a direct, usable approach across the path width.

The first guarded attempt [skipped the landing](../../../reports/yew_banks/20261229T130948206073Z/results.json).
A [survey of nearby segments](../../../reports/yew_banks/20261229T131112926542Z/console.log)
identified the wider bed below the paving. Match each earthen support to
a road span by its endpoints and continue to protect other work. The
planner projects the drive onto the road's actual normal, uses the street
curve for the elevation and surveys every column it would change. It
declines placements that are steep, reserved or overlap adjacent paving.
A landing ends 0.4 m short of the pavement. The tagged bank profile uses
bit 16 to stop the field blend on that one side. The other three sides
merge into the soil. Lot bounds, repair coverage and map roads stay fixed.

The [5.5 m shoulder](../../../reports/yew_banks/20261229T131304737867Z/results.json)
reduced the central slope to 24.3°. That check also detected 16 changes
in density at a depth of six metres below the original pad. These 16
material-8 samples kept their ore type. The original signed distance
of −3.60 m reached −4.00 m, the limit of the interior field. Check
material and burial independently and fail on any change to a paved
sample or a mineral change at the road.

The [6.5 m shoulder](../../../reports/yew_banks/20261229T131542634367Z/results.json)
has the gentler walk. The 4 m wide landing reaches a 1.25 m level lip.
Only a narrow worn trail continues across the meadow. The material and
the wild understory filter use the same local curve. The filter leaves
the rock layer, player plantings and other cover cells alone.

| Collision measurement, half-metre spacing | Original | Revised |
| --- | ---: | ---: |
| On the centre walk to the gate, Z 18–33 m | 37.91° | 6.00° |
| Across the banks beside the gate | 58.20° | 23.08° |
| Across the central 2 m of the road crossing, Z 33–50 m | 51.14° | 22.06° |
| Across its full 4 m | 53.46° | 22.19° |
| Collision contacts, gate and crossing | 1,586 / 1,586 | 1,586 / 1,586 |
| Adjacent mesh triangles, 168 tiles | 36,072 | 36,040 |

Both [original measurements](../../../reports/yew_banks/20261229T130040445536Z/results.json)
[agree](../../../reports/yew_banks/20261229T130151722706Z/results.json).
The revised survey changed 21 tiles and 42 terrain pages. Its three
additional pages take 36,876 bytes in the region. All 20,262 changed
samples on common pages were inside the site and landing bounds.
The [populated expedition](../../../reports/yew_banks/20261229T132111497479Z/results.json)
finished with all 53 buildings and 6,399 edits. The cemetery accounts
for 60 edits. The [recipe](../../../addons/addon_places/next/hollow_yew/world.json)
uses revision 3. The Places registry keys placement by ID, input digest,
structural fingerprint and grade profile. The later section on the gate
and hillside retains the earlier measurements without a street landing.

#### Seed 1703 from the road

[Open all seven before and after views](entrance.html#district). Each pair
puts the earlier terrain on the left and the revised terrain on the right.
Use **Slide to compare** to align details, or open either full-resolution
image. Godot rendered the scene with its HUD at 1920 × 1080 on a private
desktop. The two retained expeditions supply their own terrain. Their
structures, generated map and recipe are identical. These are the game's
own images at matching camera transforms and fields of view.

| Compare in the game | Inspect |
| --- | --- |
| [Gate to road](../../../reports/yew_banks/20261229T144142693848Z/district_pair.jpg) | The approach now continues across the meadow to the road on the right. |
| [Road crossing](../../../reports/yew_banks/20261229T144142693848Z/street_pair.jpg) | Look from pavement height towards the former ledge. |
| [At the entrance](../../../reports/yew_banks/20261229T143250575950Z/gate_pair.jpg) | The stone threshold remains level. |
| [Across the bank](../../../reports/yew_banks/20261229T143250575950Z/bank_pair.jpg) | Soil blends beside the gatepost. |
| [Overhead](../../../reports/yew_banks/20261229T144142693848Z/overhead_pair.jpg) | The rectangular cut at the entrance and the graded shoulders. |
| [Hillside](../../../reports/yew_banks/20261229T143250575950Z/grounds_pair.jpg) | Soil above the crypt and along the perimeter wall. |
| [Inside](../../../reports/yew_banks/20261229T143250575950Z/courtyard_pair.jpg) | Graves, planting and the central walk. |

The first [roadside pass](../../../reports/yew_banks/20261229T143250575950Z/street.jpg)
revealed a pale crescent. The shoulder that supports the new crossing
is wider than a walking trail. The [shared verge function](../../../addons/addon_places/runtime/roadside.gdshaderinc)
lets turf grow over the shoulder and leaves a scuffed edge beside the
road. The [local finish](../../../addons/addon_places/next/hollow_yew/ground.gdshaderinc)
keeps the path narrow and respects the pavement mask. Both passes use
the same physical field. The last review measured all seven views and
stored only the three that face the road. The other four links use the
preceding capture.

A [fresh gameplay process](../../../reports/yew_banks/20261229T143101330818Z/results.json)
loaded 91,545 blocks. The actual character controller reached 38 targets
in 3,049 physics ticks without jumping. The test starts on the road,
crosses both gate banks, descends the stairs and visits all six galleries.
It returns through the gate and crosses the road edge again at ±1.25 m
from the centre. The road begins at local Z 46.0 m and sits 1.92 m below
the gate. The greatest half-metre centreline height change was 0.186 m.
Moving structure focus 650 m away and back retired and restored cemetery
collision. This tests focus paging separately from walking.

#### Measuring the whole region

A fast isolated entrance hid a [regional regression](../../../reports/yew_banks/20261229T134154813243Z/run.json).
Median staged grading went from 1.54 to 7.07 seconds. The terrain editor
now stages the rounded footprint separately. Ordinary road and foundation
work can skip a horizontal column before evaluating its height when even
the widest shoulder lies outside the signed distance band. The original
commands still pass through the same edit and publication paths.

The [regional replay](../../../reports/yew_banks/20261229T140918363613Z/run.json)
used all 6,398 original packets and all 6,399 revised packets, in order.
The [local replay](../../../reports/yew_banks/20261229T141049326000Z/run.json)
used the site's 59 original and 60 revised packets. Each version used its
own native object file and a fresh field. The meter verified the expected
terrain digest on every iteration and zero unreleased allocations on exit.
After warmup and a separate allocator pass, each path used three regional
or twelve local ABBA groups. Each regional column has six timed repetitions
and each local column has 24. Results cover the terrain edit itself.

| Native measurement | Original | Revised |
| --- | ---: | ---: |
| Region, staged median / p95 | 1.457 / 1.769 s | 1.214 / 1.303 s |
| Region, staged median thread cycles | 3.581 billion | 2.998 billion |
| Region, direct median / p95 | 3.993 / 4.120 s | 2.904 / 3.017 s |
| Region, direct median thread cycles | 9.828 billion | 7.164 billion |
| Region, allocations / requested bytes | 54,534 / 307,221,448 | 54,542 / 306,902,114 |
| Region, peak / retained bytes | 36,469,714 / 36,468,096 | 36,506,578 / 36,504,960 |
| Site, staged median / p95 | 10.52 / 12.56 ms | 8.03 / 9.67 ms |
| Site, direct median / p95 | 20.23 / 23.65 ms | 11.54 / 14.54 ms |
| Site, allocations / requested bytes | 257 / 1,480,998 | 273 / 1,199,104 |
| Site, peak / retained bytes | 649,414 / 421,824 | 649,414 / 495,552 |

The landing costs eight extra regional allocations and three more pages,
36,864 resident bytes or 36,876 serialized bytes. Much of the local test's
memory is shared with the existing road in the real expedition. Keep this
cost visible when budgeting a new Place. Check both direct and staged
paths before accepting a new brush. Recheck other terrain and road inputs
before shipping the shared native change.

Two full original surveys ([A1](../../../reports/yew_banks/20261229T141612601359Z/results.json)
and [A2](../../../reports/yew_banks/20261229T141743986623Z/results.json)) used
47.23 and 47.28 s of process CPU. [B1](../../../reports/yew_banks/20261229T143820859004Z/results.json)
and [B2](../../../reports/yew_banks/20261229T144025854482Z/results.json) used
36.66 and 37.42 s. Both revised terrain digests matched the populated
fixture. The [orientation check](../../../reports/yew_banks/20261229T143910496985Z/results.json)
covers seeds 1703, 42 and 0 at four headings each. The revised approach
was gentler in all 12 cases. Only the populated expedition tests this
specific road crossing.

#### Gameplay cost on the road

**Timing remains inconclusive.** The short [road approach](../../../reports/yew_banks/20261229T144439919505Z/results.json)
compared all foliage with the split display on the same revised ground
and shader. The two initial GPU medians were 6.543 and 6.737 ms. The
subsequent measurements went from 6.848 to 5.826 ms on the GPU and 5.052
to 4.654 ms on the viewport CPU. Frame p95 went from 21.505 to 21.727 ms.
The split display ran at 2,190–2,520 MHz. It missed the clock check.

A [first round trip](../../../reports/yew_banks/20261229T145610982491Z/results.json)
and its [original](../../../reports/yew_banks/20261229T145858503552Z/results.json)
also disagreed on frame pacing. Revised minus original was −1.054 ms on
the GPU and +0.012 ms on the viewport CPU. Frame p95 and p99 rose by
0.709 and 1.323 ms. The worst 60 rose by 1.176 ms. The worst single frame
fell by 2.871 ms and 70 fewer frames missed the 61 Hz target. The original
repeats differed by 0.506, 1.086 and 0.170 ms on p95, p99 and the worst 60.
The GPU ranged from 1,695 to 2,535 MHz on the revision and from 1,920 to
2,535 on the paired original. That led to the paired cadence test below.

**Replaying the complete approach and return.** The
[shared Places recorder](../../../addons/addon_places/tools/route_capture.gd)
samples the game after drawing each camera pose. Each launch covers
four full-quality laps at the game's 60 Hz cap with sync, followed by
four at the same quality with both disabled. Each lap has 608 intervals.
Frames 0–239 cover 44 m from the road towards the chapel. Frames 240–303
turn around. Frames 304–543 retrace the path and 544–607 turn back towards
the gate. Each cadence has a 100-frame warmup. The recorder restores pacing
and compresses the measurements after timing. This is a camera replay.
The independent physics test above verifies the player's actual movement.

Every run restored the appropriate populated terrain, the same recipe,
structures and region map, 152 models, 103 props and all 1,024 woodland
owners. The 1,859 candidate roots produced 1,651 plants in seven groups
after filtering. The revision changed the planting layout outside the front wall. Repeating the
contact request kept the count and revised transforms intact. Each
revised run checked the distance detail of 1,457 plants at 37 poses,
including four narrower fields of view. There were no missing or extra
visible instances at those poses. The grade removed tree 19406 at local
(−17.157, −0.972, −20.192) behind the cemetery. The count went from 8,628
to 8,627. There were no additions, shifted trees or differences outside
the surveyed area.

**Reading the tables.** A is the original, B the revision. A1 and A2 set
the noise level. B1 pairs with A3, B2 with A4 and B3 with A5. Each row
covers 2,432 intervals. Times are milliseconds. CPU and GPU are viewport
medians. The rolling measure is the slowest mean over 60 consecutive
intervals within one lap. Its lap and first frame are zero-based. Late
means above 1,000 / 61 ms, which also counts many normally paced 60 Hz
frames. The next two counts use 20 and 33 ms. Clock values give sampled
minimum, median and maximum. The links point to each protected receipt.

**Gameplay cap and sync**

| Run | View CPU / GPU | p95 / p99 | Max / worst 60 | Late / >20 / >33 ms | Lap / start | GPU MHz |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [A1](../../../reports/yew_banks/20261229T150432852940Z/run.json) | 3.750 / 6.434 | 20.223 / 22.766 | 31.782 / 17.548 | 1373 / 149 / 0 | 2 / 222 | 2025 / 2490 / 2535 |
| [A2](../../../reports/yew_banks/20261229T150717366337Z/run.json) | 3.464 / 6.004 | 19.926 / 22.510 | 32.434 / 17.047 | 1396 / 112 / 0 | 1 / 169 | 1965 / 2460 / 2520 |
| [B1](../../../reports/yew_banks/20261229T151114673805Z/run.json) | 3.510 / 5.406 | 19.724 / 22.100 | 30.804 / 17.062 | 1408 / 101 / 0 | 1 / 548 | 1530 / 2047.5 / 2460 |
| [A3](../../../reports/yew_banks/20261229T151339574285Z/run.json) | 3.456 / 6.197 | 20.128 / 23.531 | 40.160 / 17.142 | 1368 / 133 / 1 | 3 / 166 | 1935 / 2505 / 2535 |
| [B2](../../../reports/yew_banks/20261229T152044396156Z/run.json) | 3.463 / 5.065 | 17.495 / 19.147 | 32.939 / 17.192 | 1969 / 17 / 0 | 3 / 543 | 1650 / 2295 / 2535 |
| [A4](../../../reports/yew_banks/20261229T152333212397Z/run.json) | 3.476 / 6.191 | 20.177 / 23.090 | 32.796 / 16.980 | 1380 / 136 / 0 | 2 / 63 | 1875 / 2527.5 / 2535 |
| [B3](../../../reports/yew_banks/20261229T152905101951Z/run.json) | 3.334 / 5.369 | 18.945 / 20.772 | 44.324 / 17.121 | 1396 / 48 / 1 | 1 / 149 | 1665 / 2265 / 2535 |
| [A5](../../../reports/yew_banks/20261229T153120901400Z/run.json) | 3.433 / 6.028 | 18.848 / 21.460 | 110.779 / 19.198 | 1836 / 52 / 2 | 2 / 541 | 1965 / 2520 / 2520 |

**Uncapped, same quality**

| Run | View CPU / GPU | p95 / p99 | Max / worst 60 | Late / >20 / >33 ms | Lap / start | GPU MHz |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [A1](../../../reports/yew_banks/20261229T150432852940Z/run.json) | 3.293 / 7.004 | 15.133 / 19.134 | 25.882 / 15.543 | 78 / 16 / 0 | 3 / 8 | 1935 / 2160 / 2520 |
| [A2](../../../reports/yew_banks/20261229T150717366337Z/run.json) | 3.375 / 7.369 | 13.441 / 16.124 | 20.362 / 12.901 | 20 / 1 / 0 | 2 / 219 | 1950 / 2070 / 2520 |
| [B1](../../../reports/yew_banks/20261229T151114673805Z/run.json) | 3.197 / 5.280 | 12.601 / 14.675 | 25.441 / 11.037 | 7 / 1 / 0 | 3 / 0 | 1830 / 2295 / 2520 |
| [A3](../../../reports/yew_banks/20261229T151339574285Z/run.json) | 3.111 / 6.926 | 12.791 / 15.572 | 27.147 / 11.592 | 17 / 3 / 0 | 1 / 0 | 1905 / 2115 / 2370 |
| [B2](../../../reports/yew_banks/20261229T152044396156Z/run.json) | 3.283 / 5.293 | 15.461 / 18.982 | 28.436 / 13.899 | 82 / 13 / 0 | 3 / 214 | 1905 / 2220 / 2535 |
| [A4](../../../reports/yew_banks/20261229T152333212397Z/run.json) | 3.408 / 6.716 | 15.807 / 20.568 | 30.154 / 17.490 | 88 / 29 / 0 | 1 / 0 | 1950 / 2280 / 2520 |
| [B3](../../../reports/yew_banks/20261229T152905101951Z/run.json) | 3.570 / 5.188 | 16.761 / 20.394 | 29.520 / 16.960 | 138 / 30 / 0 | 2 / 221 | 1980 / 2295 / 2520 |
| [A5](../../../reports/yew_banks/20261229T153120901400Z/run.json) | 3.668 / 6.715 | 18.456 / 23.711 | 31.822 / 20.455 | 213 / 70 / 0 | 2 / 215 | 1785 / 2265 / 2520 |

Across 38,912 intervals, both series have the required order. Neither
matches clock conditions. The [clock test](../../../addons/addon_places/tools/review_metrics.py)
allows a 10% spread within each run and a 10% difference between paired
medians. Even A1 and A2 failed the within-run check.

* At the gameplay cap, the absolute A1/A2 differences for CPU, GPU,
  p95, p99, max and worst 60 were 0.286, 0.431, 0.297, 0.256, 0.652 and
  0.502 ms. The two originals differed by 23 late frames. The three
  GPU differences were −0.791, −1.126 and −0.659 ms. The corresponding
  changes in late frames were +40, +589 and −440. A5 includes a
  110.779 ms interval in lap 2 at frame 599. Keep it in the comparison.
* Uncapped, the same baseline differences were 0.082, 0.365, 1.692,
  3.010, 5.520 and 2.641 ms and 58 late frames. The three GPU differences
  were −1.646, −1.423 and −1.527 ms. Each revised run had fewer late
  frames than its paired original. The changes were −10, −6 and −75.
  The first two differences were smaller than the baseline spread.

The GPU difference has a consistent sign. The measured intervals and
clocks do not establish smoother gameplay or rule out a cost increase
on a particular part of the route. The uncapped CPU differences ranged
from −0.124 to +0.087 ms. Treat these numbers as diagnostics.

| Cost across all launches | Original | Revised |
| --- | ---: | ---: |
| Local setup range in ms | 40.012–53.871 | 2.858–5.165 |
| Contact batches / resident patches | 26 / 7 | 19 / 11 |
| First contact callback total / worker / publish, median ms | 7.358 / 1.894 / 1.047 | 4.345 / 1.650 / 1.371 |
| Repeat contact callback total / worker / publish, median ms | 6.636 / 2.047 / 0.450 | 3.447 / 1.358 / 0.530 |
| Process peak private / dedicated GPU MiB | 3756.1–3917.3 / 1428.4–1434.6 | 3742.2–3748.7 / 1428.4–1432.6 |
| Gameplay main thread s / billion cycles per four laps | 25.42–28.42 / 64.54–73.61 | 25.28–25.50 / 64.58–66.01 |
| Gameplay typical draws / triangles in millions | 2656.5 / 2.347 | 2637.5 / 2.352 |
| Gameplay texture / buffer / static peak MiB | 736.1 / 485.5 / 968.9 | 736.1 / 485.6 / 968.9 |
| Uncapped main thread s / billion cycles per four laps | 18.88–24.13 / 47.47–59.74 | 18.52–23.59 / 46.38–58.79 |
| Uncapped typical draws / triangles in millions | 2651.0 / 2.341 | 2631.5 / 2.343 |
| Uncapped texture / buffer / static peak MiB | 736.1 / 485.8 / 968.9 | 736.1 / 486.0 / 968.9 |

The contact figures measure elapsed time inside each phase.
The original prepared a shader and scattered roots after locating the
site. The revision locates the site, sets up the road mask and reads a
baked planting sheet. Shader assembly moves to terrain setup. The local
setup timers therefore measure different boundaries. Whole-process
peaks include loading. The engine's texture, buffer and static counts
are the maxima observed at lap boundaries. Draw and triangle values
are medians of the individual run medians. These counters do not
measure per-frame allocator calls.

Every steady revised lap after the first performed 180 changes of
plant detail. That was 262,260 root checks and 9,369 transform writes.
The largest single recorded change cost 0.147 ms in capped motion and
0.723 ms uncapped. The timer only counts calls that changed the display.
The original kept every patch in the same representation. It kept
seven resident patches and needed 26 contact requests. The revision
uses 11 patches and 19 requests.

**Where to look next.** B1 and B2 had their slowest sustained gameplay
stretch in the turn back towards the cemetery. B3's largest single
interval was 44.324 ms at lap 1, frame 208 on the approach. At frames
205–211 of that lap the plant timer recorded a total of 36 µs. The
viewport CPU measurement rose to 31.102 ms at frame 210. The largest
GPU sample there was 6.556 ms. Viewport timings can arrive late. At
those seven indices the worst interval in the other eleven revised
gameplay laps was 19.733 ms. The available counters cannot assign the
stall to a particular subsystem.

Before considering release, measure the draw thread, presentation waits
and other main-thread work at that point and on the return turn. Recheck
the same poses with stable clocks, including uncapped motion. Keep the
terrain digests, the revised ground material and the fixed quality
settings. Require matched workload, interaction and moving-image review
as well as comparable timings. Do not select only the quiet laps.

#### Gate and hillside study

**29 December 2026 · Terrain and collision corrected in the private expedition**

The previous surface pass covered the gravel but left a steep wedge of soil
beside the gate. The main pad had a six-metre shoulder. The narrower drive
used four metres, started 125 mm lower and kept cutting beyond the paving.
The overlapping cuts and fills left a ridge with an abrupt change of slope.

The [place recipe](../../../addons/addon_places/next/hollow_yew/site.gd)
now keeps the drive level with the pad. Only the recess under the gate
paving continues to local Z 18.5 m. Both exterior shoulders blend to the
original field over six metres. For each column the native terrain editor
uses distance from the rounded footprint and a smoothstep weight to
interpolate the old signed density and the target. Stairs, vault cuts,
legacy commands and the protected bottom slab keep their original rules.
Only the two new level soil stamps use the tagged 56-byte form of command
28. Legacy 52-byte packets keep their former meaning. The planner key now
includes `hollow-yew-2`. Old saved terrain is never regraded on load.

| Seed 1703, generator 35 | Earlier grade | Rounded grade |
| --- | ---: | ---: |
| Steepest triangle on the walk, within 2 m of centre | 37.91° | 6.00° |
| Steepest bank within 10 m of centre | 58.20° | 23.08° |
| Hits across the entrance, collision rays | 1,271 / 1,271 | 1,271 / 1,271 |
| Hits across the wider terrain field | 1,081 / 1,081 | 1,081 / 1,081 |
| Triangles in 168 nearby mesh tiles | 36,072 | 36,040 |
| Stored regional terrain bytes | 36,052,472 | 36,089,348 |

The collision grid uses half-metre spacing at local Z 18–33 m. The
wider density grid covers Z 13–35 m and X −23 to +23 m. Only 19 of the
168 mesh tiles changed. The field changed on 38 pages, including three
additional pages. No changes were detected outside the site envelope.
The extra 36,876 bytes are the regional cost of the new terrain on this
seed. A separate local brush test dug through the bank and restored the
original and dug fields byte for byte in fresh terrain cores.

The [original](../../../reports/yew_banks/20261229T121121538083Z/results.json)
and [revised](../../../reports/yew_banks/20261229T121302858530Z/results.json)
temporary expeditions ran the regular creation task through starting-area
validation. Each generated 53 buildings, including two watchtowers,
103 cemetery props, 18 map locations, 3,608 roads and 6,398 edits. All
51 lot checks agree after exclusion of timings, including 2,640 roof
samples. The structure, navigation and recipe sections are byte-identical.
Parking, lighting, outdoor placements, locks, doors, sleepers and exploration
content also agree after removing recorded times.

The gameplay check opens four read-only sections from that generated
world with the usual `demo/world.tscn` scene. They hold terrain, structures,
navigation and recipe data. There is no player slot or Last World change.
All pictures use the same local camera transforms, 1920 × 1080 viewport,
HUD and forest coverage. Godot places the two images side by side without
painting, retouching or compositing landscape elements.

#### Work and memory

The [native comparison](../../../reports/yew_banks/20261229T121455121249Z/run.json)
replayed the game's 59 exact site commands per input in the same process,
with a fresh seed-1703 field each time. The meter verified the two Godot
terrain digests on every repetition, took separate allocation samples and
then ran twelve ABBA groups. A and B have 24 samples each in both modes.
The bank path skips unmodified columns before evaluating hill height and
reserves bounded staging capacity. Allocation counts include the extra
terrain pages. The allocator returned to zero after each field was released.

| 59 stamps, original → revised | Earlier | Revised |
| --- | ---: | ---: |
| Direct time, median / p95 | 12.33 / 15.85 ms | 8.67 / 10.92 ms |
| Direct thread cycles, median | 30.44 M | 21.17 M |
| Column reuse time, median / p95 | 8.40 / 11.28 ms | 6.53 / 8.68 ms |
| Column reuse thread cycles, median | 20.36 M | 16.22 M |
| Allocator calls | 257 | 261 |
| Requested bytes | 1,480,998 | 1,099,902 |
| Peak allocated bytes above the initial field | 649,414 | 649,414 |
| Retained bytes in the site-only field | 421,824 | 446,400 |

The site-only field needs two additional pages, compared with three in
the whole region. A first pass had 286 allocator calls. Keep the
[earlier comparison](../../../reports/yew_banks/20261229T115237160123Z/run.json)
for that distinction. The whole generation pair recorded 59.20 and
58.50 process CPU seconds and 1,706 and 1,688 MiB of peak private commit.
One pair cannot establish a change in whole-world generation speed.

The [planting recipe](../../../addons/addon_places/tools/compile_yew_planting.gd)
bakes local root positions, species, scale and orientation into the
original CC0-1.0 place data in `planting.res`. Only 373 positions beyond
the front wall moved. Live contact and exclusions still govern which
roots survive. The two versions have 1,859 candidates, 1,651 placements,
seven species and 9,677 density probes. The native contact batches pack
complete probe columns into 19 requests, down from 26. The original plant
layout is retained in the [earlier receipt](../../../reports/yew_banks/20261229T111527902332Z/planting.res).

The [original rotation check](../../../reports/yew_banks/20261229T123830020509Z/results.json)
and [new rotation check](../../../reports/yew_banks/20261229T123436640709Z/results.json)
also compare generator 19 on seeds 1703, 42 and 0, each in four orientations.
All 12 pairs selected the same lots. The 1,271 height probes per site
showed smaller peak height changes across the walk and banks in every
pair. The central drive at local Z 20–27 m stayed within 2 cm of level.
Across the full approach including the far meadow, the largest half-metre
rise corresponded to 33.16° after grading, down from 63.43°. This is a
height difference along one axis. The table above measures collision
normals in the photographed generator-35 expedition.
The first [baseline](../../../reports/yew_banks/20261229T123221882381Z/console.log)
and [candidate](../../../reports/yew_banks/20261229T123332283413Z/console.log)
rotation tests assumed every facing emitted 59 packets. The rotated
clearance mask emits 52 or 59. The corrected test requires every planned
packet to complete, and compares counts independently for each facing.
The [final survey](../../../reports/yew_banks/20261229T123741263742Z/results.json)
also rebuilds the planting resource twice on one authoring instance
and checks its metadata against the retained sheet.

#### Seed 1703 in the running game

Left is the earlier landscaped version. Right is the revised surface.
Each pair contains two full 1920 × 1080 frames. The camera, compass,
world clock settings and lighting are the same in both runs. The HUD
records live game state, so food and frame counts can differ.

| Camera | In-game comparison | Inspect |
| --- | --- | --- |
| Beside the entrance | [Bank](../../../reports/yew_banks/20261229T122048682116Z/bank_pair.jpg) | The mound next to the stone gatepost and the change of height from dirt to paving |
| On the path | [Gate](../../../reports/yew_banks/20261229T122048682116Z/gate_pair.jpg) | Both shoulders and the clear central walk |
| Straight down | [Overhead](../../../reports/yew_banks/20261229T122048682116Z/overhead_pair.jpg) | The right-hand rectangle around the approach and the edges along the walls |
| Above the hillside | [Grounds](../../../reports/yew_banks/20261229T122048682116Z/grounds_pair.jpg) | The transition from the cemetery to the meadow |
| Inside | [Courtyard](../../../reports/yew_banks/20261229T122048682116Z/courtyard_pair.jpg) | The retained graves, planting and clear passage to the crypt |

The [walking check](../../../reports/yew_banks/20261229T122638718551Z/results.json)
opened the new expedition in another game process with 91,545 blocks.
The actual player capsule and movement controller reached 27 targets in
2,130 physics ticks, including both banks, the gate, the stairs, all six
burial galleries and the meadow again. Moving the structure focus 650 m
away retired cemetery collision. Moving it back restored collision.
This checks structure paging independently of player movement. An earlier
[fixture-only attempt](../../../reports/yew_banks/20261229T121727264990Z/console.log)
could not restore the town's complete model catalog.

#### Rendering and frame intervals

Two independent runs of each version used the same five views. Each
median pools two 48-frame windows with full landscaping. Between windows
the test also measures ground-only and unlandscaped versions in reverse
order. Those diagnostic switches keep their resources resident.

| Rendering time in ms | Earlier run 1 | Earlier run 2 | Revised run 1 | Revised run 2 |
| --- | ---: | ---: | ---: | ---: |
| Bank GPU | 8.03 | 8.23 | 6.42 | 6.44 |
| Gate GPU | 7.67 | 7.52 | 6.33 | 6.00 |
| Overhead GPU | 5.27 | 5.34 | 4.74 | 4.87 |
| Grounds GPU | 6.70 | 6.64 | 6.01 | 6.08 |
| Courtyard GPU | 7.33 | 7.28 | 6.22 | 6.20 |
| 240-frame approach, GPU median / p95 | 6.73 / 8.06 | 6.76 / 8.51 | 5.66 / 6.59 | 5.76 / 6.38 |
| Approach render CPU median / p95 | 4.03 / 5.82 | 4.06 / 5.33 | 3.63 / 4.65 | 3.87 / 6.26 |
| Whole frame interval p95 | 17.77 | 17.68 | 19.07 | 19.84 |
| Place setup callback | 66.42 | 33.47 | 1.01 | 1.10 |
| Total contact callbacks | 12.57 | 6.34 | 4.41 | 5.45 |
| Contact worker | 3.40 | 1.63 | 1.54 | 1.72 |
| Publication | 2.22 | 1.01 | 1.08 | 0.96 |

[Earlier photos](../../../reports/yew_banks/20261229T121457122944Z/results.json),
[earlier repeat](../../../reports/yew_banks/20261229T121814176209Z/results.json),
[revised photos](../../../reports/yew_banks/20261229T122048682116Z/results.json)
and [revised repeat](../../../reports/yew_banks/20261229T122818800002Z/results.json)
used a private desktop and the same expedition structure coverage.
The initial approach covered 29 m in four seconds. The GPU clock samples
during those windows ranged from 2,340 to 2,535 MHz. The short fixed views
have fewer samples and some varied substantially, especially from above.
Keep the full frame interval separate from the viewport timers.

The place setup measurement excludes shader preparation moved into
initial material construction. Root coordinates now come from the place
resource. Live queries still run when terrain or structures change.
The two largest species use the original meshes and materials with
separate near, middle and distant submissions. The native owner keeps
both levels through each fade, allows for wind and camera motion, and
reuses instance slots. Terrain and building occlusion stay off.
The five camera checks found no required tier missing or duplicated.
The middle meshes matched every retained vertex attribute and index.

Over the approach, median draw counts fell from 3,330 to 3,309–3,313.
Godot reported more primitives, 3.79 M against 3.72 M. The split uses
11 patches instead of seven and adds 167,472 bytes to the reported
render buffers. Texture memory was unchanged at 771,824,640 bytes.
The measured scene processes peaked at 3,754–3,771 MiB private and
1,421–1,433 MiB dedicated GPU memory. Revised processes also ran
additional probes, so total process CPU is not a matched comparison.
The view updates, contact work and native allocation tables have
separate scopes. The engine buffer totals do not count allocator calls.

The second revised process also replayed six whole-scene approaches
with the same poses. Two original repeats gave GPU medians of 6.62
and 6.58 ms. Alternating the original and split meshes then gave 6.55
and 5.68 ms, with 4.28 and 4.40 ms render CPU. The second sample set
spanned 2,280–2,535 MHz, just outside the 10% limit. Keep this as a
diagnostic. Do not infer frame stability from the GPU medians.

#### Reproduce the bank review

Run from `TerraForest`. These IDs refer to local, retained evidence.
[Storage admission](../../../docs/DEVELOPMENT_RETENTION.md#hollow-yew-terrain-banks-and-performance)
applies to every new run. Reuse the two populated archives. Each holds
its own generation output. Neither is a player save. The baseline binds
the earlier recipe, scripts and terrain shader together. Its descriptor
archive is immutable. The private libraries are linked by the
[bank builder](../../../tools/block_capacity/yew_banks_build.py).
The normal site flag remains false.

To verify the retained results without generating a new world, writing a
report or starting Godot, run the following in PowerShell. The survey
consumes the same terrain commands as the populated archive. For a timing
replay, the later private build supplies the optimized edit code. The scene
uses the library paired with the read-only populated fixture. Matching
terrain digests connect the generation and scene checks.

```powershell
$verify = 'tools/block_capacity/verify_yew_banks.py'
py -3 -B $verify `
  --original 20261229T141612601359Z 20261229T141743986623Z `
  --grade 20261229T143820859004Z 20261229T144025854482Z `
  --expedition 20261229T121121538083Z 20261229T132111497479Z `
  --walk 20261229T143101330818Z `
  --basecost 20261229T114942547581Z 20261229T115020545668Z 20261229T123830020509Z `
  --bankcost 20261229T134434105587Z 20261229T143910496985Z `
  --profile 20261229T140918363613Z 20261229T141049326000Z `
  --control 20261229T130241467943Z 20261229T130611411533Z `
  --measure 20261229T143250575950Z 20261229T144142693848Z 20261229T144439919505Z
py -3 -B $verify --oldroute 20261229T135751370215Z 20261229T141859838909Z 20261229T145858503552Z --newroute 20261229T145610982491Z
py -3 -B $verify `
  --oldroute 20261229T150432852940Z 20261229T150717366337Z 20261229T151339574285Z 20261229T152333212397Z 20261229T153120901400Z `
  --newroute 20261229T151114673805Z 20261229T152044396156Z 20261229T152905101951Z
```

For a new Place, the [shared travel command](../../../addons/addon_places/AUTHORING.md#check-gameplay-timings-from-the-same-command)
takes just the first and last trip folders. It checks every trip for that
Place in the interval. Use the site-specific verifier above for the extra
cemetery checks on resident trees, planting, refreshed contacts and poses.

The following commands **start new tests** and require storage admission.
Use `author.py verify` for the common multi-site checks in the
[authoring guide](../../../addons/addon_places/AUTHORING.md). Use the
populated-world adapter below for the exact archived expedition.

```powershell
$review = 'tools/block_capacity/yew_banks.py'
$original = '20261229T110001191927Z'
$native = 'bafa00693be12d088540'
$earlier = '20261229T121121538083Z'
$revised = '20261229T132111497479Z'
$photos = '20261229T130241467943Z'
py -3 -B $review survey --build $native
py -3 -B $review control --world $earlier --baseline $original
py -3 -B $review measure --world $revised
py -3 -B $review walk --world $revised
py -3 -B $review oldroute --world $earlier --baseline $original --headroom
py -3 -B $review newroute --world $revised --headroom
py -3 -B $review after --world $revised --before $photos --pairs street,district,overhead
```

For a complete timing series, run `oldroute` twice, then alternate
`newroute` and `oldroute` three times. Use a new series only after
comparable clocks are possible. The current allowance cannot cover
another full series or a fresh set of pictures.

The native meter replays the original streams with the selected grading
build. Both streams must still match their recorded field digests.

```powershell
$meter = 'tools/block_capacity/yew_grade_profile.py'
py -3 -B $meter --region --build $native 20261229T133950014030Z 20261229T133659306997Z
py -3 -B $meter --build $native 20261229T123830020509Z 20261229T134434105587Z
```

For a new design, `original --baseline $original` and
`survey --build $native` check the plan in memory. Repeat the old
version first. The modes `basecost --baseline $original` and
`bankcost --build $native` write command streams for
`tools/block_capacity/yew_grade_profile.py` which takes the two receipt IDs.
The modes `fullbase --baseline $original` and `fullgrade --build $native`
created the populated fixtures. Rebuilding both would exceed the
remaining private space. To change only the views, retain the fixtures
and make a fresh `before --world $earlier --baseline $original` run.
Pass its new ID to `after`. Omit `--pairs` to capture every view. The
launcher selects headless or isolated
rendering. Do not substitute an interactive game session.

### Woodland churchyard

**29 December 2026 · Captured in gameplay · Visual approval pending**

The [courtyard](../../../reports/checks/20261228T193954775783Z/courtyard.jpg)
and [aerial view](../../../reports/checks/20261228T193954775783Z/grounds.jpg)
show the original issue on seed 1703. Grading puts gravel on changed soil.
Natural grass survives in isolated patches where the hill was already at
the requested height. The straight edge beyond the rear wall follows the
soil cover over the galleries. Removing that fill would expose the crypt.

This earlier approach in `addons/addon_places/next/hollow_yew/` retained
the original earthworks, collision, stone walk and save records.
`ground.gdshaderinc` shades the surface around the gate, plots and walls
with the existing grass and aggregate textures. `landscape.gd` reads the
gate marker, a resident architectural attachment and the actual grave
transforms. Its decorative understorey shares the ecosystem meshes.
Natural scatter probes start at the original hill height. Here each
root is checked against the current density at three heights in the yard
or seven along the outer banks, then against structures, roads and water.
The plants have no new harvesting or save records.

The earlier `yew_game.py --isolated-render` run used the first private
ABI and an immutable site snapshot. Use the bank comparison above for the
current layout. The earlier read-only game scene toggled the finish
and plants at a fixed camera, twice at baseline and once with the change.
The [first aerial pass](../../../reports/checks/20261229T081628184758Z/grounds-pair.jpg)
left a pale strip where the right bank rose above the height filter.
The second pass allows for the full bank height outside the walls.
It waits for all 1,024 woodland cells. Use the images below for review.

| Camera | Original on left, candidate on right |
| --- | --- |
| Courtyard | [Graves and paved aisle](../../../reports/checks/20261229T082143621120Z/courtyard-pair.jpg) |
| Aerial | [Perimeter and chapel](../../../reports/checks/20261229T082143621120Z/grounds-pair.jpg) |
| Straight down | [Bank and approach](../../../reports/checks/20261229T082143621120Z/overhead-pair.jpg) |

The [previous gate](../../../reports/checks/20261228T193954775783Z/player.jpg)
and [revised gate](../../../reports/checks/20261229T082143621120Z/player.jpg)
use the same player position on separate launches. The detached gate
camera exposes the first-person body. A further camera check was
blocked before launch when shared scratch passed its existing ceiling.
Use the player views instead. Check the [stairs](../../../reports/checks/20261229T082143621120Z/stairs.jpg)
and [crypt](../../../reports/checks/20261229T082143621120Z/crypt.jpg)
for clearance. The fixture lacks the rest of the town. The approach
still has straight banks, visible in the overhead frame.

Of 1,859 candidates, 1,651 passed contact and exclusion checks in 26
batches. Seven decorative mesh groups use 1,069 tufts, 388 ferns,
97 shrubs and 97 flowering plants. Setup took 47.98 ms, contact work
9.07 ms plus 2.22 ms in the worker, publication 0.92 ms. The process
peaked at 3,942,322,176 private bytes and 1,496,629,248 dedicated GPU
bytes. These include the game and the comparison harness.

Each cell below shows the two baseline medians followed by the candidate
median over 48 frames each. [Observations](../../../reports/checks/20261229T082143621120Z/results.json)
include object, buffer, texture and static memory counters. Both states
share resident assets, so this cannot isolate allocation cost.

| View | CPU ms | GPU ms | Draw calls |
| --- | --- | --- | --- |
| Courtyard | 2.88 / 2.40 / 2.28 | 4.89 / 5.63 / 6.27 | 1802 / 1802 / 1814 |
| Aerial | 2.37 / 2.41 / 2.06 | 4.81 / 5.92 / 6.68 | 1836 / 1836 / 1848 |
| Overhead | 1.69 / 2.47 / 2.21 | 3.28 / 4.42 / 5.16 | 1546 / 1546 / 1557 |

GPU medians rose at all three angles. Keep this local and disabled.
Reduce the terrain shading and draw costs, measure cold setup and
allocations separately, and retest travel, digging, paging and reloading
before considering normal activation.
Alder Run remains deferred.

## Terrain and runtime

The earlier [contact trial](PLACES.md) found the roof treated as paving.
A prefab declaration now assigns an explicit buried cube and a
lower air limit to each covered top. The compiler checks sort order, actual
shape, depth and obstruction. Another 28 cubes already sit under blocks.
For each of 264 exposed roof cubes the validator requires nine contacts
at the face and soil 25 cm above its centre. Separate air probes cover
the rooms below. Only the exposed surfaces generate paving cuts. The
ordinary rule still applies to every undeclared block. The published lot
passes 560 foundation, 560 deep support, 550 clearance, 6,634 surface and
interior, and 2,640 soil probes. Missing soil and a blocked gallery both
fail before publication. Removing the declaration reproduces the original
failure at (726.001, 56.98, 1118.001).

The native planner reserves both the approach and the shoulders, rejects
overlap with reserved sites and earlier earthworks, and surveys 1,668
samples per evaluated candidate. A bounded independent RNG samples road
verges and interior points. A region with no qualifying site omits the
optional cemetery. The candidate adds no resident, parking or house recipes.
The preview, generation and shared host catalog use one Places package.
The runtime switch in site.gd remains false. Preserve the authored R3
prefab and [approved views](README.md) unchanged.

The compact layout maps trial shapes 37, 38 and 512 to 37, 38 and 39.
These are the sloping sill, chamfered pilaster and bevelled lintel. New words
occupy 0xa000 through 0xb1ff in TFBL 6. The wide trial version 5 is rejected.
All earlier encodings remain 16-bit. No trial texture ID 199 is installed.
The candidate site contains 1,960 cells including four lamp pads.
Its 103 placements use 16 registered model identities, with collision,
durability, salvage definitions and room for up to three light sources in
the existing four-light resident pool. Gate wings and door leaves remain
fixed in the open pose. The chest-shaped tomb is a stone sarcophagus.

## Provenance and checks

Original integration code is 0BSD. Original authoring data and meshes are
CC0-1.0, derived locally from the approved cemetery layout and model source.
The same game texture arrays supply the material channels at runtime.
The three marker variants have an 18 cm buried base. No external assets
were added. The compact prefab SHA-256 is
`94149428368a7ef4e650823ef8674539447f2a1b156525ce0c83d08cf51ea437`.
The prop archive from 20261228T175804718999Z has SHA-256
`9aaf68f8bb65381940bf1fc646c7db589c043484502b2a6f13f9c70854ceb934`.

Receipts are retained under reports/checks. World checks used the
protected runner and private desktop. No visible launch or external input.

- 20261228T175615512019Z, 20261228T175804718999Z and 20261228T181722652987Z
  give identical structure hashes for all 12 seed and rotation pairs on
  generator 19. The last run also checks native destruction of a sill,
  removal of a grave marker and restoration of the altered archive.
- 20261228T180432272800Z reopens the earlier local fixture, walks the real
  player down and up the stairs and through both sides of all three
  cross-aisles, then retires and reloads distant collision. The 1,579-tick
  walk ends 3.3 mm above the surveyed ground. Earlier failures
  20261228T175943683017Z and 20261228T180041282116Z identified the needed
  gameplay collision mask and the difference between paving and natural
  ground. The earlier image set 20261228T180004569388Z used review lighting
  and a plain terrain material. It is not the final regional appearance.
- Installed writer controls 20261228T181947736292Z and 20261228T182021466995Z
  and candidate readers 20261228T182202652140Z and 20261228T182253326856Z
  preserve all 45,056 legacy combinations and leave the new model sets
  empty. The full candidate checks 49,664 combinations and invalid words.
  Ordinary-project load check 20261228T182500808152Z keeps 36 shapes.
- The independent regional archive 20261228T182326003246Z contains four
  real sections, with terrain, structures, generated_region and world_recipe_v1.
  The 36,169,006-byte file passed an independent header, digest and section
  check. Only Hollow Yew was published into that structure store. The
  surrounding districts are planned and graded. This fixture is not a
  fully populated game save.

## Reopening the regional archive

The fresh Godot process in 20261228T191257549839Z passed 187 checks
with the same checkpoint and build. A corrupt archive was refused. The
rotated approach, stair descent, six side galleries and return take
1,579 simulated physics ticks. Collision retires and reloads. The
replayed structure bytes and map marker match the generated survey.

The independent replay in 20261228T191656530145Z passed 169 checks.
It uses generated terrain, production materials and the shared four-light
pool, with a review camera and sky. Its peak was 1,530,761,216 private
bytes and 663,052,288 dedicated GPU bytes. Each view has 32 samples.
CPU and GPU medians are renderer timings in ms, excluding world creation.

| Replay view | CPU | GPU | Draws | Active lights |
| --- | ---: | ---: | ---: | ---: |
| [Grounds](../../../reports/checks/20261228T191656530145Z/grounds.jpg) | 0.818 | 2.629 | 319 | 0 |
| [Court](../../../reports/checks/20261228T191656530145Z/cemetery.jpg) | 0.846 | 2.780 | 330 | 4 |
| [Stairs](../../../reports/checks/20261228T191656530145Z/descent.jpg) | 0.829 | 4.311 | 477 | 4 |
| [Crypt](../../../reports/checks/20261228T191656530145Z/nave.jpg) | 0.412 | 2.673 | 49 | 4 |

### Game scene

The process-local descriptor pack makes both script preloads and direct
extension-manager requests use the same three native components. The
first attempts (20261228T191713059408Z and 20261228T192526543087Z)
registered duplicate classes. After matching the resource paths, the
game restored the region, but 20261228T192707510090Z timed out.
20261228T193015478632Z identified the visual preparation stall. The
inline checkpoint has no regional index. A read-only archive can open
without one, but the paging worker cannot start with a null store.
Use the native store to initialize an empty companion catalog in the
private fixture. All inline records must remain in the original file.
Never fabricate a missing catalog for a checkpoint with external records.

With the catalog, 20261228T193711627043Z and 20261228T193954775783Z
both reached gameplay at (1788, 49.82136, 1011). The actual
demo/world.tscn prepared 152 collections, 103 model records and 16 mesh
pages. The world marker resolves to the gate. The production lighting
pool has eight sources and a four-light limit. Vegetation, boulders,
terrain, HUD and terrain collision are active. The first detached crypt
camera exposed the normally hidden first-person body. Retain that
[rejected framing](../../../reports/checks/20261228T193711627043Z/crypt.jpg).
The second run uses the player's camera at three stops, with temporary
relocation for the stairs and crypt. Its peak was 3,982,413,824 private
bytes and 1,493,438,464 dedicated GPU bytes. The loading artwork emits
an existing raw PNG warning about export. These are source-project runs.

| In-game views, seed 1703 | What to check |
| --- | --- |
| [Gate](../../../reports/checks/20261228T193954775783Z/player.jpg) | First-person approach from four metres outside |
| [Courtyard](../../../reports/checks/20261228T193954775783Z/courtyard.jpg) | Detached view of the graves and mausoleum |
| [Grounds](../../../reports/checks/20261228T193954775783Z/grounds.jpg) | Detached view of the visible rectangular clearing and grass transition |
| [Stairs](../../../reports/checks/20261228T193954775783Z/stairs.jpg) | First-person threshold above the buried roof |
| [Crypt](../../../reports/checks/20261228T193954775783Z/crypt.jpg) | First-person arrival under the vault |

### Publication alongside other buildings

20261228T194214465404Z ran the expedition planner with its candidate
default, the game catalog and the same lot selection function used by
the world creation task. It placed 50 settlement lots and the cemetery
in one transaction sequence, for 84,573 cells and 103 cemetery props.
Two watchtowers have a separate publication step. Only the original
settlement lots are passed to household, reinforcement, lighting and
parking generation. The 490,563-byte structure snapshot restored exactly.
The private process peaked at 616,669,184 bytes. Validation used 82,508
microseconds and publication 1,026,094 microseconds on that run.

Keep the rejected 20261228T193741148530Z. A canonical DLL path in the
cache key identifies the installed library even when the descriptor
points to a private build. The follow-up reproduces that raw digest,
then changes only the structures DLL hash in a copy of the key and checks
the entire serialized plan against the original private planner. Both
runs have the same structure digest. 20261228T194131899825Z caught a
test script variable collision before the successful rerun.

### Temporary world creation

20261228T194518915842Z ran generate_world_task.gd from a cold plan to
the validated starting area with Hollow Yew enabled for that process.
Use expedition defaults, terrain generator 35 and seed 1703. The task
graded 6,398 edits, baked 15 lakes, placed 51 lots and two watchtowers,
stocked homes and published navigation. It finished with 18 places and
3,608 roads. The marker points at the gate. All 103 props are present.
The gameplay screenshots above come from a separate run. This headless
test creates the populated world in memory and closes it without saving.
The survey cache, identity, placement and arrival records live under
scene_review/generation/<receipt> inside the private fixture.

The task uses the normal planner, offline earthworks and native placement,
with a private survey folder and an uncached plan. Browser save, location
reset baselines, map cache handoff, Last World and later live switches
remain outside that test. Generation and gameplay on one populated save
still need a matched end-to-end comparison.

### Whole generation comparison

The two installed controls and the private candidate use the same
seed, options and temporary world creation task. Comparing their stored
outputs after excluding profiling fields gives identical contact checks
for all 50 settlement lots, home sleepers, parking, exploration sites,
lighting, outdoor placements, door reinforcement and lock assignments.
The 3,608 roads and the original 17 map entries also match after removing
only point 7200. The cemetery adds one map entry, 1,960 cells and 59
terrain edits.

| Receipt | Buildings | CPU s | Grading ms | Placement ms | Peak private bytes | Peak Godot bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 20261228T194854280510Z | 52 | 59.33 | 3764.61 | 1178.26 | 1482391552 | 1103757984 |
| 20261228T195034456193Z | 52 | 61.00 | 4992.55 | 1092.44 | 1473458176 | 1103742616 |
| 20261228T195156586780Z | 53 | 90.33 | 6944.44 | 1375.46 | 1661775872 | 1249986188 |

CPU is full child process kernel plus user time. Grading and placement
are native worker and publication elapsed times. Godot allocation before
the task was 68,095,354 bytes for each control and 212,272,839 bytes on
the candidate. The process-local package mount had already completed.
The controls started without that mount. This makes the whole-process
comparison unsuitable for attributing the difference to the site.
Concurrent Godot work also affected the wall times. The next repeat was
refused before launch at 4,632,771,641 shared report bytes. Retain the
failure and use identical loading paths for the next pair. These are
headless checks. GPU and populated gameplay route costs remain open.

## Cost and rejected evidence

| Private receipt | Planner ms | Grading ms | Peak private bytes | Existing lots plus cemetery |
| --- | ---: | ---: | ---: | ---: |
| 20261228T181746823969Z | 60371 | 3788 | 207237120 | 52 |
| 20261228T181940392800Z | 90819 | 4991 | 208150528 | 52 |
| 20261228T181357880639Z | 62598 | 3791 | 206958592 | 53 |
| 20261228T182202783953Z | 61743 | 5794 | 207417344 | 53 |

Planner and grading columns are elapsed worker microseconds converted to
milliseconds. These comparisons use the same staged binaries with the site
disabled or enabled. The native lot validation took 2.535 and 3.788 ms,
publication 2.703 and 2.721 ms. Static peak allocation for the two controls
was 109,629,474 bytes and the second candidate reached 109,842,689 bytes.
Other jobs overlapped. Grading exceeded the control range in one repeat.
There is no isolated allocator trace or comparable populated-route GPU cost.
These numbers do not clear the frame gate.

Rejected regional fixture attempts 20261228T180913350245Z and
20261228T181121335683Z exposed missing pack assets and rail resources.
The repaired fixture validates its dependencies. The first pair of logs
exceeded the run estimate and is counted in the approved storage ceiling.
A 16 m vertical test request failed at 20261228T182340043677Z and
20261228T182357376414Z. The corrected test requests aligned 32 m slabs.
The combined planning and graphics run also hit 11,158,118,400 bytes
private commit and 4,248,862,720 GPU bytes. Keep that failure visible.
The runner now separates headless planning from rendering a prior archive.
The combined run exceeded the RAM gate of 6 GiB. Investigate planning with
the full game renderer before using this path in regular generation.

## Resume in the same checkout

Run from TerraForest with the [storage limits](../../../docs/DEVELOPMENT_RETENTION.md).
The private ABI build is c86ed8c766dc28f8b563 and the active fixture is
cb41154e3f0620bb713f. The native lab and unqualified integration changes
remain local. The read-only verifier needs the pinned receipts.

```powershell
py -3 -B addons/addon_places/tools/check.py
py -3 -B addons/addon_places/tools/compile_hollow_yew.py
py -3 -B tools/block_capacity/verify_yew_native.py
py -3 -B tools/block_capacity/yew_game.py --control
py -3 -B tools/block_capacity/yew_game.py --control
py -3 -B tools/block_capacity/yew_game.py --generate
py -3 -B tools/block_capacity/yew_game.py --generate
py -3 -B tools/block_capacity/yew_game.py --batch
py -3 -B tools/block_capacity/yew_game.py --isolated-render
py -3 -B tools/block_capacity/yew_check.py c86ed8c766dc28f8b563 reopen --prior 20261228T182326003246Z
py -3 -B tools/block_capacity/yew_check.py c86ed8c766dc28f8b563 replay-view --prior 20261228T182326003246Z
py -3 -B tools/block_capacity/yew_check.py c86ed8c766dc28f8b563 restore --prior 20261228T181722652987Z
```

Rebuild by hash with `py -3 -B tools/block_capacity/yew_build.py` only if
inputs changed. For a fresh measurement use the resulting key and modes
ordinary, baseline twice, region twice, island, survey and create. The save
mode refuses to overwrite an existing regional checkpoint. The original
installed writer is invoked with
`py -3 -B tools/run_godot_check.py hollow_yew_bench --headless --require "HOLLOW YEW PASS legacy"`.
Pass its receipt to the private check with `legacy --prior <receipt>`.

## Release decision

The [ordinary browser review](PLAY.md) continues these checks on 30 December
using the production debug and release library targets in private profiles.
The decision below records the earlier expedition stage.

Keep the runtime disabled and uncommitted. The current private expedition
passes the marker, centre and side crossings, stairs, six galleries,
pavement preservation and return after collision paging. A separate
process restored the archive. The next acceptance work includes player
review of the new banks, interacting with the gates and doors, damage
and repair on a populated route, ordinary creation and Last World,
addon switching, older saves and release binaries. Repeat on other
supported recipes, including island water and shore checks. The [two-way replay](#gameplay-cost-on-the-road) needs comparable clocks
and an explanation for the variable frame times. The separate generation
and rendering measurements leave the earlier combined memory failure
open. Recheck that peak with the same full loading path. Keep the native
grading improvement disabled until the performance and compatibility
requirements pass.
