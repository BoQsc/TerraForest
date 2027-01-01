# Session menu, tool controls and development

Open **Worlds.cmd** to create or open a saved world. Choose gameplay costs or
free development before play. Existing save slots and inventory/chest contents
are preserved.

## Session and tools have separate controls

### Switch player addons

New profiles start with **Survivor**. Use **Esc → Addons → Survivor**
to change the local player. Turning it off selects **Original (legacy)**.
The Player page mirrors this choice. Both retain your
HUD and inventory. Scroll to cycle the belt, use **E** to interact and
**F** for the headlamp. With H01 selected, **Esc → Player** also has the
lab's hand, camera, stance and movement preferences. The yard's test keys
stay in the yard. **Human survivor (off for H01)** swaps the character
while keeping the current camera and held item. The yard's **P** shortcut
saves the same preference. See [controls and limits](PLAYER_VIEWS.md).

**Esc → Player → First-person clipping protection** applies to Original
and to the [local study survivor](PLAYER_VIEWS.md#world-hand-actions).
It keeps the arms and held item visible at close range. The optional
**Detailed first-person shadows** setting uses a second camera.
Neither setting changes the swing or tool range.

**Esc → Addons → Planned deprecations** lists older player options.
**Use Original** returns to the installed R11 human. **Pistol trial
settings** opens the current effects page and leaves the player selection
alone. **Clyoan weapons** independently selects VORAN and KORVEN for
Survivor in first person. It starts on and remembers an explicit opt-out.
Original retains PX9 and Ranger. Zombie A is the world default and Zombie
R4 remains in the Dev Spawner. See the [full register](DEPRECATIONS.md).

### Lock the field of view

Open **Esc → Graphics** to see your current vertical FOV. Check **Lock
vertical field of view (FOV)** to hold the same angle across Original and
Calibration Lab. The first time you check it, the angle is **61°**. Adjust
it between 55° and 95° in one-degree steps. **Reset** sets the locked
angle to the active player's default. Both players currently default to
**75°**. The reset label follows the selected player.

The lock starts off. While it is on, the personal lab lens field is disabled
and Original's landing and firing effects leave the lens fixed. Uncheck the box to restore each
player's own FOV, including any personal lab setting. Your lock choice
and angle persist across local worlds.
Eye height and the standalone calibration yard stay independent.

### Usage

**ESC → Usage** shows live process RAM, GPU allocations and free game-data-drive
space against the shared [resource budgets](RESOURCE_BUDGETS.md). RAM targets
remain provisional. Folder rows separate shipped content, protected worlds,
terrain caches and, in a development checkout, reports/build/import/history data.
**Open folder**, **Open game data** and **Open active cache** use the system file
manager. They do not delete or create directories.

Opening Usage reads saved, timestamped folder totals, not a fresh directory walk.
Game-content size comes from export metadata; active-cache size uses the terrain
worker's existing write/delete accounting. Cached totals are marked **cached**;
hover for the measurement date. Unknown folders remain explicitly unmeasured.

Use **↻** beside one folder for a targeted metadata refresh, or the toolbar for
all folders. Discovery has an eight-second work budget and bounded native CPU
workers; partial results never replace a complete cached total. Large unknown
trees may remain incomplete rather than pretending to be fully measured.
Completed totals persist across restarts. Polling stops when a refresh finishes;
leaving Usage cancels discovery and stops live sampling. No cleanup runs here.

In **development mode**, open the world map with **M**, hold **Ctrl**, and
**left-click** a point to teleport there. The map closes and the normal destination
loading screen resolves terrain height and collision before play resumes. Map pan
and zoom are respected. Ctrl-drag still pans; releasing Ctrl before mouse-up
cancels teleport. Gameplay mode cannot use this shortcut. Finish world edits and
exit a vehicle first; clicks outside the world are rejected. Ordinary destination
clicks continue to track rather than teleport.

### Dev Bag, Dev Shapes, Dev Spawner and Developer

The ESC sidebar separates four purposes:

- **Dev Bag**: searchable, categorized icon catalog of all registered inventory
  items. Click to grant the selected quantity, without changing gameplay mode.
  Names and IDs both match; no-result searches are explicit. Native inventory
  capacity and stack rules apply atomically, and full inventories are not replaced.
  Vehicle item 501 belongs here. **Place a drivable vehicle nearby** remains a
  separate one-click action for a live vehicle, including when looking at the sky.
- **Dev Shapes**: all 18 integrated native building-block shapes, with static
  thumbnails, name/ID search and block/frame/roof categories. Choose Brick, Wood,
  Concrete or Metal and a quantity, then click a shape to receive those materials
  and immediately equip that geometry. Gameplay keeps normal material costs;
  development keeps free placement. Shapes use the ordinary material stacks,
  not new inventory item IDs; the selected shape is remembered per material for
  this session when switching tools. R turns; Shift+R tips modular pieces. Every
  piece remains one independently destructible grid cell. No houses are replaced.
- **Dev Spawner**: currently spawns zombies on nearby clear, supported, loaded dry
  ground. They retain ordinary awareness, anatomy, combat and corpse behavior, with
  native world identities and saved injuries. Six active zombies remain the runtime
  limit; the UI explains when full and never silently removes existing inhabitants.
- **Developer**: development-mode switch, global diagnostic controls, targeting
  visualization and experimental impact settings. Session retains save/load,
  headlamp, camera, resume and world-browser actions. Per-tool controls stay on Alt.

Bag entries use the existing baked icon atlas, not real-time 3D previews. The list
comes from the same tool/material/resource catalog that registers player inventory,
including compatible partially filled bucket identities. Recipe-only furniture
is not an inventory item and stays in the object-placement tool. Searching or
editing a quantity does not invoke M/map, tilde/mode or gameplay shortcuts. ESC
returns directly to captured mouse control.

Explicit zombie additions are capped at 256 per world, including dead tombstones.
They extend the existing binary population section to version 2 only when needed;
unchanged 2,500-resident worlds remain byte-compatible version 1. The current build
reads both. Builds predating this extension cannot read version-2 population data.
Spawning enables zombie simulation for the session; an explicit `--no-zombies`
launch still suppresses residency on a later load. Spawning never bypasses support,
water, occupancy or collision-readiness checks.

While aiming in the world, a prompt below the crosshair identifies nearby
doors, chests, dropped items and collectible ground cover. **E** opens/closes the aimed door,
opens the aimed chest, or collects the named plant/stone within 2.5 metres.
These aimed actions take priority over nearby vehicle entry. A full inventory
leaves the collectible in place and reports that space is needed. Menus and
unavailable world regions suppress the prompt; pressing E always checks the
current target again. Development gathering removes cover without rewards.
For loose items, the nearer aimed pickup or plant wins. Dropped tools retain
their wear when recovered. If nothing is aimed at, nearby pickup recovery
remains available; terrain, buildings and vehicles block that recovery ray.

Tools wear out on successful attacks. A broken tool leaves empty hands, which
can still attack and dig. To replace a pickaxe, gather three stones and two wood
(dry twigs also yield wood), open Tab → Crafting and choose Pickaxe. Move the new
tool to a toolbelt slot to use it. Replacement recipes also exist for the
hatchet, building hammer and assembly tool.

**Escape** opens the session menu consistently, including when Roads or World
tools are selected. It contains save/load, headlamp, development mode,
world-browser/quit actions and the destination directory. Tool editors and the
second copy of the ten-slot belt have been removed from this window.

Select a tool on the belt, then **hold Alt** to use its contextual controls.
Building, object and road controls have a detailed-settings button which opens
that tool's own scrollable workspace above the belt. Releasing Alt leaves this
workspace interactive; **Escape** or **Back to world** closes it and resumes
aiming. Another Escape then opens Session. Choosing a tool never opens a modal.

- **Terrain:** brush radius and material live beside development slots 1–3.
- **Building:** shape/material/rotation and prefab/site/settlement authoring belong
  to the block tool. Gameplay hides development-only controls and retains costs.
- **Objects:** recipes, picking, transforms and history belong to the object tool.
- **Vegetation:** species selection belongs to its tool; gameplay requires an owned
  stack. E gathers ground cover independently of the selected tool.
- **Roads:** endpoints, width, grading and build actions belong to slot 7.
- **World tools:** slot 8 owns flight, water/lakes, links to Dev Bag and Developer,
  and the confirmed reset action.
- **Actors:** slot 9 owns actor placement, orders and resident authoring.
- **Inventory/crafting:** Tab remains the entry point; its Session button opens
  session actions. Drag between inventory and the actual belt to manage items.

The compact Alt panel is also available with an owned gameplay building hammer,
assembly tool or vegetation stack. **F1** hides/shows this panel. Development
controls cannot grant free authoring while in gameplay. Menus suspend player
input while world simulation continues.

## Actual inventory tools

| Item | Gameplay use |
| --- | --- |
| Pickaxe | Hold left mouse to attack any supported solid target; strongest against stone. Terrain cuts use a fixed 0.65 m radius. |
| Hatchet | Hold left mouse to attack or dig; strongest against wood. |
| Building hammer | Left mouse attacks the aimed target; right mouse builds using the selected recipe. |
| Assembly tool | Left mouse attacks the aimed target; right mouse places an object using its recipe. |
| Empty hands | Left mouse punches/digs using the shared attack path, at 5 damage per hit; no tool wear. |
| Material or placeable stack | Does not attack. Right mouse places held building materials as cubes or owned ground cover. E interacts. |

Hands and all four tools resolve one occlusion-aware 3.5 m attack query at the
held animation's contact pose. Damage, target feedback and tool wear occur there;
holding left mouse starts another swing only after recovery. Playback speed also
changes contact timing. Changing tools, opening menus/inventory/Alt controls,
losing focus or reloading cancels a pending strike. Empty hands currently use
the existing relaxed hand-reach animation. See [animation timing evidence](evidence/attack_animation_sync/README.md).
Targets are terrain patches, building blocks, trees, ground cover, furniture/static
models, active actors and vehicles. Partial damage persists through saves. Nonempty
containers remain protected; failed destruction cannot discard their contents.
Untouched targets require no individual health records or update loops.

Tools start with 200 durability. Accepted hits cost one point and break the tool
at zero. Misses and rejected interactions cost nothing. Wear follows native item
records through backpack/belt moves, swaps, chests, drops and save/load. Older
inventory/chest saves migrate with full-durability tools. Toolbelt colored durability bars and
inventory hover text show condition. Four replacement-tool recipes use hand-
gatherable stone and wood. Repair, damage-stage art, collapse physics and combat
balance are not implemented by this change. Existing held meshes remain simple.

The former selector IDs 1-4 now represent pickaxe, hatchet, building hammer and
assembly tool. Existing inventory and chest placements keep their exact slots
and quantities, with the new item definitions. No refill or save reset occurs.
Gameplay loading selects the first owned belt tool when no slot is selected.
Saved legacy editor-mode IDs cannot reactivate editing. Selecting a slot or moving its item away updates equipment;
placing a tool in a chest cannot leave it usable in the player's hands.

## Input and inventory

### Bird's-eye world editor preview

Enter development mode with the backtick key, open the session menu with Esc and select **World editor (preview)**. It opens over the character with a separate camera. Middle-drag pans and the wheel zooms. Left-click or drag on the world to apply the selected tool. **Back to game** or Esc returns to your previous camera.

For a local human playtest from this checkout, run `python tools/run.py --temporary` in the TerraForest project directory. The launcher starts a disposable session. Select the editor from its session menu.

Choose **Dig terrain** or **Fill terrain**, then a sphere, grid box or single voxel. Sphere and box sizes are radii in metres. Fill also selects the material. **Add water** places the selected amount, from 0.05 to 1 m³ per stamp, on the selected surface. **Remove water** removes water inside the displayed radius. Terrain and water use the existing world save rules. Use a disposable world for human comparison with the previous build. [Editor performance and acceptance](REAL_TIME_TERRAIN_AND_WATER_EDITING.md#the-world-editor-is-the-primary-workload)

### Belt and inventory controls

- **1-9 / 0** select belt slots in both modes; these keys no longer change editor
  shapes or object recipes. The visible belt provides the same choices by mouse.
- **E** interacts independently of the equipped placement tool: aimed chest first,
  then vehicle/harvesting/collectibles. Object selection is a visible Objects action.
- **Tab** opens inventory. Clicking selects an item or empty slot without moving
  anything; drag it to the toolbelt to hold it. Drag to move, merge or swap. **Shift-drag** moves half
  (rounded down, minimum one). Chest grids support the same exact-slot actions.
  Invalid or stale transactions preserve both inventories; nonempty chests stay
  protected from removal.
- **Tap the backtick (~) key** to switch development mode. In single player,
  hold it for 0.35 seconds to open the action wheel. Release over the centre
  or press **1** to toggle flight with either Survivor or Original. **Space**
  climbs and **Ctrl** descends. The upper card (**2**) selects Objects /
  inspection. **3** opens the **Developer console**. **4** toggles
  **Development mode**, just like a single tap of **~**. Click a card,
  release **~** over it or press its number. **Esc** or right-click cancels
  the wheel.
  Pressing **~+F** before the wheel opens enters development mode and toggles
  flight once. Plain **F** controls the headlamp. The World tools panel also
  has a Flight button.
- **F1** opens the same console directly, including in multiplayer. Enter
  `help` to list commands. **F1** or **Esc** closes it and restores mouse look.
- Development terrain brushes, radius and material choices live with their tools,
  outside inventory. Returning to gameplay restores its selected belt slot, disables flight and
  restores costs/mining rewards. Mode changes wait for pending authoring work.

Menus stop player input while the world simulation continues. Development is a
local session setting, not multiplayer authorization; free edits can be saved.
Use the separate editor slot to protect gameplay progression. The launcher sets
the mode for the next session.

Inventory, terrain edits, construction and harvest accounting still use the
existing native stores. UI/held-mesh scripts do bounded presentation and input
coordination; no new per-item simulation or physics bodies were introduced.

Evidence: [unified tools](evidence/unified_tools/README.md) and the earlier
[native drag transaction checks](evidence/player_ui/README.md). Human usability
and sustained frame-time qualification remain open.

Toolbelt selection also accepts the mouse wheel (down: next, up: previous),
including empty slots and wrapping between 0 and 1. Menu and inventory scrolling
does not change equipment. Tool selection and development/flight switches preserve
held movement keys; opening actual menus still stops movement.
Regression: [input and terrain projection](evidence/input_surface_regression/README.md).

Opening inventory also opens a separate crafting panel on the left. Click a recipe
to craft one batch; cards show owned / required ingredients and disable when short
of materials. Mining delivers materials directly into inventory. Empty slots are translucent,
the equipped slot has a mint outline and lower accent, and the selected inventory
slot has a gold outline. Container slots share the empty/selected styling.
Evidence: [inventory presentation](evidence/inventory_presentation/README.md).

Inventory leaves the world undimmed and the toolbelt accessible. Drag between the
inventory grid and belt in either direction, including swaps, merges and Shift
half-stack moves. Backpack (22 slots) and toolbelt (10 slots) occupy separate
slot ranges; each item appears in only one container. While inventory is open,
clicking a belt slot selects it for inventory
actions. [Drag regression evidence](evidence/inventory_belt_drag/README.md).

Crafting and Character buttons above the left panel switch between recipes and
character clothing. Drag woven hood, vest or footwraps to matching Head, Body or
Feet slots; drag back into carried storage to remove. Equipment saves separately.
The initial clothing has no armor bonuses or worn-model art yet.

Release a dragged backpack/belt item outside UI panels and the belt to drop it
on clear ground in front of the player. Normal drag drops the whole stack;
Shift-drag drops half. **G drops one held item** while aiming in the world.
G applies only during active gameplay, to the item equipped on the gameplay belt.
Inventory selections, menus, text entry and developer tools do not invoke G
dropping. All inventory item types, including guns, ammunition, coins and future
registered items, support dropping when held. G never toggles flight.
Invalid/blocked drops preserve items. Each dropped stack
is one world pickup; E recollects its contents. Pickup quantity and equipment
use native transactions and world snapshots. The old Equip/Drop buttons are gone.
[Character and drop evidence](evidence/character_drops/README.md).

**ESC → Player → Physical item drops** is enabled by default. New drops fall with
a slight forward impulse, bounce against solid surfaces and settle. Turn it off
to place new drops directly on validated clear ground. Existing physical drops
continue to settle. Motion pauses during menus, loading or unavailable collision;
position and motion state save with the item. Simulation uses upright collision
proxies, so the item artwork does not tumble.

**ESC → Player → Original-size dropped items** is also enabled by default. The
pickaxe, hatchet, repair hammer, assembly tool, shovel and torch now drop at their
authored held-model sizes. Turn it off to restore compact 35 cm representatives.
The setting also resizes existing drops while keeping their bottom anchor, and
physics/placement checks and pickup targeting follow their visible size. Items
without authored-size metadata retain their current representation.

Items without dedicated ground art use a small parcel with their actual item name
in the E pickup prompt. Quantity, tool wear and exact bucket contents survive
drop/recollection and saving. [Required item-drop standard](ITEM_DROP_STANDARD.md).


## Separate development toolbelt

Tapping `~` swaps the visible gameplay belt for development actions. Each mode
remembers its selection during the session; gameplay stacks stay untouched.
Numbers and mouse wheel select the currently visible belt, including empty slots.
Development actions cannot be dragged into inventory or receive item stacks.
Switch back to gameplay to manage its belt items.

| Key | Development action |
| --- | --- |
| 1 | Sculpt sphere |
| 2 | Sculpt box |
| 3 | Voxel cube |
| 4 | Build blocks |
| 5 | Place objects |
| 6 | Vegetation |
| 7 | Roads: hold Alt for grading/build settings |
| 8 | World tools: hold Alt for world/water controls and developer-page links |
| 9 | Actors: hold Alt for placement/orders/residents |
| 0 | Empty |

Selecting Roads or World tools does not open a modal or interrupt movement.
Hold Alt to use its controls and open its detailed workspace. Escape always
opens Session when no other panel is in front. Evidence: [development belt checks](evidence/developer_belt/README.md).


## Persistent development HUD and durability evidence

In development mode a compact panel stays visible beside the world and changes
with the selected development tool. **F1** hides/shows it; **hold Alt** to release
the cursor and click its controls, then release Alt to resume aiming. Brush radius
and materials, block shape/material/rotation, object choice, vegetation species,
road endpoints/width, and world actions have contextual controls. Detailed authoring
palettes open through their contextual buttons in a separate tool workspace. Inventory/menu panels
hide the compact panel temporarily. These editor actions do not wear gameplay tools.

[Attack, durability and development HUD evidence](evidence/world_attack/README.md).


## Baked item icons

Carried items use shared prerendered icons in the toolbelt, backpack, chest and character slots. Stack quantities remain in the upper right. Tools show a small green/amber/red durability line; hovering with the inventory open shows their name and exact remaining durability. Developer slots clear gameplay visuals. Recipe-based furniture has matching icons in the placement picker. See [icon evidence and rebaking](evidence/item_icons/README.md).


## Gathering and dropped models

Mining grants Stone, Iron ore, Copper ore and Topsoil directly when the terrain edit publishes. Topsoil (item 211) is natural unpainted terrain within two metres of the original surface; deeper unpainted terrain remains Stone. This is a provisional soil-depth rule, not biome-specific geology. There is no Claim row. If inventory fills during excavation, a persisted internal receipt retains excess and transfers it automatically when space opens; further mining pauses until it clears. Old saved pending rewards use this same automatic delivery.

Dropped stacks use 22 baked, single-surface item meshes from the icon baker, including stone, ores and topsoil. Existing native spatial stores and MultiMesh rendering remain in charge: no per-drop nodes, live baking, animations or rigid bodies. Tools retain their wear when dropped. Simple hands appear in an empty slot and animate on the common attack path.

The developer overlay does not own Space: jumping remains available while Alt exposes the mouse, and releasing Alt clears keyboard focus and closes option popups. See [gameplay item evidence](evidence/gameplay_items/README.md).


## Water editing

In development mode (~), choose World tools on the
development belt and click Water / lakes while holding Alt. The page lists each
lake's Ready, Baking or Failed state and its water elevation. Carve lake at aim
uses the existing terrain carving action. Remove water deletes only that water
definition and its published volume, leaving carved terrain unchanged. Save world
to retain the removal. Failed bakes show a reason and Retry bake; repair the terrain
first if the basin is open or its seed is blocked. These are static basins, not
flowing fluids. The page and mutation actions are unavailable in gameplay mode.
