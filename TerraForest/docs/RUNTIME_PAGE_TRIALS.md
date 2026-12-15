<!-- SPDX-License-Identifier: CC0-1.0 -->
# Can the renderer stop submitting hidden props?

15 December 2026 · [Runtime architecture](RUNTIME_FRAME_PLAN.md#3-reduce-work-created-by-a-moving-view) · [Earlier owner controls](RUNTIME_FRAME_TRIALS.md#what-submits-the-work-in-the-new-saved-view)

**There is avoidable submission work. Reusing the last image's visible
set is unsafe.** At both final views a turn of 0.1 radians exposed missing
pixels. Separate what the camera needs from what can cast a shadow. Retain
the original page whenever its coverage is uncertain.

## How much work reached a single image?

Use the current WorldModelPage nodes from the [native model horizon](../addons/structures/native/model_horizon.cpp).
Keep world geometry, resolution, materials, lighting, shadow quality,
simulation and physics intact through a 30-second Wild Forest sprint.
Only after movement, freeze at the actual final view and run two searches.

1. For the colour and depth passes, switch a group of in-frustum prop
   pages to shadows only. Keep the change only if every byte in the
   1080p final image matches the reference. Otherwise restore that group
   and subdivide it. Accumulate changes against one reference.
2. With those changes in place, test shadow submission across all eligible
   prop pages, including off-camera casters. Preserve visible geometry.
   A page that contributes neither way can be omitted in this view.

This uses expensive image readbacks to measure opportunity. It takes
seconds and has no role in the gameplay loop. The set depends on test
order, scene state and final pixel precision. A matching image cannot
prove correctness of depth, reflections, future views or interactions.

| View | Colour pages omitted / tested | Caster pages omitted / tested | Search time | Submissions removed, colour + further shadow | Primitives removed |
|---|---:|---:|---:|---:|---:|
| [Saved](../reports/checks/20261215T092858232314Z/run.json) | 147 / 160 | 441 / 442 | 4.243 s | 254 + 503 | 359,056 |
| [Apartments](../reports/checks/20261215T093122634644Z/run.json) | 59 / 79 | 137 / 140 | 4.040 s | 101 + 221 | 154,490 |

A page may occur in both columns or already have no draws in a pass.
Count actual engine draw deltas. They cover the entire scene and include
downstream effects. Only the successive deltas are additive.

| View and frozen configuration | Draws | CPU median ms | GPU median ms | Frame median / p95 / max ms |
|---|---:|---:|---:|---:|
| Saved, original | 4,929 | 5.091 | 5.015 | 7.538 / 9.331 / 11.252 |
| Saved, trimmed colour | 4,675 | 4.884 | 4.864 | 7.315 / 8.850 / 11.220 |
| Saved, trimmed both | 4,172 | 4.570 | 4.540 | 6.837 / 9.482 / 11.470 |
| Apartments, original | 2,362 | 3.175 | 6.037 | 6.803 / 8.657 / 9.250 |
| Apartments, trimmed colour | 2,261 | 2.956 | 5.579 | 6.423 / 7.711 / 8.932 |
| Apartments, trimmed both | 2,040 | 2.924 | 5.221 | 6.039 / 7.636 / 9.493 |

Every measurement uses 24 warm-up draws then 48 samples, in order
A B C C B A B C A A C B. Pool the four windows for each mode.
Report the middle-pair median and nearest-rank p95. All 24 timed windows
had stable counts and matched their original pixels. Counters behind the
engine CPU and device readings may lag. They overlap frame time.
The saved combined median improved in three of four triplets, and its
p95 and worst interval worsened overall. The apartment combined median
improved in all four, but its worst interval also worsened. Nearest 1 Hz
clock readings at window midpoints spanned 2,130–2,445 MHz and
1,980–2,160 MHz respectively. Withhold performance promotion.

Turn by +0.1 radians, move 0.5 m right, turn by −0.5 radians and return.
Each pose starts from the original transform. On both routes, both trimmed
variants failed the first turn and matched the other three samples. All
reference pairs matched after restoration. The [first attempt](../reports/checks/20261215T092502283095Z/run.json)
failed the return check even with identical counts. Retain that invalid
recording. Restore the exact local transform of the parented camera and
check both world transform and pixels on return.

## Predict from the editable world

The next two probes use the existing [opaque block material](../addons/structures/native/block_world.cpp)
and [publication check](../addons/structures/native/block_collision.cpp).
They do not register engine occluders or modify terrain and building
publication. Work on one frozen revision with identity block coordinates.
Accept only rectangular cross sections filled with full cubes (shape 1)
and ready at that revision. Other shapes, gaps, uncertain bounds and
untested pages retain their original passes. These are geometric
hypotheses. Occupancy and collision readiness alone cannot guarantee
visible, opaque, full-resolution geometry at all distances.

Enlarge object bounds by 5 cm. Bound all line segments from the object
box to a box 15 cm either side of the eye. Intersect this family with
successive grid midplanes on an axis separating both boxes. If the
object's near and far faces have signed coordinates N and F, and the eye
is at E ± P, any crossing at H has interpolation fraction between
`(H - N) / (E + P - N)` and `(H - F) / (E - P - F)`, where F ≤ N < H < E − P.
Use both fractions with the outer bounds on each transverse axis, add
2.5 cm and require complete coverage. This covers a range of eye positions
and is independent of yaw. Using a ray to the object's centre can miss
a visible corner. The diagnostic requires complete coverage for every
member before changing a whole page.

### Searching from each prop

The first variant probes up to 18 midplanes along the largest axis of
separation. Test camera and light paths independently. For a directional
source project all parallel rays towards the light. For finite sources
keep intersecting lights in scope and allow a 0.5 m range margin. There
was one active shadow light in each of these frozen checks. Apply the
same three timed modes as above. The decisions use geometry only.
Check references and both candidate states upon a +0.1 radian turn,
12 cm right movement, −0.5 turn, 12 cm left with a +0.6 turn, +1.5 turn
and the exact return. Retain every ordinary collision owner.

| Route | Tested placements | Covered / shaded placements | Whole pages eligible, camera / shadow | Preparation | Original → colour → both draws | Frame median original → both |
|---|---:|---:|---:|---:|---:|---:|
| [Saved](../reports/checks/20261215T093413451487Z/run.json) | 1,979 | 304 / 23 | 16 / 2 | 105.676 ms | 4,924 → 4,916 → 4,906 | 7.971 → 8.231 ms |
| [Apartments](../reports/checks/20261215T093640648411Z/run.json) | 1,909 | 395 / 4 | 9 / 1 | 88.134 ms | 2,347 → 2,344 → 2,340 | 6.283 → 6.178 ms |

All twelve view comparisons matched. The saved probe reached the
65,536-cell scratch limit during page 432 of 442. It discarded the
incomplete decision and kept the remaining pages. The apartment probe
visited all 140 pages and 58,824 cells. Preserve the cap. The saved p95
and worst intervals worsened from 11.700 / 16.321 to 11.955 / 17.246 ms.
The apartment maximum rose from 9.464 to 9.782 ms. Reject whole-world
per-placement scans on the draw path. Counting individual hidden objects
greatly overstates the achievable reduction in actual submissions.

### Searching from the camera

Start at the eye end of the same volume. Test the entire page box
first, on up to three axes. Reuse repeated rectangle answers for this
revision only. Test individual members of inconclusive multi-instance
pages in order, stopping at the first exposed member. Preserve all shadow
passes in both candidate states. Mode B here means whole-page coverage.
Mode C adds pages proven through their constituent boxes. Use the same
six views and post-route window order.

The [saved trial](../reports/checks/20261215T093902084266Z/run.json)
examined 442 pages. 99 entire boxes passed. Starting at the camera
needed 3,895 distinct cell lookups. Of 26,761 rectangle tests, 16,899
reused known answers. Whole-page checks took 21.241 ms. Refining 260
pages tested 434 placements before finding eight extra complete pages.
The combined preparation took 33.522 ms. Timing excludes that preparation.

| Saved | Draws | CPU median ms | GPU median ms | Frame median / p95 / max ms |
|---|---:|---:|---:|---:|
| Original | 4,916 | 6.343 | 5.142 | 9.535 / 13.958 / 17.316 |
| Whole page | 4,755 | 6.243 | 4.986 | 9.337 / 13.889 / 21.405 |
| Refined | 4,747 | 6.497 | 4.961 | 9.898 / 14.991 / 19.750 |

The whole-page median improved in all four triplets. The worst frame
regressed. All six views matched. Refinement cost 12.281 ms to save
another eight submissions and worsened median frame time. Preserve both
controls. Test native whole-page checks first.

The [apartment trial](../reports/checks/20261215T094200814438Z/run.json)
rejected all 140 pages for omission. The original and both candidate
sets were therefore identical. Counts were constant at 2,362 draws and
1,558,563 primitives, but the image in window 11 differed. Preserve the
failure, even though the six later reference pairs matched. No timing
comparison from this trial is admissible. A camera with no usable wall
must not pay a continuing high cost to discover the empty result.

### Native whole-page check

The local [native query](../addons/structures/native/block_world.cpp)
reads paired padded bounds for up to 1,024 pages. Cache a bounded cube
of 40³ cells around the eye, filling entries on demand. A query keeps
no state after it returns.
[Fourteen synthetic checks](../reports/checks/20261215T094601439554Z/run.json)
cover both directions, a visible corner, a page in front of the wall,
pending edits and removal, a partial block, invalid input and a
transformed world. Both engine and streamed occlusion remain disabled.

The [first saved check](../reports/checks/20261215T094617662230Z/run.json)
matched all sampled images yet 10 of 442 native decisions differed from
the script. That version returned visible for any cell outside its cache.
A ray at an oblique angle can meet the wall within 18 planes on one axis
while the intersection is over 20 cells away on a transverse axis.
The [new synthetic case](../reports/checks/20261215T094837586174Z/run.json)
reproduced the omission even though the entire beam intersected a solid
wall. Retain the local-only control. For cells outside the cache query
the block owner directly without growing the cache.

Evaluate the native array 64 times on the same prepared bounds and compare
every bit with the independent script calculation once per view set.
Use the same frozen windows. A is original. B retains the mask. C additionally
recomputes and checks the mask on every measured draw. Both B and C keep
all shadow submissions. Gather bounds and apply the mask outside these
windows and charge them separately. Include the timing of the C query in
wall time. A viewer crossing the box boundary needs a new valid mask.
No live caching or rendering flag is enabled.

The [updated synthetic replay](../reports/checks/20261215T094955633397Z/run.json)
passed 17 checks. It verifies both the earlier miss and the corrected
answer. In the [repeated saved view](../reports/checks/20261215T095009993938Z/run.json)
the limited cache still differed on 10 pages. The corrected native path
matched all 442 reference decisions and all six view comparisons. It
classified 101 pages as hidden at the centre, eliminating 164 draws and
91,136 primitives. The six views saved 164, 164, 146, 164, 17 and 164
draws. View-dependent savings vary even when the mask is identical.

| Saved | Draws | CPU median ms | GPU median ms | Frame median / p95 / max ms |
|---|---:|---:|---:|---:|
| Original | 4,922 | 5.276 | 5.119 | 7.822 / 10.441 / 13.368 |
| Retained | 4,758 | 5.099 | 5.063 | 7.610 / 8.931 / 10.550 |
| Recalculate each draw | 4,758 | 5.268 | 4.967 | 8.691 / 11.455 / 14.105 |

**Keep the native implementation. Reject per-draw recomputation.**
The script reference took 11.538 ms. Native median / p95 / maximum over
64 calls were 0.615 / 0.718 / 0.778 ms. The retained median improved in
each triplet, by 0.087, 0.003, 1.620 and 0.105 ms respectively. The
variation matters. The 0.212 ms pooled median difference is a screening
estimate. If it held, query cost alone would require about three draws
of reuse. Gathering bounds once (0.546 ms) and applying once (0.115 ms)
raise this to seven draws before any invalidation, restoration or queue
cost. The renderer cannot afford to rediscover its resident pages on
each move.

The [apartment check](../reports/checks/20261215T095221510514Z/run.json)
matched all 140 decisions, including the empty mask. Window 10, an
original window, differed from the reference. All counts and six nearby
image pairs were stable. The run is invalid. No frame gain is claimed.

The [untouched control](../reports/checks/20261215T095533547826Z/run.json)
kept the camera, block revision, 2,360 draws and 1,557,918 primitives
constant. All 180 full images taken eight draws apart matched the first.
The [native repeat with pixel difference logging](../reports/checks/20261215T095739137334Z/run.json)
matched all 140 decisions, all 12 window endpoints and six nearby
comparisons. No page was eligible. At 2,348 draws in all three modes,
frame medians were 6.439, 6.420 and 6.622 ms. The query median was
0.338 ms and p95 was 0.354 ms. Skip ongoing work for regions with no
eligible coverage. The two earlier failures remain unexplained. Since
the camera positions and workloads differ slightly, the new captures
cannot establish why the earlier references changed.

### Would the result last long enough?

**Reject a single small box for the whole mask while sprinting.** Use
the native saved run and the valid apartment repeat. Place an axis-aligned
box at the first recorded player position. Start a new box at the first
position outside any of its three limits. Count every draw, including
the last incomplete period. This is a movement proxy. The recorder samples
the player's position, so head motion, camera interpolation, page changes
and edit invalidation are missing. Only ±0.15 m was tested for actual
coverage. A wider box needs its own visibility and cost checks.

| Route | Half extent m | Refreshes | Mean draws per box | Boxes lasting one draw | Boxes reaching seven draws |
|---|---:|---:|---:|---:|---:|
| Saved | 0.15 | 1,727 | 1.08 | 1,593 | 0 |
| Saved | 0.30 | 881 | 2.11 | 39 | 0 |
| Saved | 0.60 | 442 | 4.21 | 0 | 3 |
| Apartments | 0.15 | 897 | 3.44 | 7 | 2 |
| Apartments | 0.30 | 596 | 5.17 | 0 | 49 |
| Apartments | 0.60 | 296 | 10.42 | 1 | 276 |

Use the analyzer's `player_position_proxy` field. Even ignoring gathering
and application, 1,727 refreshes at 615 µs would cost 1.062 s over the
saved route. Applying the same 211.5 µs median benefit to **every**
one of 1,862 draws would recover 0.394 s. Neither rate is a measured
moving result. The gap justifies testing a different granularity.

### Next implementation boundary

Keep one native table of padded bounds maintained at page upload, masked
door edits, transform changes and removal. Attach a generation number to
each slot. Keep rendered geometry, casting, collision and interaction
ownership separate. Admit only stable opaque, non-deforming coverage
known to be published for that pass. Keep every caster in scope while
testing camera coverage. Full-page positives are the first target.

For each covered page, retain the blocking rectangle and the eye volume
for which its edges still enclose the page. A close wall can give a
wide volume for one page and almost no margin for another. Index
expirations by volume boundary and invalidations by block chunk.
Revisit only the pages that can have changed, instead of expiring the
whole set on a small movement. Use a bounded immutable snapshot of
nearby block occupancy. Produce a sparse set of changed page IDs.
Never call live scene methods in a worker. Before using a result, confirm
the camera is in the volume and check block publication, page generation,
mesh bounds and camera configuration. On invalidation, restore affected
pages before the next draw. Use the original path throughout if a
teleport, near-plane change, secondary view or edit cannot be covered.
Enlarging the eye volume can reduce useful coverage. First measure
lifetime and useful submissions on the recorded moving camera path.
Count rejected results, transitions, queries and fallbacks. Reject a
scheme that defers required presentation or merely moves the spike.
The [moving camera follow-up](RUNTIME_CAMERA_REPLAY.md) tried a cheaper
alternative first. It rechecked remembered planes and looked for new
ones with a limit per draw. Preserve the faster lookup. It failed to
produce a net saving on the saved sequence.

## Moving work and acceptance

All captures used save `7ea99014b9fe`. Within each pair, match the runtime
identity and the 1080p Forward+ configuration. The model page tests start
**after** movement. Their route timings describe the ordinary workload
with diagnostic observers on this laptop. Do not compare a frozen result
with gameplay, or assign changes between routes to the late experiments.

| Probe | Runtime | Route | Frames | Mean / slowest 60 FPS | Late at 61 | Over reserve | GPU MHz range | Private / GPU GiB |
|---|---|---|---:|---:|---:|---:|---:|---:|
| Image | `d33a5c62fcd3` | Saved | 1,863 | 62.01 / 49.58 | 652 | 1,710 | 2,250–2,535 | 4.41 / 1.65 |
| Image | `d33a5c62fcd3` | Apartments | 2,932 | 97.58 / 53.77 | 149 | 476 | 2,040–2,520 | 4.34 / 1.40 |
| Prop | `ea5f704884d6` | Saved | 1,670 | 55.52 / 44.30 | 952 | 1,597 | 2,205–2,520 | 4.53 / 1.65 |
| Prop | `ea5f704884d6` | Apartments | 3,070 | 102.23 / 73.18 | 112 | 386 | 1,965–2,520 | 4.33 / 1.40 |
| Camera | `06998597996c` | Saved | 1,525 | 50.72 / 37.45 | 1,093 | 1,500 | 1,920–2,535 | 4.53 / 1.65 |
| Native | `232da65db5c0` | Saved | 1,862 | 61.94 / 48.66 | 669 | 1,714 | 1,950–2,535 | 4.41 / 1.65 |
| Native with difference logging | `1ff3c0155b9f` | Apartments | 3,084 | 102.69 / 65.07 | 118 | 403 | 1,980–2,520 | 4.47 / 1.65 |

Preserve the private memory warnings, clock spread and invalid attempts.
Use the image pair for a deliberately optimistic sensitivity check on
the actual interval records. Replacing `frame_ms` with
`frame_ms - min(1, draw_ms)` still leaves 422 / 111 misses at 61 and
1,750 / 1,139 over 10 ms in saved / apartment order. Replacing it with
`frame_ms - max(0, draw_ms - 5)` leaves 99 / 53 misses at 61. Even
removing the whole draw interval leaves 16 / 11. This holds all other
work fixed and cannot predict later catch-up or a different frame rate.
Keep [simulation costs](RUNTIME_TICK_TRIALS.md) and draw scheduling
in scope together.

## Reproduce

From TerraForest with the retained local probes. Use the existing
[build and capture allowances](DEVELOPMENT_RETENTION.md). Check the
canonical structures build by hash before rebuilding. Only the native
mode and synthetic fixture need the new query. Earlier captures have
a different harness and use the preceding structures binary.

Rebuild with the following two commands only when the signature changed.
The build receipt for the corrected 0BSD query records a library hash starting with
`867067d67cba`. The first trial used `321052465a4c` and the preceding
build was `c2bea9fab6e6`.

```powershell
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from development_storage import admit; admit(report_bytes=524288,scratch_bytes=67108864,world_bytes=0)"
if ($LASTEXITCODE -eq 0) { py -3 -B tools/build_native.py --addon structures --target template_debug }
```

```powershell
py -3 -B tools/run_godot_check.py static_placements --headless --timeout 120 --require PAGE_BEAM_CHECKS -- --page-beam-proof
$walk = @('--source','Wild_Forest','--seconds','30','--pacing','uncapped','--sprint-jump','--sample-clocks','--wait-idle')
foreach ($trial in '--page-contributions','--page-barriers','--page-eye','--page-native') {
    py -3 -B tools/run_walking_lab.py @walk --start saved $trial
    py -3 -B tools/run_walking_lab.py @walk --start flats --building-front $trial
}
py -3 -B tools/run_walking_lab.py @walk --start flats --building-front --page-reference
py -3 -B tools/analyze_frame_budget.py reports/checks/20261215T092858232314Z | ConvertFrom-Json | ForEach-Object { $_.page_passes }
```

The analyzer checks the full movement gate, every frozen sample, window
boundaries, counts, pixels and restoration. Check `method` and `modes`
for the meaning of each window. The image trial records transfer failures
separately. A valid diagnostic with no capacity pass exits 2. Invalid
runs exit 1. Retain all runs. The [project delivery checks](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
still apply before any performance implementation or binary can be
committed, enabled or submitted.

The [archived source check](../reports/project_script_compilation/93db898fc17921bdc6e082c5a3633d32a42704cdf8db06942a55de57df78eaa0/summary.archive.json)
compiled 1,946 managed scripts with stable inputs. The [town sign
check](../reports/checks/20261215T100057103685Z/run.json) passed 28 checks.
The canonical debug DLL matched the local build signature. Keep the
query, tests, switches and binary local. The committed offline analysis
can inspect the retained receipts without changing how the game runs.

Original AI-assisted analysis of TerraForest code and local checks.
No new assets or external dependencies.
