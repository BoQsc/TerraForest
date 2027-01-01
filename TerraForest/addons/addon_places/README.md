# TerraForest Places

Use this folder as the starting point for finding, editing and reviewing places.
The one optional addon, `terraforest.places`, contains the catalogue, browser,
source adapters and checks. It uses the existing Scene workshop for editing.

In **Addons**, enable **Scene workshop** (`example.scene_workshop`) and
**terraforest.places**. Open **Esc → Authoring → Scene workshop → Places…**.
Choose a collection and a location, then **Open structural copy**. Edit the
copy, undo changes and use **Save variant** in the regular workshop when ready.
Existing originals and existing IDs stay in place. Saving a variant uses the
normal world and workshop rules. The Places index itself never writes a save,
registers a generated site or modifies terrain.

For starting positions, seated or lying sleepers, awake residents and
explicitly empty places, see [Place zombies and sleepers](AUTHORING.md#place-zombies-and-sleepers).
Run `py -3 -B addons/addon_places/tools/author.py encounters` to check the world recipes.

For a worked example with a modular staircase, timber stacks and a walk
through a restored prefab, see [Alder Run](next/alder_run/README.md) and
the [reusable assembly kit](kits/README.md). A generation-owned prefab can
set `workshop_preview_only` to true with a short note while its models are
under review. This locks the workshop copy action. World admission is separate.

Open [Bracken House](next/bracken_house/README.md) for a four-storey timber
home with a cellar. Its workshop copy is editable. Its [starting location](AUTHORING.md#starting-locations-and-first-spawn)
uses the same building in a new world. Older choices remain available in
**Create world → World → Starting location**.

## Put a Place in a test world

Use [the authoring guide](AUTHORING.md) to start with a block prefab, derive
the pad and approach, add planting or objects, then survey and publish it
through the native systems. The [Hollow Yew example](next/hollow_yew/README.md) is the
first covered site enabled in development. Run `author.py scope` with a Place ID to [choose checks](AUTHORING.md#choose-checks-for-a-building). Its [world recipe](next/hollow_yew/world.json) owns
dimensions, marker 7200, texture bindings, model definitions and lights.
Its [review file](next/hollow_yew/review.json) owns the camera and walk points.
An ordinary above-ground Place needs none of the crypt data.

For a new design begin with [scope](AUTHORING.md#choose-checks-for-a-building).
The [historical surface and cellar comparison](AUTHORING.md#test-the-standard-blocks-by-themselves)
documents the original multi-site experiment and its optional local adapter.

From the TerraForest directory, use one entry point for all generations.

```powershell
py -3 -B addons/addon_places/tools/author.py list
py -3 -B addons/addon_places/tools/author.py show place.next.hollow_yew
py -3 -B addons/addon_places/tools/author.py scope place.next.hollow_yew
py -3 -B addons/addon_places/tools/author.py status place.next.hollow_yew
py -3 -B addons/addon_places/tools/author.py check
```

Select the relevant checks for each entry. Reuse earlier results for unchanged systems.

| Question | Shared authoring command |
| --- | --- |
| Is this a content edit or did the shared runtime change? | [`scope`](AUTHORING.md#choose-checks-for-a-building) |
| Which checks exist, and what changed since they ran? | [`status`](AUTHORING.md#find-the-last-local-check) |
| Where does it fit, and did existing routes or water change? | [`survey`](AUTHORING.md#check-where-each-place-can-appear) |
| Can the real world loader build and restore it? | [`play`](AUTHORING.md#check-a-place-through-the-game-browser) |
| For an engine change, what did the affected operation cost? | [`benchmark` and `cost`](AUTHORING.md#repeat-the-same-comparison-on-another-place) |
| Which assets and evidence would a world decision cover? | `candidate` and the [site record](next/hollow_yew/README.md) |

Use `--preview` on survey, play or benchmark to inspect the requested steps
without opening Godot. Every launch uses the existing protected runner.

A private preview can enable a selected recipe inside one checked process.
Use [the comparison command](AUTHORING.md#compare-actual-game-captures) to
check the same camera views against an earlier version and inspect them side
by side or with a slider. The [travel command](AUTHORING.md#check-gameplay-timings-from-the-same-command)
finds motion stalls in the recorded game. Use
[survey receipts](AUTHORING.md#check-where-each-place-can-appear) to revisit
several seeds without launching another test.

Saving a variant, adding a library row and compiling
a recipe leave ordinary world spawning off. Existing player saves keep their original content.

## Find a place

| Collection | Contents |
|---|---|
| [Next generation](next/index.json) | [Hollow Yew](next/hollow_yew/README.md) and [Alder Run](next/alder_run/README.md) spawn on eligible lots in new development worlds. The depot is read-only in the workshop. |
| [Original](original/index.json) | Cottages, early shop, workshop, tower, cellar, mine entrance and bridges |
| [R1](r1/index.json) | Village and civic designs |
| [E1](e1/index.json) | Rejected historical references |
| [E2](e2/index.json) | Approved expansion with its normal furnishings |
| [City](city/index.json) | Six existing city buildings including the research centre |
| [Grand buildings](grand/index.json) | Cathedral, flats, street tower and manor |
| [Exploration](exploration/index.json) | Watchtower and three cave or mine layouts |
| [Settlements](districts/index.json) | Market, metropolis and regional district plans |

The stock workshop accepts 41 of 57 records as structural documents. The
tower and Blackridge mine become available only when their required object is
in the editor's construction catalogue. The other 14 entries are references.
A settlement plan, a rejected revision or an isolated review has no Open action.
Terrain cuts, roads, loot, actors and live inventories stay with the world.
The browser reports the source and any restriction for each selection.

## Author a place

1. Choose an existing collection. For a new generation, create a directory
   with a lowercase ID and add its ID and title to [index.json](index.json).
   Keep published IDs stable. The key `place.<group>.<key>` survives title changes.
2. Keep new, self-contained structures in `<group>/<key>/building.tres` as a
   script-free NativeBlockPrefab. `author.py new` with `--write` adds its index
   entry when starting a world recipe. For a library-only model, add the row
   directly to `<group>/index.json`. For example, `next/example` uses this row.

   ```json
   {"key":"example","title":"Example","reader":"prefab","source":"addons/addon_places/next/example/building.tres"}
   ```

3. Use stock block words and registered model IDs. The regular document checks
   every attachment. An unavailable object must never silently disappear.
   Use `requires_model` and a user-facing `note` for a known optional dependency.
   Keep inherited native resources in their owning packages and refer to them
   by path. Existing city, E2 and cave recipes run through their original
   adapters. The list of adapters is closed in [library.gd](library.gd).
4. For a reviewed experimental site, follow [Hollow Yew's row](next/index.json).
   Keep the approved source immutable, reference its approval and record
   the constraints in `<group>/<key>/place.json`. Use `reader: review` until
   the ordinary runtime supports the whole design. A review record always
   has `world_generation_enabled` set to false. Document future world admission
   separately in the [location guide](../../docs/NEXT_GENERATION_POIS.md).
5. From the TerraForest directory run the read-only source check. Then run
   the protected Godot test with approved storage. Update expected counts and
   add coverage for any new reader, dependency or restriction in
   [the workshop test](../../tests/places_library.gd).

```powershell
py -3 -B addons/addon_places/tools/check.py
py -3 -B addons/addon_places/tools/check.py --list
py -3 -B addons/addon_places/tools/check.py --show place.next.hollow_yew
py -3 -B tools/run_godot_check.py places_library --headless --require "PLACES PASS" --timeout 90
```

The check compares indexed buildings with the structural and exploration
source trees. Individual doorways, stair flights, tower-floor pieces and mesh
models are parts. They do not appear as standalone places. The browser reads
bounded JSON only on activation and prepares one requested copy at a time.
An edit during loading invalidates the pending switch.

[Workshop checks and limitations](../../issues/places-library/README.md) ·
[Hollow Yew terrain and compatibility](../../issues/building-expansion/hollow_yew/PLACES.md)

## Provenance

New original scripts and test code are 0BSD under [LICENSE.txt](LICENSE.txt).
New catalogue data, world and review recipes and planting sheets are contributed
under CC0-1.0. These are project-authored descriptions and source references.
All referenced designs, names, art, models and inherited resources retain
their existing terms. See the [Hollow Yew provenance](../../reviews/cemetery/PROVENANCE.md)
and [project inventory](../../docs/LICENSE_INVENTORY.md). No third-party
material was imported for this addon.
