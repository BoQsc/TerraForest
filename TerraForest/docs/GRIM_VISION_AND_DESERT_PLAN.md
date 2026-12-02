# Grim Vision and base game desert implementation plan

Execution priority, 2026-12-02: **desert content first, minimum runtime changes**.
The [desert-first milestone](DESERT_CONTENT_MILESTONE.md) starts with an undiscovered
source pack on the existing model provider and native batches. This precedes S2
surface/environment migration; full habitat integration still requires the
applicable S0/S1/S3–S6 gates. Grim Vision remains planned later work.

2026-12-02. Status: planned; runtime and artwork implementation have not started
for the wider presentation/habitat rollout. Desert source prototypes are tracked
in the milestone above. Deliver a selectable coherent world presentation pack
and separately bundled desert content through shared, measured addon services.
Preserve existing saves, identities, texture alternatives and accepted quality.

The [modding performance standard](MODDING_PERFORMANCE_STANDARD.md) is mandatory
for this work. Equivalent built-in and addon content must execute through the
same runtime path without measured regression. Added desert content must fit
the qualified frame and resource envelope; where it does not, improve the shared
path before promotion. Zero cost for arbitrary extra content is not assumed.

## Current foundation and gaps

The current committed-state record in [foundation status](WORLD_FOUNDATION_STATUS.md)
and `MIGRATION_REQUIREMENTS.json` establishes the delivered M01 addon foundation.
Older chronological notes do not reopen that milestone. Later authoring/export
work and concurrent performance work keep their separate acceptance records.

| Domain | Existing path | Work needed for this plan |
| --- | --- | --- |
| Package lifecycle | `tf_runtime`, manifests, dependency/trust checks, source and prepared ZIP installation, retained missing-package state | Reuse; qualify these actual packs and aggregate admission |
| Block surfaces | `tf_materials/material_catalog.gd` consumes four-layer `block.texture_set`; native block world retains built-in `original`/`terraforest` loaders | Put built-in choices through the same definition/preparation path; cover separate expansion appearances without changing saved words |
| Terrain surfaces | `volumetric_terrain/runtime_assets.gd` loads fixed grass/gravel/sand/snow paths | Add a terrain surface provider and shared prepared-material binding with lifecycle fallback |
| Sky and atmosphere | `demo/world.gd::_setup_scene` creates a procedural sky, 128 radiance map, filmic tone mapping and fog; `demo/controller.gd::_setup_scene` sets the sun and shadow policy | Extract baseline definitions and one environment owner; preserve current output before adding coordinated sky/lighting/fog choices |
| Optional models | `tf_content` compiles model definitions into `NativeStaticBatch` ownership; native outdoor generation supports named models | Qualify desert use, LOD/wind/interaction needs and production population; avoid a second object runtime |
| Biome inputs | `world.biome` compiles four parameters shaping an existing vegetation field | Add only missing desert masks/distribution primitives; a woodland density field is not a climate system |
| Ground cover | Native batches with specialized catalog, woodland mesh construction and GDScript coordination | Extract prepared species definitions and move affected per-candidate/instance work to shared native jobs |
| Forest | Spruce-specific asset loader and proxy bake metadata | Generalize only if the selected desert trees require it; shrubs/rocks can use qualified prepared model batches |

Current documented optional limits include eight models per provider, 64 optional
world collections, 128 nearby collision bodies per optional model and the existing
4096-placement outdoor-generation cap. These are constraints to evaluate at S0,
not limits to multiply by adding packages. They do not establish production
desert coverage or a total memory/frame bound.

## Package and ownership design

| Owner | Proposed responsibility | Distribution |
| --- | --- | --- |
| `tf_runtime` | Existing package lifecycle and owned state; aggregate resource admission | Shared foundation |
| `tf_materials` | Terrain/block surface definitions, prepared resource reuse and surface binding | Shared foundation |
| `tf_world_presentation` | Sky/atmosphere definitions, one environment/sun binding and coordinated visual presets; proposed service name pending S0 ownership audit | Shared foundation |
| `tf_content` and existing native owners | Prepared model/species records, scatter inputs, native batches, support, collision and persistence | Shared foundation |
| `addon_base_surfaces` | Existing terrain and block palettes registered as bundled definitions with their original IDs, bytes and notices | Bundled baseline content |
| `addon_base_presentation` | Exact existing sky, sun, ambient/reflected light, fog and tone-mapping definitions | Bundled baseline content |
| `addon_grim_vision` | Terrain/building appearances, sky and atmosphere profiles, foliage/object harmonization and complete visual preset | Optional, independent of desert |
| `addon_desert_content` | Desert recipe contribution, original prepared vegetation/objects and distribution definitions | Bundled and enabled for new-world availability |

Folder names and new package IDs are proposed until S1 assigns collision-free
stable IDs. Keep all existing contributed and saved IDs. A package may publish
multiple related providers; do not make a package for every material or species.
Grim Vision and desert must work independently and together. Desert appearance
uses the selected surface palette and has a baseline-compatible presentation.
S0 checks existing presentation services before introducing the proposed new
foundation folder; extend an appropriate existing owner rather than duplicate it.

## Complete presentation scope

Grim Vision owns a coordinated visual direction, including sky and atmosphere
in the first playable release. Concept art is the reference for that whole scene.
The implementation must account for every visible contributor before claiming a
complete pack. The following scope decisions replace an open-ended texture list.

| Contributor | First release responsibility | Acceptance |
| --- | --- | --- |
| Terrain and building materials | Cover base slots, roof/expansion appearances and physical repeat scale | Daylight and overcast near/far repeats, joins, damaged assemblies and interiors |
| Sky and horizon | Authored procedural-sky profile first; support prepared panorama sky resources through the same provider when selected art needs them | Horizon/ground match, sun alignment, seams, reflection consistency and measured radiance preparation |
| Atmosphere and lighting | Sun color/energy, ambient/reflected light, existing fog, exposure/tone mapping and optional prepared color correction where supported and measured | Matched exterior/interior, vegetation, water, night/light-source readability and GPU cost |
| Vegetation and objects | Audit existing foliage, rock, wood and prop palettes against the chosen look; add measured appearance variants only where needed | Base and desert scenes remain coherent without reducing accepted geometry or altering placement identities |
| Water and material response | Review existing water, metal, glass and emissive response under the new environment; retain accepted rendering mechanisms | Shoreline/contact, reflections and interior/exterior transitions remain correct |
| Effects and decals | Inventory current dust, impact, fire and damage appearances; correct conspicuous mismatches through existing owners where feasible | No new per-effect scripts/rendering systems or unmeasured extra passes |
| UI, icons, characters and audio | Compatibility/readability audit is required; redesign and a new soundtrack are outside this world-visual release | Record visible conflicts individually; mandatory world-visual defects cannot be hidden behind this exclusion |

S0 produces a concrete coverage checklist of actual assets/settings and the owner
of each mismatch. S4 resolves first-release world-visual gaps or records them as
release blockers. Later enhancements include volumetric clouds/fog, new weather
simulation, new postprocessing passes and broader character/UI/audio redesign.
Return to each only with an explicit feature need, measured headroom and its own
acceptance scope. These enhancements are not prerequisites for a coherent sky,
atmosphere and material pack using the current renderer.

## Environment ownership and selection

One session-owned presentation service binds the existing WorldEnvironment and
sun. Built-in definitions and addon definitions use the same prepared resources
and setters. The coordinator prepares terrain, blocks, sky and atmosphere before
committing a preset; failure in any participant leaves the whole prior preset
effective. Keep a preset transaction revision so cancelled or stale sky/resource
work cannot overwrite a newer selection. Disable/reinstall restores the exact
requested state through the existing retained-state mechanism.

Separate appearance from world conditions. The world owns any existing or future
time, weather and biome state; an appearance pack maps supported conditions to
presentation. Do not invent a day/night or weather simulation just to apply a sky.
The current fixed baseline remains fixed. For the first release, desert atmosphere
is selected at recipe/load boundaries; smooth runtime biome blending is deferred
until a shared bounded transition path is justified and measured.

Selection order is explicit player component override, selected complete preset,
recipe presentation default, then bundled baseline. User graphics/accessibility
settings constrain every result and cannot be overridden by a pack. Package order
never establishes precedence. A complete preset resets its component overrides
only through an explicit UI action; otherwise show a customized preset state.
Keep selection lifetime consistent with current per-world material selection;
profile-wide defaults apply only when no saved world selection exists. Merely
installing a package does not change any world's appearance.

Sky appearance and its radiance/reflection data share one prepared identity.
Avoid rebuilding/filtering a radiance map every frame or periodically refreshing
unchanged settings. Measure first upload, filtering, shader preparation, resource
release and peak overlap during switching. Keep the existing 128 radiance baseline
for equivalence; raise its size or add effects only through separate acceptance.
No additional environment nodes, lights or overlapping full-screen passes per
pack. No per-frame package callbacks for the initial fixed profiles. Future
condition transitions use one shared owner and only update changed parameters.

Bundled baseline definitions are required fallback content. Protect their removal
through normal package policy, load only the selected prepared resources, and keep
a last-valid binding on failed activation. Existing saves resolve legacy texture
aliases to these definitions. Preserve resource paths with compatibility wrappers
where necessary; relocating assets is optional and must not break inherited users.
Do not copy or widen third-party content scope during modularization.

The host composes services; it must not enumerate pack names or special-case Grim
Vision/desert. Keep reusable native engine mechanisms in foundation addons.
Standardize the touched content domains; migrating every legacy game system is
outside this plan and must not become a prerequisite without concrete evidence.

## Definition and compatibility contract

S1 specifies additive descriptors for terrain surface sets, sky/atmosphere profiles
and coordinated visual presets;
their capability names are provisional, not existing APIs. Reuse automatic
reflection/reference generation rather than maintaining a second member schema.

- Surface slots have explicit semantic identity, repeat scale, color space and
  resource fingerprints. Preserve existing terrain blend/sampling and block UV
  conventions. Keep the four-layer block contract compatible and handle existing
  expansion families explicitly; do not reinterpret layer indices or saved bits.
- A preset references independently selectable terrain/block sets and prepared
  sky/atmosphere profiles, with the selection rules above. It changes no
  crafting, geometry, collision or biome identity. Validate and prepare its entire
  dependency set before one owner-thread commit; failure keeps the last valid set.
- Explicit selection wins; multiple installed providers never silently override
  one another. Reject conflicting stable IDs, expose diagnostics and preserve the
  original selection. Keep requested identity separately from effective fallback.
- New optional save sections are bounded/versioned and absent-compatible. Missing
  packs retain opaque owned bytes, requested appearance and placed-object identity;
  reinstatement restores the original state before publication. Test this behavior
  for the actual new sections instead of assuming existing proofs cover them.
- Pure appearance changes do not rewrite terrain, block words, prefabs, harvest
  state or placements. Old recipes retain their generator version/compiled inputs
  and deterministic output. Desert additions affect newly selected recipes only.
  No automatic reseeding, regrading, new scatter or repainting of existing worlds.
- Save compiled generation inputs and stable identifiers. Record hashes/versions
  needed to detect definition changes. Existing placed records take precedence;
  updates must not silently regenerate or substitute changed assets. Define a
  pinned-version requirement or explicit migration when compatibility cannot hold.
- Native schema/ABI additions require compatible readers, atomic rejection of
  unsupported data and restart. Preserve legacy readers and sealed codecs.

## Content scope and visual acceptance

Grim Vision begins with a settlement-edge concept board, material sheet and desert
ground-level composition, each including the intended sky, horizon and lighting.
Establish weathered earthy color, age, physical scale
and readable silhouettes in daylight as well as overcast/night conditions. Keep
concept sources, prompts, references, hashes, rejected trials and provenance.
Generate raster building materials with imagegen under the existing material
contract; engineering normalization must not substitute schematic artwork.

First playable scope covers all four terrain slots and all four base block slots,
plus a deliberate review of visible E2/roof/expansion appearances. Either provide
compatible additions through the shared path or record a specific remaining gap;
do not describe four replacement tiles as a complete building vision. Start at
existing resolution/shader cost. Normal maps, parallax, displacement and extra
atmosphere passes require separate measured acceptance; existing sky, fog and
lighting profile work is included in this release. No blanket darkening.

The initial desert set targets two dry shrub silhouettes, a grass tuft, deadwood,
small rock clusters and one larger weathered formation. These are proposed art
families, not mandatory new runtime types. Use mesh variants and clustering to
avoid visible grids. Determine triangle/material/texture/overdraw and collision
costs before final art production. Keep dense pockets, open ground and transitions
intentional; reject vegetation on wet/unsupported/blocked ground and roads.

Choose a new-world recipe named **Desert** and wire its ordinary preview,
Generate & play, My worlds reopen and construction/object interactions. Initial
scope is an arid habitat using existing landscape primitives. Dunes, weather,
hydrology, climate simulation and desert animals are excluded. Trees return when
the selected art needs taller species and a prepared multi-species bake plus near,
far, wind, shadow and collision evidence exists. Their absence must remain clear
in the scope; do not claim a generalized tree pipeline from shrub support.

Decoration remains decoration. If an asset is gatherable or buildable, register
its catalog/recipe, native transaction, removal identity and save behavior before
advertising that interaction. Inventory additions must satisfy universal drop,
recollection and save/reload rules. Large rock collision must use the existing
bounded activation path and allow deliberate access/sightline design.

## Implementation sequence

Every stage is a focused commit after its scoped evidence passes. Do not stage
other chats' work or run conflicting native builds/captures. Keep implementation
on `master`; no new worktree/export/save copy for a test label.

| Stage | Implementation and dependency | Required exit evidence |
| --- | --- | --- |
| S0 Baseline | Pin latest committed plus relevant working-source identities; coordinate active work. Trace actual built-in and addon consumers, fallback, E2 slots, generation/LOD/harvest paths and total limits. Register benchmark protocol and storage estimates. | Domain file/ownership map; exact legacy outputs/save and asset hashes; repeated control measurements; known failures and unavailable metrics retained |
| S1 Shared definitions | Specify descriptors, stable IDs/aliases, preparation/cache identity, atomic preset selection, aggregate quotas and save/update policy. Use tiny original fixtures before full art. | Definition validation/conflict/failure matrix; zero-pack/multiple-pack behavior; native record/API design; same runtime ownership for built-in and external fixtures |
| S2 Surface and environment path | Add terrain and sky/atmosphere providers; route built-in surface and environment definitions through shared preparation and one presentation owner; preserve shared materials, radiance behavior and legacy aliases. | Exact legacy material/environment/geometry/save output; prepared source/ZIP parity; atomic multi-component rollback, missing/reinstall, cold/warm radiance and lifecycle checks; equivalent-content performance gate |
| S3 Desert runtime | Compile habitat masks/clusters into existing native generation; prepare species/models once; reuse native support/spatial/LOD/collision owners. Rework touched legacy loops when needed, with the old output as oracle. | Deterministic candidate/placement IDs and bytes; cancellation/stale-edit/pressure checks; broad coverage within current global caps; no per-instance scripts; mixed-pack and streaming performance gates |
| S4 Art and prepared assets | Review complete scene concept; make materials/models, sky and lighting/fog profiles with source and provenance; resolve visual coverage checklist; bake immutable resources and matched LODs. S2/S3 fixtures establish costs first. | Inspected materials, sky/horizon, interiors, water/reflections, silhouettes and transitions; measured GPU/radiance/texture/mesh/overdraw/VRAM costs; original choices preserved |
| S5 Production integration | Bundle baseline/desert packages, expose Desert through ordinary creation, expose Grim Vision preset and individual choices. Integrate actual interactions and shared previews. | Normal UI-to-world trace, save/fresh reopen, build/remove/edit, disable/missing/reinstall; independent/together pack matrix; no developer switches |
| S6 Qualification | Run paired equivalent-content, visual-replacement and added-content matrices; inspect actual-world captures; exercise installed/exported prepared resources on declared target. | Strict functional/lifecycle/output/resource checks, performance standard and scoped human visual acceptance; final source/binary/UID/provenance/candidate identity |

S0 must stop affected measurements when another chat changes their source, save,
native binary or hardware load. Rebaseline intentionally; never merge different
inputs into one comparison. Existing M03 building exporter work is not required
for a texture/vegetation pack, but any dependency on its new prefab features must
wait for that milestone's qualified API rather than duplicate it.

## Verification and release policy

Reuse script compilation, manifest validation, automatic API/reference checks,
prepared-package checks and lifecycle/save controls described in
[addon workflow](ADDON_WORKFLOW.md). Run applicable native recipe/outdoor/model,
terrain support/contact, building-material and walking-lab checks. Resolve exact
test names and add only missing behavioral controls during S0; do not invent
passing test labels here. Run universal-item controls if desert introduces items.

Dedicated additions must exercise terrain/sky/atmosphere selection, atomic mixed preset failure,
retained missing selection, legacy alias compatibility, package ordering/conflicts,
inactive-pack costs, native desert determinism/support, actual page admission and
source/installed resource parity. Include sun/sky/reflection consistency, user
quality precedence, cold radiance preparation and repeated switching without
resource accumulation. Reuse hashes and native codec oracles instead
of duplicating binary schemas in test scripts.

Use matched settlement, desert interior, biome edge and populated travel scenes.
Include open daylight, roofs/interiors, first-use publication, turning, edits and
restoration. Preserve old texture options and original save contents; normal load
may create only documented auxiliary caches/leases. Audit all authoritative save
components, not only the archive root. Any writable mutation test uses a bounded,
receipt-owned fixture admitted under retention rules, never the player's save.

Each stage records engineering, performance and visual statuses separately.
Reproducible modularization regressions require redesign before the next stage.
An unresolved baseline all-frame failure remains an explicit release blocker for
the corresponding performance claim. No automatic budget increase, silent quality
reduction or changed benchmark route can turn it into a pass.

Existing surfaces remain the default on old worlds. Grim Vision stays selectable
until its exact reviewed revision is accepted for broader default use. Desert
becomes ordinary new-world content only after S6; bundling alone is not acceptance.
This plan does not authorize replacing approved houses or retrofitting saves.

All new original code is 0BSD and original assets CC0-1.0 under
[contribution and intake rules](../CONTRIBUTING.md). Preserve inherited notices;
record and resolve any new exception before admission. Prepared ZIPs must carry
the exact applicable notices and editable source/provenance remains retained.

## Open requirements and return triggers

| Requirement | Current disposition and return trigger | Closure evidence |
| --- | --- | --- |
| Shared built-in and addon surface route | Planned; start S0 before runtime edits | S2 equivalence, lifecycle and performance acceptance |
| Desert native distribution and reusable species inputs | Planned; S1 definitions and S0 cost map first | S3 determinism, aggregate bounds and runtime comparison |
| Complete Grim Vision material coverage | Unauthored; S2 fixture cost acceptance and concept review | S4/S6 inspected real-world materials including roof/expansion coverage |
| Complete sky and atmosphere coverage | Included, unimplemented; S0 environment ownership audit and S1 descriptors first | S2 baseline equivalence and atomic lifecycle; S4/S6 coherent sky/light/fog/reflection review and measured switching/steady costs |
| Whole scene visual compatibility | Unaudited; S0 coverage checklist before final art production | S4/S6 foliage/object/water/effect review, recorded conflicts and resolved first-release blockers |
| Base-game Desert production reachability | Unimplemented; S3/S4 qualified content first | S5/S6 ordinary preview/create/reopen/interact evidence |
| General desert trees | Deferred from initial scope; return when chosen art requires trees | Prepared species/bake pipeline and measured near/far/wind/shadow/collision evidence |
| Performance acceptance | Unmeasured for these packs; current walking baseline also has known failures | S0 protocol, paired stage results and absolute S6 gates; existing failures remain visible |

Track these entries from [foundation status](WORLD_FOUNDATION_STATUS.md). Create
dedicated visual issue folders on the first candidate/rejection, link bounded
evidence there and update this table rather than silently dropping requirements.
