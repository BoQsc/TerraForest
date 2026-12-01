## Saved shoreline corruption investigation — 2026-11-30

2026-12-01 follow-up: the latest island's uncapped performance baseline completed
shoreline blasts, bucket transfers and pickaxe mining, but **failed the lake's
2 cm terrain-waterline assertion**. This was recorded before the new terrain
publication optimization. The prior scoped cache-producer repair is not evidence
that this contact requirement passes. Preserve and reproduce
[the failed run](../../reports/checks/20261201T065122129710Z/run.json) and
[post-blast lake view](../../reports/checks/20261201T065122129710Z/player_lake_after.png);
the view shows the excavated lake after water publication, not proof of 2 cm
contact accuracy. Root save hash remained unchanged. Contact diagnosis and a
passing strict repeat remain required; see the linked
[performance investigation](../runtime-performance/WALKING_LAB.md#latest-saved-world-investigation--2026-12-01).
The [final no-screenshot repeat](../../reports/checks/20261201T092636915423Z/run.json)
again has 78 passing assertions and only this waterline assertion failing;
the failure is reproducible and is not closed by the terrain bookkeeping change.

- Status: Scoped Windows terrain and ground-impact repair validated; required checks pass.
- User review: Original gameplay was rejected. Final captures were agent-reviewed;
  user visual acceptance is not claimed.
- Scope: Fix bad-cache production, shoreline gaps/walls and soil-impact routing;
  preserve original save data and unrelated working changes.

The contended `SealedWaterContact` worker copied authored pages but omitted the
island ridge and lake configuration. It could reconstruct a different procedural
field and publish that geometry into the shared canonical column atlas before
the renderer used it. This produced both extra walls and missing triangles.
Valid packet checksums could not detect the wrong geometry. The worker now copies
those immutable fields and their height-cache identity. Caching, shared columns
and concurrent readers remain enabled. The ordinary DLL fingerprint gives the
repaired producer a new derived-cache namespace; no cache purge or save migration
is needed. Original incorrect packets remain available as regression evidence.
The faulting worker dates to `ef1c7184`, before `7479144b` and M01; prior migration
qualification did not exercise this concurrent shoreline case.

Normal terrain hits had a separate routing error: grass-covered soil selected
the vegetation event, and a missing/stale sample selected the developer brush's
material. Soil/grass now use the dirt impact; unknown ground is independent of
the brush palette. Actual plants, sampled wood/metal and rock retain their events.
The final animated pickaxe contact resolves to terrain and plays `world.break.dirt`.

Validation:

- `tests/native/sealed_water_surface_probe.cpp` forces water-first shared-column
  publication for generators 1,31,36,37,38. Before: 15 of 45 geometry comparisons
  fail in **each** native variant. After: all 45 pass in each. Reports:
  `reports/sealed_water_surface/20261130T182925106104Z` and
  `reports/sealed_water_surface/20261130T183037707750Z`.
- The actual saved checkpoint's concurrent reproduction changes from 18 incorrect
  meshes to zero across 27 comparisons: `waterlane1` and `waterlane_fixed` below.
- `focused_fixed`: all 255 terrain-field and 12 sound assertions pass; editor import
  exits 0 with no errors. The pre-change sound check failed four assertions.
  The existing nested ZombieLab warning remains. Both Windows DLLs were rebuilt
  and their source signatures verified. Automatic API reference regeneration and
  its freshness check pass; no manual API definitions were added.
- `integrated_verified`: all 33 rendered assertions pass. Ordinary barrel
  explosions cross shoreline page seams; terrain and water settle. All 70 visible
  shoreline mesh vertex/index arrays match independent authority before and after
  edits; all 82 match after reopening. Complete serialized terrain bytes survive
  normal save/close/reopen. The cache writes 1,127 packets before close and serves
  512 hits after reopening, with zero corrupt packets/write failures. The bounded
  24 MiB cache also exercises eviction. All six final images were reviewed.
- `integrated_fixed` initially exercises shallow shoreline water (0.125 m) and
  the dry bank. Subsequent runs reuse that one owned fixture and deepen the same
  cuts, including first admission of additional pages. `integrated_corrected`
  verifies in-place reload and exact terrain bytes. Final proof uses ordinary
  close/reopen with actual persisted cache hits.

The following before/control views opened the latest `Island_1703_b743c970`
(seed1703, generator36) read-only at the saved position. They established that
saved density was intact while its derived geometry was wrong.

![Rejected cached wall](../../reports/shore_regression_20261130/world_saved1/turn_3.webp)

Existing cache, unchanged save, 270-degree turn from the saved yaw. Rejected.
Vegetation streaming had not reached the user's original cell count.

![Original diagnostic without the cache](../../reports/shore_regression_20261130/world_saved_nocache1/turn_3.webp)

Matched cache-disabled diagnostic only, predating the producer fix. This was not
accepted as the repair.

![Repaired wall view after cached reopen](../../reports/shore_regression_20261130/integrated_verified/reopened_wall_view.webp)

Repaired producer, cache enabled, after repeated explosions and saved-world reopen.
The inspected shoreline has no giant wall. The test copy retains the original
world layout; repeated test excavations belong only to that copy.

![Repaired shoreline overview after cached reopen](../../reports/shore_regression_20261130/integrated_verified/reopened_shore_overview.webp)

The reported shoreline's rectangular missing-terrain strips are absent. Natural
bank faces and deliberate craters remain. Exact vertex/index comparisons cover
the surrounding visible terrain, not just this screenshot.

All investigation paths below are under `reports/shore_regression_20261130/`.
Earlier failures remain explicit: `native` underestimated the 949,070-byte save
manifest and had a monitor exception after launch; no successful exit receipt is
inferred. `field1`, `field2` and `world_live1` retain diagnostic parse attempts and
corrected runs. Serial edits/partial cache warming did not recreate the producer.
`integrated_fixed` paused the game loading update and prematurely asserted cache
reuse; `integrated_corrected` fixed loading but still lacked disk writes.
`integrated_close` exposed the direct-scene harness's missing audio adapter.
`integrated_final` used noncanonical Windows cache paths and aimed at soil before
animation but struck vegetation at contact. `integrated_verified` fixes the
harness setup: normalized cache paths, normal close/reopen, attached presentation
adapter, and a recorded actual soil contact. No production workaround was added
to make these tests pass.

Preservation/storage: `native/protected.archive.json` losslessly retains the full
4,077-file user-save baseline. Twelve original working-file identities are in
`field2/editor_run.json`. The first writable fixture run updated only the original
menu's `last_played` metadata; `integrated_fixed/presentation_restoration.json`
records exact restoration from the verified pre-run copy. All terrain/root/other
companions were unchanged. Later runs and final verification compare every
protected file byte-for-byte, including that sidecar. One admitted fixture is
reused under `.build/shoreline_repair/integrated_fixed`; its successive hashed
receipts retain ownership. Original save/cache files are never cleanup candidates.
`repair_completion.json` records final preservation, both native build identities,
the current generated API reference, reviewed images and normal-budget admission.
Normal storage limits remain unchanged. Superseded `world1` and
`integrated_fixed` captures are losslessly retained through their
`captures.archive.json` manifests. Compact logs/receipts remain ready.

Unrelated limits are unchanged: the cold 30-second target and known strict
interaction-shutdown baseline remain open; the older actor/generic sound
expectation is not fixed or claimed passing. Linux was not rebuilt/qualified in
this Windows repair. These checks do not certify every gameplay system,
whole-frame performance, or multiplayer readiness.

# First firearm and volumetric explosive destruction

The [Windows release water checks](../../docs/REAL_TIME_TERRAIN_AND_WATER_EDITING.md#windows-release-qualification) record the full wet cut and both shoreline barrels, with two views per edit. All three miss the two-frame deadline.

## Hidden Coast crater backlog

The November 21 session still logged status 6 for crater edits and ended with
a compound-save error. The retained canonical save contains 37 crater records.
Its saved water and the union of those shoreline preparation footprints span
4,761 regions. The indexed water packets total 59.25 MiB uncompressed.
The live region limit is now 8,192 and the generated-water pack writer and
reader accept up to 160 MiB of expanded water. The compound archive continues
to store the index reference. Firearm input now remains available while the
terrain worker is editing. Both changes await in-game confirmation.

The subsequent Hidden Coast save still contains 37 crater records. Its water
index contains 3,443 regions, including 600 ocean regions marked for settling.
Applying the background solver's neighbor bounds to those saved coordinates
requires another 1,392 distinct regions. Before running a background solve,
the code tried to prepare the whole set using the same leases as crater edits.
That can exhaust the 4,096 live slots and prevent the crater from reclaiming
pristine ocean. The existing gameplay log again records status 6.

Background settlement now yields while a foreground edit waits for water.
An edit can reclaim pristine regions reserved for background sampling, and
admission uses available slots even when fewer than 16 can be freed at once.
World restoration clears both sets of leases. The saved backlog was inspected
read-only. Completion of the craters while stationary remains unverified in
game.

The November 21 gameplay log recorded water status 6 at 13 crater locations.
The Godot SDK maps 6 to `ERR_OUT_OF_MEMORY`. Coastal terrain admission returned
it when adding a missing region at the 4,096-region live limit. Trimming the
separate ocean cache did not free a live slot. Admission now uses ordinary
pristine-ocean retirement to free slots outside leased footprints, preserving
edited water and outstanding settlement work. Standard detonation again
submits the crater before consuming the barrel and igniting its neighbors.
Submission uses the barrel's world position. The saved-world outcome after
this fix has not been exercised.

The next save still contained all 29 earlier craters plus four new ones.
The changed order showed that the one-second rotation ran. Its water index
contained 3,443 saved regions out of a 4,096-region resident limit. Camera
streaming could request another 676. It now leaves room for one supported
edit footprint. Admission renews the sampling requests for invalid regions.
The queue keeps a busy crater at the front while its own missing-region count
falls. After ten seconds without progress it can yield and records the water
status and remaining count in the game log. Gameplay confirmation is open.

Read-only inspection of Hidden Coast found 29 queued craters and 21 in its
backup. Both started with barrel 9 at (1937, 40.41, 1757). Only 48 of the 144
regions in that crater's ocean preparation footprint appeared in the current
water index. The save records pending craters, but does not record a reason
for each refused submission.

In the earlier queue fix, ocean admission prioritized sampling in the excavation footprint. A
crater awaiting admission for one second yields to the next queued crater
and remains saved for retry. A native rejection also lets the next crater
proceed. A pending tool hit gets one tick of priority. Gameplay confirmation
on this save remains open.

## Shoreline mining in normal gameplay

A finishing tool strike that queued behind another terrain edit or waited for
coastal water had no regular retry in gameplay. Only the developer brush loop
drained the queue. Gameplay now retries the captured mining strike on physics
ticks after the button is released. Queued barrel craters yield the next edit
to that strike. Water settlement also retries a temporary worker reservation
failure on the same revision. Source review only. The reported saved-world
case remains unverified in game.

The “Destruction blocked” inventory warning came from the finishing tool hit.
At the shoreline a terrain stroke can wait for water preparation before the
terrain marks an edit pending. The tool now recognizes that queued stroke and
reports the wait. This change was reviewed in source only.

## Saved barrels beyond the player

**Historical verification of 826350e1.** Standard mode previously waited for
the crater edit before igniting the next barrel. Shoreline water preparation
could hold that edit while the player stood still. At that revision both modes saved pending
craters and propagated ignition independently. In a read-only Hidden Coast run,
only the first saved barrel was ignited. Its neighbor detonated during ordinary
physics ticks with the player at the saved position, about 80 m away.
[Stationary chain](../../reports/checks/20261121T105922689074Z/console.log) · [Chain with all crater requests initially refused](../../reports/checks/20261121T105957859723Z/console.log)

With water admission held busy, the previous package stalled. The updated
installed pack detonated both barrels from one ignition with standard pacing
while the player stood still and the neighbor's crater remained queued.
[Previous package](../../reports/checks/20261121T110134275557Z/console.log) · [Updated package](../../reports/checks/20261121T110251435178Z/console.log)

The player could have to follow an ignited chain in a saved world. Ordinary
model paging loaded records within 384 m of the player and could retire them
beyond 512 m. Combat searched only resident barrels. At a page boundary it
could consume the source before discovering its neighbor. The earlier 160 m
test used newly placed barrels and never crossed an unloaded saved page.

Esc → Player → **Barrel simulation distance** now defaults to 3,072 m. The
shared pager applies the larger distance to barrel records. A queued blast
waits for nearby barrel and building records, and an ignited chain can finish
at a lower setting. Saved ignition can also recover from a paged-out barrel ID.
Blast sound uses the selected cutoff. The individual barrel ignition radius
is 6 m. [Player controls](../../docs/COMBAT_DESTRUCTION.md#play)

**Source verification, November 21.** A stationary player about 1.3 km from
three saved barrels completed the chain at the 384 m setting. The checkpoint
first restored only placement metadata and the source barrel's ignition. Its
neighbor and a building cell came from separate cold pages. All three barrels
submitted one crater each, the building cell was destroyed, and an unrelated
prop stayed unloaded. [Saved-page check](../../reports/checks/20261121T095108937104Z/console.log)

The read-only gameplay world passed at 768 m with ordinary and fast chains.
The check exercised the ESC slider, sound cutoff, terrain publication and
save-file integrity.
[Gameplay check](../../reports/checks/20261121T095245399988Z/console.log)

**Installed Windows build, November 21.** Launch `dist/TerraForest.exe`. The
standalone player started with its adjacent pack and loaded the matching release
structures and terrain DLLs. All 14 installed native libraries match commit
`31dd1a78`, which includes the barrel fix. [Release startup](../../reports/checks/20261121T103618450194Z/run.json)

The standalone player did not run the external test script. The test engine
loaded the installed pack and its debug DLLs for both headless checks. Three
saved barrels finished about 1.3 km from a stationary player at the minimum
setting. In the read-only gameplay world, two three-barrel chains detonated in
one step at 768 m with fast reactions enabled. The save hash stayed intact.
Player visual and listening review remains open. [Standalone test attempt](../../reports/checks/20261121T103321536422Z/run.json) · [Saved barrels](../../reports/checks/20261121T103702722798Z/console.log) · [Gameplay world](../../reports/checks/20261121T103730055153Z/console.log)

## Water and earlier combat work

Current water replacement: [continuous volumetric water plan](water-plan.md).
**November 20.** The packaged Cedar Vale route reproduced the first-visible lake
cutoff, a missing sea surface query, and delayed publication. Settled checks
passed in the same run. Two broader local solve trials missed the interaction
budget. See the [current results and image IDs](water-plan.md).

**November 14 verification.** Local
conservative response and urgent publication no longer wait for whole-lake
relaxation. Final packaged sea/lake/mining updates measure 163 / 228 / 192 ms
from terrain publication, buckets 40–68 ms including background interruption.
Two-angle first-response shores and block contacts were inspected; closed-volume,
loading, save/reopen, exact quantity and matching package/native checks pass.
[Final evidence and measured limits](water-immediate-verification-2026-11-14.json):
water-main p95 is 0.850 ms, but a 4.074 ms commit and whole-game hitch tails keep
strict 1 ms / every-frame 60 FPS targets open. User visual approval is separate.
Earlier completion statements below are historical scoped results.

**November 13 player-report repair installed and verified.** Shoreline admission,
local snapshot scope and terrain/object contact are repaired. The actual saved
world passes coast explosion, lake teleport and lake explosion with its original
save unchanged. [Final evidence, captures and performance limits](water-repair-2026-11-13.md)
record combat p99 18.691 ms and water-main peak 2.141 ms; performance tails remain
open. User visual approval remains separate. Earlier results below are historical.

**Implemented and installed**, runtime `13d0f083`; tooling `4510a46c`.
Actual barrels, shoreline excavation, mining, deposition, save/reload, old-cache
migration and unfinished-save loading pass in the game. The existing 12-lake save
also passes its remote barrel chain and an actual lake explosion, preserving all
stored water and the original save. Debug/release and installed-package checks pass.
[Verification and measured limits](water-verification-2026-11-13.json) retain timing
overruns: final combat p99/max 12.139/17.068 ms; water main max 1.173 ms.

Agent-inspected final installed-game captures (user review remains separate):

- Existing saved world after its lake explosion: [above water](images/water-existing-lake-after.png)
  and [underwater crater](images/water-existing-lake-underwater.png). This is the
  ordinary saved world, not the controlled bucket-review scenario.
- Controlled actual-game shoreline: [before](images/water-shore-before.png) and
  [after](images/water-shore-after.png) the barrel breach. Continuous contact replaces
  the rejected stacked sheets. The complete report also retains mining/deposition
  captures; a small extraction-scale rim remains at a deposited block's waterline.

Reproduction: launch `Worlds.cmd` or the installed game, load an existing lake,
and detonate a barrel at its edge or underwater. Water updates automatically;
mining and solid deposition use the same path. No water-settling opt-in is needed.
See the plan for the exact packaged test commands, provenance and bounded limits.

The dated assessments below describe earlier states, not the current default.

2026-11-13: [volumetric water assessment and implementation gates](water-assessment-2026-11-13.md).
The renewed terrain-reactive water request remains open: real 3D storage is
present, but default settling is off, thin-volume surface coverage fails, and
solid deposition deletes displaced water. Assessment only; no runtime rollout.

2026-11-10 follow-up: [distant explosion admission and crater-water settling](distance-water-2026-11-10.md).
The distance fix is installed; packaged combat and the stationary-player distant
chain pass. Installed native libraries are unchanged. Water settling remains an
opt-in source prototype: exact volume evaluation reduces crater settling work
about 37%, but timing bounds and shallow-water surface coverage still block
enablement. Foreground performance and visual qualification remain pending.

- Status: Installed package / scoped engineering checks passed; user visual review pending.
- Updated: 2026-11-01. Source: `165a75b9`; stronger tests: `a48153ed`; combined native artifacts: `579a21c1`.
- User review: Not reviewed.
- Scope: Existing carbine animations, projectiles and zombie firearm responses,
  explosive barrels, volumetric craters, individual block debris, optional integrity.

Performance follow-up, 2026-11-09: [native destructive batching and exact baked
debris collision](../runtime-performance/foundation-2026-11-09.md) remove the
measured repeated runtime convex-decomposition stall. The controlled actual-world
64-cell workload now takes 0.795–2.125 ms per batch, retaining existing physics,
visuals and damage settings. Installed combat passes 51 creation + 12 reload
checks in `reports/combat_world/20261109T091611473955Z`. Dense repeated barrel
chains, streamed-boundary collapse and whole-frame headroom remain unqualified;
this is a scoped performance improvement, not closure of the frame-rate issue.

## Images

![Packaged carbine](images/rifle-packaged.png)

Existing root game executable with the installed combined PCK. Rifle and HUD fit
after reloading. The executable was launched and hashed, never replaced.

![Packaged explosion](images/blast-packaged.png)

Two actual carbine shots ignite the barrel; the chain reaction excavates the
volumetric terrain and throws the individual building cell.

![Packaged crater](images/crater-packaged.png)

After the flash fades, the permanent crater is visible. The same density, destroyed
cell state, magazine and barrel damage survive a fresh-process reopen.

### Earlier source comparisons

![Carbine HUD](images/rifle-verified.png)

The existing carbine, hands and original inventory icons in a private seed-1703
world. The ammunition label now fits within the screen after a complete reload.

![Reload](images/reload-verified.png)

The authored magazine-removal pose and visible reload status. Ammunition is
transferred only when this animation completes.

![Barrels](images/barrel-verified.png)

Two original procedural barrels and one building cell before the chain reaction.

![Blast and flying cell](images/blast-verified.png)

Both barrels are removed, the real terrain field is excavated, and the building
cell becomes a spinning rigid body. The damage message correctly identifies a blast.

![Published crater](images/crater-verified.png)

The crater after the flash fades. Its density is identical after a fresh-process
reopen. These are agent-reviewed source images, not user visual approval.

### Retained earlier comparisons

![Initial carbine](images/rifle-initial.png)

Temporary generator-1, seed-1703 world, source build, gameplay mode. Existing
carbine and hands appear correctly and inventory icons are present. **Rejected
HUD detail:** the ammo readout overlaps the upper-left world information. This
image is retained as the initial comparison, not visual acceptance.

![Initial blast](images/blast-initial.png)

Same temporary fixture after one barrel blast. Volumetric crater and a simulated
wood block are visible. Flash illumination is still active. The HUD overlap and
the player-damage message saying “Zombie hit” for a blast need correction.
Image source/hash records are in `images/manifest.json`.

## Changes and verification

- Final strengthened source: **33 creation + 11 restore**,
  `reports/combat_world/20261101T183058376372Z`.
- Actual root executable with installed PCK: **33 creation + 11 restore**,
  `reports/combat_world/20261101T185025193271Z`. Both strict resource gates pass:
  peak sampled private commit 2.63 GiB, dedicated GPU allocation 1.12 GiB.
  Zero pointer captures; fourteen native DLL hashes match the package.
  PCK SHA-256: `4295d8f9717cda70175cba36671fc10b259f39e0b8b6454f2fed6211d3a14afe`.
  Executable SHA-256: `981c1a194797a3ebb3153b5e5ece7bcfc6573e874f4cd6250ed120d309b511a5`.
  Reviewed rifle/reload/blast/crater images. This is bounded functional evidence,
  not universal visual approval or a sustained frame-rate guarantee.

The carbine was present in `Human.r11.glb` but was not wired to inventory or
combat. All first-person rifle clips are now used. The existing anatomical hit
system already supports firearm impacts; travelling bullets call that path.

- Final native and animation suite: 66 checks pass,
  `reports/checks/20261101T181553702672Z`.
- Native-only storage/support: 46 checks per debug/release variant,
  `reports/combat_native/20261101T180838822840Z` and `20261101T180838832548Z`.
- Earlier rendered world: 31 creation + 11 fresh-process restore checks pass,
  `reports/combat_world/20261101T181508831902Z`. Includes live zombie anatomical
  projectile response, barrel placement/debit/overlap, chain reactions, no mining
  reward, debris pause, optional collapse, exact ammunition and partial barrel
  damage restore, crater persistence, and interrupted blast resumption exactly once.
  Both phases assert zero desktop mouse captures. Peak sampled private commit
  2.64 GiB and dedicated GPU allocation 1.12 GiB; this is not a general FPS guarantee.
- Melee timing 27 and durability 21 checks pass,
  `reports/checks/20261101T181422340685Z` and `20261101T181422337198Z`.
- Quests: 53 checks per debug/release variant,
  `reports/quests_native/20261101T181422371938Z` and `20261101T181422568570Z`.
- Offline credits include the new original asset notice; 15-notice freshness passes.
- Initial actual rendered world: 18 checks pass, log
  `reports/combat_world/20261101T174717454784Z/console.log`.
  The wrapper then raised a required-text argument type error; that reporting bug
  has been corrected. The successful runtime log is retained, but this is not
  reported as a successful wrapper exit.
- Earlier headless world runs could not acquire a captured mouse and failed the
  input-driven firing checks; crater, debris and integrity checks passed. A test
  helper typo (`skip` instead of `finish`) is also retained in the first failed log.
- Expanded rendered attempts `20261101T181136066222Z`, `20261101T181254742357Z`
  and `20261101T181355980793Z` failed only the zombie fixture admission because
  the launcher omitted the encounter-enabling flag. Ground offsets and an extra
  frame did not solve that cause; the final launcher explicitly enables zombies.
  The second HUD placement was also rejected for right-edge clipping and corrected.

## Remaining / resume here

The source, response/persistence checks, image corrections and installed-package
checks are complete within the declared local-simulation scope. User visual review
remains separate; manual play should assess the authored aim/reload poses, simple
explosion effect and bounded collapse behavior. See `verification.json` for retained
source and package evidence, including exact binaries and resource measurements.

The implementation uses a bounded local support model, conservatively anchors
query boundaries, treats shaped blocks as occupied cells for support, and uses
temporary capped debris. Global multi-neighborhood collapse and engineering stress
simulation are not claimed. Full rules are in
[the combat contract](../../docs/COMBAT_DESTRUCTION.md).

## Reproduce

Run `python tools/check_combat.py` for source or add `--executable` for the existing
root executable and exported PCK, in an available shared validation window.
It creates and reopens a private saved world in a nonactivating render window. For manual
play, craft or obtain Carbine, Carbine cartridges and Explosive barrel from Dev
Bag. R reloads; left mouse fires; right mouse aims or places an equipped barrel.
Esc → Player contains the structural-integrity toggle, off by default.
