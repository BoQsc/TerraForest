# Manual desert-prop beach review

This is a temporary test of the existing R6c deadwood, R3 rock and R2b shrub on
Amber Pines' actual island coastline. It does not create a desert biome, enable
automatic scatter, install an addon, modify a saved world, or qualify production
reachability. Existing textures, native runtime and asset definitions are unchanged.

## Reproduce

Run `python tools/review_desert_beach.py` from the project directory with the
existing Godot executable available and `Amber_Pines` present in My worlds.
The launcher renders on an isolated non-input desktop, waits for other Godot
work, hashes code/native inputs and existing save files before/after, and retains
receipts under `reports/desert_beach/`. It admits 2 MiB reports and zero scratch,
world copies or exports; two Ready runs remain ordinary ready evidence and older
owned evidence is verified before cold archival. Failed attempts remain visible.
The previously approved task allowance is process-local, not a raised default.

## Placement and comparison

`tests/desert_beach.gd` loads the real game through its read-only temporary-world
path with derived-cache writing disabled. The upper-beach anchor is near
(72, 41.02, 1008), sea level 40. Two deadwood pieces sit nearest the water;
three partly buried rocks and four shrubs sit farther inland. Deadwood and rock
orient to the actual terrain normal; shrubs stay upright. These are nine
explicit authored offsets. Test-only terrain rays survey five support points
per footprint and reject more than 0.35 m of variation. This is not a procedural
candidate loop or a new runtime population API. The existing native model
provider owns three shared collections and their one-core colliders.

Both states use the same camera, ordinary terrain/water/vegetation, full 1920x1080
viewport and running game scene. Five alternating empty/prop pairs sample 120
frames per state after settling, with vsync disabled and no FPS cap. The empty
control retains prepared, empty collections, so this measures resident-placement
cost rather than package activation or cold loading. Captures happen afterward.
The dedicated review camera does not substitute for a streamed travel route.

Native core rays verify all nine colliders. One two-second production-player
walk crosses the deadwood strip and checks progress and floor support. This does
not qualify every rock approach, slope, vehicle interaction or dense population.
Save hashes and the runtime read-only flag are checked; no new world is written.

## Remaining acceptance gates

Human visual approval, longer representative travel, dense-field performance,
fresh-process install/absent/reinstall behavior and bounded native placement
remain required before automatic scatter. Full-world no-loss is not inferred
from this stationary scene or from a sample in which props happen to be faster.
Uncontrolled driver clocks, temperature, OS load and live scene variation remain
limitations. Evidence and observed visual defects belong in the linked
[desert review issue](../issues/desert-content-review/README.md).

The first attempt `1796220451755072000` passed its engine checks and preserved
the source save, but failed evidence admission validation: JPEGs exceeded the
declared per-image bound. Those failed outputs remain retained. Capture encoding
now checks a 384 KiB per-image ceiling in memory before writing, reducing JPEG
quality when needed while retaining full resolution. No storage limit was raised.

The second attempt `1796220662621853100` passed engine checks, bounded captures
and save equality, but was rejected because shared `demo/world.gd` and
`addons/tf_authoring/building_pack.gd` changed during the run. Its timing is not
accepted. No conflicting edits were reverted and no other processes were stopped.

The third attempt `1796220841016494500` was Ready with stable inputs and no
observed competing engine. Low-angle visual inspection nevertheless exposed
upright deadwood on sloping sand and the airborne test observer in the reverse
view. It is retained as a rejected placement comparison. The final placement
uses terrain-normal orientation for wood/rock and a grounded observer; asset
meshes/materials remain unchanged.

## Final rendered review

[Receipt](../reports/desert_beach/1796221224817392400/receipt.json) is Ready;
inputs and existing source-save files are unchanged, with zero observed competing
engines. All four captures were inspected. The slope-aligned wood follows the
sand; rocks sit partly embedded and shrubs remain upright. The repeated identical
wood shapes and simplified fracture edges remain visible. Existing close grass
partly occludes the low inland view; it was retained, not disabled for the review.
This is engineering inspection, not maintainer art approval or final distribution.

![Nine manual beach props](../reports/desert_beach/1796221224817392400/beach_after.jpg)

[Matched empty beach](../reports/desert_beach/1796221224817392400/beach_before.jpg),
[deadwood contact](../reports/desert_beach/1796221224817392400/beach_deadwood.jpg),
[inland low view](../reports/desert_beach/1796221224817392400/beach_inland.jpg).

## Final collision and traversal check

All nine native cores are resident, with nine bodies and no deferred instances.
The production player crossed from (72, 41.074, 1011) to approximately
(71.998, 40.927, 1000), remaining grounded. This covers one 11 m forward route
through the deadwood strip, not independent traversals of every rock and shrub.
Footprint height ranges are 0.079–0.249 m before normal-aligned placement; terrain
was not flattened. Props occupy 432 resident transform bytes. Automatic scatter
is still disabled, and teardown explicitly reports that the temporary save is
skipped. All original asset files remain byte-identical to their prior revisions.

## Final performance measurements

1,200 timed frames: five paired windows, 120 frames per state per pair. Values
are milliseconds; percentiles use sorted samples at floor((n-1)*quantile).

| State | Median | p95 | p99 | Worst | GPU median | Draw median |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Empty beach | 8.365 | 10.337 | 12.582 | 15.299 | 6.302 | 3185 |
| Nine props | 8.655 | 10.567 | 13.729 | 20.619 | 6.317 | 3198 |

Across five paired window medians, prop-minus-empty cadence averages +0.1743 ms
with a 95% Student-t interval [-0.3080, +0.6566]; GPU averages +0.0670 ms,
interval [-0.0917, +0.2257]. Intervals use t(4)=2.776. No-loss remains
inconclusive. The 20.619 ms prop-on worst exceeds both 60 FPS and the earlier
61 FPS frame budgets; this is not a universal frame-time pass. No significance
claim is made for a single worst frame or for the pooled medians.

Whole-process peaks: 4283.05 MiB private commit, 2520.60 MiB working set and
1695.48 MiB dedicated GPU. Private commit crosses the provisional 4096 MiB RAM
warning, below the 6144 MiB limit. These include the loaded island, startup and
both states; they do not measure incremental prop memory. Telemetry was complete.
The final report uses 1,565,352 bytes, within its 2 MiB admission. Same-scene pairs
exclude cold activation/preparation, screenshot encoding and the walking test;
long travel, warm/cold repetitions and whole-world memory attribution remain open.
