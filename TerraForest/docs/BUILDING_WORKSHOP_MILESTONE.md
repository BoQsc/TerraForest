# M02 — Open, edit, save and place a prefab/POI variant

Status: **S00–S07 complete for the bounded M02 scope in this implementation commit.**
Execution parent: `78d51088`; planning baseline: `fd1cf11c`. M01 remains committed.
This delivers a scoped part of F04; the complete world-editor program and future
networking/performance roadmap remain open. User visual/usability acceptance is
not claimed by engineering checks.

## Verified result — 2026-12-01

Open ESC > Authoring, choose an existing prefab/structural POI or resident bounded
world selection, edit its detached scene, save a new named variant, and place it
through the ordinary catalog. Native compound history covers blocks and attached
static models with signed local coordinates/pivots, metadata and source identity.
Save/Keep/Discard/Cancel protects dirty edits. Drafts and placed variants restore
in a fresh process; removing/reinstalling the tool or restoring missing content
retains authored bytes. API/reference discovery comes from actual script methods
and native bindings; no duplicate manually maintained definition list was added.

| Acceptance family | Final scoped result |
| --- | --- |
| S01/S02 complete native document, hosted commands, malformed values, lifecycle, library | 283 assertions in six affected drivers; complete source fidelity and newly registered object-definition undo/redo pass. |
| S03 ordinary menu/input/rendering | Final 21 assertions pass for 474-block plain cottage, 474-block / 23-model furnished cottage and 74-block / 1-model mine entrance. All three final captures inspected. |
| S04 verified publication | Library/cap/refusal controls pass; actual killed publication plus a fresh consumer retain all six prior variants. |
| S05 normal edit/save/place | 84 assertions; three variants × four rotations, ordinary transactions, cost/overlap rollback, detached resident selection and compound save. Paid cottage/mine; furnished source uses normal free-build because of existing M02-B02. |
| S06 fresh process | Final 29 assertions pass: exact native blocks, object IDs/transforms, draft/library variants, disable/reactivate, missing-definition refusal and restored editing. |
| S07 cumulative controls | 2,393 passing assertions in 28 native/package/prefab/terrain/item/catalog controls; current affected/native cases additionally checked as above. |
| Shoreline control | 36 strict assertions pass: two shoreline barrels, terrain authority/mesh gaps, normal pickaxe/soil sound, cache writes/hits and exact save/reopen. All six final views inspected. |
| Native document cost with actual 129 registered bounds | 67 assertions; all required open/edit/undo/redo p95 values ≤1 ms (worst measured 0.912 ms). |
| Existing small workshop cost | 50 assertions. Warm complete command + queued mesh CPU p95 **1.057 ms** ≤2.043 ms; cold mesh work 2.285 ms and edit-to-visible 45.034 ms ≤127.690 ms. Idle/frame/RAM/VRAM limits pass. |
| Readiness and identities | 1,770 / 1,770 scripts compile; 16 paired native source/build signatures match; 7 API and 27 historical gate unit tests pass; current automatic reference identity `f75b2cdc7c10`. Seven new Godot-generated UIDs included. |
| Preservation | All 12 original working files and all 6,222 protected files match. No original save, library or setting was reset; normal limits remain unchanged. |

The preview keeps native geometry current synchronously and coalesces mesh bakes
within a frame, with no idle process loop or unused preview physics colliders.
The cost control measures deferred work as well as command calls. First isolated
UI opening still costs **163.825 ms** while preparing rendering resources;
that startup cost is explicit, not a whole-game performance improvement claim.
Earlier misses and rejected driver/fixture/admission attempts remain retained.

Final receipt: `reports/workshop_variant/s07_completion/20261201T061944Z/run.json`. It binds exact current behavioral sources,
builds, scoped results, preserved data and ready/cold evidence identities. An old
receipt unavailable loose is resolved through its adjacent archive manifest or
`run.compressed.json`; cold retention is not missing evidence. The failed initial
consumer and forecast-stopped aggregate wrappers remain failed attempts; only
completed scoped checks and the successful fresh final consumer qualify this commit.

Pre-existing **K05** remains 43/46 with the same three water persistence failures;
**K13** remains 13/15; **M02-B01** remains 20/25. No repair is included for them.
The original furnished-cottage paid recipe exceeds the unchanged 32-row inventory
limit (**[M02-B02](../issues/complex-prefab-paid-costs/README.md)**); no paid-mode fix
is claimed. M02-C01 renderer startup, earlier K01–K14 scopes and broader roadmap
limits remain explicit. This is not a 100-player, Linux-release or universal
stability certification. Live actors/inventories, cave/road terrain authoring,
and the complete editor program remain outside M02.

## Historical execution checkpoints

## S00 execution checkpoint — 2026-11-30 (uncommitted)

**Baseline recorded for the declared scope; pre-existing failures remain.** HEAD
is planning commit `78d51088`. No production feature or native-library change has
been made. S01–S07 remain Planned, and M02 is not ready to commit.

The consolidated receipt is `reports/workshop_variant/s00_complete/20261130T202619Z/run.json`. It pins
source/native identities, exact test drivers, preserved failures, storage
admission, reviewed capture identities and the limits below. Lossless compressed
details and adjacent archive manifests retain the original failed attempts.

| Baseline family | Recorded result |
| --- | --- |
| Focused authoring/package/prefab/history/terrain/item controls | 23 drivers / 2,192 assertions pass. |
| Normal building catalog, presentation addon lifecycle, original-size drops | 87 assertions pass. |
| Rendered workshop, text focus, placement-preview feedback and idle/cost control | 72 assertions pass (29 + 7 + 7 + 29). Preview and workshop captures inspected for their stated control scope. |
| Fresh managed compilation/API/native readiness | 1,763 / 1,763 scripts compile; 7 API-reference tests pass; current automatic reference and 16 native source/build signatures match. |
| K05 compound persistence | Same 43 / 46, with the three prior water restoration/shutdown/ID failures. No fix. |
| K13 G-drop | Same 13 / 15, with the two prior rifle-drop/render failures. No fix. |
| M02-B01 legacy input control | 20 / 25 on the read-only latest save: four tilde/belt assertions fail and the fixed excavation target has no loaded collider. Input cause is not diagnosed here. No source test or product fix; repeat this before-state and add required ordinary-menu workshop input proof. Missing excavation imagery is not terrain visual acceptance. |

All 12 pre-existing working files and the 6,222-file protected snapshot match:
all saved roots, complete latest-world companions, personal prefab library and
settings. Other historical companion trees are not enumerated or modified.
Rendered controls load the existing world read-only, with an owned bounded cache;
the compound persistence test writes only its small owned scratch fixture.

### Source and journal audit

| Required source | Blocks / models | Full variant bytes | Native duplicate p95 | Existing verified publication |
| --- | --- | --- | --- | --- |
| Plain cottage | 474 / 0 | 7,748 | 72 µs | 10.451 ms |
| Furnished cottage | 474 / 23 | 13,196 | 139 µs | 7.644 ms |
| Mine entrance | 74 / 1 | 1,492 | 24 µs | 7.358 ms |

Native duplication and verified publication retain records, attachment transforms,
envelope, Resource name and metadata. The furnished source has all three
`homestead_*` metadata fields; signed local coordinates are present in required
sources. Explicit gap findings: workshop edits/capture still use 0–31, block and
model histories are separate, block-prefab reconfiguration clears attachments,
and the library reader rejects a model-only native prefab. No complete source
editor or composite history has been implemented yet.

### Frozen comparison limits

Keep the current 1 MiB session state, 2 MiB / 128-step history, 32-asset library,
8 MiB library-file and native prefab/attachment limits. Ordinary staged placement
requests 2,048 cells / 16 models / 1,000 µs per advance; this is non-preemptive,
not a hard bound on an individual native call. New representative native document
operations target p95 ≤1 ms; verified publication p95 ≤50 ms.

The existing small-tool control (21 cells, cap60) measures open-idle p95
16.694 ms, closed 16.750 ms and hidden 16.675 ms. It has no document/preview
processing, pending native jobs or revision churn; its viewport retains the
existing one-shot/disabled policy. Warm edit/undo/redo p95 is 1.331–1.634 ms.
**M02-C01:** cold first-cycle stalls of 73.452–102.152 ms remain recorded; no
performance fix is bundled. Compare the same control with ≤2 ms added idle p95,
≤2.043 ms warm cycle p95 and ≤127.690 ms cold maximum (25% timing allowance
over the larger measured CPU observations). Keep the existing 50 ms steady-frame
ceiling and 6 GiB private-commit / 4 GiB dedicated-GPU limits. Cold, warm,
single-operation and whole-frame measurements remain distinct. These bounded
Windows controls do not certify 100-player, whole-world or animal performance.

### Failures, retention and remaining validation

No global storage limit was raised. An initial focused report exceeded its
512 KiB forecast by 7,379 bytes; initial readiness metadata used 202,300 bytes
against 131,072 declared. Both attempts remain retained. The corrected readiness
run reuses exact hash-verified input metadata and fits its admitted 128 KiB.
Initial new-driver indentation/reserved-name errors, a saved-camera fixture
mismatch and an overstrict viewport-mode assertion are preserved separately from
game failures. Corrected drivers preserve original consumer calls/assertions and
the existing one-shot policy. Captures/duplicate manifests/detailed telemetry
retired from ready storage are recoverable through verified ownership manifests.

The committed cache-enabled shoreline explosion/save-reopen result remains a
pinned reference with unchanged terrain/native inputs. S00 did not rerun that
full workflow. Repeat it on an owned fixture when placement integration changes,
before S07 completion; inspect walls/gaps then. Required future M02 workflow,
new-source visuals, fault injection, fresh-process variant/placement persistence
and matching after-checks remain open. No baseline observation counts as a
completed new editor feature or user visual acceptance.

## S01/S02 execution checkpoint (uncommitted)

User reconfirmed execution through S07 and one final commit; S00 is not a stop.
Fresh affected before-controls pass 213 assertions in
`reports/workshop_variant/s01_s02_before/20261130T203446_bf8543/run.json`.
The new native owner uses the existing `NativeBlockPrefab` cell/attachment stores,
one journal of sparse compound deltas (2 MiB / 128 steps), and derived block/model
preview buffers. Existing independent world journals and the legacy blank-workshop
path remain. No UI script owns another canonical geometry/history copy.

Native fidelity/compound tests pass 59 assertions, and the original authoring,
package retention and loopback controls pass 101 more after session integration:
`reports/workshop_variant/s01_s02_session/20261130T210017_47facd/run.json`.
Paired debug/release builds pass. Source flags/unknown value metadata, signed/wide
coordinates, model-only resources, cancellation, checksum/truncation, invalid and
stale edits, exact compound undo/redo and history trimming are covered. Actual
source discovery, hosted authority/lifecycle proof and frozen cost qualification
remain in progress; the furnished-source p95 of 1.569 ms in that run exceeds the
1 ms target and must be corrected and rechecked before closing these stages.

Opening and history share this native dependency, so their implementation is
coordinated; S01 and S02 retain distinct acceptance records. The workspace's two
projection/history-read changes were pulled forward from S03 to keep imported
document bytes and history status compatible. New source methods/bindings remain
the automatic API/reference inputs; no duplicate method schema is maintained.

The original protected manifest was losslessly cold-retained into adjacent
`s00_focused_repeat/20261130T194453_2b4a69/protected.archive.json`, with an exact
existing chunk match. Future checks resolve that immutable evidence directly;
normal storage limits and all original save/source identities remain unchanged.

## S01–S04 qualification checkpoint (uncommitted)

S01/S02 fidelity, hosted reflected commands, compound native history and strict
teardown now pass. The furnished p95 failure above was corrected by caching
reflected storage field names and avoiding repeated internal-state validation;
the frozen 1 ms limit was retained (latest p95: plain 209 µs, furnished 656 µs,
mine 177 µs, wide 61 µs, model-only 74 µs). The earlier failure remains evidence.
See `s01_s02_qualified/20261130T211742_ce2aba/summary.json` and
`s02_hosted_recheck/20261130T212426_a6f622/summary.json` under
`reports/workshop_variant`; adjacent archive manifests retain exact run details.

S03 normal ESC/Authoring controls pass 21 rendered assertions, including all
23 furnished attachments, mine chest, native picking, text focus and dirty-close
choices. Initial clipped layout/input-event warning was rejected and corrected;
`s03_layout_recheck/20261130T213901_67acce/run.json` and inspected captures
record the corrected scope. A later publication-row layout change awaits the
integrated capture. These are engineering/visual inspections, not user approval.

S04 public publication and affected original library/placement controls pass
132 assertions in `s04_publication_recheck/20261130T214816_d235ad/run.json`.
Titles use independent stable IDs; complete metadata/Resource flags/models,
model-only variants, unknown schema, conflicting IDs, quotas, competing writer,
occupied path and unwritable-parent refusal are covered. Publication samples
remain below 50 ms. Fresh-process consumption and actual interrupted-process
publication remain required, as do S05–S07 integrated proofs. The earlier expected
unwritable-folder engine diagnostic was corrected to a clean explicit refusal.

All original working files and protected save/library/settings comparisons
remain unchanged. No normal storage limit was raised. Historical `run.json`
links that have adjacent `details.archive.json`/`summary.json` resolve to exact
cold-retained evidence, not discarded tests. No implementation commit yet.

## S05/S06 and cumulative checkpoint — 2026-12-01 (uncommitted)

The ordinary live workflow passes 84 assertions for plain cottage, furnished
cottage (all 23 models) and mine entrance: edit/undo/redo, save a new definition,
normal catalogue/placement, all four rotations, costs/overlap rollback and a
resident composite world-selection capture. Full compound save passes. Evidence:
`reports/workshop_variant/s05_s06_integration/20261130T221112Z/details.archive.json`.
The decorated paid-mode limitation M02-B02 below remains; normal free-build mode
is used for that source, and paid placement is checked for cottage and mine.

A fresh engine process passes 29 assertions: exact bounded blocks and native
model IDs/transforms for all twelve placements, complete draft and three library
variants, live workshop disable/reactivation, missing-definition refusal and
restored editing. Full composed-view idle cost meets the frozen +2 ms p95 and
50 ms steady-frame limits. Evidence:
`reports/workshop_variant/s05_s06_integration/20261130T223435Z/run.json`.
The proof explicitly visits the saved builds so the normal client owns foreground
paging; previous attempts that sampled unloaded/out-of-focus regions remain
retained, alongside the driver method-name and snapshot-oracle corrections.

Actual interrupted public publication and a fresh consumer pass with all six
prior variants unchanged:
`reports/workshop_variant/s04_process_fault/20261130T220552Z/run.json`.
Cumulative native/authoring/package/prefab/terrain/item/catalogue controls pass
2,393 assertions in 28 drivers across `s07_focused/20261130T221843Z` and
`s07_remaining/20261130T222557Z`. Exact run/check details are cold-retained with
adjacent manifests; no test assertion was removed. The first cumulative report
exceeded its 192 KiB forecast after 21 passing drivers, so the remaining seven
ran separately. Other admission refusals allocated no game output and did not
raise normal limits. Earlier failed output identities and source/save comparisons
remain explicit. Full shoreline/input/cost/compiler/API/native/UID/candidate
closure remains required before committing.

## The finished user journey

S05 newly observed baseline limitation M02-B02: the unchanged decorated cottage
recipe expands to more than the native inventory's 32 item/count rows, so paid
placement returns `invalid_costs` (currently presented as inventory changed).
The original definition and unchanged coordinator reproduce it. Per the user's
instruction, record this without repairing it. The complete furnished variant's
four-rotation workflow uses the normal free-build toggle; plain cottage and mine
retain ordinary paid recipe/rollback proofs. This does not claim paid decorated
placement works. Future paid complex packs require a separately scoped bounded
recipe aggregation change and original/variant paid-placement regression.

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

## S00 code and the original gaps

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

S00 has a **recorded baseline with explicit failures** above; S01–S06 now have scoped proofs and S07 is in progress. Each stage must capture its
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

Paths below record the approved implementation scope. Final actual dispositions
and Godot identities are in the M02 machine tracker. Reused native histories,
source definitions and placement/inventory authorities remain unchanged.

| File(s) | Disposition | Stage / purpose |
| --- | --- | --- |
| `addons/tf_authoring/authoring_session.gd` + `.uid` | Change | S01/S02/S06: detached source, native composite document, revisions, versioned old-state reader and lifecycle. |
| `addons/tf_authoring/building_workspace.gd` + `.uid` | Change | S03: open/inspect/select/transform/save/place UI and event-driven preview. |
| `addons/tf_authoring/prefab_sources.gd` + generated `.uid` | New | S01: small source adapter over actual catalog/library/selection; explicit source capabilities, weak world ownership and cancellation. |
| `addons/tf_runtime/api/command.gd` + `.uid` | Narrow extension | S02: bounded value-only arrays/dictionaries and packed cell records for actual reflected compound-edit arguments; keep 4 KiB command limit, actor/retry/type guards. New hosted test exposes the missing codec; repeat loopback and malformed/cyclic/oversized-value checks. |
| `tests/fixtures/workshop_backend.gd` + generated `.uid` | New | S05/S06: confine the actual host's writable backend/cache to one hash-pinned owned copy of the latest world; no source/world generation copy. |
| `tests/workshop_variant_world.gd` + generated `.uid` | New | S05–S07: normal live edit/save/place, paid native placement, resident selection, fresh-process exact persistence and lifecycle proof on that same owned fixture. |
| `tools/check_workshop_commit.py` | New | S07: fail-closed M02-specific changed-file/stage/evidence/native/UID/protected-index gate; keep M01 historical gate unchanged. |
| `tests/fixtures/workshop_host.gd` + generated `.uid` | New | S01/S02: tiny independent source/model host fixture without nested test-script ownership cycles. Repeat hosted command/lifecycle and strict teardown. |
| `addons/structures/native/authoring_document.hpp`, `.cpp` | New | S02: bounded composite native document and transaction history using existing native storage/operations; import/export fidelity. |
| `addons/structures/native/register_types.cpp` | Change | S02: register the real document class; native bindings feed automatic discovery/reference. |
| `addons/structures/native/block_history.cpp`, `static_history.hpp`, `static_history.cpp` | Reuse; change only for missing atomic primitives established in S00 | S02: retain native history ownership; no speculative rewrite. |
| `addons/structures/native/block_prefab.hpp`, `.cpp` | Reuse; narrow change only if fidelity tests expose a missing native primitive | S01/S02: retain current prefab format, geometry/attachment and envelope behavior. |
| `addons/structures/prefab_library.gd` + `.uid` | Change | S04: public verified save-variant entry, complete model-only admission and catalog refresh; preserve previous personal assets and archive behavior. |
| `addons/player_runtime/session_menu.gd` + `.uid` | Narrow integration change | S03/S06: generic optional close guard for dirty authoring choices; retain ordinary input/menu ownership. R01/R06 before/after and modal focus/close proof. |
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

Current action: **S00–S07 closed for M02.** The final candidate gate and one implementation commit follow the verified receipt above; remaining F04/networking work has separate acceptance.
