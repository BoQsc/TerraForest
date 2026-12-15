# Inhabited island — recipe and human review

## Blackridge and the island trader

New Inhabited Island selections enable the trader introduction. Profile 2 with
the introduction uses RCP1 v11. Turning it off keeps v9. The city still owns
the arrival point. Frontier keeps its upstairs introduction and requires a
drivable round trip. The island first tries the same round trip with bridge
links included. If the mine has only a pedestrian approach, the planner
looks for a useful stop on the existing road network. New islands may try
up to six hillside fits. The stop needs a forward trip in both directions
and must shorten the walk by at least 12 m. The final straight-line distance
is at most 450 m. It can take longer to walk around terrain. If no stop
qualifies, follow the marker on foot with the same supplies.

On Island 1703, the trader's pickup is about 27 m from the counter. The
Blackridge road stop is about 565 m by road, then the mine marker is
about 228 m away. Return to the same stop after exploring. See the
[ride checks](../issues/trader-travel/README.md#blackridge-island-rides).

The recipe version records generation settings. The saved quest definition
identifies the mine that was actually installed. Older worlds stay unchanged
until the owner confirms the [Blackridge update](MULTIPLAYER_HOST_JOIN.md#blackridge-on-an-existing-island)
in **My worlds → Manage world**. The trader handles quests and rides.

Status: first recipe implemented and functionally verified, 2026-11-28. The human
playtest calls it a good start, while requesting better lakes, vegetation and
world organization; this is not full world-quality approval. Strict QA still
rejects a shutdown reference warning. Existing
saves and the Metropolis recipe retain their own identities.

The user supplied a regional survey image and a design description on
2026-11-28. They describe an inhabited island after a zombie apocalypse, with
geography determining water, transport, settlements and infrastructure. The
image is a design reference, not a fixed layout to copy. The first playtest
scope was explicitly chosen as geography, settlement hierarchy and connected
routes using existing buildings. Missing infrastructure follows that review.
The source attachments remain in the chat; no reference bitmap is imported into
the game. The user declared the original design/artwork CC0-1.0 to the extent
of rights held. New original implementation and tests are 0BSD; existing prefab
terms and provenance remain unchanged.

## Separate recipe and native geography

The ordinary creation menu now selects **Inhabited island · living shores**,
using terrain 38 and the native bank/woodland composition described in
[the shoreline record](SHORE_HABITATS.md). The first human fixture retains
terrain 36 and its original geometry. Both use RCP1 version 9, profile 2.
The historical first-playtest evidence below refers to 36.
The final terrain-38 run passes 128 functional creation/interaction/restoration
checks with vegetation enabled. All six lake views were inspected; the missing
physical arm and dry-bank crease are corrected, while broader smooth terrain
and town/city composition remain open. Full cold Generate-to-play is 99.469 s;
the 30-second target and strict shutdown cleanup still fail. See the shoreline
record for exact evidence and the first-play water-map cache follow-up.
Earlier recipe bytes and terrain fields remain supported. JSON remains an
authoring/inspection view; runtime generation and restoration use binary bytes.

The original terrain-36 field has broad lowlands, three asymmetric seeded ridges,
an irregular coast around all four boundaries and the existing physically
sampled long-lake system. Ridge parameters are derived once per field. It does
not flatten one pad for a city. Individual streets, foundations and entrances
still obey the existing 2 m fill / 3 m cut limits. Continuous river drainage,
streams and wetlands from the wider reference remain outstanding; long lakes
must not be described as a completed river system.

Native district composition reuses existing authored buildings:

| Role | Count | Buildings |
| --- | ---: | ---: |
| Main city quarters | 3 | 36 total, including all three grand buildings |
| Separate towns | 2 | 16 each, with coastal-storage and industrial themes |
| Smaller communities | 4 | 4 each |

Two towns must remain at least 900 m apart after fitting. City quarters remain
connected within the current 750 m coherence bound. Seeded preferences change
with geography and fitting may relocate or reject a site. Titles alone do not
establish a functioning harbor or farm. The first layout retains 84 settlement
buildings plus the existing separately fitted wilderness lookouts.

The ordinary transport planner must connect the fitted street network, preserve
alternative routes where terrain permits, and fit at least two large bridges
and one small crossing with usable approaches on both banks. New road grading
must never relax terrain/contact rules just to admit a seed.

## Historical refined shores — terrain 37

The laboratory's selected curves, shallow shelves, variable banks and more
varied ridge/coast fields now reach the ordinary recipe. Physical catalog
sections remain bounded; saved water uses canonical float32 contacts to avoid
false overfill after restoration. Existing terrain-36 saves retain their shape.
Production adapts the horizontal guides to a surveyed, region-aligned water
datum and 3.25 m basin depth; the lab's study levels/depths are not copied.

`reports/inhabited_island_world/20261128T141848823804Z` passes **116 functional
assertions** through creation, interaction, durable save and fresh restoration.
Vegetation is enabled. All six shore/overview captures were inspected: differing
outlines and visible grass/ferns/trees are established, while plain lowlands,
sparse planting, smooth banks and an angular lake-2 margin remain quality work.
The near-margin artifact needs resident terrain/water diagnosis; the previews
are not accepted natural scenery or a frame-rate qualification.

Complete cold-plan Generate-to-play is **94.855197 s**, failing the 30 s target.
Creation exits cleanly; interaction/restoration retain the known zero-reference
ObjectDB warning, so **strict QA fails**. The preceding startup access violation
is retained and unexplained. The owned QA fixture is cold-archived, not a new
human save. See [laboratory evidence and limitations](GENERATION_LAB.md) for exact
stages, rejected trials and archive receipts. The earlier human save below is
still protected and unchanged.

## Historical first verification and human review

Component checks pass native recipe corruption rejection, old recipe
compatibility, twelve byte-identical legacy terrain lattices, seeded hierarchy
variation, all-side sea boundaries and composition counts. The complete fitted
layout for seed 1703 takes 2.929 s; its town centers are about 1,873 m apart.
That is one fitted seed, not broad-seed quality acceptance. Evidence:
`reports/checks/20261128T111302609383Z` (53 checks),
`reports/checks/20261128T111415728554Z` (29 fitting checks), and
`reports/checks/20261128T113605074855Z` (53 checks using the committed legacy fixture).
The ordinary preview path also passes 55 checks in
`reports/checks/20261128T114146199862Z`; its retained 256-square image was inspected
and shows the same draft shoreline, lakes and settlement arrangement. Python
inspector checks pass nine cases, including the version-9 recipe and rejection
of mismatched profiles/introduction; eight retention checks preserve the human
save boundary.

Normal UI creation, interaction and fresh-process restoration pass 6 + 73 + 30
functional assertions in
`reports/inhabited_island_world/20261128T112502004352Z`. The generated save has
86 buildings, the three grand buildings, two large bridges and one small bridge.
The create process exits cleanly; interaction and restoration each retain the
known zero-reference ObjectDB shutdown warning. **Strict QA fails.** Diagnostic
continuation does not waive that gate. The native debug/release libraries match
their current sources; initial Zig/LLD FileNotFound build attempts and successful
retries with compiler verbosity enabled remain in the bounded build logs.

The successful functional fixture, `Island_1703_b743c970`, is protected for the
requested human playtest. `tools/launch_recipe_playtest.py` validates its receipt
and native hashes before opening that existing save. The approved temporary
256 MiB report and 256 MiB world allowances ended with QA; normal limits and
archive capacity are unchanged. No release/export or visual acceptance is claimed.

The human review should assess whether the city reads as one place, towns feel
distinct and distant, countryside is meaningful, mountain/coastal transitions
look natural, and roads/bridges meet real destinations. Inspect the overview and
ground views; automated checks do not establish visual acceptance. A supplied
playtest save becomes user-owned and is not automatically retired as QA output.

The certified saved-map overview was decoded with checksum validation and
inspected (`certified_map.png` and `map_decode.json` in the QA receipt). It shows
a nearly square coast, straight narrow long lakes and separated street clusters.
Those features do not yet meet the reference's natural coastline/waterway or
urban-form quality. Ground-level and human review remain pending; the map is a
captioned diagnostic of this draft, not an accepted visual comparison.

After that first recipe milestone, continue cold route planning, scene
initialization and first-play loading. The complete cold Generate-to-play timer
must include planning, all content, durable publication and readiness for player
control. The target is below 30 seconds; cached planning, missing content or
work moved after the timer cannot qualify it. The current performance contract
and failed exit-warning gate remain in [NATIVE_GENERATION.md](NATIVE_GENERATION.md).

This island's first complete cold-plan Generate-to-play measures **80.142 s**:
49.771 s generation, 24.569 s first-play loading, plus scene handoff and
publication. Cold plan compilation itself is 7.120 s. The largest measured
stages are generation scene/terrain initialization (19.686 s), first-play
landscape coverage (12.873 s) and first-play map preparation (8.530 s).
They identify the next profiling targets; they do not prove individual CPU
costs or a same-content speedup over the older Metropolis measurements. The
timer still fails the 30-second target. Work must not move beyond readiness
or drop content to make that timer pass.

## Outstanding design work

The first human feedback now drives the [generation laboratory](GENERATION_LAB.md).
The handoff launcher accidentally omitted the ordinary `--ground-cover` flag
(and other ordinary content flags), explaining the reported missing grass. The
launcher is corrected; the normal browser already enables this content. Tree
density, authored countryside detail and attractive lake/town forms remain open.
Native shape modules are being reviewed in a separate laboratory before physical
world promotion; the user's saved island remains unchanged.

Harbors/docks, railway/stations/yards, airstrip, major utilities, additional
public services and agricultural fields require geography-aware composition
and playable assets. Do not label an existing warehouse as completion of these
systems. Continuous waterways and more varied local street forms remain open.
Return to these after the first human geography/layout review; closure requires
ordinary generated placement, usable connections, persistence and inspected
ground-level evidence. The first playtest does not close the full design vision.

Build/check admission and bounded artifact lifecycle are recorded under
`reports/inhabited_island_20261128/`. No new worktree or export is required.
