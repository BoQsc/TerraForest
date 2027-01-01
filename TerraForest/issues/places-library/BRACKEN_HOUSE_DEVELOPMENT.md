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
| Bracken House | `bracken_house.bedroom` | Second floor of the four-storey timber home. First shelter beside the bed. |
| Frontier House | `frontier.upstairs` | Original furnished C1 within 200 m of the trader. Choose Frontier expedition or another regional world with a civic district. |
| Regional road / City arrival | `regional.road` | Original road start. The caption follows the selected layout. |

The old outdoor start has two captions and one resolver. The original C1
requires a civic district, so it remains visible but disabled on an island or
in a metropolis. A newly incompatible choice blocks generation and gives
a reason. The trader introduction remains independent. Older callers without
a start ID keep the previous recipe rules.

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
