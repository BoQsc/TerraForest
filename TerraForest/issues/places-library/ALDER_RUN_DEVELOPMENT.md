# Alder Run development review

**30 December 2026 · Revision 4 · Marker 7201**

The author accepted the [Lookout Yard study](alder_run.md) as a snapshot
for development subject to placement, access and save checks. The user
authorized this content review to record inconclusive timings and reuse
the established Places engine. This decision covers this candidate only.
Keep shared engine comparisons, release acceptance and any later designs
separate. No vehicle, new block word, generator version, library installation
or migration of existing worlds accompanies this change.

The candidate fingerprint is
`7559175a3a11a8164f377fed5e0d4e22fbdf4caecd870980edd07c90d2dd5fd5`.
The [recipe](../../addons/addon_places/next/alder_run/world.json) and
[shared pipeline](../../addons/addon_places/AUTHORING.md) place a 44 × 28 m
pad with 1,578 planned survey points. The existing model catalogue gains
21 Place object types and one light source type. The total is nine source
types with the existing four simultaneous light slots. Workshop copying
stays restricted while its independent stock catalogue lacks the prop set.

## Layout and cost

The protected runner used Godot 4.7.2 Steam on a private desktop and
the existing build `e85fc67d2ea778938cb6`. The two control launches disable
Alder Run only and the third enables the candidate. The debug and release
DLLs of all four staged extensions match the installed files by SHA-256.
Each launch ran uncached Inhabited Island generation plans for terrain 38.
The receipts are under `reports/places_integration/`.

| Island seed | Entrance X, Y, Z | Turn | Attempts | Cut / fill, m | Edits | Depot survey |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 1703 | 1516, 48, 1519 | 2 | 31 | 1.74 / 0.76 | 42 | 35.58 ms |
| 42 | 769, 55, 1364 | 3 | 16 | 0.67 / 0.92 | 44 | 37.27 ms |

Both seeds retained their original roads, other markers including Hollow
Yew, and lake audits. Road entries remained at 6,966 and 7,744 respectively.
Buildings rose from 87 to 88 and markers from 28 to 29 on each map.
The ordinary navigation digests agree across all three runs. The first
combined control `20261230T205600335642Z` was stopped while fitting
Westhaven on seed 0, before optional placement and with this site disabled.
That region remains unverified. Separate two-seed runs produced the results
above. Do not treat the interrupted control as an Alder Run fit or rejection.

| Local receipt | 1703 plan | 42 plan | Whole process CPU | Peak working set |
| --- | ---: | ---: | ---: | ---: |
| [Control one](../../reports/places_integration/20261230T205954837609Z/results.json) | 15.266 s | 12.166 s | 53.47 s | 497.29 MiB |
| [Control two](../../reports/places_integration/20261230T210112626990Z/results.json) | 8.883 s | 6.600 s | 38.44 s | 499.80 MiB |
| [With depot](../../reports/places_integration/20261230T210211083082Z/results.json) | 14.833 s | 12.733 s | 50.30 s | 498.36 MiB |

Planner object and resource counts were unchanged at each sample. Godot
static memory peaks were 358,592,035 and 358,598,939 bytes in controls
and 358,889,648 bytes with the candidate. Process CPU includes bootstrap
and both seeds. The second seed's candidate plan exceeded both controls,
and total timings varied widely. These results establish added content
and placement work only. Allocation churn, paired rendering and a timing
regression bound were not established. The scoped development exception
does not certify performance.

## Review limits

The protected Places runner counts new reports above 68,378,153 bytes and
private fixtures above 2,196,743,815 bytes. The separate allowance is
24 MiB for reports and 640 MiB of private space including up to 144 MiB of
private worlds above 203,206,637 world bytes in these profiles. One island
and its reloads are authorized. Do not create another island with this
allowance. Keep the existing live guard, free space reserve, profile owner
checks, receipts and retention. Use only a profile owned by this test.

## Development decision

Admit revision 4 to eligible new worlds. Use the shared recipe compiler,
saved addon selection and installed runtime. Keep existing saves and their
stored layouts intact. Recheck a changed candidate against its own digest.

The ordinary world browser created one private Inhabited Island on 1703
with the staged site enabled. The [creation receipt](../../reports/places_integration/20261230T210431910533Z/results.json)
has 29 markers and 6,966 road records. Against the previous private
[Hollow Yew island](../../reports/places_integration/20261230T194719938371Z/results.json),
the stored road data and all 28 prior marker records match byte for byte.
Only 7201 was added. Compare planner hashes within the planner and decoded
map hashes within the game, since the wire representations differ.

The [normal player route](../../reports/places_integration/20261230T210659917242Z/results.json)
passed all 61 waypoints in 2,858 physics ticks, including the roadside
crossing at centre and 1.25 m to either side, four stair flights, the
12 m lookout and the return to the road. Movement took 405,176 µs total
in this run. Use the access samples and player route for a plain yard.
The separate landscape road connector is disabled for this site.

A [fresh process](../../reports/places_integration/20261230T210915641116Z/results.json)
loaded the same island, with 136 save providers, 4,681 terrain pages in
389 regions, 2,067 prefab cells and all 238 attachments across 21 types.
Both reloads kept the same entrance and map digest. These are private
profile checks. Player saves were never opened or changed.

## Installed game

With the compiled admission enabled, the installed [cold plan](../../reports/places_integration/20261230T211253286716Z/results.json)
on 1703 took 11.068 s. It used no plan cache or overrides. It reproduced
the staged placement, road and lake checks. Its plan digest matched the
[world browser preview](../../reports/places_integration/20261230T211125583288Z/preview.png)
and the staged plan. Both had 88 buildings. Only one island was created.

[Last World](../../reports/places_integration/20261230T211125583288Z/results.json)
reopened the private island with the installed runtime, no staging overlay
and both Places enabled. All four game sessions agree on the entrance,
6,966 roads, 29 markers, 238 depot objects and the decoded navigation hash.
The protected runner issued a host RAM warning on this visit. The visit
completed with zero failed checks. These are development source runs.
No export or second world was made.

[Entrance](../../reports/places_integration/20261230T211125583288Z/yard.jpg) ·
[Overhead](../../reports/places_integration/20261230T211125583288Z/plan.jpg) ·
[Stair](../../reports/places_integration/20261230T211125583288Z/stairs.jpg) ·
[Cabin](../../reports/places_integration/20261230T211125583288Z/tower.jpg) ·
[Stock](../../reports/places_integration/20261230T211125583288Z/stock.jpg) ·
[Dispatch](../../reports/places_integration/20261230T211125583288Z/office.jpg)

This lot faces open grassland near town. A broad gravel apron surrounds
the yard. It looks more exposed than the forest studio. Keep that
difference visible in the review. The vehicle remains deferred.

The integration checks used 3.45 MiB of reports and 350.61 MiB of private
space, including 57.24 MiB for world files at the end of the run. The
authoring studio has its own budget. No player saves, new builds, GPU
settings, exports or cleanup were involved.

The final [studio check](../../reports/places_studio/alder_run/20261230T211338280898Z/console.log)
validated the enabled entry, its workshop restriction, the empty truck
bay, all four rotations and the restored studio route. The offline suite
passed 142 Places tests and three protected-launch policy tests. The
authoring comparison, startup index and generated catalogue are current.
