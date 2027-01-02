# Bracken House and first entry

**Development review · 2 January 2027 · Scoped development default**

## Player route

Use **Create world → World → Starting location** under the seed. Generate
and play starts a new save. Continue and Last World reopen its saved pose.
Changing the start invalidates the displayed preview. The survey and the
generation job receive the same stable ID. A blocked site must report an
error while the player can still change their choice.

| Choice | Stable ID | Where it applies |
| --- | --- | --- |
| Bracken House - Loft | `bracken_house.loft` | Default fourth-floor shelter, facing the rear window. |
| Bracken House - Bedroom | `bracken_house.bedroom` | Original second-floor shelter beside the bed. |
| Frontier House | `frontier.upstairs` | Original furnished C1 within 200 m of the trader. Choose Frontier expedition or another regional world with a civic district. |
| Regional road / City arrival | `regional.road` | Original road start. The caption follows the selected layout. |

The old outdoor start has two captions and one resolver. The original C1
requires a civic district, so it remains visible but disabled on an island or
in a metropolis. A newly incompatible choice blocks generation and gives
a reason. The trader introduction remains independent. Older callers without
a start ID keep the previous recipe rules.

## Loft and first supplies

Both rooms use the same building and starting inventory. The creator
wakes empty-handed with one apple on 8, the Field manual on 9 and five
coins on 0. Walk to the right of the rear loft window and press **E**.
The single shovel goes into the first empty slot. The stairs are on
your left when facing the trees. The independent Frontier and road
starts keep their kits. A saved character keeps their own inventory.

The creation job publishes one ordinary pickup before the first save.
The floor point and wall direction come from the Place. Each peer
identifies the saved position relative to the gate and fits the displayed
blade and handle to the floor and wall. The compact item setting still
works. The server owns collection. A later guest can collect the same
unclaimed tool, but joining does not create another one. The authored kit
is for the world creator. Multiplayer character creation is unchanged.

## Ownership and compatibility

- [Places authoring](../../addons/addon_places/AUTHORING.md#starting-locations-and-first-spawn)
  owns the marker, label, default flag, local feet, facing and shelter choice.
  Add one [start record](../../addons/addon_places/next/bracken_house/starts.json)
  to a prefab folder. The compiler validates floor, headroom and facing and
  enforces one default. World admission covers the compiled marker.
- The [registry](../../addons/addon_places/runtime/registry.gd) reserves the
  chosen place before optional sites. The [world planner](../../addons/world_runtime/custom_world_plan.gd)
  keeps different choices out of each other's cache. The selector sends
  `--world-start` on new integrated jobs. The terrain recipe stays RCP1.
- The host publishes the native pose, one-time wake flag and initial shelter.
  Continue and Last World restore these records. Client joins, developer
  travel and admin actions have no creation parameter to reapply. No save
  migration, new privilege or network command is involved. Network play and
  exported builds have no new qualification from this review.
- The ordinary [Bracken prefab](../../addons/addon_places/next/bracken_house/README.md)
  uses 2,171 native cells and 493 registered attachments. The selected site
  adds 14 native grove specifications, one approach and one terrain finish.
  It adds no authored enemies. Food, a guaranteed cellar weapon and lighting
  a first fire are outside the starting location change.

## Reproduce

Run from TerraForest using the existing protected test profiles. For an
unadmitted start add `--config candidate` on both integration commands. This
mounts a private admission switch with the installed engine libraries.
The first command below checks authoring. The next exercises form submission,
rejection, old sites and the physical C1 exit in all four orientations.

```powershell
py -3 -B addons/addon_places/tools/author.py check
py -3 -B tools/run_godot_check.py place_starts --headless --require "PLACE_STARTS failures=0"
py -3 -B addons/addon_places/tools/author.py integrate place.next.bracken_house create --recipe island --preview-map
py -3 -B addons/addon_places/tools/author.py integrate place.next.bracken_house resume --source STAMP
```

Replace STAMP with the successful creation receipt. For the matching private
island use seed 1703 and generator 38. Wait until arrival finishes before
checking the actual player position and shelter. Then visit the surveyed
entrance, save there and quit. On the next process the bedroom must remain
the shelter and the player must resume outside with zero new wake-ups.

## Development evidence

Local receipts are under `reports/checks` or `reports/places_integration`.
The user approved scoped development checks with costs recorded. This does
not establish timing parity or qualify an export.

- Original `expedition_room` check `20270101T192925860203Z` had eight failures.
  The C1 fixture lacked the registered object packs. It now loads them.
  Four church sleeper-envelope failures are outside this change. Preserve
  that check and rerun it when the church encounter is corrected.
- Pre-admission selector receipt `20270101T201734370419Z` passed 44 checks.
  The first integration attempt `20270101T194038241386Z` failed in the review
  script. The typed transform fixes its parse error. Candidate
  `20270101T203725793298Z` reached the bedroom with the correct shelter but
  recorded zero wakes. The protected camera skips animations by default.
  Places now uses the existing `--wakeup-test` option on private start visits.

- `20270101T213433855391Z` still had zero wakes with the flag. The active
  character controller discarded the pending entry while its camera was
  mounted. It now consumes the saved request with a short, skippable
  eyes-opening fade on its own camera. The base human keeps its existing
  animation. Both mark the pose changed and emit the same completion event.
- [Creation](../../reports/places_integration/20270101T215736161085Z/results.json)
  and [fresh-process Last World](../../reports/places_integration/20270101T220058876472Z/results.json)
  passed with the candidate switch, installed libraries and private desktop
  on development base `c157b07a`. One wake at (638.45, 56, 1177.65), then
  zero wakes at (642, 51.58, 1162) near the entrance. The bedroom remained
  the shelter. The preview and published world agreed on marker 7202.
  All 493 attachments in 76 model collections were resident on both visits.
  The original trader quest appeared. The 89-building island retained its
  three major city landmarks. This review used no player saves.
- In the same two runs the road binding reached all three verge probes at
  39 / 38.5 / 38.5 m. No wild roots remained across the tread. Creation
  checked 4,938 ground-cover candidates and cleared 74 in 654 µs. Its
  survey took 170 µs, versus 5,410 µs over 12 surveys on reload. Whole
  game peak static memory was 1,234,468,155 and 1,242,775,804 bytes.
  These totals cover the island, renderer and check. They cannot isolate
  incremental GPU or memory cost for a single house. No speedup is claimed.

The actual game cameras show the [second floor](../../reports/places_integration/20270101T215736161085Z/wake.jpg),
[unobstructed cellar](../../reports/places_integration/20270101T215736161085Z/cellar.jpg)
and [wooded lot](../../reports/places_integration/20270101T215736161085Z/overhead.jpg).
The first oblique exterior angle is partly obscured by pine branches.
The pad has a visible gravel boundary. Review that transition when refining
the landscaping. These are inspection cameras, separate from the recorded
player positions. Visual approval, all-seed coverage and release validation
remain open.

## Installed reader

On 2 January the [installed run](../../reports/places_integration/20270101T220454241166Z/results.json)
checked the ordinary default in Create world, reopened Last World on the same
profile and captured a clearer [porch view](../../reports/places_integration/20270101T220454241166Z/porch.jpg).
The preview digest and pixel hash matched the creation run. The player
returned at (642, 51.57, 1162) with the original shelter and zero wakes.
The trail remained connected, all 493 models were present, and no new
island was needed. No private admission override was mounted.

The 161 authoring checks passed. The first attempted commit checks used
an incomplete temporary index and were refused before engine launch
by the shared output limit (receipts `20270101T221029614373Z` through
`20270101T221419186317Z`). They supply no evidence for gameplay.
The new headless start and wake probes only write logs and use the standard
in-memory player check reservation.

## Focused commit checks

On development base `c157b07a` the corrected isolated index passed all
seven affected automated probes on the protected runner. After idle storage
upkeep the smaller fixture kept all indexed runtime sources and binaries
and all 86 referenced imports. It omitted 37,250,002 bytes of unreferenced
cache links from the disposable mount. The shared storage limits stayed
unchanged. Receipt IDs under `reports/checks` follow.

| Probe | Receipt |
| --- | --- |
| Game session controls | 20270101T222710956398Z |
| Starting locations, 50 assertions | 20270101T222846057303Z |
| Action hover | 20270101T223026174474Z |
| View selection | 20270101T223223758392Z |
| Original player session | 20270101T223259920338Z |
| Toolbelt cycle | 20270101T223424432125Z |
| Wake and interrupted wake, 31 assertions | 20270101T223521557161Z |

The starting location test includes the original C1 bedroom and exit walk
in all four directions. The original outdoor point uses the existing
road coordinates. The full browser creation and reload proof is for the
Bracken island. The historical start scenarios were exercised through
form submission, real planning, placement or resolver checks as applicable.
Broader specialist reviews for movement, world browsing, continuation and
multiplayer first entry stay open before release.

## Woodland revision 2, 2027-01-02

The maintainer approved scoped development admission for this landscape.
The installed game loaded the same private seed 1703 island through Continue
in both captures. No replacement world or player save was used. Older
Bracken sites with the matching gate and saved groves gain the trees when
loaded. Other starts and Places have no additional tree rows.

Under `reports/places_integration/`, compare `20270101T231631837837Z`
(before) and `20270101T233633655375Z` (installed) at the same cameras.
`verge.jpg` looks out from the porch toward the small remaining glimpse of
road, `porch.jpg` faces the house and `overhead.jpg` shows the clearing.
The earlier control is `20270101T220454241166Z`. The landscape preview
`20270101T233204749596Z` and installed capture have the same 170 tree IDs
and positions inside the 128 m square. The preview used a temporary overlay.

- The 72 m square went from 27 to 111 trees. All sampled wild IDs and
  positions, the 14 grove circles, grove snapshot, placement, navigation,
  structure counts, shelter and roads match. Continue did not replay the
  wake sequence. Saved horizontal position matched, with 22 mm variation
  in settling height.
- No trunk centre within 1.85 m of the path axis from local z 6 to 39.
  The planting plan reserves a 3 m lane plus plant clearance. The three
  measured road edges remained at 39, 38.5 and 38.5 m, bound and connected.
- Of 1,875 ground candidates, 1,842 passed native checks. These include
  358 ferns, 694 grass, 42 shrubs, 71 dry plants and 677 hazel.
- Reported peak static memory rose from 1,007,225,870 to 1,008,995,501
  bytes (1.69 MiB). Ground planting went from zero to 54 batches. Setup,
  requests, surface work, workers and publication took 427, 2,394, 10,723,
  6,102 and 1,041 microseconds respectively. Peak callback was 879 us,
  peak view update 190 us. Road survey went from 1 call (356 us) to 6
  (1,931 us). These are load observations, without matched GPU or allocation
  evidence. Performance and release qualification remain open.

Protected checks in `reports/checks/` include planting publication
`20270101T231102231617Z`, shared asset publication `20270101T233522645888Z`
and headless verification `20270101T233555229142Z`. Harvest went from
35 checks (`20270101T232248508095Z`) to 44 (`20270101T233502194720Z`)
including collision, felling, snapshot restore, owner replay, mixed terrain
removal, unknown ID rejection and the 64 position page limit. These were
in-memory persistence tests. Start checks `20270101T233732645936Z` passed
64 assertions including four rotations, older starts and road survey rules.

Earlier attempts `20270101T224400361613Z` and `20270101T225455687115Z`
hit the original road survey timeout while a structure read was pending.
Allow bounded slower retries for pending reads only. The optional browser
map preview exited with code 3221225477 in `20270101T231147863881Z`
before the woodland change. Its cause is unresolved. Both matched views
used ordinary Continue without that preview. The undergrowth-only trial
`20270101T231806613937Z` still had 27 trees. The first dense trial
`20270101T232513079415Z` stalled and was stopped. Limiting each surface
page to 64 candidates let the subsequent trial finish.

The installed map preview and subsequent Continue passed on retry
`20270101T235124308739Z` with the same 170 tree identities and positions,
1,842 low plants, road edges and saved player position. No repeat wake or
wild roots in the tread. This run includes map generation, so its memory
and timings are outside the matched pair.

All 12 automated experience checks passed on the isolated index, including
`20270101T234535715168Z` for harvest and `20270101T234703697180Z` for starts.
Full specialist reviews for first entry and woodland remain open, including
multiplayer on separate machines and permission boundaries. The shared
publisher refreshed the existing 14 resources with the catalog. Only
Bracken House requests the new woodland role.

## Revision 3 checks

The original selector passed 64 checks in `20270102T093803864569Z`.
With the recipe temporarily disabled, `20270102T094546023134Z` failed
the four saved woodland rotations. Its inventory and replica cases ran
against a local fixture. Repeat them with the installed registration.

The native house route in `20270102T095541391944Z` passed 35 stops
including the loft start, collection point, cellar and porch exit. It used
1,420 movement ticks, 181,787 µs of measured movement and 174,434,029
bytes of peak static memory in the process. The restored structure was
47,798 bytes with 2,171 cells and 493 attachments. The additional test
stops contribute to this result. This run checked access only.

The follow-up studio run `20270102T100320766703Z` used the installed
recipe, inventory, pickup renderer and real character capsule in the
restored prefab. Walking to the shovel, collecting it with the reach and
obstruction check and exiting with the tool still on 1 passed. The same
35 stops took 1,420 movement ticks and 167,963 µs of measured movement.
This run also drew two views. The process peaked at 276,371,562 bytes
of static memory. The two studio processes used different render modes.

Installed island creation `20270102T101159587776Z` passed on seed 1703,
generator 38. The browser chose the loft. A half-turn placed the player
and shelter at (641.35, 64, 1176.25) and started one wake. The only stacks
were 8, 9 and 0 as listed above. The rear window, three crates, shovel and
belt are visible in `wake.jpg` and `shovel.jpg`. These are review cameras
in normal gameplay with a private profile and the review HUD. The test
moved the body to the collection point after the pictures. The ordinary
nearby pickup transaction removed identity 1 from batch 5 and granted
one shovel on key 1. The driveway was connected and 1,842 roots loaded.
The complete process reported 137 save providers and peak static memory
of 1,045,061,046 bytes. The runner flagged a RAM warning at 4.52 GiB
during generation. This is a whole-world measurement.

Fresh-process Continue `20270102T103612416105Z` restored the player at
(639.35, 64.01778, 1181.15), near the empty wall, with the original loft
shelter, zero wake events, shovel on 1, apple on 8, Field manual on 9
and five coins on 0. The original pickup ID was absent. The road stayed
connected. Peak static memory was 1,024,301,053 bytes. The runner flagged
a RAM warning at 4.32 GiB. Both game checks passed on private desktops.
Use the normal world browser for play. To repeat the review from TerraForest
use the installed Places commands below. Each initial creation uses its own
runner-managed profile. Reuse its successful stamp for the second command.

```powershell
$places = "addons/addon_places/tools/author.py"
py -3 -B $places integrate place.next.bracken_house create --config installed --recipe island
py -3 -B $places integrate place.next.bracken_house resume --config installed --recipe island --source STAMP
py -3 -B tools/run_godot_check.py bracken_house --isolated-render --require "BRACKEN PASS" -- --views --loft
```

The first attempt at island creation waited for the player session and
exited without launching. The harvest rerun `20270102T100314182080Z`
and an initial isolated suite also reached the shared runtime wait limit.
Those queue timeouts provide no gameplay evidence. The two-machine and
impaired-network reviews remain open.

`20270102T110753690272Z` passed the selector and collection checks but
failed the GPU transform readback added to the headless test. The dummy
renderer does not retain those transforms. The rendered studio now checks
the actual MultiMesh pose. `20270102T111129807630Z` passed the readback
and the physical collection and exit route. Headless checks retain native
selection, support geometry, denied and duplicate collection, replication
and persistence. `20270102T112414435532Z` passed all 86 assertions,
including all four woodland rotations, the bedroom option and older starts.
It measured 229 µs for the initial belt, 32 µs to seed the tool, 1,165 µs
for its first mesh fit, 32 extra bytes in the pickup store and 304,332,778
bytes of peak static memory in the test. The fit is cached per tool, lean
angle and display size. A visible shovel can require a transform update
at the pickup refresh rate. These are feature costs on a shared machine.
No separate GPU timing or allocation comparison was made.

Harvest `20270102T112355144627Z` and wake `20270102T112526883747Z`
passed. The installed co-op checks `20270102T113120851655Z` through
`20270102T113220550060Z` passed on the live inputs at that time. The
isolated index suite `20270102T104745931245Z` through
`20270102T105120535283Z` could not launch within the shared storage
limit. Its temporary mount was released. The smaller follow-up read the
normal checkout. Original-size attempt `20270102T110505276270Z` timed
out waiting for a slot. Changes to other active inventory and co-op tests
invalidated further comparisons against the earlier index. Recheck the
merged inputs before committing or qualifying the whole suite.

On the shared working tree the 16 affected automated probes all passed
together at 13:37 local time. That includes the pickup size and drop
retries `20270102T113401628915Z`, `20270102T113417356777Z`,
`20270102T113450392295Z` and `20270102T113500378397Z`, and the two
session presentations `20270102T113512941095Z` and
`20270102T113627684071Z`. The specialist reviews for first entry and
woodland are still open. Keep the scope of these receipts separate from
the isolated commit check when other contributors change shared files.

The focused staged check on base `8930bcf5` accepted asset presentation,
original item sizes and harvest. It marked the other 13 receipts stale
because separate player, inventory and multiplayer edits were present
only in the shared checkout. The storage registry reported 839 MiB of
headroom with other checks active and no verified report or scratch
cleanup candidates. The old private runtime reserved 1,010 MiB. No
existing player world was opened by this review.

The Windows verification path in `3fe662be` shares complete unchanged
asset folders and checks each input before and after the probes. Its
own eight gameplay probes passed with a 236 MiB scratch reservation.
From the Git root use `py -3 -B TerraForest/tools/check_experience.py
--run --staged --isolated-index` for the focused candidate when other
edits are in progress. Repeat `--staged` on the exact commit inputs.
Gameplay uses the normal world browser and needs no verification flags.
