# M05 — Author, edit and place addon buildings across host and client

## M05 complete — shared building authoring and Construction (2026-12-03)

**M05 S00–S07 is complete for the bounded building-collaboration slice.** This
record belongs to the single implementation commit; it is not a whole-game or
production-release claim. The137-row file map records every change, preserved
file, generated UID and the publication driver folded into existing proofs.

The ordinary Authoring/Construction path opens an existing prefab, edits native
blocks/models and history, saves a host variant and places it with one host debit.
Clients keep separate native projections/material views; personal saves and
libraries remain separately owned. Mutable-to-client handoff checkpoints before
reopening with immutable read-only ownership; failed post-shutdown handoff returns
to the world browser. Normal invite controls support readmission at peer capacity.

The final frozen batch passes **417 assertions**: native authoring31, paid/site63,
session/UI133, ownership24, optional-model lifecycle23, actual installed-pack
process/restart71 and cost72. Two rendered full workspaces and a headless authority
use the same verified exported building ZIP. The host is forcibly terminated after
checkpoint publication; both original clients survive and the fresh authority
restores exact native IDs, transforms, outcomes and paid inventory. Lost receipts
recover the original ticket; a new epoch never automatically replays old edits.
`reports/shared_building/s07_frozen_candidate/20261203T211402Z/run.json`.

Additional final controls:59 actual-island/workshop/preview assertions;2231 original
and affected component assertions;633 transport assertions plus the original56
restart assertions with explicit observer-initialization ordering;13 original disk
drop/reload assertions;19 Python guard/compiler units. All1828 managed scripts
compile; automatic reflection/reference identity and all16 debug/release native
signatures are current. Startup index and Godot UID companions are verified.

Five alternating primed10000-edit pairs pass the unchanged local CPU/memory gate:
median CPU ratio **0.9783**, median sampled private delta0;
no extra idle socket/poll/job. Earlier2000-edit/ramp and unprimed10000-edit failures
remain retained. Connected authoring/placement observations are recorded separately,
including complete callback/deferred work; they do not qualify61 FPS, WAN or100
players. No synthetic pre-implementation M05 connected baseline is invented.

Unrelated failures remain visible. The original shoreline control produces the
same10 failure labels with this addon active and disabled on the pinned fixture,
including target/placement/contact/waterline assertions. Original direct-placement
camera fixtures also fail. Their source/thresholds stay unchanged; neither these
nor the unavailable old mutable M02/M03 fixtures are called passed. The previous
ungated restart54/56 result and earlier exporter CPU failure are retained; the
current unchanged exporter passes60 assertions and its original50ms/1s limits.

All current **4579 protected entries**, including the4265 members of the one
authorized `Island_1703_720fdf74`, remain byte-for-byte unchanged. The earlier5943
missing entries remain recorded; this new island did not recover them. No extra
playable world/copy, subagent, quota increase or unrelated gameplay repair is used.

Still separate from M05: broader world/terrain identity and replication, movement,
interest/scheduling, authentication and representative frame/latency budgets.
Long-lived shared sessions also need an explicitly safe outcome-retirement policy
before lifting the32-ticket bound. Return when the next bounded networking domain
is approved; retain exact native equivalence, old-epoch refusal and save ownership.
Detailed evidence/dispositions: [M05 contract](SHARED_BUILDING_MILESTONE.md) and
[file-by-file tracker](SHARED_BUILDING_FILE_MAP.json).

## Authorized fixture exception (2026-12-03)

The maintainer directed: **just generate the new island one** after the prior
world roots were found absent. Generate one ordinary inhabited-island world and
reuse its exact native/data identity for M05. This replaces the original
no-new-world restriction only for this single fixture creation; all normal
storage admission, preservation, retention and stage checks still apply.
The missing prior inventory remains recorded; a new fixture is not recovery of
those saved bytes. No generation algorithm or unrelated game defect is changed.

## Visible result

Through the ordinary in-game Authoring and Construction controls, a host starts
one shared building session and admits a builder. Both processes open the same
installed addon prefab, see committed block/model edits and history results,
save a named variant, and place it in a bounded shared site. The host validates
the placement and charges its construction inventory once. The client sees the
same committed geometry, object IDs, rotation and material balance. Late joining,
lost responses, restart and addon absence/reinstall retain the authored data.

Required journey: install matching prepared addon → host/admit → open source or
New scene → edit blocks and attached models → undo/redo → save variant → normal
placement preview → request placement → accepted/preparing → placed or refused
→ late join/reconnect → host save/restart → disable/remove → reinstall/reopen.
The preview simulates this proposed journey; it is not running game code.

## Scope decisions

- One authority, at most two localhost peers, one open document, one admitted
  writer at a time, and one bounded resident shared site. The host may hold or
  explicitly transfer the writer grant; a competing writer is refused.
- Reuse the full M02 workspace, not a second simplified editor. Local drafts
  remain separately owned while the workspace is bound to the shared document.
  Joining/leaving never silently overwrites a local dirty draft. Keep normal
  Save/Keep/Discard/Cancel, selection, model tools, pivots and compound history.
- Use one **host-owned construction inventory**, explicitly selected and granted
  by the host. The remote workspace labels its balance as shared/host materials.
  No client supplies an inventory owner, actor identity, recipe or debit amount.
  Other personal inventories and player movement are not replicated by M05.
- The site and construction permission are host granted. Client focus, menus and
  placement ghosts govern local input only. A headless host must validate native
  readiness, protections, occupancy, definitions, revisions and funds without
  requiring a focused HUD. Existing floating-build policy is unchanged; no new
  terrain grading or placement restriction is introduced.
- New optional composition package: `addons/addon_shared_building/`, proposed ID
  `example.shared_building`. It combines existing authoring, content and transport
  providers. Packages remain together under `addons/`; installed packages retain
  their existing writable `user://addons` catalog. Activation alone opens no
  socket and creates no recurring work. New native capabilities ship with a
  matched base build and require restart before live script/content activation.
  Proposed compatible dependency floors are authoring2.1/content2.1/network1.1;
  the map includes authoring/network minor manifests. Native capability admission
  must also pass; a version string alone does not prove availability.
- Host/client controls appear through discovered providers in the ordinary
  Authoring page. No central addon-ID branch or parallel menu/editor is added.
  Standalone workshop and placement retain their original default path.

During execution, keep the new composition manifest unpublished until S04's
functional proofs pass. S01–S03 use an admitted explicit test host with the actual
provider/UI sources; S05 qualifies ordinary project discovery and the full-world
menu journey. Do not expose a half-implemented package to normal startup, add a
permanent manual registration list, or invent a second package directory.

## Source review and actual gaps

| Existing source | Current capability | M05 work |
| --- | --- | --- |
| `tf_authoring/authoring_session.gd` | Full native document, selection, history, variants and placement handoff | Separate local UI ownership from authority; expose pending/result events without duplicating document logic. |
| `tf_authoring/building_workspace.gd` | Calls local methods synchronously and retains a local saved Resource | Bind the same controls to authority-backed results; preserve dirty-close and prevent optimistic mutation/debit. |
| `addon_network_peer/document_replica.gd` | One reflected operation; replays that operation on a native document projection | Reuse/extract bounded transfer plumbing. M05 needs several real operations and committed native state, not paid-request replay. |
| `tf_runtime/engine/command_dispatch.gd` | Actual callable reflection, actor admission, revisions, bounded duplicate receipts | Reuse unchanged. Domain wrappers are allowed where a result currently contains a Resource; their signatures remain source derived. |
| `demo/world.gd` + `construction_inventory.gd` | Native staged placement; acceptance and completion occur at different times | Route shared requests through one authority owner; retain normal preview/site/protection and debit/rollback path. |
| `NativeBlockWorld` / `NativeStaticBatch` patch methods | Bounded native cell/model patches, stable IDs and owner/revision guards | Prove complete candidate validation and coordinated publication; separate restore calls do not prove cross-owner atomicity. |
| `NativeAuthoringDocument` | Compound native history; complete-state capture and validated restore | Export/apply compact committed deltas and authoritative history availability if existing journal primitives do not expose them. |
| Save store, native archives and package installer | Opaque missing-provider retention, verified publication and prepared package install | Reuse existing ownership and native formats. Capture one coherent authority checkpoint. |

The wire already supports packed cell arrays, transforms and AABBs. No new
per-method wire schema is planned. Neither arbitrary Resource/Object decoding nor
peer-supplied scripts, paths or executable installation is permitted.

## Authority and replication contract

1. Resolve sources from the host's actual prefab/model catalogs. Match stable
   package/variant/model IDs, supported versions and native content fingerprints.
   Same ID with different content is unavailable, not a successful match. Native
   transfer bytes carry data only; they cannot load a peer-selected resource path.
2. Register actual domain callables once with the existing dispatcher. Reflection
   continues to generate API discovery/reference and argument definitions. Source
   discovery does not grant remote mutation permission. Queries stay direct/local
   where applicable; no wrapper is added to every engine call.
3. Capture authority epoch, content generation, document revision and stable
   definition identity when an intent is created. Required captured epochs survive
   retries. A new epoch refuses old intents even if a restored revision collides.
   Catalog changes invalidate pending work before any debit or publication.
4. The authority owns open/new, edits, compound changes, history and publication.
   Selection/highlight/camera may be client-local, but transform requests bind an
   explicit authoritative selection/token. Undo availability comes from the host,
   not a client's newly restored empty history. Publish replies contain stable
   IDs/fingerprints, not Resource objects or client-selected filesystem paths.
5. Replicate native committed changes, preserving signed coordinates, pivots,
   attached model IDs/transforms, source relationships and unknown metadata.
   Initial/recovery state uses bounded native snapshots. Ordinary edits do not
   retransmit a complete world or use GDScript cell/object generation loops.
6. Use one exclusive building replication owner on one transport. Do not attach
   competing document/site receivers to the same unlabelled snapshot stream.
   Extract shared bounded transfer machinery for M04/M05 rather than clone it.
   M04's standalone behavior and format remain covered by its unchanged controls.
7. Placement is an asynchronous domain job. A synchronous reflected request
   reserves an immutable ticket or refuses; it does not claim that a building is
   placed. Advance existing native preparation within its budgets. Final commit
   rechecks funds, source generation, world revisions/readiness and protections,
   then uses the existing synchronous debit/publication/rollback boundary.
8. Retried requests return the same ticket/outcome and never start another debit.
   Clients apply the host's committed native block/model records and exact IDs;
   they never run paid placement locally. On invalid/gapped data retain the last
   valid view, mark it unavailable and request a complete resynchronization.
9. Freeze/validate all members before exposing a document/site/inventory result.
   A cell patch succeeding before a model patch fails is not atomic publication.
   S00 must prove existing coordinated primitives or activate the mapped narrow
   native transaction work. All failure/allocation/stale-owner paths preserve the
   prior visible/native state. Native code owns numeric and large-record work.

## Persistence, package changes and recovery

The host is the sole writer of the authoritative draft, variant library, placed
world records, construction inventory and retained placement outcomes. Clients
keep bounded projections and unresolved intents; they do not save authoritative
copies into a personal world/library automatically. Existing local drafts survive.

Use the current save store/provider and NativeWorldArchive publication boundary.
The saved checkpoint must bind building records, inventory and completed tickets;
after restart it restores either the previous complete checkpoint or the new
complete checkpoint, never a charged-but-unplaced combination. A merely accepted
or preparing job is cancelled on recovery without debit. A new authority epoch
always requires new admission and state; unresolved old edits are never replayed
automatically. Recover completed outcomes from saved state before allowing a user
to deliberately create a new request. RAM dispatcher receipts alone are not a
durable placement journal. Physical power-loss durability is not claimed.
If an outcome has expired from the bounded retained window, report unavailable
and resynchronize; never silently execute an old payment request as a new one.

Prepared package install uses the existing Addons UI/installer, hash verification
and user-selected local/loopback HTTP sources. Missing or incompatible content
blocks relevant edits/new placements and keeps native geometry/IDs, unknown
records and drafts. Do not substitute another definition. Removal while a commit
is in progress defers until its publication boundary; pre-commit preparation may
cancel without debit. Reinstalling exact compatible content restores availability
without respawn or duplicate inventory effects. Unrelated packages/local authoring
continue. Removing an essential base native provider is safely refused/deferred.

M03's original-design export/provenance checks remain unchanged. Editing an addon
source does not silently turn it into an original blank scene or bypass rights
checks. Re-exporting inherited designs is outside this milestone.

## Execution and regression gates

M05 is qualified for the scoped slice above; source-bound receipts retain all earlier failed/unavailable controls. Existing M02–M04 evidence is a
baseline, not a result for the new composition. Each stage requires a source-bound
before receipt, its after receipt, protected-data/work comparison and retained
failures before the next stage. No unrelated failure repair or lowered threshold.
Any native input change requires both matched canonical builds before that
stage's after checks; S07 verifies those identities again without gratuitous
rebuilds. All new source files must parse before their caller is exercised.
All new M05-specific checks must pass. An inherited failing control must retain
its failed status and reproduce its before-state labels/scope without new failures;
baseline parity is not reported as that control passing. Unavailable coverage
remains unavailable and cannot substitute for a required M05-specific proof.

| Stage | Planned change | Before | Required after evidence |
| --- | --- | --- | --- |
| S00 | Preserve and freeze the current baseline, codecs, fixtures, authority and costs | Clean/current Git + source/DLL/UID/engine identities; full current data comparison; trace normal UI/placement/save; record existing failures | M04 13-driver controls, M02/M03 selected controls and native patch/history/save controls. Freeze fixture ownership, source limits and performance gates. Resolve G01–G04 below before code. |
| S01 | Optional session/provider and content admission | S00 controls; standalone idle/UI/local draft counts | Ordinary Host/Join/Leave, explicit writer transfer/refusal, same-ID/different-hash refusal, exact local draft retention, idle activation and cleanup. |
| S02 | Full workspace edits over authority | Original complete native/history controls and M04 snapshot/retry controls | Plain/furnished/mine + addon sources; block/model/compound/select/transform/undo/redo; stale/oversize requests; two actual processes converge with metadata/history state preserved. |
| S03 | Authority publication and ordinary catalog/preview | Original library/variant/export/dependency controls | Save named variant on host; stable ID/hash reaches client; normal Construction preview uses the same definition; no unsolicited personal-library write; publication failure keeps prior data. |
| S04 | Host-authoritative staged paid placement and native projection | Original cost/staging/protection/inventory/patch controls | Addon variants in four rotations; accepted ≠ placed; exact one-time debit/IDs/geometry on both peers; duplicate/lost/blocked/insufficient/busy/stale/cancelled requests; no partial client patch or changed unrelated cells. |
| S05 | Ordinary rendered journey and late join | Complete S01–S04 controls + original menu/input/preview baselines | Host and two real clients, one late join: actual Authoring → save → Construction → placement/refusal, exact shared materials; inspect captures; text/menu/G focus and leaving dirty documents unchanged. |
| S06 | Save/restart, package lifecycle, faults and measured costs | Freeze prior full successful source; actual save/provider/installer and five paired local controls | Forced process exit at publication/preparation boundaries, coherent native checkpoint, old epoch refusal, exact absence/reinstall recovery; delay/loss/duplicate/gap/overflow; native/CPU/memory/bytes/queue/visible-latency costs including deferred work. |
| S07 | Final integrated proof and one implementation commit | All prior stages qualified, original failures identified | Current script compile, automatic API/reference, UIDs/provenance, affected paired native fingerprints, full preservation, exact tested Git index/tree and postcommit verification. Updated preview/tracker; no broad release/100-player claim. |

### S00 stop gates — explicit, mapped prerequisites

- **G01: full-workspace projection.** Decide whether current native journal APIs
  provide exact committed deltas/history state. If not, extend the mapped native
  authoring methods; do not simulate undo by replaying a client-local journal.
- **G02: atomic site projection.** Prove existing patch validation/commit covers
  blocks plus all attached model owners. Otherwise implement only the mapped
  prepare/commit transaction over existing codecs. `LocationResetBatch` rollback
  across frames alone does not establish atomic visible network publication.
- **G03: coherent saved outcomes.** Trace the actual host save providers/checkpoint
  and bind inventory + placements + ticket records. If the existing capture owner
  cannot freeze these consistently, make only the mapped save/placement-boundary
  extension. No independent JSON transaction log or second world-save format.
- **G04: admitted fixtures and ceilings.** Pin an existing registered, hash-reused
  fixture; use bounded native/component archives and owned test roots for writes.
  Rendered normal-world inputs remain read-only. No personal save, new generated
  game world, full world copy, source checkout or full export may be allocated.
  If a normal save proof cannot meet these rules, retain the blocker before code.

S00 records the chosen reuse/extension disposition for every conditional file in
the map before S01 begins. A gap requires an explicit map/gate update, not hidden
unmapped implementation. The maintainer authorized direct unpublished source preparation while full gates remain open. No stage is qualified, manifest published or commit made until its required checks pass.

## Bounded work, costs and output lifecycle

- Retain M04: two peers; one pending command per client; 4,096-byte command bodies;
  16,384-byte chunks; 1 MiB per complete snapshot/candidate; 32 changes/128 KiB per
  peer; 30-second transfer expiry and five-second command timeout. Never split an
  oversized atomic edit into separately committed edits just to fit the wire.
- Proposed M05 site ceiling: 64 × 64 × 64 resident cells, 128 attached instances
  across at most16 model definitions, one staged placement,32 terminal ticket
  outcomes/128 KiB, and at most32 required package identities. These are ceilings,
  not population targets. Aggregate transfers fit the existing1MiB limit; reject
  oversize before allocation/mutation. Larger-world streaming is future work.
- Freeze site/definition bytes, source generations, ownership, counters and
  timings at S00. Keep native preparation's existing2,048-cell/16-model/1,000µs
  advance ceilings. The2ms transport admission check is not a hard full-callback
  bound; M04 observed5.099ms. Measure the complete transaction/subscriber/frame.
- At least five valid alternating pairs compare equivalent content. Preserve
  M02's complete warm preview/edit, first-open, placement and journal gates;
  measure disconnected addon absence versus active-idle, plus connected authoring
  and placement separately. Proposed local gate: median CPU ratio≤1.05, no five
  candidate phases all slower by more than15.625ms, median private-memory
  increase≤1MiB, no extra idle pump,
  and unchanged native results. Use the source-bound S00 command/transfer deadlines (5s/30s) and native advance ceilings;
  record complete connected/deferred observations separately. The new paid-site domain
  had no equivalent pre-implementation connected baseline; no before numbers are invented.
  Local comparative CPU/memory thresholds remain unchanged; failures block promotion. Use the
  existing M04 all-five CPU criterion (each candidate phase slower by more than
  15.625ms) alongside the median ratio, not a post-hoc looser test. No FPS,
  universal zero-overhead or perfect-latency inference from this gate.
- Proposed admission forecasts: 512 KiB reports/16 MiB scratch per headless family;
  1 MiB reports/32 MiB scratch for the two-client rendered family (two reviewed JPEGs
  ≤128 KiB each); 512 KiB reports/16 MiB scratch per paired cost family; ≤2 MiB of
  owned native/component archive payload within that scratch. Zero new world bytes.
  Native builds use the existing canonical admitted cache, not isolated copies.
- Every launcher must declare output/ownership and reserve normal limits before
  creation. Reuse unchanged fixtures, keep at most two ordinary ready outputs per
  family and losslessly cold-retain older receipt-owned evidence after exit. Pins,
  user saves, failures and original receipts remain. Admission refusal remains a
  refusal; no silent cap increase. Derived tool preflights must not rebake unrelated
  drops during M05 (the icon-only legacy finding remains separately recorded).

## Coverage and exclusions

Required regressions include the M04 thirteen drivers; complete authoring and
variant/library/pack roundtrips; native block/model patches and staged placement;
inventory rollback and universal/physical/G-input drops; package lifecycle and
opaque state retention; existing shoreline explosions/cache/sound/save controls;
generated startup/API freshness, managed compilation and native fingerprints.
Run the relevant subset before/after each stage and the complete affected matrix
at S07. Match inherited water/input/drop/shutdown failures without fixing them.

The full-world first-attempt placement refusal recorded by M03 remains unexplained;
M05 must record admission/abort reasons on its own placement path, not assume a
successful retry explains that old failure. Disabled GPU/loading experiments from
`878cec05` remain disabled and unqualified. Stable61, cold-load targets, world
quality/user visual acceptance, WAN/authentication, replicated player inventories,
movement/prediction, arbitrary terrain edits, whole-world interest and Linux/100-
player qualification remain separate work. Terrain is host-authoritative/read-only
in this slice; concurrent terrain change invalidates/retries placement safely.

## Tracking and commit rule

The exact paths, baseline hashes, reuse/conditional decisions and regression IDs
are in [SHARED_BUILDING_FILE_MAP.json](SHARED_BUILDING_FILE_MAP.json). No moves,
deletions, new asset imports or changes to licence exceptions are proposed. New
original implementation code would be0BSD; reuse existing admitted assets and
preserve their notices. Godot generates new `.uid` sidecars during implementation.

This planning update may receive its own documentation-only commit. M05 execution was authorized on2026-12-03 and must complete S00–S07 with preserved
failures, then makes one focused implementation commit after all required gates
pass. Planning validation or a simulated preview is never a game-test pass.
