# World generator UI and larger connected regions

## Seed reliability

**Open, 31 December 2026.** The [world generation standard](../../docs/WORLD_GENERATION_STANDARD.md)
requires the complete selected recipe on every seed. No universal fit or
visual acceptance has been demonstrated.

On 30 December two private Inhabited Island creations with seed 1703,
terrain 38, reached off-road publication and stopped. The
[control](../../reports/places_integration/20261230T123316208057Z/console.log)
and [Hollow Yew run](../../reports/places_integration/20261230T123135635187Z/console.log)
both had a Blackridge heap above a lower tunnel. The original heap at
local (4, 0, 59) failed deep support on turns 1 and 2. Commit `4fef89bd`
moved it to (5, 0, 57.5). [Original and corrected contact results](../building-expansion/hollow_yew/PLAY.md#reproduced-failures).
That change fixes one asset. A future contact rejection can still stop
the entire creation. These runs provide logs, not visual approval.

### Blackridge station support

The [source check](../../tests/coal_mine.gd) reconstructs the original
attachment on a private copy and excavates both levels in all four turns.
The [first control](../../reports/checks/20261231T074444804638Z/run.json)
and [repeat](../../reports/checks/20261231T074534920073Z/run.json) both
rejected turns 1 and 2 at the deep support scan. Turns 0 and 3 passed.
With the current layout all four turns passed. The separate
[ordinary](../../reports/checks/20261231T074145496641Z/run.json) and
[repeat](../../reports/checks/20261231T074245742244Z/run.json) runs before
adding the historical case passed 123 checks each.

The [local repair](../../addons/exploration/generation.gd) applies to the
[east station heap](../../addons/exploration/coal_mine.gd) of a newly
generated two-level mine. Match the failed support point against that
heap's native samples. Try the reserve at local (5, 0, 56.5) on a copy
inside the original envelope. Resurvey all props, including deep support
and clearance, before the existing atomic placement. Reject unrelated
failures, a second conflict or a changed terrain revision. The original
site, blocks, other attachments, cut commands, road access and inventory
quantities must stay intact. Existing saves are never scanned or repaired.

Reproduce on the source checkout from `TerraForest`. The control exercises
the historical rejection alongside the current preferred layout. Both
commands request only headless logs. The island check runs the native
region plan and earthworks in memory without publishing a save.

```powershell
py -3 -B tools/run_godot_check.py coal_mine --headless --timeout 150 --require "failures=0" -- --station-control --station-island=1703
py -3 -B tools/run_godot_check.py coal_mine --headless --timeout 150 --require "failures=0" -- --station-island=1703
```

In the [forced conflict check](../../reports/checks/20261231T074855455142Z/run.json)
the original two failures recovered. Replacing just the east heap's final
deep probe with an air column forced a conflict on each of the four current
rotations. All four alternatives retained four coal heaps and admitted
the lower structure. The heap snapshots restored byte for byte. Forcing
both positions to fail stopped at the second survey. A different unsupported
object, cancellation and a late terrain revision produced no placement.

### Island replay and cost

The [first replay](../../reports/checks/20261231T080247229549Z/run.json),
[control](../../reports/checks/20261231T080321467784Z/run.json) and
[repeat with island 42](../../reports/checks/20261231T080356103332Z/run.json)
passed 172, 137 and 177 checks on private desktops. On island 1703,
terrain 38, all three uncached plans kept 88 buildings, the mine at
(701, 47, 553) on turn 2, the same plan digest and the same 9,393
earthworks commands by hash. On that baked field the historical position
failed in the control and recovered in both trials. The current position
was unchanged in all three. Both locations passed directly on island 42,
turn 3, with 88 buildings and 9,829 commands. In the separate four-turn
excavations, a physics ray within tool reach hit the correct restored
heap ID on every turn.

| Island 1703 operation | Scans | Samples | Density scan time | Scan thread cycles | Elapsed including frames |
| --- | ---: | ---: | ---: | ---: | ---: |
| Valid station, control | 3 | 6,298 | 899 µs | 2,266,768 | 49.10 ms |
| Valid station, two trials | 3 | 6,298 | 709 / 764 µs | 1,798,175 / 1,935,912 | 49.02 / 48.94 ms |
| Original defect, rejected | 2 | 3,070 | 451 µs | 1,054,337 | 30.92 ms |
| Original defect, repaired | 5 | 9,368 | 1,098 / 1,361 µs | 2,766,846 / 2,825,466 | 81.88 / 82.00 ms |

Successful first choices do the same work with the same retained changes
of 67,004 static bytes and three engine objects. Recovery adds one complete
survey to the rejected attempt and retains the replacement prefab. Measured
static memory increased by 24,196 bytes and three objects during each
recovery. These are net changes, not a count of transient allocations.
The scans include in-memory transport. This operation has no GPU pass.
The two unchanged startup controls used 906 / 828 ms process CPU and
169.57 / 169.63 MB peak working set. The longer single-island replay used
27.84 s CPU and 307.03 MB peak against 26.89 s and 312.83 MB in its control.
Those processes perform different numbers of forced tests. The earlier
second historical run overlapped another job. Neither comparison establishes
an end-to-end speed change.

The [original trader route](../../reports/checks/20261231T074401331300Z/run.json)
and [repeat](../../reports/checks/20261231T080455950114Z/run.json) passed
14 checks each with 4,551 outbound and 8,631 return ticks on fresh plans,
22.19 s process CPU each and 252.58 / 250.65 MB peak. Two earlier attempts
at 07:53 UTC expired waiting for the runtime slot without starting Godot.
The [storage note](../../docs/DEVELOPMENT_RETENTION.md#seed-reliability-31-december-2026)
records the verification scope. Use the receipt and its adjacent archive
manifest when logs have moved to cold retention.

### Remaining work

1. Recheck a forced recovery through complete world creation, pickaxe
   harvesting, quest completion and fresh-process restore when a full
   integration fixture is available. The restored ray, regional bake and
   simulated road journey cover separate parts of that route. Inspect the
   station from ground level before visual approval.
2. Move checks of the combined excavation, construction and exposed model
   surfaces into native planning. The [hillside survey](../../addons/volumetric_terrain/native/exploration_sites.hpp)
   accepts a floor at 12 m while [Blackridge's lower works](../../addons/world_runtime/native/blackridge.cpp)
   require 13 m or higher. The [planner](../../addons/world_runtime/custom_world_plan.gd)
   can reject that fit after selecting the mine. This is a code-level
   mismatch. No failing seed has been identified for it yet. Exercise the
   12 m and 13 m boundaries on the native planner, retain other caves'
   rules and prove that the next valid hillside keeps the required route.
   Check every mandatory dependency before preview.
3. Implement bounded local and district backtracking and a constructive
   last layout per supported preset. Retain the requested seed, cost and
   quality limits. Start with the [Shuffle regressions](#shuffle-failures--2026-11-13)
   and [interrupted Westhaven control](../places-library/ALDER_RUN_DEVELOPMENT.md#layout-and-cost)
   on island seed 0. An interrupted survey is unresolved evidence.
4. Require the seed sweep, forced failures, matched timing, actual gameplay,
   save and reload, multiplayer and visual evidence in the standard before
   claiming full coverage. Keep the final publication gates throughout.


## First-play publication and actual control release — 2026-11-28

[Current evidence](../../docs/COLD_GENERATION_REUSE.md#native-first-play-publication-and-corrected-control-release-timer--2026-11-28)
records **72.354 s cold Generate-to-control**, including the ordinary entry
presentation, with vegetation enabled. The **30 s requirement remains failed**;
there is no demonstrated overall speedup in this iteration. Earlier measurements
labeled Generate-to-play ended at loading readiness, before controls unblocked.
The corrected test retains both boundaries; historical raw evidence is preserved.

Native model queues avoid scanning unstarted archive regions, upload each finished
page once and use a bounded startup allowance. Native tree/boulder batches reuse
bounds, water roots and road probes. First-play loading is 15.100 s versus the
prior 16.526 s, but generation alone is 46.791 s. Planning, scene/data preparation
and reused landscape packets still need work. Native equivalence and archive
pressure checks pass; all 130 full functional
assertions pass, but the known interaction shutdown leak rejects strict integration.

Remaining closure needs the corrected full clock below 30 s across broader seeds,
clean creation/save/reload, unchanged vegetation/content/readiness and native
ownership/cancellation checks. The intermittent RefCounted exit warning, broad
plain terrain, repetitive towns, human visual approval and whole-frame performance
remain open. Original compiled-plan bytes and the user's saved world are protected.

## Planning and startup overlap — 2026-11-28

[Full evidence](../../docs/COLD_GENERATION_REUSE.md#planning-and-startup-overlap--2026-11-28)
measures **64.241 s cold Generate-to-play**, down from 70.772 s with vegetation
enabled. All 129 creation/interaction/fresh-restore checks pass and all three
processes exit cleanly in this run. The **30 s gate remains failed**. Scene/data
initialization improves 14.744 → 9.172 s; first-play loading remains about 16.5 s,
with a longer object-visual tail after landscape readiness. The earlier sporadic
zero-reference warning, broader world quality and 60 FPS remain open.

## Native startup batches — 2026-11-28

**Faster, still above the target.** [Complete evidence](../../docs/COLD_GENERATION_REUSE.md#startup-native-batches--2026-11-28)
measures **70.771693 s cold Generate-to-play**, down from 84.626608 s with
vegetation and readiness unchanged. Native parallel landscape reconstruction,
cached lighting, model merging and local water invalidation preserve exact
reference output. All 129 full functional assertions pass; the known shutdown
warning still rejects strict integration. All six lake captures were inspected;
earlier broad terrain/settlement quality and human approval remain open.
Scene/render preparation, planning and the object-visual tail still prevent the
30 s gate from closing. The owned fixture and captures are cold-retained through
the full run's manifests; no existing player save was retired.

## First-play map and native reuse — 2026-11-28

**Map rebuild fixed; overall performance remains partial.**
[Evidence and remaining work](../../docs/COLD_GENERATION_REUSE.md): the full
cold path is **84.626608 s** versus the earlier 99.468834 s. Water, Blocks,
Objects and terrain reuse saved maps with no rebuild queries. Native exact
height sampling, prefab hashing and immutable retry inputs remove repeated
work. All 129 functional checks pass; the zero-reference exit warning still
rejects strict integration. The 30-second requirement, scene/landscape startup,
remaining native migration and human quality approval remain open.

## Native shore habitats — 2026-11-28

**Partial refinement; human visual approval and broader world quality remain
open.** New ordinary **Inhabited island · living shores** worlds use immutable
terrain 38 / LFP1 v3. Native multi-source physical filling fixes the cut-off
returning lake arm: deep missing samples fall from 92 to zero. Continuous signed
bank distance removes the intermediate dry-bank crease. Broader rolling banks
and persisted woodland/meadow blends retain ordinary grass and ferns. Existing
terrain fields and the protected human save remain unchanged.

The final laboratory passes 91 checks; native physical integration passes 87,
including 18 legacy fingerprints and complete seed-1703 water restoration. The
ordinary final run `reports/inhabited_island_world/20261128T155417394546Z` passes
128 functional creation/interaction/fresh-restore assertions. All six lake views
were inspected. **Cold Generate-to-play is 99.468834 s**, failing 30 s. Creation
exits cleanly; interaction and restoration retain the known zero-reference
shutdown warning. That baseline's first-play Water rebuild is fixed by the
newer entry above; the original measurements remain retained.

![Final rounded inner arm and continuous banks](../../reports/inhabited_island_world/20261128T155417394546Z/island_lake_2_overview.png)

Unedited final source-game capture, seed 1703 / terrain 38. The formerly cut-off
inner tip is rounded and the bank join is continuous. Grouped trees and rolling
shoulders are present. Broad smooth land, simple hills and disconnected-looking
settlement composition still need authored refinement; this is not acceptance
of the entire island or a frame-rate claim.

![Final lake ground-cover review](../../reports/inhabited_island_world/20261128T155417394546Z/island_lake_2_shore.png)

Same final run, ordinary vegetation flags: grass, ferns and trees are visible.
Generated by `tests/production_buildings.gd`; inherited asset terms are unchanged.
Earlier rejected terrain-37 and intermediate terrain-38 evidence is preserved.
See [SHORE_HABITATS.md](../../docs/SHORE_HABITATS.md) for code, reproduction,
binary inspection, timing breakdown, exact receipts and archive restoration.

Return at human ground/overview review and the next native performance pass.
Closure requires broader complete seeds, physical contacts/edits/reload, clean
exits and the unchanged full cold path below 30 s. Countryside authorship,
connected town/city graphs, continuous drainage and missing infrastructure remain
separate unfinished work. The historical angular-margin diagnosis below is now
superseded by the physical fill fix above; its screenshots remain the baseline.

## Inhabited island — 2026-11-28

Human review: a good start, but lakes are arbitrary/unappealing, terrain and empty
countryside are too primitive, and city/town planning needs authored variety.
The missing grass came from omitted normal content flags in the human launcher,
now corrected. The normal browser already supplies those flags. The requested
tree-density improvement is separate from that regression.
The corrected read-only island check passes 11 assertions and strict exit checks;
all save companions remain byte-identical. Its inspected `island_grass_restored.png`
is under `reports/generation_lab/20261128T122038255528Z_ecology`. This proves
presence for the recorded view, not enough trees at every destination or 60 FPS.

### Historical terrain-37 shores

The previous [generation laboratory](../../docs/GENERATION_LAB.md) has v2 cove/shelf,
variable-bank, ridge and coast primitives. Its selected horizontal lake guides
are integrated as immutable terrain **37**, exposed by **Inhabited island · varied
shores**. Runtime uses native fixed records and spatial bins. See the
[native guide field](../../addons/world_runtime/native/island_lake_field.hpp),
[versioned shape primitives](../../addons/world_runtime/native/landform_shapes.hpp)
and [frozen authoring data](../../addons/world_runtime/assets/island_landforms_v37.json). The separate
terrain-36 human save is unchanged. Version-1 laboratory replay remains exact;
rejected sea-spill, water-budget and precision trials remain available.

Historical final run `reports/inhabited_island_world/20261128T141848823804Z` passes **116
functional assertions**, including ordinary creation, bridge/building checks,
interaction and fresh save restoration, with ground cover enabled. Cold-plan
Generate-to-play is **94.855197 s**, failing 30 s. Strict QA rejects the known
zero-reference shutdown warning in interaction/restoration. A preceding native
resource-loading crash remains unexplained; the successful retry is not a fix.

At that milestone all six lake views were inspected. Distinct curves and visible grass/ferns/trees
are established, but broad plain areas, smooth banks and sparse planting remain.
**Partial refinement; world quality is not accepted.** Lake 2 also has an angular
near-margin patch in the overview. Reproduce that view with resident-terrain and
water diagnostics before attributing it to shape, streaming or publication.
Then add reusable shore habitat compositions and connected town/city graphs;
require ground/overview review, physical edits/reload and broader fitted seeds.
The coverage masks do not yet change production tree density. Human approval,
continuous drainage, missing infrastructure and performance qualification remain.

![Historical lake 2 shore with ordinary vegetation](../../reports/shore_habitats_20261128/legacy_inspection/island_lake_2_shore.png)

Inspected source-game capture, seed 1703, terrain 37: water meets the grassy bank;
ferns and trees are visible. This is presence/contact evidence, not a density or
frame-rate acceptance claim. The screenshot HUD is not a performance benchmark.

![Historical lake 2 overview and angular margin](../../reports/shore_habitats_20261128/legacy_inspection/island_lake_2_overview.png)

Same run, aerial view: the long curved outline is integrated, while the angular
near-margin patch and plain surroundings were unresolved. These are unedited
Godot captures made by `tests/production_buildings.gd`; inherited asset terms
remain unchanged. This historical run is now cold under `captures.archive.json`
and `review_captures.archive.json`, with the exact QA world under
`world.archive.json`. The two displayed witnesses were restored byte-identically
into the new `reports/shore_habitats_20261128/legacy_inspection` directory and
pinned for comparison; `legacy_witnesses.archive.json` records their provenance.
Restore other archived evidence into a new inspection directory.

Historical first island milestone:

A separate ordinary recipe uses the user's island survey/design reference and
existing buildings: 36 buildings in three city quarters, two 16-building towns,
four smaller communities and two lookouts, with connected roads and three bridges.
Native field 36 and binary recipe profile 2 remain distinct from Metropolis.
109 creation/interaction/restore assertions pass; strict QA retains the known
zero-reference shutdown warning. The exact save `Island_1703_b743c970` is protected
for human review. Cold-plan Generate-to-play is 80.142 s, failing the 30 s target.

The inspected certified map still has a nearly square coast, very straight long
lakes and fragmented street clusters. These remain design defects for review,
alongside missing continuous waterways and infrastructure. Human/ground-level
acceptance and broad-seed validation are pending. Map provenance and exact
pixel hashes are in `reports/inhabited_island_world/20261128T112502004352Z/map_decode.json`;
`certified_map.png` combines the generated world's certified terrain/water/building
rasters, without invented geographic features. The source image stays in the chat.
See the [design, scope and acceptance record](../../docs/INHABITED_ISLAND.md).

## Metropolis recipe — 2026-11-27

2026-11-28 native road/foundation batches, save/map publication and resource
reuse pass 109 integrated functional assertions with unchanged map hashes.
The complete Generate-to-play measurement is 89.903 s with a cached plan;
the preceding cold run is 119.416 s. **The 30-second whole-path target is open**,
and intermittent zero-reference exit warnings still fail strict acceptance.
Exact evidence, failed trials and remaining work are recorded in the
[native generation contract](../../docs/NATIVE_GENERATION.md#roads-foundations-map-and-publication-batches-2026-11-28-in-progress).

Native processing migration is in progress under
[NATIVE_GENERATION.md](../../docs/NATIVE_GENERATION.md). Outdoor placement, the
ordinary main-building pass and generated-world storage verification now run in
native code. Main-building generation reuses private prefab definitions and no
longer refreshes the construction palette. The binary inspector
provides JSON recipe authoring and restricted label management while retaining
native authoritative storage. This does not close the remaining script-driven
planning, remaining foundation/population orchestration, component format or
world-quality work. Thirty-second creation remains a measured target to pursue,
not an achieved result; save/map and generation-scene costs remain substantial.

Source integration and final-terrain checks pass for a city of 36 buildings,
six eight-building communities, 52 m / 40 m lake bridges and a 28 m seasonal-gully
footbridge. The ordinary starting recipe is **Metropolis & inhabited region**.
Its three grand buildings are named map destinations. Blocks must connect to
existing streets before acceptance; the regional network reuses those streets.

[Recipe contract, retained failures and exact evidence](../../docs/METROPOLIS_REGION.md).
The final 297-check source run validates all 84 buildings, sidewalks, bridge decks/end
supports, normal preview and independent cache identity. It does not establish
normal saved-world publication, fresh restoration, installed scope, user visual
approval or populated performance. Temporary QA headroom is explicitly approved;
normal generation/publication now passes after model-preservation and room-survey
corrections. The final source workflow passes 6 creation, 66 interaction and 23
fresh-restoration assertions; its exact test world is verified and cold-retired.
Earlier intermittent exit-cleanup warnings remain tracked in the contract and
are not universally resolved. Earlier Shuffle fixes and their installed evidence
below are retained.

![Metropolis recipe in the ordinary creation screen](images/metropolis-preview-2026-11-27.png)

Inspected source preview, seed 1703: three city quarters, six outlying communities,
86 buildings including two lookouts and three bridges. The regional road count
excludes embedded block streets. This overview does not approve street-level
terrain fit or populated-world performance. Exact capture provenance is in
[`images/manifest.json`](images/manifest.json).

![Saint Brigid in the generated civic quarter](images/metropolis-cathedral-world-2026-11-27.png)

Saint Brigid on its surveyed coastal street. The original fabric and attached
objects survive normal publication/reopening; the deep crypt is excavated below
the street. This is placement evidence, not approval of every entrance or route.

![Foundry Court against the hillside](images/metropolis-foundry-world-2026-11-27.png)

The sixty-flat court fits a separate street frontage beside the natural hillside.
The city grows through connected, individually fitted blocks rather than one
large flattened rectangle.

![Needle Street and its neighboring buildings](images/metropolis-needle-world-2026-11-27.png)

The ten-storey tower shares its frontage with medium and smaller buildings.
Green intervals between quarters remain visible; urban cohesion and density
remain subjects for ground-level and user review.

![The second large lake bridge](images/metropolis-large-bridge-world-2026-11-27.png)

The 40 m lake crossing joins both banks; the other large crossing is 52 m. A
separate 28 m footbridge spans a shallow seasonal gully near a community. These
uncontrolled captures are not a 60 FPS qualification. The original capture
paths and hashes remain in the image manifest, including after cold retention.

## Shuffle failures — 2026-11-13

Reported seeds **474546765** and **1729662740**, **Frontier expedition**; the ordinary UI enables buildable terrain (generator 29).
The green `PLAN UNAVAILABLE` headline concealed the useful explanation below
its map. Failures now use a contrasting error color and put the seed, cause and
recovery guidance inside the empty map. Resource/worker failures use the same
path; stale results cannot replace a newer recipe's message. Reasons are logged.

Installed corrections in plan v52:

- Direction-aware native road search retains incoming-edge state, so valid
  forward return loops can revisit a junction; illegal reversals remain rejected.
- Regional route construction chooses shortcuts with incoming-direction state,
  preventing backwards bends. Existing street/crossing heights participate in
  corridor search, instead of rejecting the same completed route repeatedly.
  Short fitted street sections remain in published navigation.
- A failed mine/trader fit excludes that civic site from the next bounded layout
  attempt; changing unrelated settlement hints no longer repeats the same site.
- Mine surveying now receives stops with legal forward routes out and back,
  rather than every node in an undirected road component. Native incoming-edge
  traversal and reverse reachability preserve the actual shortest outward route.
- Mine access tries bounded alternative stops and deterministic survey orderings
  before relocating settlements. Terrain/roof/road limits remain unchanged.
- Native street planning surveys the complete support and shoulder footprint (7.5 m
  for the current grid policy), with a small grade tolerance reserve, instead of
  selecting grades from the earlier 5.5 m strip. Legacy sampling stays unchanged.
- If preferred district locations fail, a deterministic bounded survey searches
  the whole region, retaining all requested districts, buildings and terrain limits.
- District candidates validate the final road support envelope before selection;
  unsuitable sites can be replaced instead of failing only after global routing.
- Generation packets omit curve-table suffixes beyond the native sampled bounds,
  avoiding duplicate data that exceeded the unchanged 4 MiB command budget for
  seed 1253652533. Prefix indices stay unchanged to preserve exact voxel bytes.
  Native admission failures now return explicit format/count/byte-budget reasons.
- Cubic road endpoints use their authoritative shared endpoint heights to avoid
  false fixed-grade disagreement from floating-point evaluation.
- Introduction-enabled civic districts use their sixth lot for the existing
  approved C1 house. Preview checks the same upstairs spawn contract as generation
  (within 200 m of the trader); cached reconstruction retains this recipe choice.
  Existing saves and approved building geometry remain unchanged.

![Visible failure explanation](images/shuffle-failure-2026-11-13.png)
Survey UI, 1920×1080: regression-injected original failure reason for seed
474546765. Inspected message layout; this is not a claim that the corrected seed
still fails.

![Recovered shuffled seed](images/shuffle-success-2026-11-13.png)
Actual automatic preview for seed 474546765, Frontier expedition, terrain 29, v48:
52 buildings, six districts, 6.32 km regional roads and 3.05 km trails.
Inspected source UI; ground-level world-quality approval remains separate.

![Reported seed recovered with default settings](images/shuffle-1729662740-pack-success-2026-11-13.png)
Actual installed-PCK automatic preview for seed 1729662740, Frontier expedition,
buildable terrain 29, v52: 52 buildings, six districts, 4.32 km regional roads
and 2.20 km trails, using the supported diagnostic engine. Inspected; optional
loops/trails remain terrain-dependent.

![Reported error displayed clearly](images/shuffle-1729662740-pack-failure-2026-11-13.png)
The user's original error injected into the real UI for a presentation regression;
seed and reason are visible in the map area and the heading uses the error color.
Earlier source [success](images/shuffle-1729662740-success-2026-11-13.png) and
[error](images/shuffle-1729662740-failure-2026-11-13.png) captures are retained.

Engineering evidence:

- `reports/checks/20261113T083907907846Z`: reported seed 1729662740 passes actual
  default terrain 29, complete preview bake, six districts, 50 settlement
  buildings, nearby approved spawn and cached plan identity.
- `20261113T084005808581Z`: ordinary asynchronous UI preview succeeds for that
  seed and terrain 29; error color/reason/reset checks pass. Both 1920×1080
  captures were inspected and retained as `shuffle-1729662740-*-2026-11-13.png`.
  Broader default-mode and installed-package results follow below.
- `20261113T085528677851Z`: actual default terrain 29, seed 1729662740, passes
  all ten data-generation/game-reopen checks with the graphical renderer:
  52 buildings, 7,616 edits, 12 lakes, exact recipe, ore continuity and unchanged
  canonical bytes during read-only verification. The fixture skips photographs
  and map-raster capture; it does not establish ground-level visual acceptance.
  Saved fixture `queued_generation_c1e95b4a14ca` remains ready; its derived plan
  is hash-verified in the report's receipt-owned archive.
- `20261113T084119892558Z`, `20261113T084344352878Z`,
  `20261113T085905407676Z` and `20261113T090152933952Z`: all **32 distinct default
  terrain-29 seeds pass**, including both reports, all ten permanent cases and
  22 deterministic random seeds. Every case passes preview bake, cache/spawn,
  district/building counts and non-trail regional forward-turn checks.
- `20261113T090611104228Z`: 43 road-journey assertions pass, including short
  fitted sections in published navigation and legal mine stop/return filtering.
  `20261113T090630708400Z`: connected-grade/collision checks pass.
  `20261113T090643205508Z`: exact curve-compaction terrain parity, three legacy
  bake/staging cases, transaction rollback and explicit 4 MiB rejection pass.
- Export gate `reports/building_standards/20261113T090825869264Z` passes all
  source/release building checks. Installed PCK is 628,451,508 bytes with 14
  matching external DLLs; packaged startup and house-light checks pass.
  Follow-up packaged default UI, 43 road assertions, terrain parity and all ten
  known seed cases pass in `reports/shuffle_pack/20261113T091241131222Z`.
  Both exported UI captures were inspected and retained in this issue's images.
- `reports/shuffle_pack/20261113T091722671446Z/release_native/absolute_cache`:
  both reported seeds pass planning and native terrain baking with the exact
  installed PCK and all seven **release** native libraries. The native variant
  and installed terrain DLL hash are asserted/recorded. The first probe used a
  read-only resource path for its cache and is retained as a failed harness run;
  the corrected filesystem-cache run is clean. Private cache/native hardlinks
  are hash-verified in `native_cache.archive.json`, with drivers/logs retained.
- `reports/shuffle_pack/20261113T092424264289Z/queued_generation`: default seed
  1729662740 passes all ten installed-package data-generation/game-reopen checks.
  `fresh_process_reopen` then passes all ten checks in a **separate process**;
  before/after canonical hashes match the creation receipt. These graphical
  checks use the supported diagnostic engine with the installed PCK/DLLs.
  `shipping_startup` separately passes startup of the actual standalone executable.
  The executable intentionally disables external script/path overrides; no
  external-driver result is presented as a standalone-executable UI check.
  Exact final sources, package and receipts are recorded in that folder's
  `verification_summary.json`.
- Failed default-mode investigations are retained in `20261113T082502859060Z`,
  `20261113T082635835893Z`, `20261113T082743028573Z`, `20261113T083002008268Z`,
  `20261113T083203091672Z`, `20261113T083356190153Z`, `20261113T083551613715Z`
  and `20261113T083720968675Z`. The last two isolated route simplification and
  crossing validation; all earlier failed attempts remain evidence, not passes.

- `reports/checks/20261113T062136813869Z`: 39 native road-journey assertions pass,
  including a forward loop that revisits a shared departure/return junction.
- `20261113T062204749813Z`: connected grading, cubic-endpoint regression and baked
  collision checks pass without changing cut/fill limits.
- `20261113T064154850015Z`: previews, cache identities and approved nearby starting
  houses pass for 1703, 474546765, 42 and 123456789.
- `20261113T063135741149Z`: error/reset/missing-reason checks and real asynchronous
  recovery of the reported seed pass; both captures inspected.
- `20261113T063247864036Z`: all 10 production data-generation/save/reopen checks
  pass for seed 474546765 in terrain 31: 52 buildings, 10,245 edits, 12 lakes, exact recipe and
  ore continuity. Photographs/map raster generation is deliberately skipped by
  this fixture; it does not prove every entrance or visual quality.
- Retained failures: `20261113T061610911158Z` (four original shuffled failures),
  `20261113T062058318386Z` (intermediate partial correction),
  `20261113T062704075731Z` (previously unchecked introduction-house distance),
  `20261113T062913881303Z` (extra house incorrectly treated as civic map metadata),
  `20261113T063024251763Z` (old generation fixture omitted normal vehicle provider).
  The fixture now uses the same fleet provider flag as normal generation.

Retained investigation history: v48 still failed 2147483647 and the user's
new seed 1729662740. These exposed incomplete road-footprint surveying and local
site-search exhaustion; v50 corrects both mechanisms. The v50 sweep in
`reports/checks/20261113T065133471997Z` passed all nine known regression seeds
(including both user reports, 2147483647 and 987654321) plus four deterministic
random seeds before it was deliberately stopped to avoid interfering with the
human FPS capture in another chat. This interrupted run is not a 32-seed pass.
The completed final-binary sweep `20261113T070732584514Z` then passed 31/32
previews and caught seed 1253652533 exceeding the bake command byte limit.
Retained diagnostic `20261113T071748680601Z` records 4,234,848 bytes.
After lossless curve suffix compaction, `20261113T071957579099Z` passes exact
terrain-byte parity for curved roads in both directions, ordinary/staged baking
for three legacy seeds, and rollback checks. The corrected sweep `20261113T072132520978Z` passes all 32 distinct seeds in
terrain 31 (natural ground),
including all ten permanent regressions and deterministic random coverage. Every
case completes preview baking, cache digest/spawn checks, all six districts and
all 50 settlement buildings (plus two optional fitted lookouts in this sample).
The first packaged UI check (`reports/shuffle_pack/20261113T075011544963Z`)
exposed a fixture mismatch: the UI selects terrain 29 with buildable ground on,
but the inherited sweep hard-coded 31. Its failed trader/mine route is retained;
the 32-seed natural-ground pass is supplementary, not proof of default readiness.
Tests now derive terrain mode from the same launch helper as the UI. The newer
default-mode preview, UI and graphical save/reopen checks above pass; the full
default sweep and scoped final package validation above are now complete.
The terrain-31 headless generation run `20261113T073707273410Z` passed all ten
functional checks but logged a dummy-renderer error; it is not a clean check.

Earlier failed trials remain evidence, including `20261113T064205074856Z` and
`20261113T064910326806Z`. No cut/fill budget or requested content was reduced.
User visual approval and all-seed/world-quality acceptance remain open.

## Images

The later [natural-map update](../natural-world-map/README.md) replaces default
gold road/mineral annotations and switches Regional belt to woodland. The images
below retain the earlier grassland/overlay baseline. Town clustering is unchanged
by that follow-up, as requested by the user.

![Distributed regional-belt preview](images/distributed-regional-belt.png)
Current installed package, seed 1703, coastal grassland, twelve lakes and nine
districts across all four quadrants. Actual plan: 104 buildings, 4.30 km regional
links and 5.36 km trails. Optional loops reduced by terrain limits, as reported
in the UI. Inspected at 1920×1080; ground-level world quality awaits player review.

![Distributed small-window settings](images/distributed-landscape-720.png)
Current package, seed 1703, custom four-district coastal recipe at 1280×720.
Settings and generation actions remain accessible alongside the actual plan.

### Earlier baseline — retained comparison

![Regional-belt creation preview](images/regional-belt.png)
Earlier source build, seed 1703, inland grassland, three centers × three districts. Actual
planning preview: 104 buildings, 5.14 km regional roads, 3.99 km trails. Inspected
at 1920×1080; not a ground-level quality approval of all nine districts.

![Settlement controls](images/settlements.png)
Source build, seed 1703, custom two-town/four-district coastal recipe. Settings
are independent controls, not merely names for unchanged generation. Inspected.

![Small-window grid settings](images/landscape-720.png)
1280×720, Landscape tab scrolled to the grouped grid preferences. Inspected for
reachability; controls scroll independently of the live map and generation actions.

## Changes and verification

### Distributed generation follow-up

- Cause: four fixed lake anchors and central/west-biased town hints limited spread.
  New terrain profiles 24–27 spread up to twelve irregular lakes and use northern,
  southern and opposite-side settlement search regions. Expanded multi-town
  layouts require eastern districts; the largest preset is now coastal.
- Regional routing shares a bounded native graph, rejects retraced optional
  links and deduplicates grading segments. Unsafe optional loops are reported
  and reduced, not allowed to break required connections or terrain-fit limits.
- Native map surveys skip proven-empty height ranges; roofs, excavation and
  water visibility retain the old raster results. Generation-only batching
  increases throughput without raising gameplay worker admission.
- Loading twelve lakes exposed contact-vector over-allocation: 140,112,600 bytes
  after restore versus 123,112,824 with exact reservation on the original deep
  seed-1703 fixture. The former exceeded the existing 128 MiB capture limit.
  New distributed small basins are five metres deep, leaving more storage headroom;
  legacy terrain fields and player saves are unchanged. Unmodified ocean caches
  are omitted from storage capture; edited sea and lake quantities remain exact.
- A two-point regional route exposed an out-of-range photograph index; the middle
  view now selects a valid segment, with empty/single/two/multi-point regression cases.
- Early retained failures: `20261028T103706_distributed_flow` (four-lake catalog
  cursor), `20261028T103939_distributed_flow` (two-point photograph),
  `20261028T104525_distributed_flow`, `20261028T105306_distributed_flow`,
  `20261028T105714_distributed_flow`, `20261028T105918_distributed_flow` (water capture),
  and `20261028T110248159767Z` (deep-basin budget and test-held snapshot reference).
- `20261028T105103_distributed_flow` timed out with 26/28 nearby vegetation regions
  ready during photography. This isolated timeout remains unconfirmed, not declared
  fixed by the water allocation change; reproduce with pending cover-job diagnostics.
- Final source: `20261028T110852397084Z` passes all five presets / 46 assertions;
  `20261028T111750707316Z` checks all 104 baked clearance envelopes.
  `20261028T110804419225Z` passes 61 distribution, old-field and cache assertions:
  twelve lakes / four quadrants for seeds 0, 42 and 1703 in all four new profiles,
  eighteen byte-identical legacy field signatures and three smaller inland plans.
  `20261028T104501961542Z` passes five photograph segment cases.
- `20261028T110748705072Z`: three twelve-lake bake/restore/capture cases pass.
  Resident storage is 89.7–90.2 MB; snapshots 48.4–48.9 MB, inside unchanged limits.
  `20261028T110309330218Z` checks pristine/edited/empty ocean storage ownership;
  existing frozen-snapshot and deferred-save suites also pass.
- `20261028T110929_distributed_flow`: full 104-building creation, photo/map baking,
  publication, play, save and reload pass 42 assertions in one window. Creation
  phase: 96.19 s; full fixture: 177.23 s including travel/reopen. Different terrain
  and water coverage prevent treating the earlier baseline as a controlled timing
  comparison. Report: `generation_reports/6811c419491ae9e2add2d97837d38cd5/run.json`
  in TerraForest app userdata; fixture: `reports/world_generator_city/result.json`.
- Installed package: `20261028T111244_distributed_pack/run.json` records all DLL
  hashes and passing recipe, distribution, map, water-storage and rendered UI tests.
  Pack SHA-256: `9413c5e6bd942b24e8bb7dc02ece301a97520a3f6b220c5642f5d96abac95c0e`.
- Controlled nine-case native map comparison retains identical pixel/visibility
  hashes. Aggregate visibility work: 201.188 → 8.451 ms; patch work: 267.229 →
  5.543 ms; calls: 250 → 75. Evidence: `reports/pack_distributed/map_efficiency/result.json`.
  These are isolated operations on this machine, not total loading or FPS claims.

### Earlier UI / larger-recipe baseline

- Three settings tabs, five editable presets, live actual-plan map and counts.
- Native recipe v6: up to nine districts, interconnected roads, existing offroad/biome controls.
- Bounded outer site search and consistent claimed-site reservations; unchanged cut/fill limits.
- Extended finite generation budgets and binary plan caching; no per-frame planner work.
- Production generation caught false buried-house failures: clearance sampled rounded-down
  lattice points instead of the fractional probe position. It now uses native interpolation.
  The small cellar also declares the same five-metre surface band as its buried shell;
  solid rooms are still rejected, underground walls are not mistaken for filled rooms.
- `reports/checks/20261028T092859632590Z/`: 104-building production data generation,
  6,190 native edits, save/reopen, exact recipe and ore continuity, no cursor capture;
  10 assertions pass. Photos/map rasters deliberately skipped in this fixture.
- `reports/checks/20261028T093027047714Z_generator_ui/`: rendered UI, both resolutions,
  preset/custom propagation, debounce/stale work and largest actual map pass.
- `20261028T091621467943Z`, `20261028T091622465312Z`, `20261028T091624334323Z`:
  native road-contact/collision, staged generation rollback and legacy recipe checks pass.
- `20261028T093308150442Z_city_flow`: full nine-district creation, photo/map baking,
  publication, play, save/reopen and exact approved-building cells pass 42 assertions
  in one OS window. Entire check takes 190.6 s, including travel/reopen/verification;
  it is not a generation-time or gameplay-FPS benchmark. Player worlds stay untouched.
- `20261028T093808352136Z`: all five presets pass 45 native-plan/codec/cache assertions.
  `20261028T093835072262Z`: all 104 building clearance envelopes are clear after baking.
  `20261028T093904660667Z`: 56 C1 geometry, traversal and default-plan assertions pass.
- `20261028094212Z_generator_pack`: packaged 45-option checks, binary navigation
  restore and rendered UI pass with all 14 external DLL hashes matching source.
  Pack SHA-256: `44d31313cb5a082871f4bec4b2fc16ebd8bce70666a6d6a7225ffea90ecb3cad`.
- Release-DLL recipe and road-contact/collision checks pass separately; evidence:
  `reports/world_recipe_native_release.json`, `reports/connected_road_native_release.json`.

## Remaining / resume here

- Maximum inland seed 1703 now fits nine districts / 86 buildings, including the
  approved city additions. An eastern-half fallback replaces the failed narrower
  search without relaxing terrain budgets or accepting a west-only cluster.
  Plan evidence: `reports/checks/20261028T154736525012Z`; production data generation
  and fresh loader: `20261028T153306904424Z`. The earlier failed trial remains;
  multi-seed maximum-layout and world-quality qualification are still open.
- Current biomes only alter temperate woodland/meadow coverage. Climate materials,
  weather and new asset ecosystems require explicit native/asset work and review.
- Experimental city regions reuse approved buildings. Zoning, a continuous urban
  street plan and all-district access are not accepted yet. Six newly approved
  designs now form mixed-use expansion districts; [populated-world evidence](../city-buildings/README.md#generated-world-integration)
  includes all six player/NPC approaches and six vehicle bays, not universal access.
- More seeds, weak-hardware profiling, all-district vehicle traversal and long-play budgets need
  dedicated evidence before claiming universal generation success or city quality.
- The earlier full-flow fixture failed to open its background map for the screenshot.
  The current fixture opens it explicitly; its inspected `material_map.png` shows
  all nine district labels while derived layers are still updating. It is not a
  completed water-raster image; completed baking checks and creation-map images
  are separate evidence. Capture the fully settled map for final visual review.
- Preserve current player saves. New controls apply to new worlds; do not regenerate old saves.

## Reproduce / retained failures

- Worlds → Create world → Regional belt; seed 1703; Generate & play creates a new slot.
- Headless: `python tools/run_godot_check.py queued_generation --headless --timeout 300 --require "QUEUED_GENERATION checks=10 failures=0" -- --city-generation --distributed`.
- Failed initial UI/plan runs remain in `reports/checks/`: `20261028T085659510035Z_generator_ui`
  (small-window layout), `20261028T090030901239Z` (reserved exits),
  `20261028T090257388444Z`, `20261028T090922368468Z` (footprint cap),
  `20261028T091025504385Z` (mineral command cap), `20261028T091318457135Z` (plan cache),
  `20261028T091945984578Z`, `20261028T092702417247Z` (production clearance).
- `20261028T092302754186Z` retains the 42 small-cellar wall probes that exposed
  missing surface-band metadata. Do not count these failures as passes.
- Implementation contract: [WORLD_GENERATION_RECIPES.md](../../docs/WORLD_GENERATION_RECIPES.md).

Original code changes and regression fixtures are AI-assisted implementation for
the reported Shuffle failure; no external code/assets or dependency upgrades were
introduced. Existing prefab geometry, notices and third-party terms are retained.
