# Empty larger buildings

- Status: The earlier large-building groups passed source and packaged checks. Saint Brigid has local source checks. Player review is pending.
- Updated: 2026-12-13.
- User review: Requested at least a few zombies in larger buildings; explicitly chose new worlds only.
- Symptom: Most large buildings lacked authored inhabitants and the sparse outdoor population did not fill them.

## Saint Brigid Cathedral

**2026-12-13 · 87e3f0f7.** The large cathedral used a separate catalog ID
and had no sleepers. In a new **Metropolis & inhabited region** world,
follow the Saint Brigid Cathedral map marker to the civic quarter.
The plan places 12 sleepers along the nave, 4 in each transept,
4 on each of the two galleries, 6 in the undercroft and 6 in the lower
crypt. Some are seated and some lie down. Their headings vary. The
smaller Church C1 still has ten.

The 40 identities share the existing pool of at most 16 active zombies.
The rest stay dormant until nearby space becomes available. The initial
40 m sanctuary still takes precedence. The placement data goes through
the existing large-building planner, geometry check and native save
records. The multiplayer guest now loads the sleep animation library and
uses the host's progress through a wake animation, including a pause when
there is no room to stand.

- [Metropolis plan](../../reports/checks/20261213T123004789744Z/run.json)
  passed 196 checks. All 40 cathedral positions were admitted on seed 1703
  with 99 planned building residents across the region.
- [Furnished cathedral](../../reports/checks/20261213T123344718144Z/run.json)
  passed 712 checks across all four rotations. These included indoor
  cover, floor support, pose and wake clearance at every site and
  playback of the host's 16-resident snapshot on guest models.
  The [first run](../../reports/checks/20261213T123210979050Z/run.json)
  failed its 160 ceiling checks because the test queried the terrain
  layer. The corrected test uses the building collision layer.
- [Fresh process](../../reports/checks/20261213T123420158368Z/run.json)
  restored the native population with one dead, one awake and 38
  sleeping. Repeating registration left the saved bytes unchanged.
- [Rendered session controls](../../reports/checks/20261213T123431310740Z/run.json)
  passed 108 checks with a 4.11 GiB memory warning within the limit. [Compilation](../../reports/project_script_compilation/139faf2a290c62eba6a59d5e67a62754585940898f9bad0a33a55d90eb281456/run.json)
  and API reference verification passed.

The [guest view in the nave](../../reports/checks/20261213T123344718144Z/grand_cathedral_interior.png)
shows prone and seated sleepers among the pews. The
[lower crypt](../../reports/checks/20261213T123344718144Z/grand_cathedral_basement.png)
shows a seated sleeper in the foreground. Both are inspected local
captures from the furnished building test with controlled lighting.
The guest models receive real snapshots within one process.

Before closing this entry, walk from the street into a newly generated
cathedral on two machines. Compare wake timing and movement between floors,
then clear a room, save and reconnect. Repeat in a packaged build. Full
town travel, crowd frame times and player review remain open.

## Changes

Three persistent seated sleepers are assigned to large two-storey houses, town
halls, schools, warehouses, police, medical and research buildings. Factories and
apartments receive four, spread among floors/rooms. The church keeps its existing
ten. Small cottage selection, trader and initial forty-metre sanctuary stay as
before; a large house inside that sanctuary can remain empty deliberately.

The generation hook runs only while publishing a new world. Existing saves are
not repopulated. Stable keys and native death records prevent duplicates, reset
waking or resurrection on republication, retirement and save/reload. The existing
256 authored record capacity and sixteen active encounter bodies are retained.
Ordinary outdoor residency stays six. More bodies can be dormant than active;
this is not a claim that every building in the whole world simulates at once.

Near authored residents can enter behind complete opaque cover instead of being
rejected only for proximity. Visible rooms cannot gain new residents in view.
Far unseen idle/sleeping residents can retire, with their state synchronized, to
make room for nearer groups. No elapsed-time spawn/refill loop is introduced.

## Verification and images

[Evidence](evidence.json) links every result and retained setup failure. The full
physical fixture places actual furnished resources in all four rotations, checks
support/indoor roof, sleeping-pose clearance and the entire guarded stand-up path.
A fresh process restores the population and confirms a killed resident stays dead.
The normal browser creates the Frontier expedition recipe, verifies groups in the
actual saved population, then reopens, kills, reopens again and admits hidden
residents through ordinary runtime paths.

![Seated resident in the generated warehouse](images/generated-warehouse.png)

Exported build, seed 1703, normal Frontier expedition generation, Forward+
1920×1080. One resident is visible at the left; the foreground pillar obscures
part of the view. Image inspected for room/pose context, not group count or player
visual approval. The live identity assertion establishes all three residents.
[Source, hash and retained asset provenance](images/manifest.json).

Original code and test changes were authored with OpenAI Codex for this request
under 0BSD. No third-party assets, animations or code were imported. Existing
building, character and dependency notices remain authoritative.

## Remaining / resume here

Player review of encounter placement/difficulty remains pending. The starting
sanctuary exemption and new-world-only scope are intentional. Existing cross-floor
routing, tight crawling spaces and broader crowd performance remain the limits in
the navigation standard and zombie aggression issue. Revisit on missing occupants,
visible spawn-in or refill after a cleared building: retain world/seed/building,
authored IDs, admission queue/capacity and geometry/readiness traces. Require a
normal browser-created world and fresh-process replay before closing that report.
