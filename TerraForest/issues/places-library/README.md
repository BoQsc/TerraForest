# Places library and workshop access

**30 December 2026 · Authoring verified · Hollow Yew enabled in development**

The player wanted one place to find buildings across generations. Previously,
asset paths, furnished recipes, reviews and settlement plans had separate
entry points. The optional [Places addon](../../addons/addon_places/README.md)
now indexes all of them. Original files, game IDs and the workshop's existing
source picker remain intact. The browser has not had player visual review.
The earlier approval covers [Hollow Yew's design](../building-expansion/hollow_yew/README.md).

The [Bracken House starting location](BRACKEN_HOUSE_DEVELOPMENT.md) adds
first-entry choices to the shared authoring and world creation workflow.

## From a library entry to a world site

The [authoring guide](../../addons/addon_places/AUTHORING.md) covers the
local block prefab, recipe, compiled index and protected review. A surface
building can start with one workshop resource. A covered building adds the
excavation and roof rectangles. Custom objects, lights, planting and
camera stops live with their Place.

The [joint survey](../../reports/yew_banks/20261229T150232301162Z/results.json)
on seed 1703 published the kiosk, test cellar and cemetery in one field.
The test exercised orientations, reservations, covered soil, clear space,
a temporary street and a blocked crossing. Neither test fixture is an
entry in the shipped library. There is a separate [populated expedition
record](../building-expansion/hollow_yew/NATIVE.md) and a [seven-angle
game comparison](../building-expansion/hollow_yew/entrance.html#district).
A [separate stock check](../../reports/yew_banks/20261229T153632821096Z/results.json)
excluded Hollow Yew from the private index and published both workshop
structures. The [command](../../addons/addon_places/AUTHORING.md#test-the-standard-blocks-by-themselves)
is independent of any selected candidate.

Hollow Yew has [development approval](../building-expansion/hollow_yew/DEVELOPMENT.md). New drafts start disabled. Use the same entry point
to [recheck all seeds](../../addons/addon_places/AUTHORING.md#review-with-the-game-systems)
or [compare motion](../../addons/addon_places/AUTHORING.md#check-gameplay-timings-from-the-same-command).
Both can read retained evidence without creating a world.

## Workshop views

Godot 4.7.2 Steam, private desktop, 1920 × 1080, detached document, no
world or seed. The test checkout was based on `97d2f571` with local native
changes already present. [Capture sources and hashes](images/manifest.json).

![Hollow Yew in the Next generation browser](images/places.jpg)

The first selection explains why the design is reference-only. Both actions
are visible. [The first capture](images/clipped.jpg) lost the dialog controls
outside the viewport. Giving wrapped labels a width before assigning their
text fixed that case. The rendered check now asserts the dialog fits.

![Brick cottage in the Scene workshop](images/opened.jpg)

The original 474-block cottage opens as a detached Places copy. The original
picker still lists its own source. The UI test exercises an edit, delayed
completion, cancel, moving into a tab and disabling and enabling Places again.

## Verification

Run the [authoring commands](../../addons/addon_places/README.md) from
TerraForest. The optional protected graphics check is
`py -3 -B tools/run_godot_check.py places_library --isolated-render --require "PLACES PASS" --timeout 100`.
Local receipt names below are relative to `reports/checks/`. Each successful
run used a private desktop.

- [Godot test](../../tests/places_library.gd) in `20261228T173034882654Z`
  passed 432 checks. The matching render `20261228T173046797618Z` passed
  426 checks with the same JPEG hashes as `20261228T172808095851Z`.
  The existing building authoring suite passed 49 checks in `20261228T172448524295Z`.
- All 55 identities resolve to a known source or review. Of 42 structural
  recipes, 40 passed the ordinary model check and native document import.
  One cottage was opened through the full UI. Nine rejected E1 entries,
  Hollow Yew and three settlements stay references.
- `20261228T172257446842Z` exposed two additional stock editor exclusions.
  The tower needs `architecture/metal_stairrail/v1` and Blackridge needs
  `resources/coal_heap/v1`. Both models exist in world collections but lack
  stock workshop entries. Keep the action disabled until the corresponding
  entry exists. Recheck attachment fidelity, recipes and placement when
  those definitions become available.

### Cost observations

The original controls `20261228T170628379154Z` and `20261228T170734633606Z`
opened the same cottage 500 times per run. Median elapsed time per 100 opens
was 61.2 and 59.1 ms. The snapshot hash was 2277325833 with zero net objects
and 3,326 net static bytes. The paired harness repeats those operations
before and after activating Places, then registers stock construction
definitions and checks the full list.

| Headless receipt | Median ms per 100 opens, off / on | Activation ms | List check ms | Peak private bytes |
|---|---:|---:|---:|---:|
| 20261228T172617709070Z | 61.4 / 51.6 | 175.7 | 1,527 | 239,837,184 |
| 20261228T172652032537Z | 54.7 / 58.7 | 163.5 | 1,408 | 240,902,144 |
| 20261228T172721513405Z | 66.0 / 68.3 | 31.7 | 1,677 | 239,697,920 |
| 20261228T172753673657Z | 76.7 / 80.9 | 29.9 | 1,627 | 240,054,272 |
| 20261228T173034882654Z | 57.2 / 55.5 | 14.9 | 1,501 | 239,108,096 |

The first two rows preloaded adapters. Loading adapters on demand moves
work from activation to the requested recipe. The complete batch varies.
The paired runs kept the same snapshot hash, zero net objects and 3,494
net static bytes in both modes. These are elapsed times and net changes,
not total CPU or allocation counts. Peak process memory includes the
stock model fixture and the full catalogue test. The first synchronous
implementation (`20261228T171025996702Z`) could stall on a cold furnished
recipe. A single worker now prepares the requested source. The main thread
checks the draft revision before invoking the workshop.

## Review in the game

The [normal browser trial](../building-expansion/hollow_yew/PLAY.md)
used private, runner-owned profiles. A fresh process restored the saved
editor choice, verified the registered library entry, switched it live
and confirmed the authored object counts and map marker. The gameplay
catalogue and the optional Scene workshop library have separate lifetimes.
The [play command](../../addons/addon_places/AUTHORING.md#check-a-place-through-the-game-browser)
chains these checks for the selected Place.

## Authoring without starting a world

Commits `0e5aa8ae` and `3acbcb58` record the [guide](../../addons/addon_places/AUTHORING.md)
and offline tools. The Git snapshot passed 14 tests and the nine-collection,
55-entry catalogue check. One additional test needs the runtime adapters.
The integration checkout also exercised the adapters and passed 127 tests.
The standalone workshop compiles a stock canopy and an underground room in
memory, checks the buried roof and refuses stale outputs. A partial runtime
blocks publishing. `footprint` separates source files from private test data.

The [capacity and old-world checks](../building-expansion/hollow_yew/PLAY.md#wider-sites-and-shared-lighting)
cover a wide factory floor and 64 light source types. Keep these limits
labelled as staged until the deployed readers pass the same checks.

## Remaining checks

The [installed browser and reload checks](../building-expansion/hollow_yew/PLAY.md#installed-development-world)
passed on a private profile. Check the packaged build when authorized.
The editor still needs player review. Keep the recorded timing issues open
for the affected systems. [Choose checks for a building](../../addons/addon_places/AUTHORING.md#choose-checks-for-a-building)
before scheduling new runs.
