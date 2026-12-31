# Addon workflow

Content-provider and runtime-consumer changes must follow the
[modding performance standard](MODDING_PERFORMANCE_STANDARD.md): prepare definitions
once and use the same bounded native path for built-in and optional content.
Equivalent-content modularization requires no measured regression. The
[Grim Vision and desert plan](GRIM_VISION_AND_DESERT_PLAN.md) defines the next
surface, species and biome work without claiming those additions are delivered.

All packages share `addons/`. `tf_` folders supply reusable foundation services;
`addon_` folders supply optional content or behavior. The folder prefix is for
people. The stable ID, dependencies and activation policy come from `module.json`.
Keep stable IDs when releasing an update: saves refer to those identities.

## Normal addon activation

Use the saved addon selection as the main entry point for every addon.
Enabling it loads the current verified implementation and its declared
dependencies, assets and behaviors together. Keep the installation default
separate from what an enabled addon provides. For example, selecting
[Survivor](PLAYER_VIEWS.md) activates the current body, paired hands, grips
and gestures together. Preserve an explicit choice of Original (legacy).

* Load the same provider on a live switch, a fresh launch, a restored save
  and Last World. Keep the user's explicit options. Use one runtime path
  for the game and a standalone preview.
* Ship runtime resources in the addon or a declared dependency. Keep lab
  fixtures, authoring inputs and diagnostic switches separate. A player
  must be able to use the current behavior without a developer launch
  option, environment variable, ignored build folder or editor.
* Check clean startup and a return to the previous provider. Verify the
  actual game consumer with the saved choice, without additional feature
  arguments. Check existing saves, missing optional providers and exports.
  Keep isolated comparisons available for development.

## Creating and testing a package

See [player HUD packages](PLAYER_HUD.md) to add a widget, replace one slot
or take over the entire in-game HUD.

1. Copy the closest small example into a new `addon_` folder. Change its package
   and contributed IDs, version, actual definitions and assets. Declare its
   dependencies in the manifest. There is no central addon or API member list.
2. Open the project in Godot to import authoring assets and generate source UIDs.
   Start with `python tools/run.py`; normal preparation regenerates the API
   reference when defining sources, resource dependencies or native bindings change.
3. Run `python tools/check_project_scripts.py` to compile all managed scripts,
   then the relevant checks using `python tools/run_godot_check.py <check>`.
   Check discovery, real consumption, live disable, save/reload without the addon,
   and reinstall. Test the actual game consumer as well as a small fixture.
4. Validate the selected manifests with `tools/validate_package.py`. For a live
   download, run `python tools/addon_package.py pack <package-id>`. The printed
   receipt directory contains `addon.zip`, its SHA-256 and preparation identity.
   Dependencies are separately installed packages; a ZIP contains one folder.
5. Install through the game's package service with the expected ZIP SHA-256 and
   an explicit executable-trust decision. Disabling retains opaque saved state.
   Removing a managed folder also retains state; reinstalling the same stable
   IDs lets the original providers reclaim it. Installer receipts own deletion.

Examples to edit:

| Change | Starting folder | Existing consumer |
|---|---|---|
| Building textures | `addon_clay_surfaces` | Shared native material and Graphics selection |
| Model and biome inputs | `addon_sparse_content` | Native model batch, generation and world creation |
| Tool, hand model and preview | `addon_survey_tools` | Native inventory, universal pickup and shared preview |
| Vehicle and dependent behavior | `addon_boats`, `addon_boat_fishing` | Generic native fleet, residency and saved payloads |
| Entity profile, behavior and representation | `addon_entity_profiles` | Native population, orders and bounded local bodies |
| Building authoring consumer | `addon_scene_workshop` | Native block edits, history and prefab authoring |
| Command delivery adapter | `addon_loopback` | Existing per-world dispatcher and native state |

For a completely different menu, the `tf_ui` presentation provider accepts an
arbitrary owned Control scene bound to the persistent session. The small
`tests/fixtures/menu_proof` package demonstrates replacement, ordinary actions,
focus, disabling and fallback. It is a test fixture, not a finished alternate UI.

Source exchange and prepared downloads have different asset needs. A source
folder keeps original editable assets, provenance and Godot UIDs. The pack tool
reads the current Godot import metadata for textures, includes the exact `.ctex`
payloads, rewrites their data/scene references relative to the installed folder,
and records `PREPARED_ASSETS.json`. It never edits the source assets. Retained
asset notices travel with the ZIP. Test prepared resources with the intended
Godot version and rendering target. Bake other imported formats, including GLB
models, to portable native resources before packaging; unsupported imports fail
explicitly. Dynamic resource paths and script preloads must be authored to use
the package's actual location; automatic discovery cannot infer arbitrary code.

`python tools/addon_package.py files <package-id>` lists the manifest dependency
closure and literal resource dependencies. It can assemble a small independent
host without copying the game. The minimal-host proof uses only runtime,
generic vehicles, boats and the dependent addon, plus two referenced compatibility
helpers. Ranger, player, camera and the main game world are absent. The host
still supplies the world/query, scheduling and persistence owners it needs.

The generated reference lives in `.build/api_reference/`, with JSON, Markdown,
source/native/engine hashes and a receipt. Generate explicitly with
`python tools/generate_api_reference.py`; use `--check` to reject stale output.
Runtime provider and component inspection uses the same reflection model.
Comments live beside code; signatures, constants, properties and signals are
derived from actual definitions. Internal members are discoverable and carry
no stability promise. New members need no second manual definition.

Live install and enable prepare engine-recognized resources off the scene thread
before the atomic lifecycle transaction. Preparation is bounded to64 resources
and64MiB per operation; larger/dynamic assets still need their own streaming
policy. Cancellation drains loading and rolls back unpublished activation;
shutdown drains before releasing storage ownership and leaves interrupted
publication disabled for explicit recovery. Resource constructors used by these
packages must support background loading: keep scene-tree/node work in the
main-thread lifecycle hooks. Compatible assets can still incur GPU-driver or
custom-hook stalls; the proof pack measurements are not a universal frame bound.

Native ABI changes require a prepared native addon and process restart. Live
activation covers compatible script/data/resource packages. New climate,
locomotion or simulation primitives may need a native extension; the existing
proof packs do not certify arbitrary primitives or extreme population costs.

Reflection grants access, not multiplayer authority. A transport admits peers
and actors, then submits serialized commands to the actual world dispatcher.
Vehicles and prepared models demonstrate duplicate/stale/competing-operation
handling through real owners. Actor orders and editor edits use their native
transaction owners. Inventory/drop and arbitrary reflected methods remain
trusted local operations until an authority adapter admits them. A production
transport must add authentication, interest/replication and domain policy; M01
does not implement that transport or certify 100-player latency.

The [player creativity proposal](PLAYER_CREATIVITY.md) describes how existing
providers could supply player tools and console suggestions, including which
permission and capacity checks must stay with the owner of each action.

All new original code is 0BSD; new original assets are CC0. Retain the exact
notices and provenance of inherited material. See `CONTRIBUTING.md` before
bringing in external assets, dependencies or native libraries.
