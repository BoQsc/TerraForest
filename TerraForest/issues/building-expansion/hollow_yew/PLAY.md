# Hollow Yew in the ordinary world loader

**30 December 2026 · Installed development world verified**

See [installed results](#installed-development-world) and [the development decision](DEVELOPMENT.md).
All earlier activation and performance findings below refer to their respective builds.

The reviewed site has 1,960 block cells, 103 model instances, 18 object
bindings and 16 distinct meshes. Right-hand gates and doors keep separate
hinge axes and share the original meshes. The immutable [visual design](README.md)
and [terrain evidence](NATIVE.md) precede these checks. All dated links here
refer to retained local receipts. They do not form game dependencies.

## What was exercised

* The [normal creation form](../../../reports/places_integration/20261230T130831930053Z/run.json)
  created an Inhabited Island on seed 1703, terrain 38, including the trader
  introduction. Its navigation has 6,966 road segments and 28 markers.
  Marker 7200 lies at (975, 48, 978). The form, handoff and playable scene
  completed together, with peak private commit 4.794 GiB, working set
  3.160 GiB and dedicated GPU allocation 1.658 GiB. This exceeded the 4 GiB
  warning level. It stayed below the 6 GiB limit.
* The [browser map](../../../reports/places_integration/20261230T150403011283Z/preview.png)
  listed 87 buildings. Its displayed pixel hash matched a second read
  from the cached regional plan. The preview marker and saved entrance
  coincide. An [inspection from the road](../../../reports/places_integration/20261230T150403011283Z/street.jpg)
  and an [overhead inspection](../../../reports/places_integration/20261230T150403011283Z/overhead.jpg)
  recorded the complete site. The native placement audit found 44
  natural roots on the verges and zero in the walking corridor.
* [Last World](../../../reports/places_integration/20261230T131201926401Z/results.json)
  in a fresh release-library process restored the full site. The
  [courtyard](../../../reports/places_integration/20261230T131201926401Z/courtyard.jpg),
  [overhead](../../../reports/places_integration/20261230T131201926401Z/overhead.jpg)
  and [crypt](../../../reports/places_integration/20261230T131201926401Z/crypt.jpg)
  show the in-game geometry. Reject the old street camera at this location.
  Its expedition height placed the lens underground on the island. The
  detached gate view also framed the avatar on the teleport marker.
* The [street walk](../../../reports/places_integration/20261230T131955241673Z/results.json)
  used the player body and native movement, with no jumping or flying.
  It reached 39 stops in 3,051 simulation ticks. The service rejected a
  guarded swing at each hinge. Both leaves at each doorway then opened
  through a real hit within 3 m. The walk covered stairs, six galleries,
  the direct return and both 1.25 m side offsets at the road. It finished
  grounded at the original road.
* The optional editor library switched live
  [off to on](../../../reports/places_integration/20261230T131834582824Z/results.json)
  and back. The [release reload](../../../reports/places_integration/20261230T133428668875Z/results.json)
  restored every open pose exactly. The next
  [debug reload](../../../reports/places_integration/20261230T134106804212Z/results.json)
  verified the saved selection, left it disabled, and found all 18 bindings,
  four usable hinges and three lighting sources alongside the five existing
  sources. The resident limit stayed at four active lights. The editor
  selection never controls the generated site's availability.
* The [older expedition](../../../reports/places_integration/20261230T122931771653Z/results.json)
  and its [release reload](../../../reports/places_integration/20261230T130359819837Z/results.json)
  retained 17 places and 3,608 roads. Loading an old world did not insert
  a cemetery. The compact block catalogue kept the 45,056 original
  encodings and TFBL versions 1 to 4. New shapes use TFBL6 when needed.
  [Legacy](../../../reports/places_integration/20261230T121557902757Z/results.json)
  and [extended](../../../reports/places_integration/20261230T122021031318Z/results.json)
  checks also exercised transactional rejection of the incompatible wide
  trial format. No wide trial texture IDs are part of the site.

These runs used private user data and verified staged extensions. Ordinary
creation and Last World use the actual browser and persistence services.
The test moves a camera or player to the generated location only after
finding its map entry. No placement command is issued by the browser check.

## Reproduced failures

The [unchanged island](../../../reports/places_integration/20261230T123316208057Z/run.json)
and the [island with the new site](../../../reports/places_integration/20261230T123135635187Z/run.json)
both failed at Blackridge. A heap at local (4, 0, 59) extended above a
lower drive. Ten of its support samples failed. Moving that one heap to
(5, 0, 57.5) retained the excavation and all other objects. Across four
rotations the [original](../../../reports/places_integration/20261230T125816927264Z/results.json)
and [repeat](../../../reports/places_integration/20261230T125829955741Z/results.json)
failed 20 of 6,252 checks. The [revised control](../../../reports/places_integration/20261230T125838634598Z/results.json)
and [staged set](../../../reports/places_integration/20261230T130004172562Z/results.json)
passed all checks with the same 132 excavation commands.

The [script registration ceiling](../../../reports/places_integration/20261230T125910005670Z/run.json)
blocked the trader when the game needed 135 save components. Native archives
already supported 4,095 component sections plus terrain. The candidate uses
that bound, still validates and rejects conflicts atomically, and counts
retained names by exact union only when there are retained sections.

Sixteen of 18 object bindings passed a construction material to the tool
damage table. The compiler now supplies separate damage categories and
precomputed object IDs. Concrete uses stone damage, metal uses other damage,
and wood retains wood damage. The recipes, salvage, names, health and
binding identities are unchanged. The [original](../../../reports/places_integration/20261230T133556211573Z/results.json)
succeeded for only 14 tool and prop combinations. The
[corrected set](../../../reports/places_integration/20261230T134025649684Z/results.json)
covers all 126 combinations.

## Operation costs

Each series begins with two unchanged controls, then three alternating
pairs. Values below are medians within each run. Keep elapsed time and
thread cycles separate. The native operation does no GPU work. Registration
runs use the same common workload before an untimed archive limit test.

| Operation | Two control times, ms | Paired controls, ms | Paired candidate, ms | Thread cycles saved, millions per pair |
| --- | --- | --- | --- | --- |
| 12 placements, 18 registered models | 11.24, 11.91 | 11.43, 13.74, 11.06 | 6.11, 7.30, 6.82 | 14.31, 16.32, 10.65 |
| 12 placements, 136 models | 53.72, 60.37 | 53.41, 56.18, 57.06 | 7.21, 7.49, 7.63 | 113.11, 120.07, 122.77 |
| 12 placements, 154 models | 63.31, 61.98 | 57.76, 62.39, 63.85 | 7.73, 7.30, 7.31 | 122.15, 132.69, 140.43 |
| 12 placements, 256 models | 90.20, 98.09 | 112.57, 104.38, 95.06 | 8.68, 8.41, 8.68 | 256.57, 238.11, 213.91 |
| Register 127 components | 4.16, 4.08 | 4.00, 4.01, 3.99 | 1.88, 1.55, 0.79 | 5.28, 6.11, 7.98 |
| Register 2,304 authored object definitions | 15.40, 15.55 | 15.40, 15.44, 15.77 | 13.21, 13.27, 13.49 | 5.45, 5.17, 5.33 |

The paired reduction exceeded the difference between unchanged controls in
each row. At 154 models that spread was 3.25 million cycles. The native
placement transaction validates all live sources and revisions. It checks
resident and paged root bounds once per slice, then reuses one query and
mask for the relevant batches. Each release process covered 144 copies
across four orientations. Complete block and model snapshots matched.
Overlap, protection, paging, restoration, and a mid-transaction edit were
checked separately. Engine static peaks were 250.74 to 250.78 MiB and
process private peaks 345.92 to 351.14 MiB. The observed net engine
allocation deltas in each placement workload matched. They exclude
short-lived native allocations.

Run from the TerraForest project to recompute the comparisons from all
receipts in each interval.

```powershell
py -3 -B addons/addon_places/tools/author.py cost place.next.hollow_yew 20261230T133112519704Z 20261230T133404753626Z
py -3 -B addons/addon_places/tools/author.py cost place.next.hollow_yew 20261230T132651350427Z 20261230T133045450029Z
py -3 -B addons/addon_places/tools/author.py cost place.next.hollow_yew 20261230T133556211573Z 20261230T134025649684Z
```

## Full default island and entrance

The [revised publication](../../../reports/places_integration/20261230T140028484312Z/run.json) on seed 1703 used
the actual generation job. Its one new lot adds 1,960 cells, 59 earthworks
and 103 props. Both [original runs](../../../reports/places_integration/20261230T125017704534Z/run.json)
and the [repeat](../../../reports/places_integration/20261230T125148331276Z/run.json)
use the corrected Blackridge support point. The navigation, other buildings,
parking, unrelated choices and water content passed the common checks. Two
unsuccessful coastal lot proposals changed the reported rejection category.
No coastal lot was displaced. The additional site was eligible on this seed.

| Island stage | Reference 1 | Reference 2 | Revised |
| --- | ---: | ---: | ---: |
| Generated block cells | 237,736 | 237,736 | 239,696 |
| Terrain operations | 9,292 | 9,292 | 9,351 |
| Earthwork time, ms | 7,221 | 7,489 | 5,596 |
| Entire building pass, ms | 4,990 | 5,211 | 918 |
| Publication inside that pass, ms | 2,364 | 2,467 | 258 |
| Longest building step, ms | 32 | 30 | 21 |
| Generation task, s | 63.61 | 64.61 | 60.10 |
| Process CPU, s | 103.13 | 106.64 | 101.80 |
| Peak private commit, MiB | 1,949.6 | 1,947.7 | 1,865.9 |

These are separate stage and whole-process counters. They overlap. The
first improvement covered grading but publication still cost 2,780 ms.
Reusing one set of exclusion queries per transaction slice addresses
that remaining cost. The isolated placement series above is the
fixed-work comparison. This single generation comparison follows the
changed output through the rest of the job.

```powershell
py -3 -B addons/addon_places/tools/author.py audit place.next.hollow_yew 20261230T125017704534Z 20261230T125148331276Z 20261230T140028484312Z
```

The [original gate](../../../reports/places_integration/20261230T134556095147Z/gate.jpg)
had 18 natural plants rooted in the walking lane. The access filter
started a metre before the far end of the apron and skipped every base
layer because that layer also supplies rocks. Four intruders belonged
to this mixed layer. The [updated gate](../../../reports/places_integration/20261230T135802382600Z/gate.jpg)
has zero in the same lane. Both visits found the same 44 IDs in the
verges between 2.25 and 3 m from the local axis. The updated
[street view](../../../reports/places_integration/20261230T135802382600Z/street.jpg)
uses the live road height. See the [overhead](../../../reports/places_integration/20261230T135802382600Z/overhead.jpg)
and [courtyard](../../../reports/places_integration/20261230T135802382600Z/courtyard.jpg)
from that same Last World process.

The shared approach filter runs once after all wild layers have been
assembled in a registered cell. It preserves stone rows, road masks,
prior removals, ordering and complete transform records. Player additions
are applied afterward. The source cell is invalidated on reservation
changes so re-entry cannot resurrect an obsolete batch.

## Excluded runs

The [first ordinary baseline](../../../reports/places_integration/20261230T122425019486Z/run.json)
published its world before the terrain cache exceeded the initial private
scratch allowance. It is a legacy restoration fixture only. The new
cumulative allowance includes that overrun. A live guard checks child writes
and all three quotas. The [first release switch](../../../reports/places_integration/20261230T132505167533Z/run.json)
and [one reference generation](../../../reports/places_integration/20261230T124533090868Z/run.json)
logged a null texture in Godot's dummy renderer. Both remain excluded.
Fresh processes ran those checks without the error. The intermittent
engine diagnostic is unresolved.

## Saved block compatibility and approach costs

The [unchanged block writer](../../../reports/places_integration/20261230T142132258295Z/run.json)
and the [staged writer](../../../reports/places_integration/20261230T142459278498Z/run.json)
produced exactly the same 181,484-byte v4 save for the 45,056 shipped
encodings. Both respected the touched bounds, duplicate writes, atomic
rejection, undo, protected redo, successful redo, region eviction and both
coordinate limits. A separate [release run](../../../reports/places_integration/20261230T142529960051Z/run.json)
passed the same checks. The extra 4,608 encodings use v6.

In the first complete paired series on logical CPU 4, nine complete
edit/encode/restore cycles per process gave a repeat difference of 0.237
million thread cycles per median round trip. Savings were 1.459, 2.556
and 2.978 million cycles. The retained memory delta stayed at 272,742 bytes.
Restore alone was 181 µs slower in the first pair. Keep that stage under
review. A second fixture now writes the same number of edits into 512
partially occupied chunks with long runs. It verifies the 20,528-byte
archive, corrupt runs and the per-column occupancy masks independently of
the encoded bytes.

The first vegetation trial ran the walking-line filter on all classified
species, including the plants from the layer that also supplies rocks.
The next trial allocated final arrays per species while assembling the
layers. All eight [first](../../../reports/places_integration/20261230T143208907341Z/run.json)
through [last](../../../reports/places_integration/20261230T143712512805Z/run.json)
runs retained the same ordered transforms, IDs and rocks. The four test
cells removed 50, 77, 27 and 0 plants. For the three affected cells
combined, 24 assemblies per cell saved 6.260 and 2.910 million median
thread cycles followed by a loss of 1.288 million. The unchanged distant
cell slowed down in all three pairs. This measurement is inconclusive.

```powershell
$places = "addons/addon_places/tools/author.py"
$id = "place.next.hollow_yew"
py -3 -B $places cost $id 20261230T142132258295Z 20261230T142459278498Z
py -3 -B $places cost $id 20261230T143208907341Z 20261230T143712512805Z
```

The staged source history includes reverse patches under
`.build/places_integration/runtime`. To inspect the writer change use
`7e1ac0d663840c93b2bf/pre_archive.patch`. The two-step vegetation version
is preserved by `057efdff309ab2e807d3/pre_assembly.patch`. Use the receipt
keys to identify earlier binaries. Never install a retained control as an
ordinary library.

## Integrated vegetation assembly

Stage `e51d6d0de5230cc2a756` reuses two dictionary keys across the
16 layers and nine species in one cell. The native operation visits each
classified layer once per species, tests only natural plant roots, allocates
the final ID and transform buffers and preserves layer order. The previous
stage is recoverable from `2d2791ffa2b319deddff/pre_lookup.patch`.

The [first CPU series](../../../reports/places_integration/20261230T145317023558Z/run.json)
through its [last pair](../../../reports/places_integration/20261230T145659780853Z/run.json)
repeated 96 cells at each of three offsets, nine times. Thread time for
assembly fell in every pair. One repeat was very slow. The two unchanged
measurements for the complete work were 187 and 311 million cycles.

The [second CPU series](../../../reports/places_integration/20261230T145811154102Z/run.json)
through [its final run](../../../reports/places_integration/20261230T150309362191Z/run.json)
repeated the same work on logical CPU 10. The values below sum the
three affected cells' median measurements, each representing 96 batches.
The complete measurement includes native packing, exclusions and assembly.
The fourth cell is outside the site and follows the original path.

| Series | Assembly, million thread cycles | Complete, million thread cycles | Complete elapsed, ms | Complete thread time for nine samples, ms |
| --- | ---: | ---: | ---: | ---: |
| Control 1 | 95.49 | 308.05 | 124.31 | 1,109 |
| Control 2 | 94.37 | 308.53 | 124.22 | 1,125 |
| Pair 1 | 112.61 → 63.51 | 390.37 → 321.11 | 162.64 → 129.19 | 1,438 → 1,234 |
| Pair 2 | 94.61 → 55.09 | 319.46 → 278.44 | 128.46 → 112.60 | 1,172 → 1,047 |
| Pair 3 | 110.17 → 53.26 | 378.99 → 272.55 | 153.79 → 109.42 | 1,375 → 1,000 |

Complete cycle savings ranged from 12.8% to 28.1% against 0.16% variation
in the two controls. The direct operation saved 39.52 to 56.91 million
cycles against a 1.13 million repeat difference. All four ID and transform
stream hashes match. The full loop retained 160 additional Godot bytes on
both sides. The isolated test deliberately holds all 96 completed batches
through its final sample. It uses about 1 KiB more per held batch for
independently owned output. Peak private commit was 322.39–323.40 MiB.
These are placement costs. The camera route and world startup are separate
measurements.

```powershell
py -3 -B $places benchmark $id scatter --config release --support revised --providers counted --bench-core 10 --control-build 057efdff309ab2e807d3
py -3 -B $places cost $id 20261230T145811154102Z 20261230T150309362191Z
```

## World archive registrations

The early `--providers counted` experiment removed the legacy API's own
127-registration limit. The migration contract tests that boundary.
Retain the experiment for comparison only. The new `--providers world`
case lets the regional world adapter register world components through
a dedicated method. The ordinary setup API keeps its limit. Both reject
duplicates, terrain ownership, invalid callbacks and overflow. A retained
owner and its replacement count only once. The existing native archive
reserves one of its 4,096 sections for terrain.

[Controls](../../../reports/places_integration/20261230T151824712938Z/run.json)
and [the full series](../../../reports/places_integration/20261230T152310942270Z/run.json)
exercise the actual world persistence wrapper. Each process measured
96 registrations of 127 owners, or 12,192 calls. Median elapsed time per
127 fell from 4.207 to 1.907 ms, 4.214 to 1.759 ms and 4.476 to 1.742 ms.
Median thread savings were 5.704, 6.119 and 6.773 million cycles against
a 1.020 million control difference. Total thread time for 96 samples
fell from 422 to 203, 406 to 156 and 453 to 172 ms. Both paths reached
129,300 additional Godot bytes in the common timed workload. Registration
of eight more hinge and lock sections then retained 6,304 extra bytes.
The new case alone loaded the separate package regression and exercised
a full archive outside the timing window. Peak private commit including
that work was 349.24 MiB against 322.42 MiB in a control.

All nine [boundary checks](../../../reports/places_integration/20261230T152016682921Z/results.json)
passed, including active and dormant package owners, an atomic collision,
the last available slot, overflow and reopening the native archive.

```powershell
py -3 -B $places benchmark $id providers --config release --bench-core 10
py -3 -B $places cost $id 20261230T151824712938Z 20261230T152310942270Z
```

## Block archive restoration

In the [first series](../../../reports/places_integration/20261230T150608494810Z/run.json)
through the [last pair](../../../reports/places_integration/20261230T151048544779Z/run.json)
editing and saving were faster overall. Isolated restoration had two slower
pairs for each layout. Preserve that version using the reverse patch in
`.build/places_integration/runtime/e51d6d0de5230cc2a756/pre_parse.patch`.

The [revised series](../../../reports/places_integration/20261230T151258902790Z/run.json)
through [pair three](../../../reports/places_integration/20261230T151733710794Z/run.json)
uses stage `841e7fadea6fb28f87dd`. The reader uses a new staging map
to reject duplicates, builds occupancy directly from nonempty runs and
avoids allocating cells during validation. No file format changed for
this revision. Each run contains nine trials per layout, each with
45,056 public edits, one capture and one restore. All times are medians.
The two controls measure repeat variation. Three pairs follow in order.

| Work in million thread cycles | Repeated controls | Pair 1 | Pair 2 | Pair 3 |
| --- | ---: | ---: | ---: | ---: |
| Dense complete | 11.287, 11.143 | 11.034 → 7.031 | 11.010 → 7.049 | 13.026 → 7.025 |
| Dense restore | 3.185, 3.130 | 3.180 → 3.134 | 3.160 → 3.150 | 3.609 → 3.125 |
| Sparse complete | 40.945, 39.141 | 42.338 → 25.117 | 41.271 → 24.775 | 43.079 → 26.321 |
| Sparse restore | 12.061, 11.971 | 12.759 → 5.879 | 12.445 → 5.974 | 13.029 → 6.413 |

The dense restore repeat spread was 0.055 million cycles and 23 µs.
One pair took 13 µs longer and 0.010 million fewer cycles. Treat the
first two dense restores as equivalent within that resolution. End-to-end
savings exceed the entire repeat spread in every pair. Dense elapsed time
fell from 4.409–5.216 to 2.813–2.872 ms per batch, sparse from
16.566–17.272 to 9.927–10.567 ms. Retained Godot bytes match at 273,150
and 31,716. Private memory peaked at 335.29 MiB in the controls and
334.18 MiB in a candidate. Native map allocations no longer include a
second copy of each key on restore. The test measures live bytes and
peak memory. It does not instrument the allocator.

The dense and sparse archives remained 181,484 and 20,528 bytes with
matching hashes, exclusion columns and legacy TFBL1–4 encodings. Tests
also checked undo, redo, region paging and checksum-valid invalid runs.
Both legal coordinate corners round-tripped. Each illegal negative
face, an empty chunk, a duplicate chunk and a truncated run failed
validation and restoration without modifying the live collection.

```powershell
py -3 -B $places benchmark $id compat --bench-core 10
py -3 -B $places cost $id 20261230T151258902790Z 20261230T151733710794Z
```

## Route clock diagnostics

The initial [2× MSAA control](../../../reports/places_integration/20261230T134740460018Z/run.json)
and [8× MSAA diagnostic](../../../reports/places_integration/20261230T144622232633Z/run.json)
each recorded 2,432 paced and 2,432 uncapped frames at 1920 × 1080.
At 2×, frequencies reached 780–1,290 MHz and 1,170–1,860 MHz.
At 8× the ranges were 2,070–2,520 and 1,800–2,460 MHz with a 4.18 GiB
private commit warning. These are different quality levels and separate
diagnostics. Both exceed the 10% limit. Do not compare their timings.
Only the private replay viewport changed. Game settings stayed intact.

Both diagnostics below returned to the ordinary 2× MSAA setting. They
used the same private release libraries, road poses, seed, lighting and
quality. Each recorded all 4,864 frame intervals. The matching workload
has 103 object placements and 1,651 plants. Each row gives the p95, p99
and maximum interval in ms. The two workload columns give the median
viewport CPU and GPU readings in ms, which can include waits.

| Read-only checkpoint | Cadence | MHz range | Intervals | CPU | GPU |
| --- | --- | --- | --- | ---: | ---: |
| [Original](../../../reports/places_integration/20261230T153933510396Z/run.json) | 60 | 1875–2520 | 19.136 / 20.959 / 30.540 | 3.065 | 6.062 |
| Original | Uncapped | 1995–2430 | 13.621 / 16.563 / 22.995 | 3.265 | 7.229 |
| [Regraded](../../../reports/places_integration/20261230T154215822029Z/run.json) | 60 | 1650–2520 | 19.167 / 20.959 / 29.823 | 3.063 | 5.151 |
| Regraded | Uncapped | 1800–2445 | 14.477 / 17.953 / 28.317 | 3.306 | 5.512 |

All four windows exceed the frequency tolerance. The faster-looking GPU
numbers cannot establish a gain. Uncapped late intervals still need
investigation. Keep these records as diagnostics. To reproduce a single
window use `author.py integrate place.next.hollow_yew replay --config release
--providers world --support revised --checkpoint 20261229T153120901400Z
--source 20261230T134740460018Z --motion-stills`. The revised checkpoint
is `20261229T152905101951Z`. The stills follow the timed passes.

## Loading worlds without the location

[Two](../../../reports/places_integration/20261230T152356429483Z/results.json)
[controls](../../../reports/places_integration/20261230T152515835816Z/results.json)
of the old expedition loaded 13,964 bytes of terrain shader even though
none of the 17 sites on its 3,608 road segments were Hollow Yew. The
registry now selects finishes from published navigation on terrain
initialization and plan changes. There is no per-frame search.
[Rendered](../../../reports/places_integration/20261230T153048877053Z/results.json)
and [headless](../../../reports/places_integration/20261230T153154743530Z/results.json)
Last World each restored the exact 8,348-byte stock shader and the original
plan. The [island](../../../reports/places_integration/20261230T152908449635Z/results.json)
kept one finish, its four textures and the full 13,964-byte shader.
The [gate](../../../reports/places_integration/20261230T152908449635Z/gate.jpg),
[overhead](../../../reports/places_integration/20261230T152908449635Z/overhead.jpg)
and [crypt](../../../reports/places_integration/20261230T152908449635Z/crypt.jpg)
are normal game views with candidate libraries and a private user directory.
The [dummy rendering error](../../../reports/places_integration/20261230T152645263935Z/console.log)
and [early photograph shutdown](../../../reports/places_integration/20261230T152808636419Z/console.log)
are excluded. Rendered checks now wait for a valid arrival photograph.

A separate [installed reader failure](../../../reports/places_integration/20261230T153327512154Z/console.log)
followed a save from a staged process in that same private expedition.
The game protected the file. The failed child was stopped after reporting
the validation error. The review driver now exits its wait on a terminal
load error. The primary and backup each carried 18 additional checkpoint
references even with zero placed cemetery objects. The old schema accepts
only its registered IDs. Keep this failure distinct from the number of
save providers.

### Two-way save compatibility

The pre-change controls at [15:44](../../../reports/places_integration/20261230T154443923823Z/results.json)
and [15:45](../../../reports/places_integration/20261230T154526068775Z/results.json)
both showed the failure with an otherwise empty collection set. Required
names remain mandatory. A Place's models and hinge aliases opt into sparse
storage at registration. The same canonical schema handles resident bytes,
paged captures and frozen worker saves. Its inputs still require the complete
catalogue and the exact asset identity.

[First staged save](../../../reports/places_integration/20261230T155336745683Z/results.json)
and [second staged save](../../../reports/places_integration/20261230T155453624712Z/results.json)
restored both private roots to 136 checkpoint owners, down from 154.
The file shrank from 642,081 to 640,276 bytes. The
[installed renderer](../../../reports/places_integration/20261230T155703891716Z/results.json)
then opened and saved the same private profile. It restored 17 map entries,
3,608 road segments and the original navigation digest starting with
`757115525ad2`. It had 127 world providers. The staged process owned 135.
A separate [headless attempt](../../../reports/places_integration/20261230T155603592552Z/console.log)
finished the archive round trip but emitted a dummy renderer error and
is excluded from passing evidence.

For the first encoding change the [full series](../../../reports/places_integration/20261230T154749675955Z/run.json)
through [the last pair](../../../reports/places_integration/20261230T155240233587Z/run.json)
reduced work on empty collections. With occupied assets it took 0.122
million more cycles in one pair against a 0.012 million repeat spread.
That finding prompted the cache of immutable, canonical empty model
snapshots per schema. It avoids building and validating the same empty
payload repeatedly. Regional envelopes with no resident records still
retain their unavailable regions. The cache exists only for a schema
that declares optional assets.

### Cached snapshots and populated saves

The [unchanged control](../../../reports/places_integration/20261230T155929730457Z/run.json)
through the [final paired revision](../../../reports/places_integration/20261230T160354648548Z/run.json)
used two repeats and three alternating pairs on logical CPU 10. Each
process ran 40 samples per row, retaining 46 original records in 136
collections mixed in sort order with 18 optional types. All 64 placements
survived the resident case. All 18 unloaded regions and 46 original records
survived the paged case. The latter two produced exactly the control bytes
at 14,837 and 15,493 bytes. The unoccupied case reproduced the exact
12,528-byte legacy payload in place of 13,829 bytes. Swapped identities,
corrupted digests, missing input collections and duplicate or foreign
optional IDs failed validation.

| Operation | Baseline spread, M cycles | Cycles saved per pair, M | Original median ms by pair | Revised median ms by pair |
| --- | ---: | --- | --- | --- |
| Configure and save once | 0.007 | 0.387 / 0.341 / 0.437 | 1.274 / 1.269 / 1.284 | 1.118 / 1.134 / 1.111 |
| No optional objects | 0.032 | 1.613 / 1.613 / 1.600 | 1.174 / 1.173 / 1.166 | 0.526 / 0.527 / 0.525 |
| All optional objects resident | 0.060 | 1.374 / 1.469 / 1.370 | 1.213 / 1.254 / 1.214 | 0.665 / 0.666 / 0.663 |
| All optional objects paged | 0.038 | 1.496 / 1.496 / 1.462 | 1.406 / 1.417 / 1.425 | 0.807 / 0.814 / 0.849 |

The one-time registration step itself takes 566–593 µs instead of
88–91 µs. Its largest observed Godot allocation delta grew from 432 to
15,961 bytes. The combined first operation costs less even with setup.
Frozen reservations stayed at 169,112 / 170,120 / 169,904 bytes.
Process private peaks were 325.3–327.6 MiB and Godot peaks 246.5–246.6
MiB over the group. These are CPU operations and have no graphics pass.

```powershell
py -3 -B addons/addon_places/tools/author.py benchmark place.next.hollow_yew catalogue --config release --bench-core 10 --control-build 841e7fadea6fb28f87dd
py -3 -B addons/addon_places/tools/author.py cost place.next.hollow_yew 20261230T155929730457Z 20261230T160354648548Z
```

The [town lettering test](../../../reports/places_integration/20261230T155741812072Z/results.json)
passed 28 checks. The [existing coal mine](../../../reports/places_integration/20261230T155750498868Z/results.json)
passed 117 checks before the rotational support adjustment. These use the
installed assemblies with the same privately redirected profile boundary.

### Reopening an edited island

Release build `9402f876bb3787d76eab` ran under the protected browser harness
with `--support revised --providers world`, using the full production scene
and a private profile. The [first activation](../../../reports/places_integration/20261230T160452031876Z/results.json)
and [reverse activation](../../../reports/places_integration/20261230T160626708311Z/results.json)
verified live changes to the Places library, the saved selection and unchanged
gameplay data. The [repeat walk](../../../reports/places_integration/20261230T160757586599Z/results.json)
reached all 40 stops in 3,052 ticks with the four previously opened leaves.
The new stop is within tool reach of a lantern.

The [preview](../../../reports/places_integration/20261230T161014126320Z/preview.png)
and [published world](../../../reports/places_integration/20261230T161014126320Z/results.json)
agree on the entrance. The approach has 44 wild plants on its shoulders
and zero in the walking corridor. See the [gate](../../../reports/places_integration/20261230T161014126320Z/gate.jpg),
[overhead](../../../reports/places_integration/20261230T161014126320Z/overhead.jpg)
and [burial gallery](../../../reports/places_integration/20261230T161014126320Z/crypt.jpg).
These are the game's private Forward+ captures before the tool test.

The [populated trip](../../../reports/places_integration/20261230T161147409502Z/run.json)
covered 2,432 frames per cadence. At the gameplay cap, p95 / p99 / maximum /
worst 60 were 21.164 / 27.529 / 43.441 / 20.312 ms. Uncapped they were
17.441 / 21.949 / 69.884 / 16.812 ms. The two sets had 1,184 and 161
intervals longer than 1/60 s. GPU clocks spanned 2,175–2,520 and
1,905–2,520 MHz. This single trip includes normal world services and
autosaving. It cannot establish a speed change.

The [tool run](../../../reports/places_integration/20261230T161423036347Z/results.json)
**failed its final placement assertion**. A real pickaxe ray from 2.66 m
removed 15 of 120 hit points from path lantern 4. One repair restored it
without salvage. Eight hits then removed it, cleared wear and the collision
target, and paid two units of item 104. The assertion incorrectly expected
four lanterns after removal. Keep the original result failed. The checker
now compares the entire catalogue against the new count after a verified edit.

A [fresh process](../../../reports/places_integration/20261230T162244973518Z/results.json)
used the last passing pre-edit source and the expected edit as a prediction.
It verified 102 objects, the exact missing ID, no residual wear, two inventory
units, unchanged four open transforms, all 28 markers and 6,966 road segments.
The navigation digest starts with `c4a5ed02a8d7`. This check used the ordered
headless texture loader. Future visits to this profile must use the post-edit
receipt. Repeating the destructive test needs an intact review slot.

### Reading the placement figures

The [compiled prefab](../../../addons/addon_places/next/hollow_yew/site.tres)
uses eight shapes across 1,960 cells. Below the local origin are 1,418 of
those cells, including foundation and underground work. The shape inventory
is 1,734 cubes, 114 coping pieces, 32 lintels, 20 sills, 20 quarter arches,
16 pilasters, 12 pitched slopes and 12 stairs. Changes to rotation or finish
produce different cell words while keeping the same shape. An intact site
adds 103 props.

At 154 registered types the median batch divided by 12 placements took
4.813–5.321 ms before the transaction change and 0.608–0.644 ms afterward.
Only 18 types are Hollow Yew's real model bindings. The benchmark fills the
rest of that catalogue with synthetic types and distant obstacles. This
isolates the search and transaction cost. Rendering, texture preparation
and terrain modification have independent measurements.

## Ordinary movement checks

Two installed controls on the original seed 1703 expedition used the
protected native walking lab and an immutable private archive. Both kept
occlusion disabled for the entire 30-second sprint and jump and published
zero terrain or building occluders. All intervals are retained. The final
two columns count intervals longer than 1/61 s and 1/60 s. Times are ms.

| Saved position | Metres | Frames | p95 | p99 | Worst | Worst 60 | Over 1/61 | Over 1/60 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [Control 1](../../../reports/places_integration/20261230T162922215448Z/results.json) | 96.88 | 3,891 | 11.070 | 13.990 | 16.839 | 9.948 | 4 | 2 |
| [Control 2](../../../reports/places_integration/20261230T163129738195Z/results.json) | 96.98 | 3,850 | 11.917 | 14.602 | 22.322 | 10.147 | 15 | 14 |

An [earlier run](../../../reports/places_integration/20261230T162629335896Z/run.json)
was excluded. The initial checker expected counters for an occlusion owner
that the native code never creates when disabled. It now distinguishes
an empty dictionary from a partial report. NVIDIA also refused a temporary
1,500 MHz request on that run with exit code 4. The Windows session lacks
clock-control permission. Power and clock policies were unchanged.

[First](../../../reports/places_integration/20261230T163050992510Z/walking.json)
and [second](../../../reports/places_integration/20261230T163254438190Z/walking.json)
attempts to run the apartment route on that expedition failed before
movement. The expedition has no Foundry Court. The launcher now rejects
this pairing before starting Godot and records actual city landmarks in
new browser receipts. Use the apartment route on the island or metropolis.

## Texture loading during compatibility checks

The [startup baseline](../../../reports/places_integration/20261230T161833734205Z/results.json)
passed 23 short checks. In repeated headless sessions the dummy renderer
still reported a null texture in `texture_2d_initialize`. The shape count
has no bearing on the problem. The [first dedicated probe](../../../reports/places_integration/20261230T161923274954Z/console.log)
reproduced the error without a POI, terrain generation or gameplay.
It requests the 512 × 512 water texture, a 1,254 × 1,254 boulder and 15
inventory icons at 128 × 128. Their base images contain 2,080,420 pixels
per set. Each process repeats 40 cold sets, or 680 resource requests.
For example, the [first measured ordered revision](../../../reports/places_integration/20261230T163705738635Z/run.json)
used 359 ms of process CPU in total. This is roughly 9 ms per set. Engine
setup, mounting the private libraries, rendering and map generation are
outside the measurement.

A separate [background worker trial](../../../reports/places_integration/20261230T163903820972Z/console.log)
retained 17 objects after one wave and failed the second. Reject that
implementation. The replacement keeps Godot's own loader. In a headless
session it delivers ordinary texture dependencies in order and feeds the
generation queue one large texture at a time. Small imported icons run
after the outstanding handle drains, within the existing time slice.
Rendered clients keep their original four-request window.

For each path two unchanged runs preceded three alternating pairs. All ten
controls reproduced dummy texture allocation faults and are **failed runs**.
Their measured cost includes any error handling. All six revised processes
passed on private desktops. All runs completed the same 40 ordered sets
with the same dimensions, zero hot inputs and coverage verified by path.
A process sampler counts work across loader threads and the main thread.
Use the complete samples inside each interval and the first samples outside
it to bound measurement uncertainty.

| Path and paired operation | Reference CPU ms per set | Revised CPU ms per set | Reference elapsed ms per set | Revised elapsed ms per set |
| --- | ---: | ---: | ---: | ---: |
| [Generation queue](../../../reports/places_integration/20261230T164024284194Z/run.json) to [last pair](../../../reports/places_integration/20261230T164630145739Z/run.json) | 19.5–24.2 | 15.6–21.9 | 116.7 | 77.5–84.6 |
| [World loading](../../../reports/places_integration/20261230T164210818237Z/run.json) to [last pair](../../../reports/places_integration/20261230T164900100417Z/run.json) | 26.6–28.5 | 9.8–16.4 | 180.4–182.5 | 26.7–33.8 |

The conservative per-process CPU reductions for the first row were
109 / 47 / 344 ms with a repeat spread up to 16 ms. For the second row
they were 406 / 484 / 734 ms against up to 141 ms. The corresponding
minimum reductions in process cycles were 0.470 / 0.433 / 0.773 and
1.536 / 1.513 / 2.097 billion, above repeat variation of 0.016 and 0.598.
Main-thread work increased for the generation queue with the ordered icon
reads. Net allocation per set peaked at 2,630,716 bytes in both variants
on the background test. The ordered test peaked at 2,634,324 before and
2,419,200 after. Process private peaks were 327.4–328.8 MiB and Godot peaks
were 246.96–247.03 MiB. No graphics pass runs in these probes.

Repeat with `author.py integrate place.next.hollow_yew prefetchio --config reference --prefetch existing`
or `textureio` for direct delivery. Use `--prefetch guarded` for the
revision. Each trial owns its private cache and generated evidence.

## Work per frame and per authored site

The staged [Foundry Court route](../../../reports/places_integration/20261230T164923966794Z/walking.json)
completed 308.78 m over 3,378 frames in the island world. The private
fixture digest was unchanged. Streamed terrain and block occlusion both
remained off. The p95, p99 and maximum intervals were 13.482, 16.559 and
54.771 ms. The slowest 60-frame mean was 12.171 ms. Thirty-five frames
missed 1,000 / 61 ms. This confirms route coverage only.

The [normal game camera trip](../../../reports/places_integration/20261230T161147409502Z/results.json)
sampled four 608-pose laps per cadence. Its 81.43 billion main-thread
cycles at the gameplay cap average 33.48 million per frame. The uncapped
series averaged 27.33 million. Average thread CPU times were 13.132 and
10.929 ms respectively. The median visible workload reported by the
renderer at the gameplay cap was 3,831.5 draw calls and 3,538,112
primitives across passes. Draw counts cover the entire scene. Attributing
all that work to the cemetery would be misleading.

The `cost` command now prints both frame averages and full thread totals.
For placement, a batch includes 12 copies. The [paired controls](../../../reports/places_integration/20261230T133112519704Z/run.json)
and [revision](../../../reports/places_integration/20261230T133404753626Z/run.json)
at 154 registered types give about 4.81–5.32 and 0.61–0.64 ms per
placement. These timings exclude the rest of the world and rendering.

## Native counts after saving

The [fresh-process visit](../../../reports/places_integration/20261230T170214516040Z/results.json)
read the prefab through the native block decoder. There are 20 unique block
words including finishes and poses. They represent eight different shapes.
Of the 1,960 block cells, 1,418 have a negative local Y coordinate.
The 103 original attachments now have 102 live instances in this edited
fixture. The four door poses, removed beacon and two salvaged parts
survived. The [older expedition](../../../reports/places_integration/20261230T165403444749Z/results.json)
kept its original shader, all 3,608 road records and 17 markers.

| Shape | Count | Shape | Count |
| --- | ---: | --- | ---: |
| Cube | 1,734 | Quarter arch | 20 |
| Beveled coping | 114 | Chamfered pilaster | 16 |
| Bevelled lintel | 32 | Pitched gable slope | 12 |
| Sloping sill | 20 | Stairs | 12 |

The island root selects a single `TFTR` terrain reference. Its authenticated
index beginning `27bf9b3dca0069` has 4,657 unique terrain pages in 388
regions. A [page](../../../addons/volumetric_terrain/native/core.h)
has 4,096 sample positions, giving 19,075,072 stored positions across
the region. The [HUD](../../../demo/world.gd) counts currently resident
ecosystem cells. These units answer different questions. Neither value
predicts how many CPU instructions or GPU triangles a frame needs.

## Stacked tunnel support in all four orientations

The [new regression](../../../tests/coal_mine.gd) replays the upper
station and lower drive in four rotations. A [test parsing error](../../../reports/places_integration/20261230T170958577402Z/console.log)
was corrected first. The [old position](../../../reports/places_integration/20261230T171027984282Z/console.log)
reproduced both failures. The [new position](../../../reports/places_integration/20261230T171101020457Z/console.log)
passed all 123 checks. Commit `4fef89bd` changes the position of just one
newly generated coal heap. Existing saves retain their object transforms.

The [separate processes](../../../reports/places_integration/20261230T165530504608Z/run.json)
through the [third pair](../../../reports/places_integration/20261230T170045244561Z/run.json)
found the expected 20 unsupported contacts in every original and zero
in every revision. A source search overlapped the second original. Do
not use that run to establish timing noise. An [unrestricted-core check](../../../reports/places_integration/20261230T171115827322Z/results.json)
confirmed all positions and had coarse thread-time variation.

The following measurements alternate both poses inside one process.
Each uses the same 132 excavation commands with hash starting
`513800e02d878a4a`. One set covers 12,280 shallow and deep prop
queries. Each time sample repeats 32 sets on the same core. Each
process includes four sequences of two unchanged controls and three
pairs. The original always reproduced 20 failed depth samples. The
revised pose always had zero. Geometry, excavation, sample counts,
IDs and all other poses are unchanged. Timings include sampling and
checking every result, without console output or failure reports.

| Reader, 24 pairs each | Mean µs per rotation | Mean million cycles | Mean absolute repeat difference in µs / million cycles | Mean thread µs |
| --- | ---: | ---: | ---: | ---: |
| Reference [1](../../../reports/places_integration/20261230T170425507649Z/results.json) and [2](../../../reports/places_integration/20261230T170515215648Z/results.json) | 611.39 → 610.29 | 1.518 → 1.514 | 18.21 / 0.043 | 600 → 615 |
| Installed [1](../../../reports/places_integration/20261230T171446361301Z/results.json) and [2](../../../reports/places_integration/20261230T171457449645Z/results.json) | 615.19 → 615.54 | 1.527 → 1.517 | 27.15 / 0.060 | 610 → 615 |

Thread time is quantized in 15.625 ms steps over 128 rotations. The
corresponding mean control spreads per rotation were 46 and 61 µs.
Both runs measured zero retained allocation per batch. Private process
peaks were 332.1–333.2 MiB with the reference mount and 123.1–123.3 MiB
installed. No GPU work occurs during this check. There is no measurable
cost regression for this one-time contact test. No speedup is claimed.
Reproduce with `author.py integrate place.next.hollow_yew rotations --config installed --bench-core 10`.

## Repeated cold starts and renderer ownership

The [eight original-world controls](../../../reports/places_integration/20261230T171506539903Z/run.json)
through the [last guarded run](../../../reports/places_integration/20261230T172549518996Z/run.json)
compare the headless texture queue only. For each pass run
`author.py integrate place.next.hollow_yew validate --config reference --recipe island --seed 1703 --generator 38 --support revised --providers world --prefetch existing`.
Substitute `guarded` for the candidate. Start with two controls, then
alternate three pairs. No Place was added in this comparison.

All eight completed 17 textures and 110 model preparations. The shared
output hash starts with `751bff16e345`, the generated result with
`1daf78f9afc8`. All 84 published buildings, 237,736 block cells, 9,292
edits, 136 registered model types, 6,966 road entries, 27 markers and
5,303 objects at exit matched. Godot peaks were 1,327.5–1,331.5 MiB.
Process peaks were 1,897.4–1,966.0 MiB. The two unchanged controls took
80.9 and 55.1 CPU seconds. Candidate process work across the full task
rose by 8.6, 1.2 and 7.9 CPU seconds in the three pairs, within that
spread. That series establishes output identity. It cannot resolve the
cost of one texture batch. The independent probe below isolates the work.

The first guarded code short-circuited its model classification on an
empty queue, which skipped visits counted by the render preparation
regression. Preserve this spelling only as a control. The `serialized`
revision visits every model, including cached aliases, exactly as the
original model window did. It keeps both the existing four-request
window on graphical clients and the shader and script boundaries.

The [original ownership checks](../../../reports/places_integration/20261230T170128338892Z/console.log)
validated icon coverage and failed both window expectations. The
[original overlapping authoring test](../../../reports/places_integration/20261230T173710351338Z/console.log)
and [original render preparation](../../../reports/places_integration/20261230T173726264699Z/console.log)
passed eight and twelve checks respectively.

### Forty cold deliveries per process

The second series uses `textureio` and `prefetchio` with
`--config reference --generator 35 --prefetch existing` and
`--prefetch serialized`. All ten original controls reproduced the
dummy texture error. Retain them as failed controls. Each of the six
revised runs delivered 680 requests with 17 distinct cold textures per
set. Order, dimensions, valid handles and absence of cache hits were
checked on every set. The process observer covers all threads and
brackets the exact wave with outer and inner samples. Minimum reductions
compare the original lower bound with the revised upper bound.

| Loader, linked endpoints | CPU saving per 40 sets in ms | Lower bound on million cycles saved per 40 sets | Baseline spread in ms / million cycles | Original → revised elapsed per set in ms |
| --- | --- | --- | --- | --- |
| [Direct](../../../reports/places_integration/20261230T172832404098Z/run.json) to [last](../../../reports/places_integration/20261230T173247032282Z/run.json) | 312 / 406 / 469 | 1,145 / 1,475 / 1,554 | 172 / 513 | 182.5–183.4 → 32.5–41.3 |
| [Background](../../../reports/places_integration/20261230T173309390662Z/run.json) to [last](../../../reports/places_integration/20261230T173624520573Z/run.json) | 203 / 172 / 297 | 794 / 803 / 750 | 172 / 26 | 116.7 → 67.1–68.4 |

One background CPU difference equals the repeat spread. Every pair
reduced process cycles beyond the repeat spread. This workload includes
error reporting in the original. Main-thread work increased for icon
decoding, while the complete job used fewer cycles and elapsed time.
The direct per-set retained allocation peaked at 2,634,324 → 2,420,472
bytes, and both background variants peaked at 2,630,716 bytes. Process
peaks were 327.6–329.8 MiB and Godot peaks 247.5–247.6 MiB. These
measurements describe the headless generation and restore paths. They
do not establish a graphical startup or gameplay speedup.

### Texture delivery alongside a regional build

The [cold-island controls](../../../reports/places_integration/20261230T173740742778Z/run.json)
through the [last paired run](../../../reports/places_integration/20261230T174457387420Z/run.json)
use the same 1703 island, generator 38, reference libraries and disabled
site as the guarded trial. Replace `guarded` with `serialized`. Both output
hashes, the 84 buildings, 237,736 block cells, 9,292 edits, 136 models,
6,966 road entries, 27 markers, 17 textures, 110 prepared meshes and
5,303 objects at exit matched. The first two controls took 50.86 and
49.72 CPU seconds. Old → revised pairs took 50.34 → 53.67, 50.77 → 51.39
and 54.97 → 80.02 seconds. Godot peaks ranged from 1,329 to 1,332 MiB,
process peaks from 1,901 to 1,959 MiB. Keep this slower series visible.
Its last run also spent considerably longer planning, grading, preparing
water and publishing buildings. A full region is sensitive to scheduling
and does not establish a saving on the texture queue.

Use `integrate place.next.hollow_yew inputio --config reference --recipe
island --generator 38 --prefetch existing` and `--prefetch serialized`
to separate cold imports and the actual overlap between textures and mesh
preparation. [First](../../../reports/places_integration/20261230T174646094638Z/run.json)
and [last](../../../reports/places_integration/20261230T175047310104Z/run.json)
of eight runs. All 114 model inputs, 110 model preparations, 17 delivered
textures, 109 LOD calls and input digest prefix `9b638da8b` matched. The
first two controls took 4.69 and 4.72 CPU seconds. The following three pairs
took 3.19 → 3.36, 3.11 → 2.97 and 3.16 → 4.61 seconds. The cold authoring
stage alone took 5.18 → 5.38, 5.08 → 5.08 and 5.12 → 6.27 elapsed seconds
before texture submission. The last texture arrived with 98 meshes still
to prepare on all three paired controls and 104, 104 and 103 on the three
revisions. Godot peaks stayed between 288.8 and 288.9 MiB. Process peaks
were 376–386 MiB. These runs demonstrate complete deliveries and variable
whole-process timings. The follow-up records the two CPU intervals
separately, including loader workers and the main thread.

The [first fixed-processor run](../../../reports/places_integration/20261230T180032916484Z/run.json)
through the [eighth](../../../reports/places_integration/20261230T180646345650Z/run.json)
also used `--bench-core 10` in the headless comparison process. Each
completed the same 109 LOD calls and 441 surface reads. The table shows
bounds on CPU time across all threads **after** authoring. Earlier imports
and engine startup are excluded. Driver samples bracket the exact overlap.
The control spread was approximately 94 ms. All eight retained 60.88 MiB
and peaked at 288.89–288.93 MiB of engine memory.

| Pair | Original CPU ms | Revised CPU ms | Original → revised elapsed ms | Last texture delivered at ms |
| --- | ---: | ---: | ---: | ---: |
| Repeat, original both times | 1031–1063 | 938–969 | 1212 → 1146 | 140 → 123 |
| 1 | 1094 | 1188–1203 | 1381 → 1329 | 181 → 141 |
| 2 | 1109–1141 | 1031 | 1276 → 1145 | 141 → 122 |
| 3 | 1000–1016 | 1063 | 1131 → 1202 | 124 → 107 |

The revised queue handed off all textures with 106 models still queued in
all three pairs, compared with 103, 102 and 100. Combined CPU differences
change sign between pairs. Do not assign the whole render cost to one
queue. Repeating the overlap on the same loaded source models can remove
cold-process variation and measure mesh preparation separately.

## A sealed read-only trip on the edited island

The [ordinary inspection](../../../reports/places_integration/20261230T175412831496Z/results.json)
loaded seed 1703, generator 38. The terrain index contained 4,657 pages
of 4,096 sample positions, 19,075,072 in total, grouped into 388 regions.
The stored count does not describe work performed in each frame. At
(975, 48, 978) all 1,960 block cells, 20 distinct encoded blocks, eight
shapes and 103 authored attachments were accounted for. The actual live
count is 102 after removing one lantern.

[First attempt](../../../reports/places_integration/20261230T175604989992Z/console.log)
failed. The temporary root skipped map preparation. A stationary character
at the entrance came under attack and respawned during the camera trip.
Keep that route out of comparisons. The read-only driver now uses the
normal map barrier, verifies its 28 markers and 6,966 road segments, then
puts the observer on the declared roof floor. The road poses still follow
actual terrain heights. Enemy behaviour, damage, collision and the
separate physical walk remain unchanged. A change in the death counter,
health or body location invalidates a trip. Both attempts left all bytes
of the inactive test slot unchanged.

[Second attempt](../../../reports/places_integration/20261230T180818669930Z/run.json)
used `integrate place.next.hollow_yew travel --config release --recipe island
--generator 38 --support revised --providers world --prefetch serialized
--source 20261230T175412831496Z --snapshot --phase-timing`. The real body stayed
grounded at (955.5, 53, 976.5) with 100 health and no deaths. All four saved
hinges and the missing lamp were checked. Each row covers four trips of
608 poses at 1920 × 1080. Counters refer to the whole game scene. Values in
the split columns are millions of main-thread cycles per frame. Boundaries
are process, pre-draw and post-draw. They include engine work and waits.

| Cadence | Total billion cycles | CPU ms per frame | Million cycles per frame | Before process | Process → pre-draw | Pre-draw → post-draw |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 60 cap | 83.156 | 13.69 | 34.19 | 8.36 | 5.84 | 19.99 |
| Uncapped | 79.715 | 13.22 | 32.78 | 7.25 | 5.67 | 19.85 |

Median submissions at the cap were 3,842.5 draws and 3,607,097 primitives
per frame across all passes. Plant updates averaged 9.91 µs per frame,
maximum 185 µs, with 1,651 plants. Uncapped, they averaged 9.83 µs with a
248 µs maximum. This counter measures planting updates alone. The process
peaked at 4,442 MiB private memory and 1,693 MiB dedicated GPU memory.
Godot peaked at 1,098 MiB. The runner reported a memory warning. GPU
clocks varied from 855 to 1,425 MHz and 975 to 1,620 MHz respectively.
This is a low-clock diagnostic with timing probes and no paired baseline.
It cannot establish an improvement or the incremental cost of Hollow Yew.

## Repeating the cold model and texture handoff

The isolated `inputio` command now accepts `--input-pairs`. It retains the
114 source models once, resets the prepared meshes and their material
layers between waves and rebuilds all 110 models on every wave. Each wave
must finish 109 LOD operations, 441 surface reads and 17 texture requests
on this revision. It records the exact input digest, model count at last
texture, pending window, retained bytes, elapsed time, render preparation
cycles and main-thread cycles. The process observer brackets all workers.
Each run starts with two unchanged controls then alternates six pairs,
reversing the order on every other pair.

```powershell
$places = "addons/addon_places/tools/author.py"
$id = "place.next.hollow_yew"
py -3 -B $places integrate $id inputio --config reference --recipe island --prefetch serialized --input-pairs --bench-core 10
py -3 -B $places cost $id 20261230T181154309723Z
```

[Core 10](../../../reports/places_integration/20261230T181154309723Z/run.json)
delivered all textures earlier in all six pairs. The means were 143.26
and 119.20 ms. Complete wave elapsed times averaged 1182.2 and 1185.0 ms.
The two original controls differed by 14 ms. Retained memory stayed near
19.37 MiB per paired wave. This difference is too small to establish an
improvement to the whole job.

[Ordinary scheduling](../../../reports/places_integration/20261230T181323965539Z/console.log)
recorded a null texture in the original queue, in `source_image` during
model preparation. It completed every operation, but the error disqualifies
the run. Even one background request can collide with mesh generation.
Keep the `serialized` variant for comparison. The `owner` variant joins
the first cancellable request before preparing meshes, then delivers other
headless textures on the main thread in bounded slices. Use the same
command with `--prefetch owner` and also omit `--bench-core` for the
ordinary worker configuration.

## Matching the player during terrain comparisons

The [earlier](../../../reports/places_integration/20261230T182815497044Z/results.json)
and [regraded](../../../reports/places_integration/20261230T183029728302Z/results.json)
routes had identical camera poses, life state and player X/Z coordinates.
The feet rested at Y 49.75904 and 50.00101. Keep both out of comparisons.
The shared read-only driver now settles the real player at the authored
observation point before the first warm-up lap on both the legacy
checkpoints and current inspected worlds. It keeps movement, collision,
AI, damage and the original camera path active.

[Original](../../../reports/places_integration/20261230T183310801423Z/results.json)
and [regraded](../../../reports/places_integration/20261230T183526346318Z/results.json)
both settled at (1764.5, 55, 1009.5) with health 100 and no deaths.
These are diagnostic views. The [first timed attempt](../../../reports/places_integration/20261230T183821782718Z/run.json)
was cancelled when the user limited the task to authoring and the Places
pipeline. The temporary clock helper restored defaults and exited. This
attempt cannot support a comparison. No further performance work is scheduled.

The [native inventory](../../../reports/places_integration/20261230T175412831496Z/results.json)
accounts for 1,892 cells using existing shapes and 68 using detail shapes
(20 sloping sills, 16 chamfered pilasters and 32 bevelled lintels). All
1,960 cells belong to one [NativeBlockPrefab](../../../addons/addon_places/next/hollow_yew/site.tres).
The installed reader lacks those three details and the site needs its object
registrations. Keep the approved design intact and normal generation off.

## Wider sites and shared lighting

The [authoring guide](../../../addons/addon_places/AUTHORING.md) and offline
compiler are in `0e5aa8ae`. The staged runtime is separate. Its first
capacity check failed on an invalid conversion of a build ID to a Boolean
([log](../../../reports/places_integration/20261230T185413998985Z/engine.log)).
The [regional trial](../../../reports/places_integration/20261230T185552576826Z/results.json)
found no admissible terrain among the selected locations. Keep the original
two metre fill and three metre cut limits. The positive test uses the
island preset on seed 1703, with surveyed support at (736, 52, 1220).

A [successful check](../../../reports/places_integration/20261230T185847728388Z/results.json)
placed a single 4,324-cell factory floor on a 96 × 48 m pad. Both
one-metre margins fit. The native survey visited 5,026 points. Maximum
fill was 1.92 m and maximum cut was 2.66 m. Verify a real candidate
against its own roads and reservations before treating this as a possible
map position. It is an in-memory fixture, with no factory in the catalogue.

The 64th model collection won a light slot when placed closest to the
viewer. A 65th collection was rejected atomically. The active limit is
four. Oversized access, excavation and old-format packets remain invalid.
The previous reader rejects the wide pad and the expanded light table.

```powershell
$places = "addons/addon_places/tools/author.py"
$id = "place.next.hollow_yew"
py -3 -B $places benchmark $id limits --config release --control-build 9402f876bb3787d76eab
py -3 -B $places cost $id 20261230T185958759875Z 20261230T190350866664Z
```

All eight original scheduling checks agreed on the old pad and its
serialized terrain, 834 survey points and the four light identities.
Each recorded batch ran 20 pad plans or 2,000 light refreshes with
eight types. Godot retained 80 bytes per batch in each version. The
paired cycle differences in millions were +6.067, −6.057 and +1.959
for pad planning and +23.440, −45.662 and −23.964 for lighting
(original minus expanded). The respective control spreads were 0.150
and 31.339. This is mixed evidence.

The [same first control](../../../reports/places_integration/20261230T190840601452Z/run.json)
through the [last expansion](../../../reports/places_integration/20261230T191357105938Z/run.json)
with `--bench-core 10` passed again. The paired differences were −1.213,
+0.158 and +0.196 million cycles for 20 pad plans with control spread
0.194 million. The first pair took 6.736 and 7.175 ms. All six timed
runs used 31.25 ms of thread time over five recorded batches. Light
refreshes saved 28.726, 9.565 and 2.842 million cycles per 2,000 with
spread 12.646 million. Retained memory stayed at 80 bytes per batch.
Peak process memory ranged from 329.4 to 357.6 MiB. The common output
did not change. One pad comparison was slower beyond the control spread.
Keep both sets, withhold normal activation and use an isolated planner
measurement with equivalent work before any later adoption.

### Reopening an older expedition

Use the original, runner-owned expedition only.

```powershell
py -3 -B $places play $id --config release --support revised --providers world --source 20261230T122425019486Z --legacy-return
```

[First load](../../../reports/places_integration/20261230T190435080389Z/results.json),
[second load](../../../reports/places_integration/20261230T190613269617Z/results.json)
and [installed reader](../../../reports/places_integration/20261230T190741998645Z/results.json)
preserved the navigation digest, 17 markers and 3,608 roads. The staged
reader registered 154 types. The installed reader reopened all 136
original collections. The private archive and backup contained 136
collections each, with no Hollow Yew model keys. This verifies the old
world round trip. A world created with the new detail shapes still needs
the new reader.

### Where review storage goes

`author.py footprint place.next.hollow_yew` measured 253,882 bytes in the
local site folder including documentation. The four staged Windows
release DLLs together were 86,528 bytes larger than their installed
counterparts. This is a shared build difference. Neither measurement
establishes a download size. Ten retained runtime revisions used 858.3 MiB
including 744.9 MiB of debugger symbols. Private terrain caches, maps,
plans and worlds used another 957.7 MiB. The review ceiling remains
2 GiB for the whole family. Do not charge a new site for all earlier
tests or add another world when a read-only check can answer the question.

### Existing island with edits

[Release inspection](../../../reports/places_integration/20261230T191439186694Z/results.json)
on `e85fc67d2ea778938cb6` reproduced the
[earlier edited island](../../../reports/places_integration/20261230T175412831496Z/results.json)
in a fresh process. Four open gate and door leaves, the missing beacon,
102 surviving objects, 154 model types, 6,966 roads, 28 markers, navigation
digest and entrance at (975, 48, 978) all agreed. This is a private profile.

```powershell
py -3 -B $places integrate $id inspect --config release --recipe island --generator 38 --support revised --providers world --source 20261230T175412831496Z
```

A design-only iteration reused the eight existing signed targets.
The private staging tool now matches each target against retained
receipts when a native file changes. Its read-only verification recovered
eight of eight current targets and, excluding the current build, the two
unchanged player targets. No additional build or player data was needed.

### Gameplay clock qualification

The [protected release checkpoint](../../../reports/places_integration/20261230T191738425441Z/run.json)
ran with ordinary scheduling and graphics settings. The original route
completed 2,432 frames in each cadence. Gameplay clocks ranged from
1,980 to 2,535 MHz, median 2,520. Uncapped clocks ranged from 1,995 to
2,445 MHz, median 2,175. The first control fails the 10% limit by itself.
The command stopped before a second launch. These 4,864 frames provide
no candidate comparison. Use a matched environment before admission.
Do not change GPU settings or prompt for administrator access.

```powershell
py -3 -B $places benchmark $id replay --config release --support revised --providers world --checkpoints 20261229T153120901400Z 20261229T152905101951Z --source 20261230T134740460018Z
py -3 -B $places cost $id 20261230T191738425441Z
```

## Seed 1703 generation with the expanded reader

The strict eight-run comparison completed under the original 2 GiB private
ceiling. From TerraForest, repeat the comparison or read the retained
receipts without creating a world.

```powershell
$places = "addons/addon_places/tools/author.py"
$id = "place.next.hollow_yew"
py -3 -B $places benchmark $id validate --recipe island --seed 1703 --reference
py -3 -B $places audit $id 20261230T192000299413Z 20261230T192119358680Z 20261230T192237972248Z 20261230T192353916086Z 20261230T192515274640Z 20261230T192622974270Z 20261230T192752810308Z 20261230T192932810836Z
```

All three candidate runs produced Hollow Yew at (975, 48, 978). The
[reference](../../../reports/places_integration/20261230T192000299413Z/results.json)
and [candidate](../../../reports/places_integration/20261230T192932810836Z/results.json)
matched on the ordinary checks, navigation, all 6,966 roads, markers other
than the addition, parking, exploration, outdoor selections, lights, locks,
sleepers and water content. Two failed coastline proposals changed rejection
category in the second control only. The original 84 building lots became
85. Including the two watchtowers, the world log counted 86 and 87.
The new lot added 1,960 cells, 59 terrain operations, 103 props and one
marker. The 16 prop types use two additional handed door profiles.

| Measurement | Repeated controls | First pair | Second pair | Third pair |
| --- | --- | --- | --- | --- |
| Building stage, ms | 4,194 / 5,215 | 4,947 → 659 | 3,532 → 910 | 5,207 → 1,054 |
| Grading, ms | 5,473 / 4,823 | 5,920 → 3,106 | 4,362 → 5,120 | 7,376 → 5,266 |
| Task CPU upper bound, s | 68.22 / 68.69 | 70.16 → 51.97 | 57.80 → 73.56 | 83.05 → 72.27 |
| Task cycle upper bound, billions | 171.24 / 173.65 | 178.08 → 132.27 | 146.74 → 185.30 | 207.51 → 181.79 |
| Peak process memory, MiB | 1,912 / 1,996 | 1,992 → 1,885 | 1,919 → 1,897 | 1,963 → 1,872 |
| Peak stage object count | 17,834 / 17,905 | 17,926 → 17,402 | 17,905 → 17,464 | 17,890 → 17,364 |

Each run prepared 17 common inputs and 110 render models. There were
5,303 objects at exit in each control and 5,310 with the new site.
The task counters cover all regional work. The building stage improved in
each pair. Total CPU and grading moved both ways beyond repeat spread.
These mixed results and the clock qualification above blocked normal
creation at the end of the staged tests. The test family had used
2,085,804,027 bytes, leaving 58.8 MiB under its original 2 GiB ceiling.

## Installed development world

Following the [scoped decision](DEVELOPMENT.md) the installed debug and
release libraries use the tested Places implementation. These five isolated
processes used the ordinary game, a private profile and one new Inhabited
Island on seed 1703, terrain 38. No player saves or export were used.

| Check | Result |
| --- | --- |
| [Browser and creation](../../../reports/places_integration/20261230T193917529284Z/results.json) | Preview and playable plan agreed. 87 buildings, 28 markers, 6,966 roads and 9,351 edits. Marker 7200 at (975, 48, 978). The road was accessible with zero plants blocking the approach. |
| [Last World and enable](../../../reports/places_integration/20261230T194318292706Z/results.json) | Started with the authoring addon off, restored 103 objects and enabled the addon. |
| [Last World and disable](../../../reports/places_integration/20261230T194431390024Z/results.json) | Started with the addon on, matched all objects and switched it off. |
| [Walk and save](../../../reports/places_integration/20261230T194529393490Z/results.json) | The actor followed 40 stops from the road through the crypt and back, operating four leaves within reach in 3,052 simulation ticks. |
| [Fresh reload](../../../reports/places_integration/20261230T194719938371Z/results.json) | All four open poses and 103 objects persisted. The authoring addon remained off. |

[Street](../../../reports/places_integration/20261230T193917529284Z/street.jpg) ·
[Gate](../../../reports/places_integration/20261230T193917529284Z/gate.jpg) ·
[Courtyard](../../../reports/places_integration/20261230T193917529284Z/courtyard.jpg) ·
[Overhead](../../../reports/places_integration/20261230T193917529284Z/overhead.jpg) ·
[Crypt](../../../reports/places_integration/20261230T193917529284Z/crypt.jpg)

The final receipt counted 2,196,743,815 bytes of private scratch and
68,326,883 bytes of reports across the entire review family. Those figures
include prior builds, test profiles and terrain caches. They measure developer
storage. For actual per-site assets use `author.py footprint place.next.hollow_yew`.
Player visual review and an authorized packaged-build test remain open.
