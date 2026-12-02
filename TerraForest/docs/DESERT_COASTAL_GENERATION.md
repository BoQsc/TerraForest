# Native coastal prop generation

## 0.4.2 coverage correction — scoped verification passed

## Final 0.4.2 coverage and rendered review — 2026-12-02

Automatic placement remains enabled for new-world generation. The unchanged
assets now repeat along all four tested Amber Pines shores: 446 props (93 shrubs,
128 deadwood, 225 rocks), below the existing 512 cap. All 432 audited stations
are within 27 m alongshore of a prop. The largest alongshore prop gap drops from
317 m to 58.41 m. This is one seed's straight-shore audit, excluding corners;
it does not establish every recipe's visual acceptance.

| Shore | Props | Stations within 48 m | Worst station distance | Largest prop gap |
| --- | ---: | ---: | ---: | ---: |
| North | 110 | 108/108 | 23.05 m | 54.83 m |
| East | 112 | 108/108 | 23.00 m | 56.84 m |
| South | 114 | 108/108 | 26.26 m | 58.41 m |
| West | 110 | 108/108 | 23.97 m | 54.35 m |

Final [review receipt](../reports/desert_beach/1796248062424374800/receipt.json)
is Ready, with unchanged input/save hashes, no sampled contention and no errors.
All four unretouched game captures were inspected: repeated wood, rocks and
shrubs are visible on exposed sand. The test observer stands behind the camera.
[North](../reports/desert_beach/1796248062424374800/beach_north.jpg),
[east](../reports/desert_beach/1796248062424374800/beach_east.jpg),
[south](../reports/desert_beach/1796248062424374800/beach_south.jpg), and
[west](../reports/desert_beach/1796248062424374800/beach_west.jpg).
The preceding successful review `1796247835845884600` retains the same population
and coverage; earlier failed coverage evidence is preserved below.

### Native and save checks

[Native receipt](../reports/desert_coastal/1796247803282781800/receipt.json):
11 coastal and 94 legacy assertions pass, including pending archived exclusions
and unavailable data failing closed. Both native debug/release binaries match
current source fingerprints. The actual provider produces exact live/frozen
saved snapshots, and an 11 m production-controller crossing stays grounded.
Existing saved populations are not backfilled. Meshes, textures/options, stable
IDs and the existing simplified collider policy are unchanged.

### Performance measurements

The final run samples 600 frames per state in grouped settled windows:

| State | Median frame | p95 frame | p99 frame | Worst frame | Median GPU | Median draws |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Empty | 7.424 ms | 11.072 ms | 12.347 ms | 23.342 ms | 5.278 ms | 2139 |
| Props | 6.121 ms | 9.257 ms | 11.254 ms | 16.126 ms | 5.103 ms | 2151 |

These descriptive results do not prove a speedup or zero loss: temporal order,
live actors and vegetation differ between grouped windows. The earlier CPU-tail
regression therefore remains open until matched, repeated/interleaved controls
and full travel pass. The prop view has 47 resident instances, 43 native batches,
and 8 nearby bodies/shapes; no pending batches or budget deferrals at the sample.
Native process p95 is 2 microseconds in both states. Live generation wall time
is 22,384 ms (mostly async terrain waits); frozen generation is 225.115 ms.
Exact exclusion waits total 19.320 ms live / 1.993 ms frozen. These are generation
costs, not per-frame scatter. Whole-process peaks are 4,443,213,824 private bytes,
2,591,969,280 working-set bytes and 1,768,726,528 dedicated GPU bytes; private
memory still exceeds the provisional warning, and is not isolated prop cost.
The report occupies 1,858,078 bytes within its 2 MiB forecast.

### Remaining acceptance

Human distribution/asset acceptance, complete Generate-to-play and fresh-process
restore, other seeds/coast recipes, whole-world travel and controlled no-loss
qualification remain open. Resume those checks in the next world-generation
qualification window with matched actor state and cold/warm memory attribution.
Standalone ZIP relocation/absent/reinstall also still requires the separate
packaging gate. This scoped coverage fix does not close those milestones.

The prior 269-prop fixture still leaves alongshore gaps up to 317 m on the west
and 209 m on the south. The richest-group photograph did not establish sufficient
coverage. Version 0.4.2 spends the same maximum 64 candidates per tile on coastal
strata: two-member groups at jittered 32 m alongshore intervals, shared between
both shores in corner tiles. Early admissions are spatially spread before the
unchanged 16-per-tile / 512-world caps fill. Wider coast recipes reserve a share
for every coastal tile, preventing the global cap from starving later shores.
Within a tile, each supported alongshore stratum receives one member before
second/third members; radial retries cannot fill the cap in one short stretch.
Terrain support, slope, exclusions,
physical normals, mesh/texture resources, native streaming and saves are unchanged.

The read-only Amber Pines audit checks 108 stations on each straight shore,
144..1856 m every 16 m. Each side must have at least 90% of stations within 48 m
alongshore of a prop, and none farther than 80 m. This measures distribution;
it is not a visibility guarantee or approval of excluded corners/other recipes.
Four midpoint views replace the single-group review in `--coverage-review` mode.
The first retry `reports/desert_beach/1796245502383817900/` is rejected: 440 props
gave 100%/100%/100%/95.4% proximity coverage, but one western station remained
82.85 m away (over the 80 m gate). The admission-order retry
`1796247038065438200` improved other shores but left the same western gap.
Diagnostic `1796247403484627400` retains four images and exact transect heights:
all seven sampled beach footprints at z=272..416 falsely appeared occupied to
the conservative block query because surrounding 64 m regions were unloaded.
The western image shows empty sand beside the existing town, not a terrain gap.

The coastal pass now reuses the host's existing native exact exclusion query and
archive cache. It preflights at most 64 candidate boxes per tile, yields for
pending pages, fails closed on unavailable data, and rechecks actual occupancy
before insertion. No distant scene activation, new cache allocation, per-object
GDScript generation, structure-query ABI change or per-frame scatter was added.
The shared 32 MiB / two-pending-read cache limits are unchanged. The legacy outdoor
path retains its exact existing behavior. Two final rendered/coverage reviews
pass; the prior CPU frame-tail regression remains an open qualification gate.

The original +4 MiB report allowance no longer admitted a build check after
shared report growth. On 2026-12-02 the maintainer explicitly approved a bounded
32 MiB task-scoped report allowance for this coverage verification. Use it only
in the launching process, retain the earlier +2 MiB archive allowance, and keep
shared defaults unchanged. Forecasts remain 128 KiB report / 16 MiB incremental
scratch for builds, 512 KiB for native checks and 2 MiB for four rendered images
and telemetry. Subsequent shared growth again refused admission. Verified cold
retention recovered 5,271,609 bytes from 78 completed, passing November check log
pairs, retaining two ready runs per script family and all pins/failures. Exact
originals reconstruct from each check folder's `desert_coverage_logs.archive.json`;
run receipts remain ready. No limit was widened again. No save copy, export or new world is allocated.

## Historical 0.4.1 result

The new [generated beach view](../reports/desert_beach/1796227424116733000/beach_inland.jpg)
visibly contains two deadwood pieces, three rocks and one dry shrub on exposed
sand. The island fixture contains 269 props total (65 shrubs, 71 wood, 133 rock),
in local groups. All four final captures were inspected; earlier sparse, woodland
and masked-normal drafts below are rejected comparisons. Human approval of the
whole distribution remains open.

The decisive missing support was separation of physical terrain normals from
command 17's ecological vegetation mask. That API intentionally zeros normals
on bare beaches. The coastal job now derives actual physical normals from six
native interpolated-density probes per candidate, before slope and support checks.
Existing grass/tree behavior and the core query format remain unchanged. No
per-object GDScript generation or per-frame scatter scan was added.

## 0.4.1 visibility correction

The maintainer rejected the 0.4.0 images: 44 isolated props across the island
were too sparse to read as beach content, and the captures barely showed them.
0.4.1 proposes occasional local groups rather than single isolated objects.
All existing support, slope, water, road/tree/object exclusions and the 512 cap
remain. Each member still has to pass its own support checks; groups do not force
bad placements. Existing saved populations remain intact without regeneration.

The fixture selects an actual generated group around deadwood, requires all
three types within 12 m, frames its centroid from two directions, and walks along
the local coast tangent. Earlier screenshots and measurements below are retained
historical evidence, not acceptance of the rejected sparse distribution.

The desert pack is promoted to `addons/addon_desert_content/` as version 0.4.1.
It retains all three stable model/state identities and original texture choices.
The offline authoring source and source PNG provenance stay in
`authoring/desert_content/`. No mesh is generated during gameplay. Resources move
once; they are not duplicated into a second package.

## Generation and loading

The normal new-world `NativeOutdoorGeneration` publication seam invokes active
`world.beach` providers. The bundled desert provider submits one native job,
then yields while it advances. GDScript does not evaluate candidates or insert
individual objects. This hook runs at world creation, not ordinary load, and
model instances remain in the existing native package save sections. Existing
saves keep their current population, including absent-pack retained records.
Disabling/reinstalling the pack uses the existing package lifecycle.

Candidate and footprint decisions are compiled native code. Each 256 m coastal
tile proposes at most 64 candidates in jittered 32 m alongshore strata, using
wood/rock and rock/shrub pairs across bounded radial attempts. Corner tiles share
the allocation between their adjoining shores. The 28 legacy / 48 wider-coast
tiles stay below the existing 4096-candidate bound (at most 3072 for these recipes).
Surface requests remain <=64 points. Admission gives each supported stratum one
member before second/third members, capped at 16 per tile. The unchanged world
cap of 512 is reserved across coastal tiles so earlier tiles cannot starve later
shores. Active collision/render budgets are unchanged. Candidates keep original
scale and share three meshes/materials.

Only surrounding-ocean island recipes (19,21,23,25,27,29,31,33,35–38) participate.
Only terrain 0.3–2.0 m above sea level 40 and normal.y >= 0.96 is eligible.
Shrubs start 0.8 m above sea level. At least one authoritative terrain sample
24 m away must lie below 39.8 m. This coastal mask does not depend on whether
implicit ocean water cells are currently resident. Wood and rocks align to the
surface normal, with 0.025/0.06 m burial; shrubs remain upright. Nine transformed
footprint points each test solid terrain below and clear air above. Existing road,
protected-location/spawn, tree, block/model and vehicle exclusions apply.
Failed/unavailable support is refused, not guessed. There is no per-frame
scatter processing; ordinary native model streaming owns placed content.

## Verification

The standalone lifecycle check passes 49 assertions after relocation, including
native pose parity, core/cavity collision, exact restore and absent/reinstall.
`tools/review_desert_beach.py --scatter` exercises the bundled provider in the
actual read-only Amber Pines host. It checks ordinary loading adds no new props,
generation caps, repeated-seed exact native snapshots, images and paired scene
costs. The source save is hashed before/after. Tests do not write a new world.

The first automatic run `1796222175312792100` completed but placed zero props;
that is failed evidence. The first coastal filter queried resident water, which
cannot identify implicit surrounding ocean reliably. Authoritative terrain
samples replace that filter. Rejection counters are retained in the native report
(surface/slope/wet, height band, shrub band, coast, exclusions, admitted support).

Full new-world generation/publication and fresh-process restoration remain
separate evidence requirements. Human visual acceptance, long travel, density
stress and a demonstrated no-performance-loss bound are not inferred from a
small stationary scene. No result is represented as universal zero overhead.

The second automatic attempt `1796222467828984300` correctly refused an
oversized terrain surface request and timed out without publishing. Native
requests now split at the existing 64-sample API limit; that limit is unchanged.

The subsequent validation failure `1796222873170263000` and diagnostic run
`1796223049692573200` exposed probes outside command 17's [2,1998) x/z bounds.
Centers now remain at least 18 m from the world edge, retaining their 16 m coast
probes. The request size and native terrain bounds remain unchanged.

## Native and legacy regression

Both debug and release builds pass. Receipt
`reports/desert_coastal/1796223393740196000/receipt.json` passes three coastal
assertions and all 94 existing outdoor-generation assertions. The analytic
coastal fixture enforces <=64 samples per surface request, valid world bounds,
terrain-density support, positive population and the 512-instance cap. Existing
legacy RNG proposals, exact native placement bytes and rejection behavior pass.
The relocated pack also passed its 49 lifecycle assertions in receipt
`reports/desert_content/1796222108892050300/receipt.json`.

The first deterministic 44-instance run `1796223512891288800` passed its engine
assertions, but visual inspection rejected its loading-room captures and timing:
authoritative population changes invalidated world coverage. That run does not
qualify beach appearance or performance, and skipped walking is not a pass.
The fixture now waits for playable readiness at the actual generated destination,
requires walk-route terrain, and measures grouped settled populations. Those
windows are not interleaved/randomized; temporal bias remains explicit.

The frozen new-world path now splits the same authoritative surface queries at
64 samples too, without raising the core API limit. Final qualification compares
its exact saved instance bytes with the live-worker path, using the same seed
and empty native snapshots. This protects the actual world-creation path rather
than only the rendered inspection path.

## Final automatic placement and rendered review

[Final receipt](../reports/desert_beach/1796223871272916200/receipt.json) is Ready,
with stable measured inputs, zero competing engines observed, no engine/test
errors and exact original-save hashes. The ordinary bundled host activated the
pack. The normal outdoor-generation bridge produced 44 props: 13 shrubs,
16 deadwood pieces and 15 rocks. Exact native instance snapshots match between
the live worker and frozen world-creation paths after resetting empty snapshots.
The frozen pass took 116.777 ms; the live bridge took 27.891 s under active scene
streaming/worker scheduling. These are one fixture's timings, not guaranteed
whole-generation startup costs. The production hook already uses frozen terrain
when offline generation owns it; no scatter work runs per gameplay frame.

![Automatically placed coastal deadwood](../reports/desert_beach/1796223871272916200/beach_deadwood.jpg)

[Empty same view](../reports/desert_beach/1796223871272916200/beach_before.jpg),
[populated same view](../reports/desert_beach/1796223871272916200/beach_after.jpg),
[inland/reverse](../reports/desert_beach/1796223871272916200/beach_inland.jpg).
All four were inspected. The view is the wooded upper coastal margin, rather
than an arranged nine-object showcase. The wood follows local sand support;
existing plants/trees remain, and the accepted source meshes are unchanged.
The low inland view is partly occluded by existing vegetation. This is one
representative generated destination, not inspection of every island placement
or human visual acceptance of the full distribution.

## Final traversal and save check

The production player crossed approximately 11 m, from
(77.008,42.838,1267.198) to (77.006,42.489,1256.199), remaining grounded. Missing
walk-route terrain is now an explicit failure, never a skipped pass. At the
measured destination, native streaming admitted four render instances and one
nearby physics body, within unchanged budgets. Distant records remain saved
native data; the fixture does not instantiate 44 scene scripts or active bodies.
Core/cavity and absent/reinstall checks remain covered by the lifecycle suite.
This does not qualify every slope, vehicle contact or long shoreline traversal.

## Final performance measurements

1,200 timed frames at 1920x1080, Forward+, uncapped and vsync off. Five empty
windows precede five populated windows; world coverage must settle before each
population is measured. Readback and the player walk are outside timing.

| State | Median ms | p95 ms | p99 ms | Worst ms | GPU median ms | Draw median |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Empty population | 9.937 | 14.725 | 17.055 | 20.085 | 7.571 | 3461 |
| Automatic population | 9.686 | 12.155 | 14.135 | 15.854 | 7.718 | 3507 |

Pooled GPU median increases by 0.147 ms. Temporal bias, live scene activity,
driver clocks and OS load prevent attributing the cadence decrease to the pack.
No no-loss/significance claim is made from grouped windows. The baseline worst
exceeds 60 FPS; populated worst is below 16.667 ms in this short run. Broader
world/travel performance remains open. Geometry and texture rendering still use
the existing native path; added visible content has measurable render work.

Whole-process peaks were 4301.64 MiB private commit, 2540.72 MiB working set and
1687.03 MiB dedicated GPU. The provisional 4096 MiB private-memory warning remains;
these include startup and the whole world, not incremental prop memory. The
1,654,758-byte report fits 2 MiB. Existing +4 MiB report/+2 MiB archive task
allowances were reused locally. Native builds reused their existing incremental
cache (16 MiB planned scratch, 128 KiB report forecast), with debug/release
outputs retained through the ordinary build lifecycle. No new saved world,
worktree, export or source copy was allocated.

## Remaining production evidence

The new-world hook is wired and exercised through its actual bridge on an
existing read-only world. A complete new Generate-to-play publication and
fresh-process restored generated island, distribution-wide visual approval,
long travel and cold/warm memory attribution remain open. Return to these gates
on the next approved world-generation qualification window. Existing retained
save tests prove the model-state seam, not that entire end-to-end milestone.
Installable archive relocation/absent/reinstall at a real downloaded destination
also remains a separate packaging gate. Bundled resource paths are currently the
canonical project paths; do not advertise a downloadable standalone ZIP yet.

Final lifecycle repeat `reports/desert_content/1796224162203031000/receipt.json`
passes all 49 checks with the final native binaries. After qualification, text
cleanup restored inherited line endings and equivalent manifest formatting;
logical scripts, geometry, textures and native binary bytes were unchanged.

0.4.1 draft `1796224700921136400` passed functional checks but is visually
rejected: the selected four-member group was in an inland lowland, not on sand
by the ocean. Height and a wet neighbor alone were insufficient. The corrected
pass restricts candidates to the existing surrounding-ocean terrain margin
(140 m from the world edge for legacy island recipes, 300 m for rounded 37/38
coasts), then checks the authoritative nearby below-sea-level surface. The
24 m probes admit the upper beach for shrubs without admitting inland lakes.
Centers preserve the core sampler's strict [2,1998) probe bounds. Camera angles
follow the local downslope direction to view the group from the water side.

The subsequent draft `1796225422367846500` reached the ocean margin but still
put the selected group in canopy shade at the wooded upper edge. Its captures
are not accepted as the requested readable beach review. The eligible dry-sand
band is now 40.3–42.0 m, with shrub roots >=40.8 m. A closer camera shows the
existing asset scale. The fixture shields its observer from combat through the
existing developer permission and hides inventory UI during image readback;
normal gameplay/lighting/assets are unchanged. Timings retain the regular HUD
and live scene simulation, with the same protected observer in both populations.

## Final 0.4.1 engineering and visual evidence

[Render receipt](../reports/desert_beach/1796227424116733000/receipt.json) is Ready,
with unchanged measured inputs, zero observed competing engines and no test errors.
[Native regression receipt](../reports/desert_coastal/1796227385458477100/receipt.json)
passes 4 coastal and 94 legacy assertions. The coastal fixture now deliberately
returns zero ecological normals over valid ground; native density normals still
admit supported props. Inland low terrain remains rejected. Debug and release
builds pass. Geometry, prepared textures, collision policy, saved IDs and native
model renderer are unchanged.

Candidate groups retain the 4096 proposal/512 placed caps. Up to three bounded
shoreline refinements resample between observed high/low terrain values, with
final displacement <=20 m from the seed. Every moved member gets fresh physical
normal, slope, coastal-band, water, footprint and overlap validation. Final points
stay inside the ocean margin with a 1 m inset. Surface requests remain <=64;
physical normals use six density samples per candidate (<=384 per tile). The
coarse survey may repeat up to three times; the extra work is generation-only.

The live and frozen native paths produce exact identical instance snapshots.
Frozen generation took 388.407 ms; the live bridge took 15.351 s under ordinary
worker scheduling. One approximately 11 m production-player crossing remains
grounded: (1752.366,40.672,68.406) to (1763.367,40.687,68.429). The protected
temporary observer cannot die and respawn during comparison; gameplay actors
continue running. The retained captures still include the game's HUD (the HUD
refresh restores its normal display), and images are unretouched.

## Final 0.4.1 performance check — open regression

1,200 timed frames at 1920x1080 Forward+, uncapped/vsync off, with screenshot
readback outside timing. Grouped windows retain temporal/live-scene bias; these
are descriptive measurements, not randomized no-loss evidence.

| State | Median ms | p95 ms | p99 ms | Worst ms | GPU median ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Empty population | 9.422 | 13.831 | 15.437 | 18.360 | 6.378 |
| Grouped coastal population | 10.520 | 16.538 | 19.602 | 27.661 | 6.307 |

The CPU/cadence tail is worse; no performance-loss gate is passed. The visible
quality correction does not close this requirement. Return to attribution with
matched actor/world state and repeated interleaved or fresh-process comparisons
before asserting no-loss or whole-island readiness. GPU medians and draw medians
(2748/2726) are also affected by live-scene changes and vegetation exclusions;
they do not prove that adding props reduces rendering cost. At this destination,
47 render instances and 8 near physics bodies are resident under unchanged caps.

Whole-process peaks: 4199.34 MiB private commit (RAM warning remains), 2425.51 MiB
working set, 1703.72 MiB dedicated GPU. These are whole-fixture peaks, not incremental
asset allocation. Report size is 1,584,858 bytes, within 2 MiB. Existing task-scoped
storage allowances were reused without widening defaults; no saves were written.

[Matched before](../reports/desert_beach/1796227424116733000/beach_before.jpg),
[populated overview](../reports/desert_beach/1796227424116733000/beach_after.jpg),
[wood contact](../reports/desert_beach/1796227424116733000/beach_deadwood.jpg),
[shoreline group](../reports/desert_beach/1796227424116733000/beach_inland.jpg).

Failed normal/height refinements `1796225976064370800`, `1796226463367591800`
and `1796227117300352800` remain retained. They failed the mixed-group assertion.
Regression `1796226988997799100` caught movement outside the final ocean band;
that final validation is now retained. Shared-slot waits and one locked-DLL
publication refusal were respected; no other processes or chats were stopped.
Earlier complete new-world/fresh-process, distribution and packaging gates remain
open as recorded below; existing saved populations are preserved without reseeding.
