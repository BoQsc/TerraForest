# Developer catalog pack selectors

- Status: Implemented; six scoped suites pass their strict gates, totaling 1,594 assertions.
- Updated: 2026-12-02. Fix: `feat: add pack sidebars to developer catalogs`.
- User review: Pending desktop playtest.
- Symptom: Developer catalogs mix pack content without a consistent left-side selector.

## Changes and scope

Dev Bag (including objects), Dev Shapes and Dev Spawner share rectangular pack
buttons on the left of their existing grids. **All** is the initial selection
and shows the combined catalog. It stays above an independently scrollable pack
list; TerraForest base content appears first when present. Selected buttons are
highlighted and keep search focus available for typing.

Pack filtering combines with the existing search and category controls. Dev Bag
gets object-pack identities from the existing registry and addon-item ownership
from active item providers. Its category dropdown now contains item types only;
object-pack choices move into the sidebar. Dev Spawner groups vehicle providers
by module and the existing Zombie under TerraForest Actors. Native shapes
currently have one real source, TerraForest, so their sidebar contains All and
TerraForest. There is no separate runtime Dev Objects page: carried objects use
Dev Bag's object-pack entries and Objects & furniture category.

Live item/vehicle notifications update pack buttons while keeping valid selected
packs and current search/category filters. Removing the selected pack returns to
All. Each page keeps its selection while navigating during the session; a new
catalog starts on All. Item grants, construction, spawn actions, save records and
population limits keep their existing behavior.

The shared [`catalog_packs.gd`](../../addons/player_runtime/catalog_packs.gd)
control is original AI-assisted 0BSD code. Godot's ResourceUID API generated its
versioned sidecar. No external code/assets or dependencies were imported.

## Images

![Dev Bag pack selector](images/bag_catalog.jpg)

All selected; base-game content first and a bounded scroller for the object-pack
list. The production controls show the current catalog in a UI-only 1920×1080
fixture; no saved world or item model preview is opened.

![Dev Shapes pack selector](images/shapes_catalog.jpg)

All selected; the single real native-shape source is TerraForest.

![Dev Spawner pack selector](images/spawn_catalog.jpg)

All selected with the actor source and Ranger/Rowboat provider metadata.

![One pack selected](images/spawn_pack.jpg)

Example Boats selected; only its Rowboat tile is visible. These captures qualify
catalog presentation, not world generation or player visual approval. All four
unaltered images were inspected. [Source paths, captions and SHA-256 provenance](images/manifest.json).

## Verification / remaining

The final UI-only layout/filter check passes **20 assertions**:
`reports/checks/20261202T110939118329Z/run.json`. It covers object-pack filtering,
pack/category combinations, addon item addition/removal, selected-pack fallback,
shape search, a selected boat pack and the bounded independent sidebar scroller.
Earlier passing iterations remain at `20261202T110104804104Z` (18 layout checks)
and `20261202T110044370223Z` (41 actual-world focus/input checks).

All six final suites pass with zero diagnostics. Each report is under
`reports/checks/<timestamp>/run.json`, with its logs and admission receipt.

| Suite | Assertions | Report timestamp |
| --- | ---: | --- |
| UI layout, pack filters and live item changes | 20 | `20261202T110939118329Z` |
| Actual-world spawning and live vehicle packs | 31 | `20261202T111015528064Z` |
| Actual-world focus/input in all three catalogs | 41 | `20261202T111403749417Z` |
| Universal-item drop | 1,273 | `20261202T111530474121Z` |
| Physical-item drops | 196 | `20261202T111624625525Z` |
| G-input standard, isolated render | 33 | `20261202T111728035715Z` |

Capture mode shares a 1.5 MiB ceiling for up to four JPEGs inside the existing
2 MiB run admission. Receipt-owned retention keeps two ordinary ready sets;
earlier images are cold-retained with logs/receipts preserved. No new saved world,
export, source copy or native build was allocated.

Reproduce: Tab > any developer catalog, choose a pack at left, then combine it
with search/category filters. Select All to see every pack again. Add/remove an
optional vehicle or item pack to check live updates. Desktop user review and
other display sizes remain pending; resume here if pack membership is wrong,
typing loses focus, or a long pack list becomes inaccessible.
