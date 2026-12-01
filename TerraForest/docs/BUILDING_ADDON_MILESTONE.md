# M03 — Create, export, install and remove a building addon

Status: **Planned; implementation has not started.** Baseline game commit:
`5f1b9c41`. Authority: plan, preview, file map and tracker only. No production
code, native binary, test source, addon source or save changes are part of this
planning task. M02 remains complete; no M03 runtime check has run yet.

## Finished user journey

1. In ESC > Authoring, open/create a scene, edit it and save one or more variants.
2. Choose Export addon, select saved variants, name the pack and choose a new
   destination. Dependencies, stable identifiers, entry, files and checksums are
   generated. Export snapshots the saved definitions; unsaved drafts remain intact.
3. Receive one `addon_building_pack/` folder and a prepared ZIP with SHA-256.
   Source/bundled packs belong under `res://addons/`; installed downloads belong
   under writable `user://addons/`. Both appear in the existing Addons catalog.
4. Install the ZIP through ESC > Addons using the existing service. Local file
   browsing computes its digest; the same prepared artifact works through the
   existing download path. Existing trust/dependency rules remain in force.
5. The three pack definitions appear in the ordinary building and authoring
   catalogs. Place them in normal paid gameplay, with the same protection,
   support, collision, water and inventory transactions as builtin buildings.
6. Disable, then remove the building pack. Its new-source choices disappear;
   already placed native geometry, draft bytes and personal variants remain.
7. Save while absent, close and reopen in a fresh process. The saved world and
   authored data still match; no reinstall is needed just to save that state.
8. Reinstall the same archive. The same definitions return with the same IDs;
   retained drafts and native records remain usable and editable.

The modder does not edit engine code, write an entry script, assign runtime item
IDs or maintain an API inventory. A generated one-line 0BSD entry extends a
shared prefab provider. It declares actual content through a generated index;
real methods/bindings remain the automatic API/reference source.

## Audited starting point and exact gaps

- M02 already provides complete native variant capture/edit/history, verified
  personal-library publication, ordinary placement, actor/revision commands and
  fresh-process draft/placement restoration. Keep its three source fixtures.
- `package_manifest.gd`, `package_host.gd`, `package_archive.gd` and
  `package_download.gd` already validate one prefixed folder, prepared resources,
  versions/dependencies, ownership/trust and live install/disable/removal. Reuse
  them; do not build a parallel downloader, manifest parser or save serializer.
- `tools/addon_package.py` prepares source packages and imported texture payloads
  from project addons. It does not expose a Godot-runtime saved-building exporter.
  M03's runtime exporter must work without Python or editor import on a player PC.
- `prefab_sources.gd` can read real `prefab.source` Resources, but no shared
  exporter/provider currently publishes saved buildings into the normal live
  catalog. `demo/world.gd` primarily builds a static catalog plus personal saves.
- Authoring model lookup currently uses `model_tool.catalog`, and ordinary
  combined-placement calls use `structures.model_collections()` (legacy only).
  `all_model_collections()` already exists for optional batches. Connect those
  actual providers and their recipes; keep the sealed legacy codec intact.
- Model providers already retain native instance bytes across absence. Their
  current model definition lacks an ordinary gameplay recipe field. Add one
  validated optional field on the actual definition, not an external ID table.
- M02-B02 is a real pre-existing blocker: furnished recipes append repeated
  item/count rows beyond the inventory's 32-row limit. **Native aggregation and
  accurate refusal feedback are expressly in M03.** Keep the existing unique-item
  and count limits. Other K01–K14 scopes, K05/K13/M02-B01 and unrelated cleanup
  remain outside repair scope; record their exact before failures.

## Architecture and ownership

Use existing flat package folders. New reusable domain code stays beside its
owner: `tf_content/prefab_catalog.gd`, `prefab_provider.gd` and
`prefab_definition.gd`; export coordination lives in
`tf_authoring/building_pack.gd`. There is no new top-level modules/core system.

The prefab provider reads its package-local native building resources, validates
all of them before publication and provides actual Resources under the existing
`prefab.source` capability. The shared catalog subscribes to owned package
changes, handles identity aliases/conflicts and projects those sources into the
normal host. One reusable exporter generates the thin entry and index. No
per-pack loader logic or per-building runtime node is needed.

Resources load/validate from detached immutable inputs; native block/model data
and transformations stay in native storage. Export snapshotting and recipe
aggregation must not add per-cell/per-world-object GDScript traversal. File and
ZIP work runs through a bounded owned worker; verified main-thread publication
is the boundary. Catalog reconciliation is event-driven. Quiescence/removal
leases defer while export/placement still owns package resources; cancellation
and stale requests cannot publish partial catalog, inventory or filesystem state.

The world keeps ordinary native block storage and native model batches. The
building pack owns definitions, not placed geometry. Do not add a competing
world store, a mandatory per-building save format, or live template propagation
into already placed buildings. New personal variants are independent snapshots.
Existing package save retention handles package-owned model state.

## Identity, dependency and provenance rules

- A saved variant's UUID identifies its immutable definition; its content
  fingerprint identifies full native records, attachments, envelope and metadata.
  Package identity/version and folder display name are separate.
- Same UUID/same content across personal and installed locations is an alias,
  with deterministic ownership/display and no duplicate selectable building.
  Same UUID/different content rejects the incoming publication atomically.
  Duplicate titles with different IDs remain distinct. Edited variants get a new ID.
- Source/ancestor metadata is lineage, not automatically a hard dependency.
  Fully copied geometry must not require the original source pack to remain.
- Required model/content packages and compatible version ranges are derived from
  the actual referenced definitions/provider owners. Builtin definitions belong
  to the existing base. Unresolved ownership/compatibility refuses export before
  writing. Never guess based on a filename or silently embed whole dependency packs.
- First M03 exports preserve builtin block material codes; the world's selected
  texture theme stays a world preference. General imported texture/model bundling
  and theme authoring are outside this building-definition milestone.
- Portable native `.res` payloads contain the definition, not world/session data
  or live inventory. Paths inside the pack are relative. A cold consumer with the
  source library/export staging unavailable must resolve every payload/dependency
  without editor UID or source-project fallback.
- New original code is 0BSD and new original proof assets/data are CC0-1.0.
  Record actual creator/source/hash/terms. Preserve inherited terms and lineage;
  never relabel an edited inherited asset as original CC0. First distributed
  proof geometry/prop is original. Existing cottage/furnished/mine assets remain
  read-only regression references, not unreviewed content copied into the ZIP.
  Unknown/non-default redistribution rights block admission; no exception is
  silently widened. External tools/engine terms remain separate.

## What removal means

| State | Catalog/source choice | Placed geometry and collisions | Saved authored data |
| --- | --- | --- | --- |
| Not installed / missing prerequisites | No new placement source; explicit dependency reason | Existing independent native records are retained | Original variants/draft/opaque dependency state retained |
| Installed and active | Validated pack definitions available | Normal paid placement publishes ordinary native records | Draft/library/source identity unchanged |
| Disabled | Pack choices withdraw; personal variants remain independent | Already placed blocks/models stay when their definition dependencies are active | Save while disabled preserves exact native records |
| Removed through Addons | Only receipt-owned installed files are removed | Removing the definition pack does not remove its dependencies or world instances | No save/library/draft purge; unowned/edited files preserved/refused |
| Fresh process while absent | No pack source is reconstructed from hidden original paths | Bounded cells/model IDs/transforms and existing collision match | Absence is recorded; saving cannot erase unavailable state |
| Same archive reinstalled | Same IDs and sources return once | No duplicate instances, re-spawn or inventory debit | Retained content remains exact and editable |

**Removing the building pack is different from removing a referenced model
package.** Normal building-pack removal leaves its dependencies active. A missing
model dependency is explicitly unavailable, retains opaque bytes and blocks
operations needing it; restoring a compatible dependency restores its native
instances/IDs. Do not promise invisible replacement geometry or live removal of
an occupied/supporting model domain when it cannot guarantee safe quiescence.
Test missing/incompatible dependency refusal and fresh restoration separately.

No destructive “uninstall and delete world data” option is added. Direct external
folder deletion is not a hot filesystem watcher feature: on the next explicit
rescan/start it is absence, with saved data retained. Live removal uses Addons.
Updates/hot replacement, linked-instance rewrites, arbitrary scripts/native DLL
hot reload, networking and the complete world-editor program remain future scope.

## Proof content and process matrix

Author the original compact cabin through the ordinary New scene/editor controls,
then save three variants: a block-only cabin, a furnished variant using admitted
base attachments, and one using a tiny original wooden prop provided by
`addons/addon_building_props/`. This small model dependency reuses the existing
model provider/native batch with a bounded ordinary recipe and explicit notices.
It is not a new asset importer or entity system. The compact original fixture is
an expected-record oracle only; it is not injected as a hidden runtime source.
Replay a bounded recorded set of ordinary editor actions through native methods,
then compare full native records. Do not generate world geometry in script loops.

The building pack itself is generated by the actual editor/exporter into owned
output, not hand-written into `addons/` as a shortcut. Keep its folder, native
resources, entry, index, notices, ZIP and digest as the proof artifact. It is not
a second project source tree. No source-folder copy is allowed to masquerade as
an installed consumer. A copied/exported definition retains its UUID/content;
installed and local-library aliases follow the rules above.

Use the existing explicit `package_install_root` / `package_staging_root` fields
and owned backend fixture. Separate processes must perform: (A) author/export,
(B) install/place/save, (C) save/reopen while the building pack is absent,
(D) reinstall/reopen/edit. Repeat disable/remove/reinstall cycles at least three
times, with exact bounded native records, IDs/transforms, draft/library bytes,
provider/subscription counts, inventory and unrelated content compared.

Exercise all three variants in all four rotations in ordinary **paid** play.
Keep the original plain cottage, furnished cottage and mine entrance as controls;
replace only the documented M02-B02 test workaround once the targeted repair is
proven. Keep the prior M02 evidence and failed attempts intact.

Fault cases include: malformed/truncated/native-scripted or over-budget resources,
duplicate/conflicting identities, unavailable/incompatible dependency, full personal
library, occupied/unwritable output, linked/path-traversal ZIP input, hash mismatch,
missing/changed installer receipt, cancel at each job phase, concurrent export or
package management, stale source/revision, publication interruption with a fresh
consumer, and save/shutdown during an accepted operation. Prior exports, native
world state, materials and unrelated packages must be unchanged on refusal.

## Limits and measurable gates

M03 S00 freezes fresh affected before measurements before production changes.
Keep all existing caps: 1 MiB authoring state, 2 MiB / 128 history steps, personal
library 32 assets / 8 MiB per file; inventory 32 distinct item/count rows and
existing native count limits. Intake stays 64 MiB archive, 64 MiB/member,
256 MiB expanded and 2,048 files; canonical manifest maximum is 64 KiB with
32 provider descriptors and host maximum 64 packages. Existing resource preparation
and command/native capture bounds remain in force; never bypass a limit by
silently dropping an asset or dependency.

Proposed new building-export admission: one active job per owner; at most 32
native building definitions, each also passing the existing native 1 MiB state
admission and 8 MiB file limit; at most 64 MiB prepared building payload/cache,
always bounded further by current resource-preparation/intake limits. Stage/file
counts include generated code, metadata and notices. No unbounded queue or idle
poll. Failed/cancelled output remains receipt-owned until verified retirement.
These are planned new ceilings, not increases to existing quotas.

Keep M02's existing comparisons: native representative operations p95 ≤1 ms,
verified publication p95 ≤50 ms, warm complete edit/undo/redo CPU p95 ≤2.043 ms,
cold edit-to-visible maximum ≤127.690 ms, added idle p95 ≤2 ms and steady rendered
frame ceiling 50 ms; process-private RAM ≤6 GiB and dedicated GPU ≤4 GiB.
First UI opening was separately 163.825 ms; proposed M03 comparison maximum
204.781 ms (25% allowance), with actual startup work kept visible.

For the three small representative exports propose active export CPU p95 ≤50 ms,
request-to-verified-export p95 ≤1 s, local install/activate request-to-ready p95
≤5 s and main-thread catalog/activation publication p95 ≤50 ms. Exclude user
file-dialog dwell and network transfer time from CPU metrics, but record both
end-to-end/queue time and all deferred/resource work. Keep content fingerprints
stable for identical frozen definitions; record SHA-256 over actual ZIP bytes.
Do not promise byte-identical ZIP files until writer/timestamp behavior is audited.
S00 validates/finalizes these new measurement contracts before coding; an unmet
or unavailable result blocks that stage, not a threshold edit after the fact.
These controls do not certify 100 players or extreme active entity populations.

## Execution stages and before/after checks

Every stage records its exact source/engine/native/fixture identity, affected
before result, intentional new behavior and identical after control. A new failure,
partial publication, lost record or worsened frozen cost blocks the next stage.
Record unrelated pre-existing failures without repair. Scope changes require an
updated map and before evidence before editing the newly needed file.

| Stage | Planned work | Required closure | M03 status |
| --- | --- | --- | --- |
| S00 — Freeze regression and preservation baseline | Audit actual source/provider ownership, ResourceSaver/ZIP portability and limits; pin user changes/saves, fixtures, known failures, current binaries/API and storage availability. | No implementation until fresh affected baselines and retention admission exist. | Before: Not run · After: Not run |
| S01 — Shared building catalog and provider | Add reusable prefab provider/catalog with actual model definitions, aliases/conflict refusal and one tiny original prop dependency. | Live normal catalog uses actual providers; invalid packs publish no partial definition. | Before: Not run · After: Not run |
| S02 — Repair bounded paid recipes | Aggregate materials/model recipes natively; keep inventory 32-unique-row/count limits; fix precise refusal feedback and original furnished paid placement. | M02-B02 closes only with original source, exact debit/rollback and ordinary paid-placement proof. | Before: Not run · After: Not run |
| S03 — Export from the live workshop | Freeze saved variants; generate one addon folder + prepared ZIP/hash, notices and dependency ranges through a cancelable Godot runtime job. | No hand-authored code/API list; sources/drafts and previous exports unchanged on every failed/cancelled publish. | Before: Not run · After: Not run |
| S04 — Install and activate through Addons | Use existing local-file and download service with owned roots, verification/preparation/trust, rollback and canonical dependency lifecycle. | Same exported ZIP works from local file and recorded loopback HTTP; missing/incompatible dependency is explicit and non-destructive. | Before: Not run · After: Not run |
| S05 — Paid ordinary placement | Author/export/install three variants and place all four rotations using the normal game catalog, native transactions, recipes and active external model definitions. | No free-build workaround; protection/terrain/water/collision and exact inventory failure rollback hold. | Before: Not run · After: Not run |
| S06 — Remove, save absent, reopen and reinstall | Disable/remove only building pack; retain dependent content, geometry, native IDs, draft/personal variants; save while absent, reopen fresh, reinstall same archive and prove editability. | No test-only copy-back from original source, no save reset or silent data purge; repeat cycles preserve exact bounded records. | Before: Not run · After: Not run |
| S07 — Cumulative qualification and final commit | Repeat affected controls, strict shoreline proof and fresh-process phases; inspect images, measure costs, regenerate automatic reference, pair native builds and audit exact index. | One focused implementation commit only when required scoped comparisons pass; no push and no universal networking/performance claim. | Before: Not run · After: Not run |

## Regression matrix

| Family | Existing controls to capture and repeat | New M03 acceptance |
| --- | --- | --- |
| R01 — Ownership, commands and lifecycle | `tests/building_authoring.gd`; `tests/package_lifecycle.gd`; `tests/package_save_retention.gd`; `tests/addon_loopback.gd`; `tests/minimal_addon_host.gd` | Actor/revision export; busy leases; complete prepare rollback; dependency/provider events and strict teardown. |
| R02 — Prepared intake and portable export | `tests/package_download.gd`; `tests/prepared_addon_download.gd`; `tools/test_addon_package.py`; `tools/validate_package.py` | Actual exported folder/ZIP with source path unavailable; malformed/resource/ID/license/dependency/cancel/fault/corruption cases; same canonical parser/limits. |
| R03 — Full definition fidelity/catalog | `tests/workshop_prefab_roundtrip.gd`; `tests/workshop_variant_library.gd`; `tests/prefab_model_only.gd`; `tests/prefab_envelope.gd`; `tests/production_building_catalog.gd` | Exact signed coordinates, records, attached models, metadata/envelope, UUIDs/content and source lineage; aliases vs conflicting same UUID; library capacity unchanged. |
| R04 — Recipes/native transactions and inventory | `tests/prefab_transaction.gd`; `tests/prefab_staged.gd`; `tests/prefab_publication.gd`; `tests/model_admission_history.gd`; `tests/direct_prefab_staging.gd`; `tests/direct_prefab_cost.gd` | Duplicate aggregation, 31/32/33 unique items, invalid/missing recipe, int64/count overflow, debit/revision/protection rejection and exact rollback; original furnished paid case. |
| R05 — World collision, placement and shoreline | `tests/prefab_foundation.gd`; `tests/prefab_clearance.gd`; `tests/prefab_preview_feedback.gd`; `tests/water_building_admission.gd`; `tests/terrain_block_contract.gd`; `tests/terrain_field_patch.gd`; `tests/terrain_hit_sound.gd`; `tests/workshop_variant_world.gd` | Three variants x4 paid rotations with builtin and package-owned models, normal overlap/terrain/support rules; cache-enabled shoreline barrel/gap/audio/save/reopen reference. |
| R06 — Ordinary UI and item input | `tests/workshop_variant_input.gd`; `tests/text_input_focus.gd`; `tests/input_surface_regression.gd`; `tests/drop_key_standard.gd`; `tests/universal_item_drop.gd`; `tests/physical_item_drops.gd`; `tests/original_size_drops.gd` | Author/export/Addons file selection, dependency/progress/cancel/dirty-close behavior and visible controls; G/attack shortcuts never leak from text/menu. |
| R07 — Save while absent and fresh process | `tests/package_save_retention.gd`; `tests/world_persistence.gd`; `tests/workshop_variant_world.gd`; `tools/test_archive_process.py` | Producer, absent pack save, absent fresh consumer, reinstall consumer and repeated cycles; exact native bounded geometry/IDs/model transforms and draft/library bytes; original state schemas retained. |
| R08 — Performance/readiness and candidate | `tools/check_project_scripts.py`; `tools/test_api_reference.py`; `tools/test_migration_gate.py` | Frozen M02 costs plus S00 new export/install baselines; one job/zero idle ticks; all-script compile, current auto API, paired native signatures, generated UIDs, provenance and exact M03 candidate gate. |

K05's three water persistence failures, K13's two G-drop failures and M02-B01's
five input/target failures must be freshly compared with their exact labels.
Earlier M01/M02 engineering receipts are references, not new M03 passes. Only
M02-B02's paid recipe/feedback defect is an intentional repair here. Strict
shutdown, shoreline visuals, source/consumer portability and user visual/usability
acceptance remain distinct; no unchecked requirement is silently treated as passed.

## File-by-file plan

The canonical [machine map](BUILDING_ADDON_FILE_MAP.json) records every current
path/hash, new/conditional touch, purpose, before/after test and UID companion.
All rows below are future dispositions; no mapped code/native/test/pack path is
edited by this planning milestone. No move or removal is planned. New GDScript
identities must be generated by Godot and included with their sources.

| ID | File | Disposition | Stage / purpose |
| --- | --- | --- | --- |
| M03-F001 | `addons/tf_content/module.json` | Change | S01 — Declare the shared prefab catalog entry and versioned content capability (proposed content 2.1.0); generated building packs require that supported base. |
| M03-F002 | `addons/tf_content/prefab_catalog.gd` + `.uid` | New | S01 — World-owned catalog over actual prefab.source Resource providers; stable-ID aliases/conflicts, owned events/removal leases, no canonical world geometry. |
| M03-F003 | `addons/tf_content/prefab_provider.gd` + `.uid` | New | S01 — Reusable lifecycle owner loading a bounded buildings.json + script-free native .res set. Generated entry extends this; modders author no code. |
| M03-F004 | `addons/tf_content/prefab_definition.gd` + `.uid` | New | S01 — One shared definition admission/identity/dependency/provenance helper for provider and exporter; invoke native authoring codec, no copied binary schema. |
| M03-F005 | `addons/tf_content/model_state.gd` + `.uid` | Narrow change | S01 — Expose validated optional gameplay recipe on the actual model definition; absent recipe explicitly prevents paid use. Keep native state schema/identity. |
| M03-F006 | `addons/tf_content/model_provider.gd` + `.uid` | Reuse | S01 — Existing namespaced model owner, attachment and save/lifecycle implementation. |
| M03-F007 | `addons/tf_content/README.md` | Change | S07 — Document actual prefab/catalog/recipe contracts and absence behavior only after they pass. |
| M03-F008 | `addons/tf_authoring/building_pack.gd` + `.uid` | New | S03 — Single export job owner: freeze saved variants, derive dependency closure, stage native resources/notices, worker ZIP, verify then atomically publish folder/ZIP/hash. |
| M03-F009 | `addons/tf_authoring/authoring_session.gd` + `.uid` | Change | S03 — Actor/revision-aware export requests over immutable saved-variant snapshots; explicit job lifetime and cancellation. |
| M03-F010 | `addons/tf_authoring/building_workspace.gd` + `.uid` | Change | S03 — Export addon dialog: saved variants, display name/location and generated dependencies; job progress/cancel and ordinary Addons handoff. |
| M03-F011 | `addons/tf_authoring/prefab_sources.gd` + `.uid` | Change | S01/S05 — Consume shared actual prefab/model catalogs, including package-owned external batches; retain existing standalone/legacy source fallback. |
| M03-F012 | `addons/tf_authoring/README.md` | Change | S07 — Describe complete author/export/install/remove workflow and tested limitations. |
| M03-F013 | `demo/world.gd` + `.uid` | Narrow change | S01/S05 — Bind catalog once; project ordinary prefab choices by stable ID, retain personal variants; use all_model_collections and actual discovered recipes in existing placement paths. Reuse existing explicit install/staging root fields. |
| M03-F014 | `addons/player_runtime/construction_inventory.gd` + `.uid` | Change | S02 — Use bounded native aggregate recipe, expose accurate invalid/unavailable/insufficient reasons; retain same synchronous debit/rollback and staging. |
| M03-F015 | `addons/structures/construction_catalog.gd` + `.uid` | Narrow change | S02 — Merge recipes from actual active model provider definitions through an optional argument; retain all builtin and legacy callers. |
| M03-F016 | `addons/structures/native/prefab_transaction.hpp` | Change | S02 — Add native aggregate-cost operation over material totals and distinct attachment definitions, checked int64 accumulation and existing inventory bounds; leave placement/journals intact. |
| M03-F017 | `addons/structures/native/prefab_transaction.cpp` | Change | S02 — Add native aggregate-cost operation over material totals and distinct attachment definitions, checked int64 accumulation and existing inventory bounds; leave placement/journals intact. |
| M03-F018 | `addons/structures/bin/structures.windows.template_debug.x86_64.dll` | Regenerate | S02 — Paired source-identified structures binaries only after native changes. |
| M03-F019 | `addons/structures/bin/structures.windows.template_release.x86_64.dll` | Regenerate | S02 — Paired source-identified structures binaries only after native changes. |
| M03-F020 | `addons/player_runtime/package_panel.gd` + `.uid` | Conditional change | S04 — Optional exported-file handoff/select_file convenience; all install/disable/remove actions stay on the existing service. |
| M03-F021 | `addons/tf_runtime/engine/package_manifest.gd` + `.uid` | Reuse | S00-S07 — Reuse existing canonical discovery, manifests, trust, dependency transactions, prepared resources, removal ownership and opaque save retention. No M03 parallel installer/serializer/API list. |
| M03-F022 | `addons/tf_runtime/engine/package_host.gd` + `.uid` | Reuse | S00-S07 — Reuse existing canonical discovery, manifests, trust, dependency transactions, prepared resources, removal ownership and opaque save retention. No M03 parallel installer/serializer/API list. |
| M03-F023 | `addons/tf_runtime/engine/package_archive.gd` + `.uid` | Reuse | S00-S07 — Reuse existing canonical discovery, manifests, trust, dependency transactions, prepared resources, removal ownership and opaque save retention. No M03 parallel installer/serializer/API list. |
| M03-F024 | `addons/tf_runtime/engine/package_download.gd` + `.uid` | Reuse | S00-S07 — Reuse existing canonical discovery, manifests, trust, dependency transactions, prepared resources, removal ownership and opaque save retention. No M03 parallel installer/serializer/API list. |
| M03-F025 | `addons/tf_runtime/engine/save_store.gd` + `.uid` | Reuse | S00-S07 — Reuse existing canonical discovery, manifests, trust, dependency transactions, prepared resources, removal ownership and opaque save retention. No M03 parallel installer/serializer/API list. |
| M03-F026 | `addons/tf_runtime/engine/world_context.gd` + `.uid` | Reuse | S00-S07 — Reuse existing canonical discovery, manifests, trust, dependency transactions, prepared resources, removal ownership and opaque save retention. No M03 parallel installer/serializer/API list. |
| M03-F027 | `addons/tf_runtime/api/package_context.gd` + `.uid` | Reuse | S00-S07 — Reuse existing canonical discovery, manifests, trust, dependency transactions, prepared resources, removal ownership and opaque save retention. No M03 parallel installer/serializer/API list. |
| M03-F028 | `addons/tf_runtime/api/command.gd` + `.uid` | Reuse | S00-S07 — Reuse existing canonical discovery, manifests, trust, dependency transactions, prepared resources, removal ownership and opaque save retention. No M03 parallel installer/serializer/API list. |
| M03-F029 | `addons/tf_runtime/api/state_provider.gd` + `.uid` | Reuse | S00-S07 — Reuse existing canonical discovery, manifests, trust, dependency transactions, prepared resources, removal ownership and opaque save retention. No M03 parallel installer/serializer/API list. |
| M03-F030 | `addons/structures/structures_world.gd` + `.uid` | Reuse | S01-S06 — Reuse existing native geometry/metadata, all_model_collections, legacy codecs and static batch ownership; no per-building save format, block traversal or per-instance GDScript ticks. |
| M03-F031 | `addons/structures/model_tool.gd` + `.uid` | Reuse | S01-S06 — Reuse existing native geometry/metadata, all_model_collections, legacy codecs and static batch ownership; no per-building save format, block traversal or per-instance GDScript ticks. |
| M03-F032 | `addons/structures/pack_registry.gd` + `.uid` | Reuse | S01-S06 — Reuse existing native geometry/metadata, all_model_collections, legacy codecs and static batch ownership; no per-building save format, block traversal or per-instance GDScript ticks. |
| M03-F033 | `addons/structures/native/authoring_document.hpp` | Reuse | S01-S06 — Reuse existing native geometry/metadata, all_model_collections, legacy codecs and static batch ownership; no per-building save format, block traversal or per-instance GDScript ticks. |
| M03-F034 | `addons/structures/native/authoring_document.cpp` | Reuse | S01-S06 — Reuse existing native geometry/metadata, all_model_collections, legacy codecs and static batch ownership; no per-building save format, block traversal or per-instance GDScript ticks. |
| M03-F035 | `addons/structures/native/block_prefab.hpp` | Reuse | S01-S06 — Reuse existing native geometry/metadata, all_model_collections, legacy codecs and static batch ownership; no per-building save format, block traversal or per-instance GDScript ticks. |
| M03-F036 | `addons/structures/native/block_prefab.cpp` | Reuse | S01-S06 — Reuse existing native geometry/metadata, all_model_collections, legacy codecs and static batch ownership; no per-building save format, block traversal or per-instance GDScript ticks. |
| M03-F037 | `addons/addon_building_props/module.json` | New | S01/S05 — One small shared live model dependency using the existing model provider; separate identity from exported building pack |
| M03-F038 | `addons/addon_building_props/entry.gd` + `.uid` | New | S01/S05 — One-line original extension of existing tf_content/model_provider.gd |
| M03-F039 | `addons/addon_building_props/models.json` | New | S01/S05 — One namespaced wooden prop with explicit recipe and local mesh path |
| M03-F040 | `addons/addon_building_props/models/wooden_post.tres` | New | S01/S05 — New original primitive mesh with admitted collision boxes; no third-party art |
| M03-F041 | `addons/addon_building_props/CONTENT_ORIGINS.json` | New | S01/S05 — Exact original asset/code authorship, terms, source hashes and generated provenance |
| M03-F042 | `addons/addon_building_props/CC0-1.0.txt` | New | S01/S05 — CC0 dedication for new original prop asset/data |
| M03-F043 | `tests/building_addon_export.gd` + `.uid` | New | S00-S07 — Actor/revision/freeze/rights/dependency/ZIP/fault/cancel and unchanged original source controls |
| M03-F044 | `tests/building_addon_roundtrip.gd` + `.uid` | New | S00-S07 — Complete native identity/pivot/metadata/model-only/source path/alias/conflict and independent-host checks |
| M03-F045 | `tests/building_addon_lifecycle.gd` + `.uid` | New | S00-S07 — Existing installer actual local/loopback HTTP/disable/remove/reinstall and corruption/race/busy/prefs rollback |
| M03-F046 | `tests/building_addon_world.gd` + `.uid` | New | S00-S07 — Ordinary author/export/Addons UI/paid place/save absent/fresh process/reinstall with exact native records |
| M03-F047 | `tests/fixtures/building_pack_source.tres` | New | S00-S07 — New original compact design oracle for the scene authored through normal New scene controls; no hidden source/catalog injection or third-party building copy |
| M03-F048 | `tests/fixtures/building_pack_origins.json` | New | S00-S07 — CC0 fixture data provenance; reference builtin/dependency definitions without copying them |
| M03-F049 | `tests/workshop_variant_world.gd` + `.uid` | Narrow change | S02/S07 — Replace only the documented M02-B02 free-build workaround with newly expected paid furnished-placement proof after recipe repair; retain old evidence. |
| M03-F050 | `tests/fixtures/workshop_backend.gd` + `.uid` | Reuse | S00-S07 — Reuse current fixtures/assertions and existing explicit package_install_root/package_staging_root; M03-specific cases live in new drivers. |
| M03-F051 | `tests/fixtures/workshop_host.gd` + `.uid` | Reuse | S00-S07 — Reuse current fixtures/assertions and existing explicit package_install_root/package_staging_root; M03-specific cases live in new drivers. |
| M03-F052 | `tests/building_authoring.gd` + `.uid` | Reuse | S00-S07 — Reuse current fixtures/assertions and existing explicit package_install_root/package_staging_root; M03-specific cases live in new drivers. |
| M03-F053 | `tests/workshop_prefab_roundtrip.gd` + `.uid` | Reuse | S00-S07 — Reuse current fixtures/assertions and existing explicit package_install_root/package_staging_root; M03-specific cases live in new drivers. |
| M03-F054 | `tests/workshop_variant_input.gd` + `.uid` | Reuse | S00-S07 — Reuse current fixtures/assertions and existing explicit package_install_root/package_staging_root; M03-specific cases live in new drivers. |
| M03-F055 | `tests/workshop_variant_library.gd` + `.uid` | Reuse | S00-S07 — Reuse current fixtures/assertions and existing explicit package_install_root/package_staging_root; M03-specific cases live in new drivers. |
| M03-F056 | `tests/package_download.gd` + `.uid` | Reuse | S00-S07 — Reuse current fixtures/assertions and existing explicit package_install_root/package_staging_root; M03-specific cases live in new drivers. |
| M03-F057 | `tests/prepared_addon_download.gd` + `.uid` | Reuse | S00-S07 — Reuse current fixtures/assertions and existing explicit package_install_root/package_staging_root; M03-specific cases live in new drivers. |
| M03-F058 | `tests/package_lifecycle.gd` + `.uid` | Reuse | S00-S07 — Reuse current fixtures/assertions and existing explicit package_install_root/package_staging_root; M03-specific cases live in new drivers. |
| M03-F059 | `tests/package_save_retention.gd` + `.uid` | Reuse | S00-S07 — Reuse current fixtures/assertions and existing explicit package_install_root/package_staging_root; M03-specific cases live in new drivers. |
| M03-F060 | `tests/addon_loopback.gd` + `.uid` | Reuse | S00-S07 — Reuse current fixtures/assertions and existing explicit package_install_root/package_staging_root; M03-specific cases live in new drivers. |
| M03-F061 | `tools/check_building_addon.py` | New | S00/S07 — Bounded stage launcher with per-step identities, protected hashes, resource/cadence measurements and real producer/absent/reinstall process phases |
| M03-F062 | `tools/check_building_addon_commit.py` | New | S00/S07 — Fail-closed M03 map/stage/source/build/API/UID/evidence/index and original-change audit; do not modify M01/M02 gates |
| M03-F063 | `tools/test_building_addon_gate.py` | New | S00/S07 — Meaningful negative gate cases: unfinished stage, changed source/evidence, user file staged, missing UID, false/nonboolean gate and invalid final tree |
| M03-F064 | `tools/addon_package.py` | Preserve/Reuse | S00-S07 — Preserve existing package preparation/parser/reference/history/configuration; share intake policy and test payload interoperability without widening old packaging scope. |
| M03-F065 | `tools/test_addon_package.py` | Preserve/Reuse | S00-S07 — Preserve existing package preparation/parser/reference/history/configuration; share intake policy and test payload interoperability without widening old packaging scope. |
| M03-F066 | `tools/validate_package.py` | Preserve/Reuse | S00-S07 — Preserve existing package preparation/parser/reference/history/configuration; share intake policy and test payload interoperability without widening old packaging scope. |
| M03-F067 | `tools/generate_api_reference.py` | Preserve/Reuse | S00-S07 — Preserve existing package preparation/parser/reference/history/configuration; share intake policy and test payload interoperability without widening old packaging scope. |
| M03-F068 | `tools/generate_api_reference.gd` + `.uid` | Preserve/Reuse | S00-S07 — Preserve existing package preparation/parser/reference/history/configuration; share intake policy and test payload interoperability without widening old packaging scope. |
| M03-F069 | `tools/test_api_reference.py` | Preserve/Reuse | S00-S07 — Preserve existing package preparation/parser/reference/history/configuration; share intake policy and test payload interoperability without widening old packaging scope. |
| M03-F070 | `tools/check_workshop_commit.py` | Preserve/Reuse | S00-S07 — Preserve existing package preparation/parser/reference/history/configuration; share intake policy and test payload interoperability without widening old packaging scope. |
| M03-F071 | `docs/BUILDING_WORKSHOP_MILESTONE.md` | Preserve/Reuse | S00-S07 — Preserve existing package preparation/parser/reference/history/configuration; share intake policy and test payload interoperability without widening old packaging scope. |
| M03-F072 | `docs/MIGRATION_FILE_MAP.json` | Preserve/Reuse | S00-S07 — Preserve existing package preparation/parser/reference/history/configuration; share intake policy and test payload interoperability without widening old packaging scope. |
| M03-F073 | `project.godot` | Preserve/Reuse | S00-S07 — Preserve existing package preparation/parser/reference/history/configuration; share intake policy and test payload interoperability without widening old packaging scope. |
| M03-F074 | `issues/complex-prefab-paid-costs/README.md` | Conditional documentation | S02/S07 — Update M02-B02 only after original furnished paid path is repaired and proven; preserve original context view and add honest after evidence/limits. |
| M03-F075 | `issues/complex-prefab-paid-costs/images/manifest.json` | Conditional documentation | S02/S07 — Update M02-B02 only after original furnished paid path is repaired and proven; preserve original context view and add honest after evidence/limits. |
| M03-F076 | `issues/README.md` | Conditional documentation | S02/S07 — Update M02-B02 only after original furnished paid path is repaired and proven; preserve original context view and add honest after evidence/limits. |
| M03-F077 | `docs/BUILDING_ADDON_MILESTONE.md` | Planning now; track execution later | S00-S07 — Authoritative M03 plan/map/stage regression status; distinguish planning validation from unrun implementation checks. |
| M03-F078 | `docs/BUILDING_ADDON_FILE_MAP.json` | Planning now; track execution later | S00-S07 — Authoritative M03 plan/map/stage regression status; distinguish planning validation from unrun implementation checks. |
| M03-F079 | `docs/ADDON_MIGRATION_TRACKER.md` | Planning now; track execution later | S00-S07 — Authoritative M03 plan/map/stage regression status; distinguish planning validation from unrun implementation checks. |
| M03-F080 | `docs/WORLD_FOUNDATION_STATUS.md` | Planning now; track execution later | S00-S07 — Authoritative M03 plan/map/stage regression status; distinguish planning validation from unrun implementation checks. |
| M03-F081 | `docs/MIGRATION_REQUIREMENTS.json` | Planning now; track execution later | S00-S07 — Authoritative M03 plan/map/stage regression status; distinguish planning validation from unrun implementation checks. |

### Generated package/output layout

```text
<new chosen export destination>/
  addon_building_pack/
    module.json             # generated identity, version, dependencies
    entry.gd                # generated one-line shared-provider extension
    buildings.json          # generated resource index and content fingerprints
    buildings/<id>.res      # complete native saved definitions
    CONTENT_ORIGINS.json
    README.md
    <applicable license notices>
  addon_building_pack.zip
  addon_building_pack.sha256
```

The exported folder is directly shareable under a compatible Godot project's
`addons/`; its manifest/base/native dependencies are still required. Installed
copies use the existing receipt-owned `<prefix>_<archive-digest>` folder under
writable `user://addons`, presented alongside bundled/source packages. No
separate modules folder or per-pack engine edits are introduced. A source folder
in the project is user-owned and is disabled rather than deleted by the installer.

## Preservation, evidence and commit boundary

Planning verifies the original twelve dirty files and the existing 6,222-file
protected save/library/settings snapshot; no game/editor/install/export is
launched. Execution S00 must establish a fresh before identity in case the user
has continued playing or editing. Never restore an older baseline over newer work.
Preserve all source resources and UIDs, personal library, preferences and saves.

Reuse the main checkout and one existing owned mutable world fixture by hash;
constrain all library/addon/staging/output roots explicitly. No branch/worktree,
full export, new generated world or full source copy for a test label. Admission
must precede captures/builds/output allocation under normal current limits.
Read the actual admission result before starting; archive pressure was already
material in M02. Losslessly retain exact receipt-owned evidence; keep two ordinary
ready outputs per family. No eviction of saves/pins/regression evidence, silent
budget increase or reuse of historical temporary allowances.

Required final evidence includes full native definition and placed-record hashes,
ordinary author/export/Addons/paid-placement images reviewed for their scope,
real interrupted-publication recovery, fresh absent/reinstall processes, measured
costs/resources, current automatic API/reference, all managed scripts, paired
native signatures, original/UID/provenance checks and a fail-closed exact candidate.
One focused M03 implementation commit follows only after all required scoped
comparisons pass. No automatic push. This planning document is not authorization
to implement or a claim that export/install of building packs already works.

### Concurrent workspace changes observed during planning

Walking/performance tests and retention tools were updated concurrently, including
`tests/water_player_world.gd` and `tools/run_godot_check.py` from the original
working set. This planning task does not restore or stage those edits. Its owned
Git changes are restricted to the five planning documents. The planning receipt
records the earlier and final identities separately; S00 must pin the latest
worktree and protected data instead of asserting that an old dirty-file snapshot
is still current. Historical M01/M02 source-bound candidate gates keep their old
receipts; M03's new gate will qualify M03 sources. Do not change an old gate or
its evidence to make it accept later, intentionally changed code.

Current action: **Reviewable M03 plan only. S00–S07 remain Planned.**
