# M02 — Open, edit, save and place a prefab/POI variant

Status: **Planned. Implementation has not started.** Planning baseline:
`fd1cf11c`, 2026-11-30. This document and the conversation preview describe the
intended result; they are not evidence that the game already supports it.
M01 remains committed. M02 implements one usable part of F04; F04's complete
editor program and the other roadmap requirements remain open.

## The finished user journey

1. Open **ESC > Authoring > Scene workshop** and choose **Open prefab / POI**.
   Browse the existing construction catalog or personal library. **Open world
   selection** uses the existing bounded capture selection with attached models.
2. Inspect a detached editable scene: block geometry, attached objects, local
   origin, bounds, materials and preserved metadata. Opening changes neither the
   source asset nor the placed source instance/world.
3. Select, add/remove, move, rotate and duplicate parts. Blocks retain integer
   grid positions and supported quarter-turn orientations; attached models retain
   validated native transforms. Orbit/zoom and immediate preview use the same
   authoritative document as edits and undo/redo.
4. Choose **Save variant**, give it a name, and publish a new personal prefab.
   The original remains intact. The saved variant appears in the normal
   construction catalog and can be reopened in the workshop.
5. Choose **Place variant**, preview its footprint/rotation, and confirm through
   the existing placement path. A rejected or cancelled placement changes no
   world blocks, objects, inventory or saved state.
6. Save and close the world. In a fresh process, reopen it, inspect the placed
   building, reopen the saved variant, edit it and continue authoring. Disable
   and restore the workshop/content addon without losing authored data.

Creating a blank scene remains available. The acceptance journey must work with
normal menus; a test-only button or developer-only route does not qualify it.
“Save variant” means a new reusable definition. This milestone does not overwrite
a built-in prefab or automatically replace every existing world instance.
Switching sources or closing a dirty document must offer Save variant, keep draft
or discard with an explicit choice. Draft/session persistence and a published
library variant are distinct: a world autosave must not silently overwrite an
asset. Each published variant gets a stable identity independent of its display
name and records source package/asset identity and revision for provenance.

## Source coverage and fidelity

| Source/aspect | M02 contract |
| --- | --- |
| Existing `NativeBlockPrefab` | Load a detached copy; preserve block words, materials, transforms, attachment envelope and Resource metadata. Include composed and model-only resources supported by existing native placement. |
| Furnished building | Load the actual catalog result, including attached furniture; do not reopen only the unfurnished base `.tres`. |
| Mine-entrance POI | Load `mine_catalog.gd::entrance()` as the structural POI definition, including its negative local coordinates and attached chest model. |
| Placed world selection | Capture a declared, fully resident volume and model collection snapshot with a revision; do not guess an entire building's ownership from arbitrary nearby blocks. |
| Local coordinates/pivot | Keep an explicit document-to-source transform. Any normalization must preserve exact exported positions, orientation, bounds and placement anchor. No truncation to the current 32-cube workshop. |
| Metadata/dependencies | Retain unknown serializable metadata and stable content references. Refuse an editable import when a structural aspect cannot be represented losslessly. Report missing dependencies before mutation. |
| POI terrain, cave/road generation, actors and live container contents | Separate aspects, not part of the current structural prefab format. Identify them in the source inspector. Keep their source data intact; do not label a structural copy as a complete clone of those systems. No duplication of a live chest's inventory. |

Completion requires the plain cottage, furnished cottage and structural
mine-entrance POI paths. This makes both “prefab” and “POI” concrete. Editing cave
density, changing settlement generation and new actor/spawn authoring remain
separate F04/domain work. Existing attachment definitions still place through
their ordinary world consumers, including the chest model's normal behavior.

Representative sources to pin by hash when execution starts:

- `addons/structures/prefabs/brick_cottage.tres` and its normal furnished catalog
  result (`furniture_catalog.gd` / `house_furnishings.gd`).
- `addons/structures/mine_catalog.gd::entrance()`; its returned native prefab is
  an authored procedural definition, not an arbitrary Godot scene file.
- A model-only and an overhanging-attachment fixture, plus a bounded negative-
  coordinate/more-than-32-cell document to expose the current import limits.
- One explicitly owned world selection in a test fixture. Never alter the user's
  latest world or personal prefab library to generate evidence.

## Current code and the missing work

The committed `authoring_session.gd` owns a `NativeBlockWorld`, block undo/redo and
opaque state. `building_workspace.gd` renders its block snapshot on change, but
only authors coordinates 0–31 and has no open-existing/save-variant/place flow.
It does not yet retain or edit prefab attachments and metadata as one document.

`prefab_library.gd` already captures, reads and verifies new `.res` files, including
attachment envelopes and metadata on write. Its current read/capture admission
requires blocks, so model-only authoring needs explicit admission coverage.
`NativePrefabPlacement` and `construction_inventory.gd` already coordinate block,
model, protection, water and inventory placement. Reuse these consumers.

The planned document owner is a small native composite adapter over existing
block/model stores and journals. It owns source identity, detached working state,
selection and one revision/transaction history for compound edits. It must not
introduce a second world simulation or a second canonical geometry copy in UI
code. Bulk import, transforms, duplicate/erase and atomic undo belong in native
operations; GDScript owns source selection, panels and job coordination.
An initial audit must confirm which journal operations can be reused before
implementing the adapter. Required operation semantics are below; public methods
and the API reference continue to derive from actual definitions/bindings.

Document operations: open/create, select, apply a validated edit, undo/redo,
capture a lossless prefab, capture/restore session state, and request ordinary
placement. Mutations carry the existing actor identity and expected revision.
No-op/retry/stale/foreign-author cases preserve exact state and revision rules.

Existing limits remain admission boundaries: session state 1 MiB, history
2 MiB / 128 steps, personal library 32 assets / 8 MiB per file, existing native
capture/attachment limits. Measure the selected fixtures before implementing.
If a representative source exceeds a limit, stop that stage and record a bounded
design/format decision; do not silently raise quotas, clip content or remove
the required source from acceptance. Freeze CPU/memory/frame thresholds in S00
from existing controls and runtime budgets, before production changes.

## Execution and regression gates

Every stage is **Planned; no fresh M02 checks run**. Each stage must capture its
affected before result, make only the mapped change, repeat the same check with
matching source/engine/native/fixture identities, and record the intentional new
behavior separately. A new failure, partial write, missing component or worsened
cost blocks the next stage. Preserve failed attempts. Do not repair unrelated
K01–K14 failures to obtain a milestone pass.

| Stage | Change / result | Before and after / new acceptance |
| --- | --- | --- |
| S00 — Baseline | Pin current working edits, user save/library identities, fixtures, relevant native builds and budgets. Audit import/history capability. | Run R01–R08 controls below. Record existing failures/skips. Baselines and storage admission must exist before implementation. |
| S01 — Open | Discover catalog/library/world-selection sources, inspect aspects, detach a complete editable document. | R01–R03; native records/attachments/metadata/source hashes unchanged by open/cancel. Unsupported, missing, oversized or nonresident input refuses atomically. |
| S02 — Edit | Native composite document, grid/model selection and one atomic undo/redo history. | R01/R02/R04; edit/undo/redo restores exact full state; pivot/rotation/materials and unaffected parts preserved. Invalid/stale/retried/competing edits do not partially mutate. |
| S03 — Workspace | Add the real open/select/transform/history controls and source inspector. | R01/R06/R08; normal input/focus, picking, orbit/zoom and visible preview match the same document. No idle viewport or per-cell script tick. |
| S04 — Save variant | Public verified library publication; new identity, source/provenance relationship, cache-safe reopen and catalog event. | R02/R03/R07; fresh resource load preserves every supported part; duplicate title/path, full library, unwritable storage, cancellation and interrupted publish leave prior files/catalog intact. |
| S05 — Place | Existing native placement and inventory coordinator consume the saved variant. | R03–R05; all four rotations, model overhang, collision, ordinary inventory cost and rejected/cancelled/stale placement. No private terrain offset, silent terrain grading or bypass of player-building rules. |
| S06 — Persistence/lifecycle | Fresh-process reopen, missing workshop/content and restoration. | R01/R03/R07; source/personal variant and placed native state survive; closed/disabled view, worker and subscriptions retire. A restored document remains editable. |
| S07 — Final proof | One recorded ordinary workflow for cottage, furnished cottage and mine entrance; review images and costs. | R01–R08 cumulative repeat, source/save preservation, automatic API freshness, paired Windows native identities, UIDs/provenance and explicit changed-file audit. Commit implementation only after required comparisons pass. |

| Regression family | Existing controls to capture and repeat | M02-specific additions required |
| --- | --- | --- |
| R01 Authoring/lifecycle/authority | `tests/building_authoring.gd`, `package_lifecycle.gd`, `package_save_retention.gd`, `addon_loopback.gd` | Whole-document open/edit/undo/redo, old session-state compatibility, duplicate/stale/foreign actor commands, busy disable/cancel and missing/reinstall. |
| R02 Prefab fidelity | `prefab_building.gd`, `prefab_composition.gd`, `prefab_model_attachments.gd`, `prefab_envelope.gd`, `prefab_model_only.gd` | No-edit import/export equivalence; negative origin, more-than-32 bounds, metadata and dependencies; block+attachment compound history. |
| R03 Library/catalog | `prefab_library.gd`, `prefab_library_envelope.gd`, `production_building_catalog.gd` | Original unchanged; new variant uses ordinary catalog; missing/corrupt/incomplete/new-schema file refused; duplicate IDs/names and concurrent or interrupted save. |
| R04 Native transactions/history | `prefab_transaction.gd`, `prefab_staged.gd`, `prefab_publication.gd`, `model_admission_history.gd` | Open/edit/save jobs cancel safely; no partial blocks/models, exactly-once events and bounded history bytes. |
| R05 Placement/world | `prefab_clearance.gd`, `prefab_foundation.gd`, `prefab_preview_feedback.gd`, `water_building_admission.gd`, `terrain_block_contract.gd`, `terrain_field_patch.gd`, `terrain_hit_sound.gd` | Saved variant's preview/final collider alignment and rejection rollback; representative dry/slope/shore placement without damaging unrelated terrain. Repeat cache-enabled shoreline explosions/save-reopen on the owned fixture, using the retained terrain repair driver as the reference; inspect for walls/gaps. |
| R06 Input/item policy | `input_surface_regression.gd`, `text_input_focus.gd`, `drop_key_standard.gd`, `universal_item_drop.gd`, `physical_item_drops.gd` | Workshop keyboard focus, delete/duplicate shortcuts and closing controls cannot trigger world attacks/drop actions. Retain the same K13 baseline failures. |
| R07 Save/recovery | `package_save_retention.gd`, `world_persistence.gd`, `prefab_transaction.gd`, existing archive process-interruption controls | Save/reopen document + variant + placement in a fresh process; interrupted variant publication; incompatible/missing package retains bytes; session save cannot publish partial import. Match K05 instead of claiming universal persistence reliability. |
| R08 Rendering/cost/readiness | `building_authoring.gd`, `presentation_packages.gd`, existing rendered UI controls; `tools/check_project_scripts.py`, `tools/test_api_reference.py` and native build signature checks | Inspect the actual three source workflows, picking and rotated placement. Measure open/edit/undo/save latency, frame cadence, peak memory and closed-tool idle work against S00 thresholds. |

Existing `.gd` test names in R01–R08 resolve under `tests/`. The named paths are
test selectors, not authorization to run their raw
scripts against default user storage. Use existing audited launchers with explicit
fixture/output paths. Record each exact launcher and result in S00. Tests which
allocate must receive storage
admission and a receipt-owned lifecycle first. Reuse one hash-pinned fixture
where possible. No blanket full export, source copy, new worktree or save reset.
The recent shoreline reference is
`reports/shore_regression_20261130/integrated_verified/driver.gd` and its result
receipt. The new milestone runner must adapt its fixture/output arguments rather
than write to the original user world or reuse a report folder for new evidence.

## Planned file-by-file changes

Paths below are relative to the project root. **These are proposed touches, not
edits made by this planning milestone.** UID companions accompany changed/new
GDScript resources; Godot generates new identities when implementation begins.

| File(s) | Disposition | Stage / purpose |
| --- | --- | --- |
| `addons/tf_authoring/authoring_session.gd` + `.uid` | Change | S01/S02/S06: detached source, native composite document, revisions, versioned old-state reader and lifecycle. |
| `addons/tf_authoring/building_workspace.gd` + `.uid` | Change | S03: open/inspect/select/transform/save/place UI and event-driven preview. |
| `addons/tf_authoring/prefab_sources.gd` + generated `.uid` | New | S01: small source adapter over actual catalog/library/selection; explicit source capabilities, weak world ownership and cancellation. |
| `addons/structures/native/authoring_document.hpp`, `.cpp` | New | S02: bounded composite native document and transaction history using existing native storage/operations; import/export fidelity. |
| `addons/structures/native/register_types.cpp` | Change | S02: register the real document class; native bindings feed automatic discovery/reference. |
| `addons/structures/native/block_history.cpp`, `static_history.hpp`, `static_history.cpp` | Reuse; change only for missing atomic primitives established in S00 | S02: retain native history ownership; no speculative rewrite. |
| `addons/structures/native/block_prefab.hpp`, `.cpp` | Reuse; narrow change only if fidelity tests expose a missing native primitive | S01/S02: retain current prefab format, geometry/attachment and envelope behavior. |
| `addons/structures/prefab_library.gd` + `.uid` | Change | S04: public verified save-variant entry, complete model-only admission and catalog refresh; preserve previous personal assets and archive behavior. |
| `addons/player_runtime/authoring_panel.gd` + `.uid` | Narrow integration change if required | S03/S06: discovered tool view, source selection/focus and cleanup. |
| `addons/structures/construction_palette.gd` + `.uid` | Change | S04/S05: open selected definition and refresh saved variants through ordinary catalog behavior. |
| `demo/world.gd` + `.uid` | Minimal host bridge | S01/S05: supply current catalog/selection and existing placement request; no package-ID branches or second placement path. |
| `addons/player_runtime/construction_inventory.gd` + `.uid` | Reuse; only change if cancellation/feedback bridge needs it | S05: retain ordinary native transaction/inventory rules. |
| `addons/structures/native/prefab_transaction.hpp`, `.cpp`, `prefab_placement.cpp` | Reuse | S05: staged admission/commit/cancel, bounds and world publication remain the placement authority. |
| `addons/structures/furniture_catalog.gd`, `house_furnishings.gd`, `mine_catalog.gd`, `prefabs/brick_cottage.tres` | Stay; pin as fixtures | Preserve their definitions. Source changes are not a shortcut to make importing pass. |
| `addons/addon_scene_workshop/entry.gd`, `module.json` | Stay unless a demonstrated dependency contract changes | Reuse the independent addon; no new parallel editor addon or native hot-reload promise. |
| `addons/structures/bin/structures.windows.template_debug.x86_64.dll`, `structures.windows.template_release.x86_64.dll` | Regenerate in implementation | Paired source-identified native builds after native edits; no build during planning. |
| `tests/building_authoring.gd` + `.uid` | Extend | Preserve original assertions and add backward-compatible document coverage. |
| `tests/workshop_prefab_roundtrip.gd`, `workshop_variant_library.gd`, `workshop_variant_world.gd`, `workshop_variant_input.gd` + generated `.uid` | New | R01–R08 focused fidelity, fault, fresh-process/UI and normal-world workflow evidence. |
| `tools/check_workshop_variant.py` | New | Explicit read-only sources, owned fixture/library/cache/output paths, admission, before/after hashes, resource measurements and retention. |
| `addons/tf_authoring/README.md`, `addons/addon_scene_workshop/README.md` | Change at final validation | Describe the actual delivered workflow, bounds, failure behavior and examples. |
| Generated API reference | Regenerate automatically in implementation | No duplicated method list; verify that actual new methods/bindings are discovered. |

Nothing is scheduled for removal. Keep compatibility readers, existing fixtures,
old evidence and source assets. Any newly discovered touched file must be added
to this map with its before/after checks before editing it. The canonical migration
file inventory remains historical; M02 stage/file dispositions will be recorded
separately rather than marking all P01–P30 work complete.

## Acceptance, tracking and commit

- All S00–S07 gates pass for the declared source formats and bounded workloads.
  Existing failures stay explicitly matched; unavailable evidence stays open.
- Every source remains byte-identical after open/edit/save/cancel/placement of
  its new variant. The original placed world selection remains unchanged.
- A saved variant reopens with exact canonical geometry, attachments, envelope,
  metadata and source relationship. Saved world instances retain normal identity
  and gameplay behavior; optional package absence retains rather than discards data.
- Preview, collision, world placement and persistence use the same document/
  native asset definitions. Rendering/cost checks are measured and images reviewed;
  engineering success and user visual/usability acceptance are separate outcomes.
- Original user files, worlds, personal library, settings and unrelated deltas
  are hashed/protected. No new or worsened failure or silently increased budget.
- One focused M02 implementation commit follows complete required evidence and
  changed-file/UID/native/provenance audit. No push. A documentation-only planning
  commit does not authorize implementation or qualify a game feature.

Next action after implementation is authorized: **S00 baseline**, with no feature
change until that baseline, source support matrix and measured limits are recorded.
