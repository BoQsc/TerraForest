# Residents at Hollow Yew and Alder Run

31 December 2026 · Places development review · Inhabited Island 1703 · generator 38

## How these sites are populated

The old building pass receives town lots. Its indoor sleeper tables
do not include independently placed sites. The [Places registry](../../addons/addon_places/runtime/registry.gd)
now reads the approved local slots for each successfully placed site.
The [generation task](../../addons/world_runtime/generate_world_task.gd)
runs this pass after legacy and exploration residents have their IDs.
Ambient zombies, the older authored placements, the actor pool, AI and
the save format retain their existing owners.

| Place | Authored positions | Optional positions |
|---|---|---|
| [Hollow Yew](../../addons/addon_places/next/hollow_yew/encounters.json) | Five awake residents and nine sleepers across the cemetery walks, chapel and underground galleries | East walk 55%, sanctuary guard 60% |
| [Alder Run](../../addons/addon_places/next/alder_run/encounters.json) | Three awake residents and four sleepers around the loading yard, dispatch, saw shed and lookout | Tower service room 60% |

The entries are starting positions. Awake zombies use the normal population
behaviour, and sleepers may wake before the player sees them. The world
chooses who to stream. The shared encounter limit remains 16 nearby active
residents. Guards and other area labels do not imply special AI.

A stable key combines the Places namespace (bit 48), the existing indoor
cohort flag (bit 41), the unique marker and a permanent slot number.
The resident store registers keyed positions in one batch. Only a newly
allocated awake resident has its initial sleep bytes cleared. On later
visits the normal population restores pose, damage and deaths. Existing
saves are never backfilled. No new archive section or native build is
needed. The game retains the native player sanctuary and overall resident
cap. A full save can therefore have fewer residents than the sheet lists.

See [authoring residents](../../addons/addon_places/AUTHORING.md#place-zombies-and-sleepers)
for the source format, commands, explicit empty decision and private checks.

## Rejected placements

* The [first clearance check](../../reports/places_integration/20261231T075736571619Z/results.json)
  found collisions with lamps, tombs and pillars. A change to the authoring
  script during that run also invalidated it for comparison.
* The [next check](../../reports/places_integration/20261231T075944397922Z/results.json)
  still flagged a lamp by the west nave.
* [Checking both zombie rigs](../../reports/places_integration/20261231T080127772805Z/results.json)
  revealed a wider envelope around some poses. The audit now checks
  blocks and support over the whole motion. For a possible fixture hit,
  it also tests the individual baked motion intervals at the correct height.
  The check includes the upright capsule, seated and lying poses, and
  standing and crawling wake animations. It checks furniture, hinged
  door swings, other starting positions and reserved space.
* The [fourth check](../../reports/places_integration/20261231T080522299457Z/results.json)
  found the sanctuary guard's wake space touching the western pillar.
  Moving that slot 23 cm towards the aisle cleared the pillar.

## What passed

The maintainer approved scoped encounter checks for development.
The [isolated check](../../reports/places_integration/20261231T080712938944Z/results.json)
examined all 21 possible slots across the two sites. It verified that
the four quarter turns preserved the selected slots, orientation and
positions. A nearly full store accepted one resident, skipped 18 and
preserved the earlier IDs. A separate fixture confirmed the sanctuary
exclusion. The controller admitted one real actor of each starting state
on isolated flat supports. Both sleepers stood up after hearing nearby
noise, within 127 physics frames. A separate native population snapshot
preserved a completed wake and a death through restore and a second
registration attempt.

The [private generation](../../reports/places_integration/20261231T080758868351Z/results.json)
included 12 residents at Hollow Yew (four awake, eight asleep) and seven
at Alder Run (three awake, four asleep). The native store added all 19
without a capacity or sanctuary skip. The two optional cemetery positions
did not roll on this seed. The optional service room position did.
The position comparison used the generated entrance, rotation and the
offset from each authored slot. The in-memory population snapshot grew
from 371,032 to 373,692 bytes, 140 bytes per added resident.

The two earlier controls and the revised generation have the same roads,
markers, navigation fingerprint, depot attachment counts, original house
sleepers, exploration records, door reinforcements and container locks.
Parking, lighting, outdoor and building results match after excluding
timing fields. The 160 Places tests, three protected launch policy tests,
startup index and both site bindings passed.

The [installed generation](../../reports/places_integration/20261231T081121338666Z/results.json)
loaded the ordinary installed files with no private bindings. All
resident IDs, positions and poses matched the preview. Both site
scripts matched the tested bytes. This check generated a temporary
island and restored its zombie component in memory. It wrote no saved
world and left existing player saves untouched.

## Work and limits

| Headless generation | Population records | Task seconds | Process CPU seconds | Godot peak bytes |
|---|---:|---:|---:|---:|
| [Baseline 1](../../reports/places_integration/20261231T075032767624Z/run.json) | 2650 | 49.499 | 63.688 | 1,299,708,851 |
| [Baseline 2](../../reports/places_integration/20261231T075145617913Z/run.json) | 2650 | 40.316 | 50.844 | 1,293,191,612 |
| [Preview](../../reports/places_integration/20261231T080758868351Z/run.json) | 2669 | 44.804 | 76.812 | 1,490,096,695 |
| [Installed](../../reports/places_integration/20261231T081121338666Z/run.json) | 2669 | 42.364 | 53.859 | 1,301,078,258 |

The isolated registration probe measured 175–261 µs of elapsed time
and 438,953–661,625 thread cycles per 19-resident batch over four
rotations. Godot's net memory increase over each call was 2,660–3,608
bytes. The measurements include planning, native insertion and the seven
updates for awake slots. They exclude later actor streaming.

The generation table describes full runs. Other work changed demo/world.gd
between controls and the preview. The preview also mounted private bindings.
Timing varied, and the preview's peak was higher. These samples do not
establish a performance improvement or exclude a regression. The headless
review did not measure rendered crowd cost, GPU time or allocation counts.
The scoped development approval covers these encounters only. Review
balance, line of sight, wake timing and cost during live visits before
claiming release readiness or visual acceptance.

The approved checks used about 0.48 MiB of reports and 19.0 MiB of
private scratch including unsuccessful attempts. The temporary review
used the standard Places report and fixture retention policy. The compiler
cache, native binaries and GPU settings were unchanged.

## Source and terms

Original AI-assisted code and tests use 0BSD. The two linked
`encounters.json` sheets are original project authoring data under
CC0-1.0. OpenAI Codex placed them at the maintainer's request using the
project's existing prefab coordinates and animation bounds. The sheets
are the editable sources for the generated per-site scripts. No external
art, clips, character models or libraries were imported.
