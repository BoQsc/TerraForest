# From a building to a Place

Use the Places authoring pipeline for new **locations/places/pois/buildings**.

Author the layout here and use the game's existing systems for behavior.
For example, mature trees use the native grove and harvest system. Planting
sheets describe the understory and use the shared woodland meshes, materials
and distance rules. When a system lacks a needed capability, explain the gap
and improve that system for every Place. Avoid a second renderer, terrain
material rule or gameplay owner for a single site.

Start in [the Places library](README.md). The collection and folder own a stable ID such as `place.next.hollow_yew`. A place can be browsable, usable in a private world or approved for normal generation. Each decision is separate. A model approval alone leaves generation off.

For a building made from reusable runs, landings, roofs and model attachments,
start with the [modular kit](kits/README.md). [Alder Run](next/alder_run/README.md)
shows how to rotate a whole module with its walking route and reserve a vehicle
bay before a vehicle exists. Keep the workshop entry read-only with
`workshop_preview_only` and a note if its models are still under review
or absent from the construction palette. The depot illustrates how a
read-only workshop entry can ship through normal world generation.
See its [review record](../../issues/places-library/ALDER_RUN_DEVELOPMENT.md)
for the admission steps and measurements. On Inhabited Island 1703,
terrain 38, the depot gate is at X 1516, Y 48, Z 1519.
The ordinary scope, survey and admission checks still apply before publication.

## Starting locations and first spawn

A Place can supply a first morning for a new world. The working example is
[Bracken House](next/bracken_house/starts.json). Its ordinary block prefab,
terrain survey, peaceful encounter decision, local trees and path all belong
to the same folder. The workshop addon only controls editing.

1. Add an optional `starts.json` beside `world.json` on a prefab Place. Use
   schema 1, the CC0 license, a stable `place_key.marker` ID, a short label
   and description. Set `default` on at most one start. The compiler checks
   local feet against the floor and two open cells. `look_at` supplies the
   initial heading. Rotate both points about the block grid's half-cell pivot.
   Set `shelter` to seed the existing health system's first death-return point.
   Keep the entry safe in `encounters.json`. A peaceful sheet adds no residents.
   Ambient population still uses the game's ordinary sanctuary rules.
2. Keep the starter building's surveyed pad, entrance and forest in its
   world recipe. Above-ground homes with shallow, open basements use the
   native visible-floor clearance pass. Verify the basement after baking.
   A buried roof needs the separate explicit cover and cut declarations.
   For a shared attachment anchor use its complete model ID. A landscape
   with `native_only` uses normal wild vegetation and authored mature groves
   without a custom low-plant sheet. The driveway survey can also carry a
   narrow footpath. The shader receives the actual road edges.
3. Build and check the Places library. Review the disabled candidate with
   `py -3 -B addons/addon_places/tools/author.py integrate place.next.bracken_house create --config candidate --recipe island --preview-map`.
   Use the creation receipt with `resume --config candidate --source STAMP`
   in a fresh process. Only the private review mounts the candidate switch.
   Inspect the first wake, road contact and the saved position after leaving
   the room. Run `py -3 -B tools/run_godot_check.py place_starts --headless --require "PLACE_STARTS failures=0"`
   for the menu, old house, rotation and refusal cases. Follow normal admission
   and repeat with the installed bindings. Keep the original binary recipe
   readable when adding new start types.

**Create world → World → Starting location** is the last choice before
Generate & play. A selected Place reserves its lot before optional Places.
The same selection enters the survey and creation cache key. Refuse an
unavailable start explicitly. Never silently pick a road, change seeds or
rebuild an already played world. The trader quest has its own setting.
`frontier.upstairs` uses the approved C1 near the trader on regional layouts.
`regional.road` uses the original road through the settlement or island city.
Calls without a selection keep their historic recipe behaviour. The host
makes the choice before publication. Continue, clients joining a host,
admin travel and later respawns never reapply the creation form.

### Several wake points and loose items

Use the [Bracken starts](next/bracken_house/starts.json) to give one house
several entries in the selector. The top-level marker owns the default.
Each optional `alternatives` entry supplies its own stable ID, label,
description, feet, look target and shelter flag. Keep earlier IDs as
alternatives when changing the default. All options reserve the same lot.

An optional `belt` replaces the initial inventory for the world creator at
this Place. Each row gives the displayed key, item ID and quantity. Use
keys 1–9 and 0, with 0 for the final slot. Keep items and keys unique.
For example, `[[8,229,1],[9,214,1],[0,601,5]]` leaves the first seven
slots empty. Validate the entire kit in a clone of the installed inventory
schema before writing it. Omitting the list preserves the ordinary kit.
Joining players retain the session's character rules.

Use `pickups` in [world.json](next/bracken_house/world.json) for loose
items shared by everyone. Supply a catalog `item` and local floor point
`at` for each single. Keep a solid floor, two open cells above it and
at most one pickup per cell. For the existing shovel (5), add `lean`
in degrees (5–25) and a quarter turn `turn` (0–3). Place its centre
12 cm inside the room. Turn 0 faces +Z, then −X, −Z and +X. Verify
the surface fit, line of sight and E collection in the game. Other
items use their normal ground model.

Generation seeds the existing pickup store once. The gate and exact
position recover the tool pose on either peer. The save owns removal.
A later layout revision cannot restock a collected item. Preserve the
authored coordinates of leaning tools in existing worlds. After moving
a marker or removing its pose the saved item retains its location and
uses the ordinary drop model. No further save provider is needed.

For a collection check, add `"collect":{"index":0,"feet":[2.65,14,-11.15]}`
to the Place's `review.json`. The zero-based index selects a pickup. The
private creation check photographs it first, moves the player to the
specified local point and attempts ordinary collection with reach and
obstruction checks. Pass the creation receipt to `resume` to check the
carried stack and removal in a fresh process.

## Check the available tools

Run `py -3 -B addons/addon_places/tools/author.py --help` from TerraForest.
The shared workshop includes `list`, `show`, `new`, `build`, `check`, `capacity`,
`footprint`, `connections`, `encounters` and `candidate`. Run `check` to see which target is available.

* **Authoring only** validates the catalogue, creates drafts, compiles covered
  prefabs and verifies the proposed bindings in memory. It never writes
  runtime scripts, launches the game or changes the live map.
* **Runtime bindings** also checks generated scripts and startup dependencies
  when the complete runtime adapters are available. Private game review
  commands in the later sections appear in help only with the review tools.
  Those sections describe the integration checkout, including its local
  files and evidence. A partially installed runtime fails validation.

Hollow Yew is [enabled for development](../../issues/building-expansion/hollow_yew/DEVELOPMENT.md).
Create an Inhabited Island on seed 1703 with terrain generator 38 to find
the gate at X 975, Z 978. Existing saves preserve their layout.

## Choose checks for a building

From TerraForest, run these read-only commands after compiling the recipe.
Substitute the new Place ID for the example.

```powershell
$places = "addons/addon_places/tools/author.py"
py -3 -B $places check
py -3 -B $places scope place.next.hollow_yew
py -3 -B $places capacity place.next.hollow_yew
py -3 -B $places survey place.next.hollow_yew --recipe island --preview
py -3 -B $places play place.next.hollow_yew --config installed --preview
```

The two previews list proposed checks without launching Godot. Use
`--config debug` for an unapproved draft in the private runner. A normal
installed check uses the compiled admission. Use [status](#find-the-last-local-check)
to find existing results before launching anything. Each launch still needs
storage admission. The historical Hollow Yew and Alder Run allowances
cover their respective reviews only.

* **New or edited content on the same runtime** — review the footprint,
  materials, capacity, access and placement across the recipe's seeds.
  Verify the map, in-game appearance, persistence and any new interactions.
  Measure the work the content adds, including affected downstream paths.
  Reuse unchanged engine evidence. A new name or mesh alone does not require
  repeating every engine benchmark.
* **Shared system changes** — `changed_systems` identifies the affected
  planners, libraries, surface data or readers. Follow the
  [measured comparison rules](../../docs/FRAME_HEADROOM.md#comparing-system-cost)
  for those paths and their consumers. Check any dependencies outside the
  listed groups separately. The timing exceptions for Hollow Yew and Alder
  Run cover only the tested revisions.
* **Several sites changed** — review combined capacity and lot conflicts
  alongside individual checks. An empty plan means the recorded inputs
  match. It cannot grant approval or certify performance.

[The reference hashes](review_baseline.json) identify the shared implementation
and each reviewed candidate. After review, update only the entries supported
by evidence. Add a `site_references` entry keyed by Place ID to link its
own review while retaining the shared engine reference. The advisory command
writes nothing and never generates a test world. The separate
[admission decision](#keep-release-approval-attached-to-the-right-version)
is what enables a design.

## Make the first pass

Use the existing Scene workshop to assemble the structure from TerraForest blocks and registered objects. Put its script-free NativeBlockPrefab in `<generation>/<key>/building.tres`. Put the front at positive Z. Keep the centre of the entrance on X = 0 and the walking surface at Y = 0. One cell measures one metre. The example below assumes a new folder named `next/example`. It does not add an example to the game.

Run these commands from the TerraForest directory. The first command only previews a recipe.

```powershell
$places = "addons/addon_places/tools/author.py"
py -3 -B $places new place.next.example --title "Example"
py -3 -B $places new place.next.example --title "Example" --write
```

The command derives a pad from occupied cells, chooses an unused map marker and adds a missing collection row. An existing row keeps its title and source. An existing recipe is protected from overwrite. Edit the new `world.json` before compiling. Check which side faces the road, the path width, the clearance against trees and masonry, and the map description a player will see.

```powershell
py -3 -B $places build --write
py -3 -B $places check
py -3 -B $places show place.next.example
py -3 -B -m unittest discover -s addons/addon_places/tools -p "test_*.py"
```

The compiler checks all registered generations. With the runtime adapters it emits per-place bindings and [one ordered index](runtime/world_index.gd). The shared [registry](runtime/registry.gd) supplies the cache identity, native surveys, map markers, lots for the generator and map preview, models, lights, planting and ground materials. A new combination of supported parts needs no edits to the world planner, terrain controller, light catalogue or shape list. A new behaviour, native shape family or reader still needs its own implementation and tests.

## Which files belong where

| Owner | Inputs | Derived or shared work |
| --- | --- | --- |
| Collection | `index.json` lists key, title, reader and structural source | Browser, source audit and stable ID |
| Each Place | `building.tres` or the protected source referenced by `place.json` | `site.tres` for covered structures |
| Each Place | [world.json](next/hollow_yew/world.json) sets terrain, map marker and optional object and landscape settings | Generated `site.gd`, `fixtures.gd` for custom props and `landscape.gd` for planted sites |
| Each Place | Optional `props.res`, [planting design](next/hollow_yew/planting.gd), `planting.res` and [ground finish](next/hollow_yew/ground.gdshaderinc) | Shared model registration, collision, contact, paging, lighting and distance detail |
| Each Place | Optional [review.json](next/hollow_yew/review.json) names cameras and local waypoints | [Shared camera, terrain and player checks](tools/site_review.gd) with default viewpoints for a simple building |
| Places | [Authoring tools](tools/author.py) and [runtime modules](runtime) | Validation, compilation and the bridge to native systems |

Keep original designs and approvals immutable. The existing city, district and exploration sources stay with their owning addons and keep their stable paths. Use `author.py list` to find them from one catalogue. Put new independent work in the appropriate generation folder. A test fixture, draft or rejected sample does not need a permanent library entry.

## Fit the site before furnishing it

* The pad and approach each specify `[start_z, end_z, height, half_width, clearance, shoulder]` in metres. Keep height zero. Overlap the two strips, continue the approach beyond the pad, leave room for both shoulders and check the whole footprint. Draft a level pad up to 96 m wide, including both one-metre margins. Above 32 m the pad needs whole-metre edges and a positive shoulder. The approach and each cut still have a maximum half-width of 16 m. A survey has 8,192 points for the whole pad and walk combined. The installed development reader supports this wider pad.
* The marker sits at the start of the approach. The native map accepts printable ASCII, up to 96 bytes for the title and 192 for its description. Rotation uses the half-cell pivot used by blocks and attachments. A change to the geometry or surveyed parameters changes the placement cache key. The minimum generator controls eligibility. Reserved sites, roads and previously accepted Places constrain subsequent surveys.
* The native fit rejects more than 2 m of fill or 3 m of cut. A safe street landing ends short of pavement. A road nearby does not prove access. Check both edges and use the registered road mask. A missing fit can skip a site. Malformed input fails the plan.
* A surface-only building needs just the two strips. Covered designs also need `cuts` and `cover`. A cut is `[start_z, end_z, floor_y, half_width, clearance]`. A repeated stair entry moves one metre back and down per step and extends clearance to keep the ceiling height. Terrain owns the soil. Structural cells own the cap and exposed floors. The native publisher independently verifies roof soil, support and clear air after the bake.
* Hollow Yew's [design record](next/hollow_yew/place.json) retains the original bounds, test seeds, trial lamp pads and roof rectangles. Its [gameplay recipe](next/hollow_yew/world.json) specifies which paving cell supplies those pads, the occupied footprint below the cap and the expected 264 owned cells. Its compact conversion keeps all 103 attachments and all seven approved Town & Yard finishes available. The rejected finish and the wide-word trial stay excluded.

### Place zombies and sleepers

Give every new world recipe an `encounters.json` in the same folder as
`world.json`. This is a separate authoring decision from the road and
structure. See the [cemetery](next/hollow_yew/encounters.json) and the
[depot](next/alder_run/encounters.json). Run the following from TerraForest.

```powershell
$places = "addons/addon_places/tools/author.py"
py -3 -B $places encounters
py -3 -B $places check
```

**MISSING** means the sheet was omitted. A draft can stay empty while
being edited. Publishing a new or changed enabled binding requires a
decision. To leave a place without authored residents, give a reason.

```json
{"schema":1,"license":"CC0-1.0","peaceful":"Staffed refuge on the main trail"}
```

**INTENTIONALLY EMPTY** affects authored residents only. Ambient zombies
can still approach. For an occupied place use 1–16 residents. For example,
these are two positions in the depot's local frame.

```json
{
  "schema": 1,
  "license": "CC0-1.0",
  "residents": [
    {"slot": 1, "area": "Log yard", "state": "awake", "at": [-4.35,0,4.2], "yaw": -70, "chance": 100},
    {"slot": 4, "area": "Dispatch office", "state": "seated", "at": [15.6,0,3.54], "yaw": 90, "chance": 100}
  ]
}
```

* Keep each integer `slot` (1–255) permanent within its marker. Give
  replacements new numbers. Reordering the sheet preserves identity.
  `area` is a short human-readable label for review.
* `at` is the feet position in prefab metres, on a flat block floor or
  horizontal top plate. Use the actual floor level for basements and
  upper stories. The compiler checks support, standing space, separation
  and reserved bays. Avoid doors, stair landings and player arrivals.
* Set `yaw` in whole degrees from −180 to 180. Local positions and yaw
  follow the same half-cell rotation as the placed prefab.
* Choose `awake`, `seated` or `lying`. Awake residents use the existing
  zombie behaviour. This field defines initial posture. It does not define a patrol route.
  `chance` is an integer percentage (1–100). The seed and stable key
  decide each roll independently. All positions must fit, including
  optional ones.
* Choose a modest group. All Places share the existing world population
  with old buildings and exploration sites. The game allocates the older
  residents first. A crowded world prioritizes guaranteed slots, then
  lower slot numbers across sites. The spawn sanctuary can suppress a
  position. Review `PLACE_ENCOUNTERS_SKIPPED` whenever it appears.

For a disabled draft, compile it first. The private encounter configuration
can activate that one draft with its sheet in memory. To try new positions
in an enabled Place, use `encounters.preview.json` for the complete
replacement sheet. The runner includes other enabled sites' preview sheets
so you can check joint capacity. Both commands below use the protected
headless runner with installed libraries, subject to storage admission.
Replace the ID and seed with a planned site. Use `--config installed`
to check the published sheets.

```powershell
py -3 -B $places integrate place.next.alder_run encounters --config encounters --recipe island --generator 38 --seed 1703
py -3 -B $places integrate place.next.alder_run occupied --config encounters --recipe island --generator 38 --seed 1703
```

The first check measures placement in four orientations, checks all
enabled sheets against mounted props, doors and the sleep and wake
animations, and exercises live zombies on isolated supports. It verifies
the population limit, player sanctuary, death and wake persistence. The
second runs temporary generation and checks actual saved population bytes
in memory against the placed markers. Check the site counts and retain
both receipts. Neither check writes a playable world.

Promote the reviewed sheet to `encounters.json` and refresh the site's
admission using the [usual publication steps](#choose-checks-for-a-building).
The generated site carries the encounter data. The structure survey key
does not change just because the inhabitants change. Registration runs
once at new-world creation. Reloads restore native residents, including
their wounds, completed wakes and deaths. Existing saves receive no
additional population. See [the integration checks](../../issues/places-library/ENCOUNTERS.md).

### Add a room below an ordinary building

Keep the workshop's `building.tres` as the editable source. Add the room to
that prefab with structural blocks. A floor with a walking surface at −6 m
uses blocks at Y = −7. A roof with its top at −1 m uses full cubes at Y = −2.
Leave the layer immediately above the cap available for soil.

For example, the small [test cellar](tools/test_recipes.py) uses the following
`terrain` object. The first and last X and Z limits in each rectangle are
inclusive and exclusive respectively. The 6 by 6 roof contains 36 cubes.
The clear area inside its perimeter walls measures 4 by 4 m.

```json
{
  "pad": [-6, 6, 0, 4, 8, 6],
  "approach": [5, 15, 0, 3, 8, 6],
  "cuts": [[-4.125, 0.125, -6.125, 2.125, 4.35]],
  "cover": {
    "roof_top_y": -1,
    "lower_floor_y": -6,
    "roof_xz": [[-3, -5, 3, 1]],
    "clear_floor_xz": [[-2, -4, 2, 0]],
    "expected_cells": 36
  }
}
```

Combine rectangles to describe the actual cap. Leave stair openings out.
The compiler checks their union against the count and the blocks. It also
checks that the interior stays inside the cap and that the walking surface
has a floor. It derives sorted ownership in `site.tres`. A surface-only
building continues to use `building.tres` directly. Neither workflow
requires a historical design record or experimental shapes.

This sealed test room checks soil and clearance. A playable cellar also
needs an entrance, stair clearance and a player route through it. See
[Hollow Yew's six steps](next/hollow_yew/world.json) and
[the walk through its galleries](next/hollow_yew/review.json).

## Add identity only where it helps the place

Use stock blocks and catalogue objects first. Use a per-place prop catalogue when a distinct object needs a real silhouette, collision, durability or salvage. Declare `[display name, material, health]` once per fixed prop. The compiler adds the tool damage category and stable `<key>/<model>/v1` binding to each record. Keep the construction material separate from tool response. A concrete object takes stone damage, metal takes other damage and wood takes wood damage. Bind prop materials by array and layer. Refer to the base, expansion and yard arrays without duplicating texture pixels. Attach light sources in priority order with local offsets, colour, energy, range and shadow preference. All Places share the existing resident-light pool. Offsets must stay within 4 m of the source. Energy is positive up to 8, range is positive up to 16 m. A full catalogue audit catches omitted source types when the global pool is full.

For planted sites, extend [planting.gd](tools/planting.gd) in the place folder. Seed the layout, compose small drifts, exclude paving, thresholds and masonry in `_band`, then compare a repeated bake against the stored sheet. A band of zero rejects a point. The sheet stores local roots and species, radius, size and yaw. Keep plant identities stable through a reload. Native contacts, water, structures and road masks decide which roots survive. A streamed architectural anchor recovers the local axes from the map marker. Choose several long-lived anchors close to the entrance centre line.

A custom ground finish supplies `place_ground` with a `plot_` uniform prefix. Keep work outside the plot to an early return. The first layer keeps its original shader text. Additional layers receive independent function and uniform names. Avoid helper globals outside this interface. The winding trail uses the approach exit as its reference. Regrade the actual density field before adjusting its appearance. For a graded street connection use [place_verge](runtime/roadside.gdshaderinc) to blend turf over the wider support. Supply local X and Z in metres, the approach end plus the survey setback of 19 m, the drive half-width and a small surface variation. Keep the pavement mask and the access check active.

### Connect the entrance to a road

Run `py -3 -B addons/addon_places/tools/author.py connections` from the project root.
It lists every world recipe, including disabled drafts. It exits unsuccessfully
when a connection is missing and reports private previews separately. An
unconnected draft can still be edited. A new or changed enabled recipe must
resolve the omission before publication. Review these notices with the author.

* **REQUIRED driveway** uses `"driveway": true, "trail": false, "finish": true` in
  the landscape. Use the driveway for a truck apron or a wider drive. Put
  local +Z through the entrance and set the half-width in `terrain.approach`.
  At each refresh the [landscape owner](runtime/landscape.gd) sends three
  rows of 45 probes to the native road and water masks. Each row runs from
  the end of the approach to the survey crossing in half-metre steps.
  The three edge distances can differ on a diagonal. Obstructions in the
  approach volume, water, broken corridors and missing samples disable the
  surface and report why. Allow a pending structure page to load before
  diagnosing a blocked corridor. A local road mask excludes wild growth
  from the lane and its flared mouth. The registered road network, rock
  rows and player plantings stay intact. Keep authored root positions
  and trees clear of the drive as well. Check `wild_cover.blocked` and
  the shoulder count on a rendered reload.
* **REQUIRED trail** uses `"trail": true, "finish": true`. See
  [Hollow Yew](next/hollow_yew/ground.gdshaderinc) for a winding footpath.
* **INTENTIONALLY DISCONNECTED** requires an explicit top-level reason in
  `world.json`, for example `"no_road": "Boat landing reached from the lake"`.
  Leave both connection switches off. The walking review starts at the end of
  the local approach. This exception describes the surface and access test.
  It does not change the lot planner or prove an alternative route is usable.
* **MISSING** means the author has supplied neither a connector nor a reason,
  or the gameplay survey found a required connection unavailable. A walkable
  patch of grass alone cannot pass the connected entrance review.

For a driveway, declare `uniform bool plot_access = false;`, `uniform vec3 plot_road;`
and `uniform vec2 plot_drive;` in the ground finish. Pass local X and +Z in
metres to [place_driveway](runtime/driveway.gdshaderinc). Use the two returned
weights for the surface and tyre marks. Extend the footprint to cover the
entire drive, retaining the native pavement, material and slope masks.

```glsl
vec2 contact = vec2(0.);
if (plot_access) {
    contact = place_driveway(p,plot_road,plot_drive,wear);
}
weight *= max(footprint,contact.x);
```

Use `author.py integrate <id> resume --config installed --source <stamp> --connection-views`
on an approved private profile. Check the junction, the approach from the
pavement and the whole lot overhead. Then use `interact` to walk the route.
Read `road_connection` in the receipt alongside the images. A surveyed
connection only establishes that the road was found and the parameters
were supplied. Inspect the final surface for gaps, abrupt seams and grass
before recording visual approval.

For a private finish study on the same saved lot, use `--config landscape`
with `ground.preview.txt` and an optional complete `landscaping.preview.json`
beside the installed sources. It never writes these files into the published
recipe. Keep the saved grove table, anchors and planting unchanged for this
comparison. Use the separate planting workflow below for a new sheet. Once
approved, promote the chosen sources, increment the design revision, update
the evidence and fingerprint, and verify an ordinary installed reload.

### Woodland around a Place

#### Taller trees along a path

Use [Bracken House](next/bracken_house/README.md#woodland-and-the-walk-to-the-road)
for a walkable forest opening. The optional `landscape.trees` list supplies
extra **harvestable** stems within existing groves. Each row is
`[slot, local_x, local_z, uniform_scale]`. Use permanent slots 0–255 per
map marker. Keep retired slots vacant. Order rows by importance, putting
the trees that screen a road first. The survey accepts scales 0.4–1.18
and local coordinates within 64 m. Reserve at least 1.2 m outside each
shoulder for trunks. Leave enough room for eaves and other entrances.

The host and player recover the same rotation from the gate and saved
grove centres. Keep at least two unambiguous centres on the map. Missing
or ambiguous markers leave the wild grid alone. A change to the added
stems can affect an existing Place on reload. Changing the saved circles
still needs a matched new world. Each terrain page accepts 64 tree
samples, including all its native candidates. Low planting uses a
separate contact budget. Road, structure, slope, water, density, proximity
and harvest filters may remove individual trees. Count live trunks and
review both a view down the path and one overhead.

#### Groves and understory

Check the ground under a planting with the normal shovel. A material
painted in a ground shader has no effect on impact sounds or mining.
The [native grading pass](../volumetric_terrain/native/core.cpp) gives new
blended site pads and approaches two metres of topsoil above stone.
The road landing keeps its hard fill. Use a positive shoulder for these
soil banks. Ordinary road and excavation profiles have different rules.
The [start check](../../tests/place_starts.gd) samples both sides of
Bracken House, its path and the deeper stone, then restores the excavation.
Never repaint an old save from the current lot outline. A player may
have placed, dug or replaced those materials already.

Keep the last valid planting visible during terrain and structure edits.
The [landscape adapter](runtime/landscape.gd) checks support through
`NativePlaceGrounds` and replaces changed batches once the survey completes.
Only a map reset clears the whole plot. Grass and ferns share one visibility
owner. Low and woody bushes use the [woodland detail rules](../world_ecosystem/opaque_lod_fade.gd).
Keep the mesh cutoff beyond the end of the shader fade when changing plant
scale. Preserve the authored root count and the trail clearances.

Run `py -3 -B tools/run_godot_check.py ground_cover_reuse --isolated-render --require GROUND_COVER_REUSE`
from TerraForest. The check uses Bracken's published planting sheet over a
controlled surface. It compares moving views at the same wind phase, exercises
overlapping edits and verifies removal and restoration of a single root.
Check the real site as well when changing a planting plan or surveying a new pad.

Start with [Alder Run](next/alder_run/README.md#woodland) for a working yard with a clear approach. Use two layers. Low plants and a ground finish follow the saved marker when the Place loads. A mature grove influences the world's native trees when the site is first placed. Those trees use the ordinary scatter, visibility, felling and persistence systems.

1. In the Place folder, put the `landscape` object in [landscaping.json](next/alder_run/landscaping.json). Choose unambiguous anchors and allow enough vertical clearance in `bounds` for uneven ground. Extend [kits/woodland.gd](kits/woodland.gd) in `planting.gd`. Seed the generator and clear both exclusion lists at the start of `_plan()`. Call `keep_open` on doors, paving, the vehicle bay and the full approach before placing any `copse` clusters or `seam` strips. A shrubs-only exclusion still allows grass and ferns. These rectangles govern low planting only.
2. Add optional `groves` as unique integer `[local X, local Z, radius]` circles in metres. Centres must be within ±96 m and radii within 4–64 m. Leave the surveyed approach clear. Check the working space and reserved volumes separately. The compiler budgets 32 circles across the full catalogue. The registry rotates centres about the same half-cell pivot as the blocks and skips off-map centres. Use groups with an irregular outline. The outer four metres taper off. The density setting, custom biome fields, shore habitat and ordinary clearance tests still apply.
3. Bake with [compile_sheet(home)](tools/bake_planting.gd) in a protected studio check. Pass the resource directory with its trailing slash. The compiler checks a repeated bake against native contacts and bounds, then verifies the saved sheet. The example command below rebakes Alder Run. Use the same compiler in other Place studios. Edit `ground.gdshaderinc` only if a finish is needed.

```powershell
py -3 -B tools/run_godot_check.py places_studio --timeout 100 --require "PLACES STUDIO PASS" --headless -- --planting
```

For an admitted site, keep the current island as a control. With storage approval for one matched private world, run `author.py integrate <id> recreate --config landscape --source <control>`. This previews the next revision of the site and index privately. Follow it with `interact` and `resume` using each successful receipt as the next source. Keep camera positions unchanged. If a second island is now Last World, use `resume --config installed --snapshot --source <inspection>` on the original before promotion. It requires the unchanged private save from a successful installed or landscape inspection and verifies the digest again on exit. Inspect the canopy from above and check the entrance and work areas at player height. Check both the saved circles and the live tree counts. An older save with no circles can show the new undergrowth while retaining its old canopy.

For admission copy the same landscape object into the authoring recipe, increment the revision once, rebuild the bindings and compare them to the preview. Follow the normal scope and admission steps. Further sites using this vocabulary need no new engine dispatch, native class or save format. See the [Alder Run evidence](../../issues/places-library/ALDER_RUN_WOODS.md) for a worked example.

#### Making a clearing feel enclosed

Look at [Alder Run's forest](../../issues/places-library/ALDER_RUN_FOREST.md) from both the entrance and a wide aerial camera. At ground level, look for gaps that show distant buildings and sky between the trunks. From above, check for isolated circles, rows and open meadow between the yard and the canopy.

* Keep the small stands that already work. Extend them with larger, offset groups behind and to each side. Let the edges overlap beyond the camera frame. Overlapping circles raise the woodland preference to the strongest of the local values. They never multiply the density. A wider connected footprint can support more trees while preserving the original native candidates.
* Leave windows at the road and important signs. Use short runs of `thicket(a,b,width,groups)` for woody regrowth inside the tree line. Each group uses up to eight of the 2,048 root slots. Reserve the full extent of the plants and the vertical probes in `bounds`. Keep the terrain blend irregular and let grass break through between the darker patches.
* A changed grove table needs a matched new island. The private reviewer supports the original and two successive comparisons in an owned profile. Use the latest receipt as the source for `recreate --config landscape` and obtain storage approval before another creation. Each comparison verifies the earlier slots and their sidecars. Do not reuse a player world.
* To try a new understory on that island, the studio's `--planting-preview` check writes a verified `planting.res` under its own receipt. Keep the site and ground finish installed during review. A draft replacement for the finish may be supplied in the Place folder as `ground.preview.txt`. Add `--planting-bake <studio stamp>` to `resume` and `interact` with `--config landscape`. Use the same candidate recipe, including grove coordinates, for those reloads. Changing the circles after generation requires a new comparison world.
* On approval, publish the reviewed planting resource and rename the finish draft to `ground.gdshaderinc` preserving its existing UID. Compare both by hash to the overlay before running the installed reader. No draft or report is needed for normal play.

### Give double doors a working hinge

Use one centred mesh for each pair. The model's X axis runs across the
panel, Y points up and the latch is toward positive X. Author both panels
fully open in the structural source. Facing into the building, list the
left panel first with its local X pointing out, then the right panel with X
pointing in. The panels must stand upright, parallel and the same distance
from the floor. Pairs can face any direction. Use a distinct model key for
fixed panels. Keep the swing clear of masonry, stairs and loot.

In `world.json` add the distance in metres from the panel centre to its
hinge. Hollow Yew uses the following values.

```json
"paired_doors": {"gate": 0.913, "leaf": 0.426}
```

The [compiler](tools/door_pairs.py) checks matching transforms and generates
closed positions in `site.tres`. It reuses the mesh for a second binding
with the suffix `_right`. Each side has its own persistent ID. Keep both
IDs stable after shipping. The existing native door controller, animated
collision, reinforcement, durability and save providers handle both leaves.
A pair uses two model bindings and four save sections. Include a stop in
`review.json` outside each swing and within three metres of both faces.
Check the blocked swing, both working leaves and the return trip on foot.

## Keep release approval attached to the right version

`author.py candidate place.next.hollow_yew` prints a **disabled** decision
template and the digest of the candidate. It writes nothing. The digest covers
the compiled bindings before activation, structural resource, model pack and
any planting sheet or ground finish. Recompiling the same inputs preserves it.

Only a reviewed decision in the Place folder named `admission.json` can
promote the compiled binding. Reference the checked-in records for visual
quality, generation, interaction, compatibility and performance with paths
relative to TerraForest. The team must review those results on the relevant
engine build, including the saved addon selection and fallback. The compiler
checks file ownership, evidence paths and asset identity. It cannot judge
the results or grant approval. A changed candidate with a stale decision
fails the build. See [Hollow Yew’s decision](next/hollow_yew/admission.json) for the installed example.

## Find the last local check

```powershell
$places = "addons/addon_places/tools/author.py"
$id = "place.next.hollow_yew"
py -3 -B $places status $id
py -3 -B $places status $id --recipe island --seed 1703
py -3 -B $places cost $id $inspection
py -3 -B $places cost $id $journey
```

Use the receipt names from the status table for `$inspection` and
`$journey`. These commands only read local data. They start no game and
grant no release approval. A site with no matching work still shows the
candidate fingerprint, normal generation switch and any verified private stage.

* Read the **reader** column before reusing a result. An installed visit,
  a staged release visit and an old save without the site are different
  checks. `status` keeps the newest attempt for each step, reader and world
  type. It keeps failed, unfinished and older-format attempts visible.
  Optional steps may have no entry. Filters match all cases in a grouped
  survey, even if the primary case differs.
* **Changed inputs** compares the local sources with each receipt. It
  distinguishes the selected design, runtime, native stage and test code.
  `match` covers the inputs tracked at launch. Checkpoints have a separate
  source check. A latest launch alone cannot establish a full matrix,
  a successful comparison or performance approval.
* For an inspection, `cost` separates geometry types from placed cells,
  material and orientation encodings and live objects. A terrain page
  contains 4,096 sample positions. Only the active index is counted.
  Earlier records or inline saves may lack that number. Stored samples
  are independent of how many ecosystem cells are currently visible.
* For a journey, read per-frame main-thread time and cycles before the
  full totals. Slow intervals include scheduling and waits. The report
  retains every interval, tracks consecutive deadline misses and resets
  streaks between laps. Use the complete paired replay for comparisons.

## Check a Place through the game browser

Use the same [authoring command](tools/author.py) for every site. Start
with a preview of the steps, the chosen recipe, seed and storage estimates.
The examples run from the TerraForest folder.

```powershell
$places = "addons/addon_places/tools/author.py"
$id = "place.next.hollow_yew"
py -3 -B $places check
py -3 -B $places play $id --config release --views --motion --tools --preview
# Continue a successful browser receipt stored in $created.
py -3 -B $places play $id --config release --source $created --views --motion --tools
```

Omit `--preview` when the required runner space and private build are
available. Every step obtains its own storage admission and protected slot.
A failed launch or missing expected result stops the sequence. Each step
prints its dated receipt. Use `--source` with a successful browser receipt
to continue in that test profile. The profile lives inside the private
fixture directory. The system never selects the player's world folder.

| Phase | Evidence |
| --- | --- |
| Plan | Survey the declared street, reload the cache and compare placements and ordinary navigation. An explicit no-fit result stops creation. |
| Generate | Open the game browser, use its creation form, wait for the real handoff and count the authored blocks and objects. |
| Switch twice | Change the authoring library live, reopen Last World with the saved choice, then restore the starting choice. Check map and object identities throughout. |
| Interact | Follow the recorded walking route, including both road shoulders. Operate each declared hinge from the standing player. |
| Optional views | Refresh the browser map. Compare the displayed pixels and building count to the cached plan, reopen the saved world and match the entrance. Photograph the requested in-game views. |
| Optional motion | Check both directions at gameplay and uncapped cadence. Record six motion samples after timing. A single trip is a diagnostic. |
| Optional tools | Exercise the target in the selected private test slot. Verify damage, repair and any requested removal and salvage. |
| Inspect | Open Last World in a fresh process. Compare the map, doors, objects and inventory. With a pre-Places receipt the command runs this compatibility check alone. |

Use `--recipe island`, `expedition` or `metropolis`. The initial seed is
the first one in the Place review or 1703 for a bare prefab. An explicit
`--seed` overrides that choice. For a continuation the receipt supplies
both. Reserve `--config installed` for the normal target. It permits no
runtime overlays. The two private configurations are `debug` and `release`.
The [Hollow Yew evidence](../../issues/building-expansion/hollow_yew/PLAY.md)
records the exact pre-admission controls used for that case.

The optional `in_game` list in `review.json` selects up to seven distinct
camera names from `views`. Without it the first seven are used. The street
camera follows the actual terrain. A plain prefab needs no decorative
anchor to be photographed. The review matches the map entrance and a
sample of loaded blocks at all four turns. Ambiguity is a review failure.
Choose a gate position that distinguishes the frontage. Planted sites
use their streamed architectural anchors.

For tool checks put a standing point from `interior` in `damage.at` and
the local point to hit in `damage.aim`. Use a declared `model` key.
Set `destroy` to false for repair alone or true to check removal and
salvage after repair. Run destructive checks last. Keep this data with the
site. See the [complete recipe](next/hollow_yew/review.json).

For a single step use `integrate`. For a cost comparison use `cost`
with two receipt names. It includes every trial of the same kind in that
interval. For one movement diagnostic supply the same receipt twice.
Release evidence still needs complete paired runs and review of the
images and gameplay. A successful command cannot enable spawning.

## Review with the game systems

For a current Place use [survey](#choose-checks-for-a-building) and the
[game browser](#check-a-place-through-the-game-browser). The following
`verify` examples reproduce the historical kiosk and cellar experiment.
They require the optional local banks adapter from that experiment. The
ordinary workflow has no dependency on that private build.

Start with existing evidence when the inputs have not changed. This command
checks Hollow Yew together with the two small test buildings on every seed
in [its review recipe](next/hollow_yew/review.json).

```powershell
$places = "addons/addon_places/tools/author.py"
py -3 -B $places verify place.next.hollow_yew --all-seeds --kiosk --cellar --recorded
```

`--recorded` reads the newest matching receipt for each seed. It compares
the selected entries, generator, private build, resource overlay and recorded
game inputs. Missing evidence, a newer failure or changed inputs stop the
check. It launches nothing and writes no reports. A skipped street remains
visible as a gap. This command cannot grant release approval.

Omit `--recorded` to collect fresh results after checking the available
storage. `--all-seeds` runs each distinct seed in the selected recipes once.
Entries without a review recipe contribute 1703, 42 and 0. Each seed has
its own protected run and storage check. A failure stops the batch.
Use `--seed` for one run while iterating.

The protected adapter selects the private runtime whose native source list and hashes match the checkout. It checks both library hashes and requires exactly one match. A stale build is rejected. To choose between matching receipts, pass `--build` with the reviewed ID. The command uses the project's storage admission and profiling slot. It never builds or installs a binary.

```powershell
$places = "addons/addon_places/tools/author.py"
py -3 -B $places verify place.next.hollow_yew --seed 1703 --generator 35 --kiosk --cellar
```

Select one or more Place IDs. Leave off `--kiosk` and `--cellar` for the selected content alone. The extra surface and underground structures exist only in the private resource overlay. They use the regular index compiler and marker order. The check uses the native terrain core, verifies pivots and reservations at four rotations, submits one combined set of earthworks, samples each deck and publishes the selected lots together. It also checks that a fully reserved area leaves no partial lot or terrain edit. This isolated check never selects a player world. See [retention limits](../../docs/DEVELOPMENT_RETENTION.md) before allocating a report.

Camera names also become file names. Use lowercase identifiers and
reserve the `_pair` suffix for side-by-side images.

A [shared surface and underground test](../../reports/yew_banks/20261229T143621945624Z/results.json)
on seed 1703 published three entries together. The same test passed on
[42](../../reports/yew_banks/20261229T144824814130Z/results.json) and
[0](../../reports/yew_banks/20261229T144922012440Z/results.json). Each run
checked four rotations per entry, 62 earthworks and 2,196 building cells.
The 264 owned crypt cells required 2,640 cover samples. The 36 owned
cellar cells required 360. The kiosk required none. The blocked version
left the terrain unchanged and published no lots. The survey is an
in-memory test. The next step checks a real road in a populated world.

### Test the standard blocks by themselves

To isolate a terrain or publication problem, omit all Place IDs. This uses
a private index with just the selected stock structures. No authored
candidate is registered in the test. The on-disk index stays untouched.

```powershell
py -3 -B $places verify --kiosk --cellar --seed 1703 --recorded
```

The [stock control](../../reports/yew_banks/20261229T153632821096Z/results.json)
published 236 cells and applied 10 terrain edits with special shapes
disabled. The 72-block kiosk and 164-block cellar used the same compiler,
native survey, street, reservation, roof and publication checks. The
cellar had 360 cover probes. Both street profiles matched the seed 1703
results below with Hollow Yew present. The room tests cover and
clearance only. It has no playable entrance. If this control fails,
inspect the shared stages before changing the design of the next Place.

### Check a street before entering the game

The [protected test](tools/verify_sites.gd) also tries a straight test road
beside each recipe. The road sits one metre below the sampled ground,
rounded to a quarter metre and limited to the survey range. Its bed and
paving share endpoints. The check compares a reserved crossing with a
permitted one in separate fresh copies of the same terrain. Only the extra
landing may change. The survey uses the first safe heading. If no heading
fits, the street result records a skip. Treat that as missing road evidence.

The table reports the greatest rise or drop along any half-metre step on
five lines across the path. Each cell gives the reserved result followed
by the result with a landing, in centimetres. The opening remained 40 cm
short of the paved edge. None of the 35 pavement height samples moved by
more than 1 mm in any case.

| Seed | Hollow Yew | Kiosk | Cellar |
| --- | ---: | ---: | ---: |
| [1703](../../reports/yew_banks/20261229T150232301162Z/results.json) | 77.4 → 10.7 | 84.2 → 13.5 | 97.1 → 21.6 |
| [42](../../reports/yew_banks/20261229T150940616505Z/results.json) | 94.2 → 14.3 | 92.0 → 14.9 | 92.6 → 15.1 |
| [0](../../reports/yew_banks/20261229T151033240835Z/results.json) | 49.2 → 6.8 | 85.2 → 17.7 | 66.6 → 15.6 |

These fixtures expose the former step without creating another game world.
A real road may curve, cross another road, sit beside water or be too far
from the door. Verify those conditions in the generated region itself.

Keep a second, populated-world test. Confirm the full recipe still produces the intended roads, buildings, minerals, vegetation and story objects. Inspect the road, entrance, sides, yard and overhead view under identical conditions. Test the player capsule from the road, through the interior and back, then page the site out and return. Reopen a generated snapshot in a fresh process. Confirm collision, damage, repair and valid access after edits. Record exact stamps, terrain digests, counts, CPU, allocations, GPU and peak memory. Repeat the original twice and compare the same work with the candidate. Keep failed attempts with the evidence.

## Compare actual game captures

Use one full revised capture followed by any focused updates, oldest first.
Pass the receipt folders for those captures. Each one records the earlier
capture it used. For the [Hollow Yew comparison](../../issues/building-expansion/hollow_yew/entrance.html#district)
the final three views update only the road edge.

```powershell
py -3 -B $places compare place.next.hollow_yew `
  reports/yew_banks/20261229T143250575950Z `
  reports/yew_banks/20261229T144142693848Z
```

Open the printed local link to switch between two full frames or drag
a divider across the same shot. The [viewer](tools/compare.html) and
[receipt check](tools/comparison.py) work offline. The command reads
existing images in place. It writes no files and starts no game.

A capture adapter supplies the protected `before` and `after` receipts,
the `fullbase` and `fullgrade` world receipts and the individual 1080p
pictures plus pairs. The command checks the scene, engine, input images,
camera transforms, fields of view and every image digest. A missing angle
or a mismatched world fails the comparison. A focused update can replace
individual views of the same candidate world. Recapture all angles if the
underlying terrain or structures change. The tool checks evidence for a
visual review. Performance and release decisions have separate requirements.

### Check gameplay timings from the same command

Give the first and last trip folders. The [reader](tools/travel.py)
includes every recorded `oldroute` and `newroute` receipt for that Place
between them, in time order. It reads both cadences without launching
Godot or unpacking a copy to disk. Start with two unchanged originals
to measure variability. Alternate the two versions for three or more
pairs. This example uses the same scene as the seven comparisons above.

```powershell
py -3 -B $places travel place.next.hollow_yew `
  reports/yew_banks/20261229T150432852940Z `
  reports/yew_banks/20261229T153120901400Z
```

The command checks the scene, camera path, recording digest, population,
world sections and presentation settings for each phase. It marks
incomplete pairs or unmatched GPU frequencies as inconclusive. The peak
column locates the longest interval. The window column gives the lap
and first frame of the slowest 60 intervals. Both indices start at zero. Use them with the stored camera route to
locate a bend, view change or entrance that needs investigation.

A new adapter must also check its own workload, including which objects
and plants are visible and what changed in the terrain. See the [Hollow
Yew results](../../issues/building-expansion/hollow_yew/NATIVE.md#gameplay-cost-on-the-road).
A timing table cannot authorize admission.

## Repeat the acceptance checks

A useful review reproduces a failure. At Hollow Yew the old ten-metre
approach ended before the road, so a walk from the meadow passed while a
walk from the asphalt failed. Capture both nearby detail and the whole
connection to the rest of the world. Store the shots and player stops in
`review.json`. Set their positions in local metres. Route points with two
numbers use sampled ground height. Supply all three coordinates inside
buildings so an underground target cannot accidentally select the roof.

Use the same controller, route, cameras, simulation work and image quality
for each version. Record the baseline twice, then alternate versions.
Measure the isolated operation as well as a complete region. Keep separate
records of edits, changed terrain pages, collision, visible instances, CPU,
GPU and memory. The [route analysis](tools/review_metrics.py) keeps every
measured interval and calculates the worst 60-frame average within each
continuous lap. It separates the two baseline observations from subsequent
pairs and identifies pairs with incompatible GPU clocks. A faster still
view alone cannot establish smoother travel.

```powershell
py -3 -B -m unittest discover -s addons/addon_places/tools -p 'test_*.py'
```

The [command test](tools/test_author_flow.py) runs the full authoring
workflow with in-memory writes. A new surface structure and a buried room
go through `new`, `build`, `check` and `candidate`. It checks that a second
build leaves identical files, a changed source needs another build, and the
original workshop inputs remain intact. It never writes a new library row
to disk.

The [route recorder](tools/route_capture.gd) accepts precomputed camera
poses, the live game and optional plant counters. Its paired mode runs
four gameplay laps and four uncapped laps at identical image quality,
then restores the previous pacing in the test process. It compresses the
complete timeline after measurement. The reader checks the digest,
coverage, cadence, timestamp order and clock variability independently
of the scene. The camera test and the player movement test answer
different questions. Perform both.

New full route comparisons run two controls followed by A/B, B/A and A/B
to expose order effects. Each lap needs clock coverage with gaps no longer
than two seconds. A spread above 10% within a full cadence or between the
two medians in a pair stops further launches. Older consecutive-pair
records remain readable and identify their own order. A diagnostic with
`--phase-timing` separates elapsed time and main-thread cycles at the
process, pre-draw and post-draw signals. Its individual `cost` report
includes the slowest pose. The tool rejects it from paired comparisons.

### Repeat a trip without changing a test world

Start with a successful `inspect` on a runner-owned slot that already
contains the site. It records a digest of every file in that slot,
including its history and terrain catalogue. To diagnose a slow pose
without advancing that world, use the same release reader and receipt.

```powershell
py -3 -B $places integrate $id travel --config release --source $inspection --snapshot --phase-timing
py -3 -B $places cost $id $trip
```

The runner checks the digest before the launch and after shutdown. It
rejects a different reader, a missing site or a changed slot. Reuse the
inspection as the source for every visit. A snapshot never becomes the
source of a writable session. Keep the ordinary browser, Last World and
live switch checks in the review. Those exercise paths a read-only
session deliberately skips.

For a terrain or planting revision, keep an inspection of each private
generation. Choose the same seed, game build, site, orientation and
player actions. Verify the gate, surrounding map, doors and inventory
first. Compare the two independent inputs from the same command.

```powershell
py -3 -B $places benchmark $id replay --config release --inspections $before $after --preview
py -3 -B $places benchmark $id replay --config release --inspections $before $after
```

The pair uses the two original saved slots unchanged. It takes the recipe,
seed and generator from each inspection. It rejects a missing archive,
changed sidecar, duplicate input, different map or different action history
before launching. The two controls precede three comparisons in AB, BA,
AB order. Every trip must repeat the same 608 camera poses at full quality,
with equal coverage, player location and health. A changed route, damaged
observer or excessive graphics clock variation stops the series. Do not
discard a slow frame or combine partial attempts. Use a single diagnostic
trip to investigate failures. Historical `--checkpoints` are only for
replaying the pre-library Hollow Yew terrain comparison.

An optional `observer` in `review.json` is a local [x, y, z] foot position
on a supported surface. The actual character stays there while a detached
camera covers the road. Use a safe spot close to the route to keep the
same near-field objects resident. If omitted, the player remains at the
entrance. Verify ground contact, any door poses and the saved prop count
before starting. The capture checks the body position, health and death
counter across the full trip. It never grants immunity or disables
hostile actors. A separate `interact` visit tests the playable approach.

Use the [Hollow Yew field report](../../issues/building-expansion/hollow_yew/NATIVE.md) for the actual gameplay and performance trials. The private adapter is temporary. Ordinary creation, preview, publication, interaction, previous saves, Last World and addon switching must agree with the supported runtime and assets before release. See [world acceptance](../../docs/WORLD_BUILDING_STANDARD.md), [terrain contact](../../docs/TERRAIN_BUILDING_CONTRACT.md) and [frame headroom](../../docs/FRAME_HEADROOM.md).

Original scripts and generated code use 0BSD. Original authoring data uses CC0-1.0. Preserve provenance for every inherited design and asset.

## Test a real generated world

From TerraForest, use `author.py integrate` to test a specific entry against
the game. The check owns its entire profile, including Last World, caches
and any test save. Never pass a personal slot. The launcher checks the
[development limits](../../docs/DEVELOPMENT_RETENTION.md) before allocating
space and tracks new writes during the run. A receipt records the exact
engine, native libraries, source hashes and generated products.

```powershell
$places = "addons/addon_places/tools/author.py"
$id = "place.next.hollow_yew"
py -3 -B $places stage
py -3 -B $places integrate $id compat --config release
py -3 -B $places integrate $id survey --config debug --recipe island --generator 38
py -3 -B $places integrate $id contacts --config debug --recipe island --generator 38
```

* `stage` reuses a complete, matching private build. When native inputs
  change it checks retained library signatures and owners before compiling
  missing targets. Use `--reuse <build>` to restrict the search to one
  known revision. A design-only change requires no new native binaries.
  The command never replaces an installed DLL.
* `installed` uses normal startup. `reference` mounts the original libraries
  through the same review path as the candidate. `library` uses the proposed
  libraries without enabling an unapproved site. `debug` and `release` activate
  the selected candidate only inside this check.
* `survey` runs the regional planner from scratch. `plan` also checks a
  second read from the generated cache. `contacts` replays the actual
  earthworks and reports the site, turn, position and density down through
  the support band. Use these before an expensive browser run.
* `validate` executes the complete preparation task in a temporary world.
  It checks the marker, navigation, resident model counts and absence of
  save files. Compare two unchanged runs first, then alternate the matched
  control and candidate. Pass receipt names in chronological order to
  `author.py audit <id> <control1> <control2> <candidate> …`. The report
  checks the original routes, map entries, building contacts, lake volumes,
  parking, lights, locks, sleepers, exploration and outdoor placements.
  It lists the work counts and cost for each pass. The process total includes
  private startup. The task window brackets generation after the libraries
  are mounted. Read its lower and upper CPU bounds together with the task's
  elapsed time. A slow test launch can hide a fast planner. Approval still
  requires a review of the timing variation, memory and the resulting gameplay.
* `create` goes through the normal browser, preparation, publication and
  entry with graphics. `generate` runs that path headless. Follow with
  `inspect` or `resume` in a fresh process, keeping the seed, recipe and
  generator unchanged and providing `--source <creation-receipt>`. Inspect
  is headless and resume captures in-game images. Use an earlier installed
  creation to verify an older world retains its map and content. Use a fresh
  creation to verify new placement. When a marker exists, `inspect` counts
  each block in the source prefab and decodes each distinct word using the
  actual native reader. Check `prefab.shapes`, `below_origin` and
  `attachments`. A placed model may be missing from `loaded` after a player
  edit. The original source count stays the same.

### Compare an entire new world

```powershell
py -3 -B $places benchmark $id validate --recipe island --seed 1703 --preview
py -3 -B $places benchmark $id validate --recipe island --seed 1703
```

Choose a seed with a successful placement in the survey. This runs eight
fresh generation tasks, with two controls and three paired comparisons.
It never opens the player's world. The default control turns off just
this Place and uses the same staged debug libraries. A Place that also
needs new native code can use `--reference` before activation to take
the installed debug libraries as the control. That comparison includes
both changes. Keep the two questions separate in the report.

The command stops on any failed launch. It prints the receipt list for
`audit`, checks for changed source inputs and verifies the generated
products. Compare the work per edit, total task CPU range, object counts
and downstream gameplay. For storage planning use the per-task
reservations in [the runner](../../tools/places_review_storage.py). All
eight processes require individual admission.

### Preserve old worlds as the catalogue grows

Declare meshes and aliases once in the recipe. Shared registration assigns
each a stable model ID, including any independently hinged leaves. It marks
these Place collections as optional for storage. Keep required owners on
the ordinary registration path. Never make an existing required owner
optional as a shortcut around a missing model.

The writer still requires every collection in the input. It can leave out
a validated, empty resident optional collection. Any object, region on
disk, bootstrap record or pinned checkpoint must survive. The old reader
must accept a re-saved world with no new content. A world that uses new
content needs a reader with that content. Do not mask an unknown asset or
convert a failed page read into an empty collection.

Use `integrate $id catalogue --config release` to check missing, malformed,
placed and fully paged cases before trying a full game save. For a real
compatibility check start with a private creation from the installed game.
Open it with the candidate, save twice to exercise both roots, then use
`inspect --config installed` on that same profile. Compare its navigation,
object counts and terrain shader with the original. Run a second check on
a newly generated world with the site present. The normal player directory
is never an input to these commands.

### Repeat the same comparison on another Place

Run `benchmark` once for the operation that changed. The command starts with
two unmodified measurements and then runs three alternating pairs in fresh
processes. Add `--preview` to print the commands without starting the game.
The program never installs a library, enables a site or edits a real profile.

```powershell
py -3 -B $places benchmark $id compat --preview
py -3 -B $places benchmark $id compat
py -3 -B $places benchmark $id fixtures --config release
py -3 -B $places benchmark $id providers --config release
py -3 -B $places benchmark $id catalogue --config release --control-build $original
py -3 -B $places benchmark $id placement --config release --control-build $original
py -3 -B $places benchmark $id scatter --config release --control-build $original
py -3 -B $places benchmark $id limits --config release --control-build $original
```

The `limits` comparison exercises the wide pad and light-source changes
together. It requires the retained predecessor of those three translation
units. The island fixture checks a 94 × 46 m floor, an approach, nine
contact points, overlap rejection, the last of 64 light sources and a
four-light pool. It creates no world. Run it when changing those readers.

For the last four commands `$original` is the 20-character key from the stage
immediately before the corresponding native edit. Placement and scatter
expect a single changed translation unit. The catalogue test covers the
shared snapshot header, which invalidates every structures translation
unit. Check the original source manifest alongside the build signatures.
Unrelated libraries must match.
On a hybrid CPU the optional `--bench-core` selects one logical CPU for
a private microbenchmark. Set the same index on both sides. Gameplay and
generation always use their ordinary scheduling.

Review the first and last receipt with `author.py cost <id> <first> <last>`.
It checks every attempt of that type within the interval, exact inputs,
ordered work and output identity. Repeat spread estimates measurement noise.
Read the per-operation timings, allocations and process peaks before drawing
conclusions. For multiple copies in a placement test the report divides
batch time by copy count. For a route it divides main-thread work by all
measured frames. These are averages. Use the complete interval statistics
to find stalls. The viewport covers the whole scene and all its passes. A successful command validates the comparison data. It grants
no approval to ship.

### Check where each Place can appear

```powershell
py -3 -B $places survey $id --preview
py -3 -B $places survey $id
py -3 -B $places survey $id --receipts $a $repeat $b
py -3 -B $places survey $id --recipe island --seed 42
py -3 -B $places survey $id --recipe island --seed 42 --receipts $a $repeat $b
```

Omit `--seed` to use every seed in the local review recipe. Omit
`--recipe` to include each supported regional preset. The survey runs the
uncached planner twice with the selected entry disabled and once with it
enabled, using the same staged debug libraries. It never writes a world.
The command groups up to nine scenarios per process. All three passes
start separate processes. For nine scenarios this takes three launches
instead of 27. Use `--separate` to investigate an individual cold start
or to review receipts collected one scenario at a time. The ordinary
creation defaults are generator 33 for Expedition and Metropolis and 38
for Inhabited Island. Explicit historical scenarios keep their recorded
version. A failed plan stays in the grouped report. The runner finishes
the other cases in that group and withholds the next launch.
Supply every trio in execution order to `--receipts` with the original
options. It verifies
coverage without repeating the surveys.

Watch `PLACES SURVEY` in the protected console for slow plans. A baseline can
reject a district before optional placement begins. Use `--diagnose-layout`
to compare a bounded lot-search refusal across all three passes. It requires
the same reason and rejection counters each time. It returns exit code 2
if any such region could not be built. This explains a failed baseline.
It cannot qualify the region. All other errors still stop the group.

Every group needs the same original navigation, roads and lake audit. A
successful placement must add exactly one building and one corresponding
map marker. An unsuitable seed must produce a specific skip reason and
leave the map unchanged. Check the recorded entrance, turn and earthworks
before spending time on a full publication. This is a map comparison. Use
`validate` and `play` for later checks.

### Separate the size of a Place from its test storage

```powershell
py -3 -B $places footprint place.next.hollow_yew
```

This read-only command lists files in the chosen source folder in bytes.
It reports the whole library's private builds, terrain caches, maps, test
worlds and other fixtures separately. It creates no report or world.
The folder total includes documentation and excludes shared dependencies.
Only a measured export comparison can establish the final download size.

Use the same compiled libraries across designs with unchanged native inputs.
Start with the checks in memory. Reuse an owned profile for another visit
to the same world. Reserve a fresh creation for changes to generation
or a final check that actually needs a new world.

### Check shared limits before a new design

```powershell
py -3 -B $places capacity
py -3 -B $places capacity $id
py -3 -B $places build --write
py -3 -B $places check
```

The first command counts the active sites, the bundled house lights and
every object pack with a light. Name one or more additional drafts to
project a future combination. The report lists each selected pad's size,
survey points used and remaining, and whether it needs the wider pad.
It flags a combination that would exceed the original eight source types.
These are draft limits. The preview cannot guarantee a terrain fit or
confirm that an installed reader understands the blocks. Each distinct light-bearing model collection
uses one source slot even if distant. More instances of that model share
its slot. The original catalogue supports eight types. The five bundled
types plus three at Hollow Yew use all eight. The expanded authoring
target supports 64, leaving 56 for additional types in that combination.
Both versions keep at most four lights active. Check the target reader
before publishing a design that needs the extra capacity.

The compiler checks all active sites **before** writing generated files.
A private candidate check includes its own sources alongside all active
sites. The browser audit checks the bindings against the actual loaded
host, including any external providers. The build command refreshes the
shared startup index, including relative script imports. The check command
detects a stale index without writing it.

### Rehearse persistence and ordinary travel

Start on an older private creation that lacks the site. Keep the installation
on the old reader for this compatibility test.

```powershell
py -3 -B $places play $id --config release --source $originalWorld --legacy-return
py -3 -B $places integrate $id sprint --config installed --source $originalWorld
py -3 -B $places integrate $id flats --config installed --source $originalWorld
```

The return trip runs two candidate saves, then opens the same world under
the installed reader. The motion checks reuse the normal walking lab in a
private desktop. They fingerprint all source files, including sidecars,
before and after a read-only 30-second sprint and jump. The commands shown
use the default expedition. For an island supply `--recipe island --generator 38`
and use the correct seed and a reader that supports the saved content.
The game checks movement and occlusion coverage. The analysis retains every
interval. A valid route may still miss the frame target.

Use `play --tools` only on a runner world with an intact target. It runs
after the requested views and motion, checks repair and any destructive edit,
then verifies the edit in a fresh process. For further visits use the last
successful inspection receipt. The original, unedited world remains a
separate test case. Never select a personal save.
