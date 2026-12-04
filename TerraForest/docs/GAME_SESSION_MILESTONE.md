# M06 — Shared game session, world identity and basic player replication

Status: **Complete for bounded M06 scope; implementation recorded by the containing commit.**

Execution baseline: `df7d57ffb9fc492cedaafa1a9c35eb8fe3cea2ff`. Preserve existing changes/saves, no subagents,
validate each stage and make one implementation commit only after required checks
pass. The planning record below remains historical; execution status is in the map.
Planning baseline: `8d07a84e60896e7bdb4de7e5a18d925741d5d392`; runtime source baseline is M05 `a704915d`. That earlier planning checkpoint changed documentation only. Current execution
results and retained limitations are recorded above and in the file map.

The [file-by-file map](GAME_SESSION_FILE_MAP.json) is the execution checklist.
M01–M05 remain committed; M06 results must never be inferred from those proofs.

## The result we want

A headless authority and two clients open the same verified world view. Both
clients see distinct player avatars, walk, sprint, jump, crouch and look around.
The owner responds locally without waiting for the network; the server decides
the physical result; remote views interpolate committed motion. Leaving, late
joining and reconnecting cannot create duplicate players or overwrite local saves.
M05 building authoring joins this same game session without a second socket.

This is a reusable networking foundation with a player integration, not a second
building-specific transport or a claim that the entire game is synchronized.
The listen-host proof has three players: a host player and two remote peers.
The headless proof has two client players and no phantom server player. Both
use the same service/motor path. Native record, interest and scheduling tests
use larger synthetic sets; they do not prove a
100-player dedicated-server capacity or latency target.

## Architectural decisions

1. **One authoritative simulation, one physical integrator per body/process.**
   Reuse `NativePlayerMovement` and extract one explicit motor/input/state boundary
   shared by offline play, server execution and client prediction. Keep the
   existing walking, stairs, crouch, swim, ladder and readiness policies. Camera,
   local input, UI, audio and first-person equipment remain presentation concerns.
   No separate network movement formula, second hidden player or remote AI motor.
2. **Inputs upstream; committed component state downstream.** A client supplies
   bounded movement intent and a sequence, never authoritative position, speed,
   identity, elapsed simulation time, inventory, spawn or world edits. The server
   advances at its fixed cadence and acknowledges consumed input. Prediction
   history and replay are bounded; remote avatars are presentation-only. Initial
   M06 peer bodies do not physically push one another on either side. World
   collision remains active; PvP physics is a later separately qualified domain.
3. **One session/transport owner; several independently budgeted streams.** Keep
   ENet and the existing dispatcher/transfer machinery. Add negotiated session
   streams: reliable control/lifecycle, unreliable input, unreliable latest motion,
   and reliable bulk data. Reserve motion/control credit before admitting bulk
   data into ENet. Do not send movement through M04's one-outstanding-command
   receipt queue, or run two replication owners on its unlabelled document stream.
   Channel separation alone cannot fix a slow callback: queued receive admission,
   preparation, application, collider readiness and deferred render work are all
   measured. G04 below closes the remaining publication-budget question.
4. **Canonical state belongs to components, not networking shadows.** A domain
   provides one replication source/codec binding for a component family. Native
   owners produce and consume their own bounded records; the common layer handles
   identity, sequence/ack, dirty records, lifecycle, interest and budgets. No manual
   player/vehicle/zombie switch in the router; no per-instance network flags,
   mirrored property lists, per-property RPCs or automatic scene-tree scans.
   A tiny second addon source must work without changing the engine/router/player
   code. Binding/ownership policy is declared once at the component boundary.
5. **Reflection discovers contracts; it does not invent semantics.** Continue
   generating API discovery/reference from actual registered methods and native
   codec descriptions. There is no parallel RPC schema/reference to maintain.
   Reflection cannot safely infer privacy, authority, relevance, update frequency
   or how to reconcile physics. Those explicit component policies are essential.
   Durable save formats and fast motion records serve different purposes; reuse
   canonical owner state without serializing whole saves on each tick. The native
   codec is the single layout authority; no duplicate GDScript field-by-field DTO.
6. **Native hot paths, thin scene bridges.** Record packing/validation, histories,
   interpolation, coalescing, interest queries and fan-out operate on native packed
   arrays and stable numeric IDs. GDScript handles lifecycle/UI and bounded batch
   calls. Cache reflection and provider discovery at admission/catalog boundaries.
   Physics/scene APIs stay on their supported thread; data-only work may use workers
   against immutable inputs. Do not build a new UDP stack, physics engine or ECS.
7. **Offline calls stay direct.** One driver binding selects local, authoritative,
   predicted or presentation roles. Existing gameplay code does not test network
   state at every action. An absent/idle addon creates no socket, pump, recurring
   job or serializer. Preserve native ABI defaults, offline saves and current APIs.

### Why this direction

Godot's peer API provides independent channels and transfer modes. Its built-in
property synchronizer requires configured properties and does not synchronize
Resources, RIDs or process-local object IDs. For this project's existing native
batch owners, a shared component-record path is a better fit than converting every
world object into a synchronized Node. This is a project design choice, not a
claim that Godot's synchronizers are universally slow or unsuitable.

Snapshot interpolation handles remote presentation; local prediction uses input
and explicit motion state. Neither requires cross-machine deterministic lockstep.
Jolt/CharacterBody contacts must be qualified, not assumed replayable.

Primary design references (no implementation/assets imported):

- [Godot MultiplayerPeer modes/channels](https://docs.godotengine.org/en/latest/classes/class_multiplayerpeer.html)
- [Godot high-level/mid-level networking](https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html)
- [Godot MultiplayerSynchronizer limitations](https://docs.godotengine.org/en/stable/classes/class_multiplayersynchronizer.html)
- [Glenn Fiedler: input/state and prediction](https://gafferongames.com/post/networked_physics_2004/)
- [Glenn Fiedler: snapshot interpolation](https://gafferongames.com/post/snapshot_interpolation/)

Confirm signatures against the pinned local Godot 4.7 toolchain at S00; `latest`
documentation is not an ABI guarantee. New original code remains 0BSD, assets CC0;
existing notices/provenance remain. No new dependency or asset import is planned.

## World identity and ownership

Separate four identities: persistent world/lineage, verified checkpoint content,
live authority epoch, and entity ID plus spawn generation. A filename, seed,
Godot instance ID, RID, ENet peer ID or terrain cache ID cannot substitute for them.
The current `terrain_backend.snapshot_id` hashes terrain/cache inputs, not the
complete world. Current read-only leases also intentionally exclude a writer.

The proposed world descriptor binds a stable world key, a verified native
checkpoint/sidecar-manifest digest, generator/physics/collision profile, negotiated
component codecs and actual shared-package content fingerprints. Derive these
from existing native owners and manifests, never a manually maintained package or
networkable-member list. Native checkpoint hashing/inspection is cached outside
the hot path; avoid reading an entire large world during every handshake.

For legacy saves without a persistent world key, use a namespaced verified legacy
checkpoint identity without rewriting the save on load/join. A new persistent key
may be recorded only through a normal explicit verified save. Read-only clients
can adopt a verified host identity in memory; conflicting persisted identities or
content fail admission. Identity records use the existing optional/opaque state
envelope; unknown metadata/providers survive older or missing addons.

M06 initially requires an exact prepared checkpoint/collision/content match.
Different or edited worlds get an actionable refusal before player spawn; equal
seeds are insufficient. No automatic world regeneration, save copying, executable
download or arbitrary peer-selected path is permitted. World streaming and
cross-checkpoint catch-up are later domains. A whole-checkpoint match may be more
restrictive than a later public-world/private-player split; do not pretend that
privacy or relevance can be inferred from arbitrary saved fields.

Freeze the verified admission anchor for the authority epoch. Later M05 document
and site revisions travel through their existing bounded authoritative baselines
and collision-readiness fences; a save publication does not silently redefine the
join anchor. Late join starts from the same prepared anchor plus current admitted
domain baselines. Unsupported terrain/world mutations require a new verified
anchor/epoch or remain unavailable. This is not arbitrary world catch-up.

Use a pinned immutable checkpoint-generation view for client/source readers and
one mutable authority writer. Preserve the existing exclusive writer/read-only
API semantics; add an explicit generation-view operation only if required. Pin
all referenced immutable sidecars against publication/GC races. Never relax a lock
without proving old/new complete-generation recovery. G01 is a prerequisite, not
permission to create extra playable worlds or silently turn off saving/caches.

Client join checkpoints any personal mutable world before a fresh session view.
Received player/world data never becomes personal loadout/draft/library state.
Leaving returns through a normal owned reload. Session admission, native source
readiness and received baseline commit must all finish before a body can move.
Test writer/readers on small owned native archives and use the one pinned island
read-only for rendered checks; never test writes against the protected user world.

## Session, movement and publication contract

- Distinguish connection principal, entity handle and scoped domain role. One
  session owns admission; M05 builder roles remain scoped capabilities. Never
  equate a peer/entity number with a saved builder identity. Preserve M05's saved
  format and standalone path; explicit role grants bind a principal to a domain.
- Register sources from live addon providers. Negotiate locally installed codec
  IDs/versions; peer bytes cannot instantiate arbitrary scripts/classes/resources.
  Commands invoke only admitted domain callables. Discovery grants no permission.
- Listening address, port and peer capacity are server-owned configuration,
  defaulting to loopback for qualification. Keep numeric/protocol capacity separate
  from fixture size. LAN/Internet exposure, authentication and capacity claims
  need their own admission and deployment qualification.
- Collect input, simulate once, publish, and present through explicit phases.
  Keep the existing single world clock and AI authority cadence. Do not change
  global physics frequency per peer, or let controller and authority both step a
  body. A server keeps its cadence while unfocused or a client menu is open.
- Default proposed profile:60 Hz physics/input,20 Hz motion. Send recent redundant
  input frames with bounded sequence windows; preserve current held/edge semantics.
  Host supplies timestep and limits. Drop stale/future-invalid input; a missing
  peer never stalls everyone. Brief held-input grace ends in neutral input.
- Use one native motor for local prediction and authoritative execution. Preserve
  explicit crouch, support/grounded, velocity, locomotion and ladder-detach state.
  Restore/requery contacts and readiness before bounded replay. Do not serialize
  local RIDs. Engine frame guards/contact caches are an explicit G03 audit item.
- Acknowledge consumed inputs in snapshots; restore authoritative state and replay
  only the bounded unacknowledged history against a matching collision view. A
  changed/unavailable view invalidates replay and requests a fresh baseline. Never
  teleport through unready geometry to hide a failure. Physical corrections apply
  to the body; bounded visual smoothing acts only on its presentation root.
- Remote motion samples use server tick/time, bounded interpolation and limited
  extrapolation, then an explicit stale state. Reset buffers on spawn, teleport,
  reconnect or epoch change. Do not layer engine physics interpolation over a
  second network interpolation of the same transform.
- Each motion record is independently valid, or refers only to an acknowledged
  baseline. Dirty state remains pending until acknowledged; periodic complete
  refresh prevents a lost final stop packet leaving a player moving forever.
  A late packet cannot respawn a retired entity or overwrite a newer generation.
- Relevance uses native spatial membership and per-peer budgets, with lifecycle
  events, age fairness and latest-state coalescing. No repeated all-peer/all-object
  scene scans. Dense all-visible crowds still require work proportional to visible
  relationships; use measured budgets/LOD rather than claiming impossible scaling.
- M05 binds a domain to the game session and releases its standalone socket path
  while attached. Legacy M04/M05 defaults remain covered unchanged. Bulk native
  state must not starve inputs or become an unlimited reliable queue. Collision
  fences/readiness from actual committed geometry govern dependent player states;
  unrelated ready actors/streams keep progressing while a view catches up.
- M06 provides movement and M05's already-authoritative building domain. NPC AI,
  combat, mining, buckets, vehicles, general inventory/drop transactions and terrain
  edits are not silently client-authoritative. The session's central input/action
  profile makes unreplicated actions unavailable; single-player retains them. No
  per-item droppable whitelist, per-weapon network branch or scene-wide auto-RPC.
- Reconnect within a retained lease resumes one entity; expiry retires it and uses
  a new generation. Restart creates a new authority epoch and requires admission.
  Do not auto-replay old inputs, commands or payments. Persistent accounts, host
  migration, Internet authentication and durable player inventories are excluded.

## Decision gates before implementation

| Gate | Required S00 decision/evidence | If missing |
| --- | --- | --- |
| G01 identity/view | Actual canonical native checkpoint/sidecar identity and safe reader-generation pin while one writer publishes; legacy/read-only no-write proof | Map a narrow archive/view addition; resolve before admission code. No copied world or weakened old lease. |
| G02 scene/clock | Trace input, simulation, readiness, save and presentation ownership; headless host exposes required services without HUD/camera | Extract one shared world/player service boundary. Do not duplicate demo initialization or use a fake HUD as authority. |
| G03 motor/replay | Capture all needed state; establish whether existing CharacterBody/frame guards can safely restore/replay static-world inputs | Add narrow native explicit-step/state support using the same motor, or revise the plan before code. No second solver or silently omitted prediction. |
| G04 QoS/apply | Whole M05 receive/preparation/commit/collider/render cost under simultaneous motion; define and freeze baseline/limits | Activate mapped budgeted native preparation/publication work. Transport channels alone do not close this gate. |
| G05 generic source | Same registry/scheduler accepts a second addon source without engine/player/router changes; actual codec/reference derives from source | Simplify/reuse contracts before adding another generic abstraction or a per-type case list. |
| G06 domain/save | One session principal/role binding, backward-readable M05 state, source/view ownership and restart behavior | Resolve a versioned compatibility adapter before sharing sessions. No silent ID reassignment or overwritten local saves. |

## Stages and regression tracking

Every stage starts with a frozen source/native/UID/fixture/work identity and the
relevant original controls, then repeats the affected slice after its change.
Keep passing and failed evidence with exact hashes. No manifest activation until
the bounded functional gates pass. No unrelated failure repair or new dependency.

| Stage | Work | Before / after evidence |
| --- | --- | --- |
| S00 | Reconcile current baseline, preserve saves/changes, resolve G01–G06, freeze protocol/budgets/tolerances/noise rules | Current M04/M05, movement/readiness/clock/save/input controls; explicit source ownership trace and cost/fixture decisions. No M06 pass yet. |
| S01 | Generic session streams, native identity and immutable views | Original wire/retry/leases before; mismatches, malformed peers, writer/pinned readers, old epoch and bounded routing after. |
| S02 | Shared motor and headless/world service extraction with networking inactive | Capture current real native trajectories before; offline movement, stairs, stance, swim/ladder, focus/menu, saves and CPU equivalence after. |
| S03 | Authority players, lifecycle, stable handles and input ownership | S02 parity; headless+two clients, distinct bodies, speed/input validation, one integration owner, disconnect/expiry and no ghost after. |
| S04 | Local prediction/reconciliation and remote interpolation | Frozen accepted-input traces; delayed/lost/reordered/duplicate input, corrections, sequence wrap, stale views, mode/teleport reset and readiness after. |
| S05 | Ordinary Host/Join/Leave UI, verified world, avatar views, M05 domain and second addon source | Existing normal input/workshop controls; actual source-compatible world/play/late join/reconnect, one socket, protected personal data and addon absence/reinstall after. |
| S06 | Faults, fairness and measured costs | Freeze prior candidate; actual ENet impairment, slow bulk/native publication, source removal, server restart, complete input-to-view traces and synthetic relevance scaling. |
| S07 | Final source-bound matrix, automatic API/UID/native/provenance/preservation and focused commit | Required M06 proofs pass; unrelated failures stay recorded; exact index/tree and postcommit audit. One implementation commit when authorized. |

Execution is authorized. The map records the frozen S00 decisions and acceptance
limits. Candidate native gate proofs remain required before dependent admission
or prediction; a baseline/design disposition is not a new-feature pass.

Rendered functional fixture forecast (2026-12-04): use three normal scenes with
one process rendered at a time; qualify host and client drawing separately.
Serial loading and 8 MiB disk cache per scene preserve the 32 MiB scratch bound.
The initial 6 GiB aggregate launcher forecast could not accommodate the existing
normal scene (observed peak 4.18 GiB) plus two other scenes. The revised functional
forecast is 8 GiB sampled concurrent aggregate private commit, retaining the
repository's 6 GiB per-process ceiling. Earlier stopped attempts remain failed.
Triplicating the UI scene also exceeded that forecast. Functional drawing now
uses the role-appropriate production data/physics host for unrendered peers: one
rendered listen-host with two data clients, then one rendered client against the
dedicated authority and another data client. These complement the headless proof;
they do not claim three simultaneously rendered full UI scenes.
No disk quota, feature acceptance, CPU/memory equivalence or frame-cost threshold
changes. This fixture is not a minimum hardware/capacity qualification.

## Proposed limits and measurable acceptance

These are planning targets to reconcile and freeze at S00 before implementation;
no values are measured M06 results. Do not lower them after seeing a failure.

- Functional profile: one authority/two remote peers; configurable server-owned
  admission limits and numeric IDs, not a two-player wire format. Native synthetic
  tests cover 3/16/64/128+ records and sparse/dense relevance. Larger capacity needs
  representative full-game qualification, not only a raised constant.
- Input history 128 frames/owner, host pending 64/peer, replay at most 8 steps/tick;
  backlog/invalid collision view triggers explicit resync. Start with Float32
  authoritative numeric state matching the pinned ABI. Lossy quantization/deltas
  need declared error/ack bounds and measurements before adoption.
- Motion datagrams at most 1200 bytes including application header; reliable bulk
  chunks independently budgeted (proposed 4 KiB in game mode, legacy 16 KiB unchanged).
  Control command 4 KiB; snapshots 1 MiB/domain; total candidate/outgoing memory capped
  (proposed 4 MiB) with existing 32-change/128 KiB stream limits. No unbounded queues.
- Proposed total bandwidth 128 KiB/s/direction for the small profile, with explicit
  motion/control reservation and bounded bulk credit. Account actual bytes,
  fragmentation, retries and ENet buffering; a configured limit is not a measurement.
- Local prediction responds within the next simulation/presentation opportunity,
  independent of RTT. Measure local input-to-body and input-to-draw; trace authority
  acknowledgment and remote view separately with clock uncertainty reported.
  Proposed test network profiles: RTT 0/50/100 ms, jitter 0/20 ms, loss 0/1/5%, duplicates,
  reorder and three-packet bursts. Initial interpolation 50–150 ms and extrapolation
  at most 50 ms are explicit smoothness/latency tradeoffs, not hidden latency claims.
- Proposed native stream/registry cost for the three-player fixture: p95 ≤ 1 ms,
  p99 ≤ 2 ms, including drain/decode/fan-out/application coordination. Record complete
  physics, subscribers, collider and renderer work separately. Under bulk load,
  movement/control must progress; no giant apply hidden outside the timed interval.
  Added full-frame p99 ≤ 2 ms and added worst stall ≤ 8 ms versus equivalent fixed-input
  local/native control are proposed targets. G04 blocks promotion if unmet.
- At least five alternating equivalent local pairs: median process CPU ratio ≤ 1.05,
  not all five slower by more than 15.625 ms, median private-memory delta ≤ 1 MiB for
  absent versus active-idle; no extra idle pump/job. Motor extraction has its own
  offline parity/cost comparison. Prime the actual complete native path; phase
  CPU must span at least 64 Windows CPU ticks. Freeze control/control noise and
  bounded repeat/inconclusive rules first; retain every failed/inconclusive attempt.
- Player motion/collision tolerances are frozen from original traces before S02.
  No new floor/wall penetration, lost stance, extra integration or save mutation.
  Collision-unavailable tests must stop/refuse safely. Existing failures are not
  silently loosened, repaired or relabelled as passes to close M06.

## Storage, preservation and known limitations

Planning verified 4579 current protected entries and a clean source baseline;
the one pinned `Island_1703_720fdf74` remains the fixture. The earlier 5943 missing
entries remain missing/unrecovered. Current proofs and admission are in
`reports/game_session/planning/`; this planning check runs no game code.

Execution forecasts: 512 KiB reports/16 MiB scratch per headless family; 1 MiB/32 MiB
per ordinary rendered family, at most two JPEGs ≤ 128 KiB; 512 KiB/16 MiB per paired cost family;
at most 2 MiB owned native/component checkpoint payload within scratch. Zero new
playable worlds, full exports, project/source copies or fixture world copies.
The original native terrain-cache/restart control admits32 MiB for its disposable
mesh/cache results and a relocated native archive bounded to2 MiB; it creates no
playable slot. This is a declared control forecast, not an increase to repository
report, scratch, archive or save quotas.
Use normal `development_storage.py` admission, RuntimeSlot/build leases, hash reuse
and two-ready receipt-owned cold retention. Preserve failures, pins and evidence;
no quota increases or save eviction. Native builds use matched canonical pairs.

Retain M05's original ten shoreline failures with/without the addon, legacy direct
placement camera failures, earlier CPU/ramp attempts, ungated restart 54/56 and the
qualified ordered 56/56 result. Existing stable61/loading/shutdown/gameplay and
world-quality limitations remain. Unavailable old mutable fixtures are not passed.
If an affected current failure gains a new label/cause, investigate attribution
before promoting; do not dismiss it merely because that area already has failures.

M06 ends with a small shared playable movement session and reusable infrastructure.
World/terrain streaming, NPC/animal/vehicle/combat/inventory domains, prediction of
dynamic interactions, authentication/NAT/encryption, host migration, rollback combat
and long-lived M05 ticket retirement require explicit later contracts. Each later
domain should supply a component binding and actual authority rules, not another
transport, copied state fields or invasive networking statements throughout gameplay.

## Historical planning validation

This subsection records the planning-only checkpoint. Current execution evidence
and remaining S07 work are tracked above and in the file map; the statements
below describe that earlier checkpoint only.

The planning audit verifies all 149 mapped paths/dispositions, baseline source
hashes, UID companions, six decision gates and twelve regression groups. Both
trackers preserve their previous contents byte-for-byte; the registry preserves
historic milestone proofs and known failures while recording committed M05
`a704915d` separately from planned M06. All six runtime/source tree identities
match M05, and all 4579 protected entries remain unchanged.

Offline preview checks pass 96 M06 journey/stage combinations and 149 file
selections. Existing M05 checks still pass 96 combinations and 137 selections;
M03/M04 interactions and all 23 known-failure records remain available. These
are data/JavaScript interaction checks, not browser-layout or gameplay approval.

Receipt: `reports/game_session/planning/20261203T222150Z/planning_checks.json`.
No M06 runtime, native build, performance or gameplay check has run. S00–S07
remain not started. The planning commit changes documentation only; a future
implementation commit requires authorization and all required checks to pass.

Final capture-adapter forecast: original saved-water selectors admit48MiB scratch
and1MiB report for their existing PNG/telemetry outputs, with zero playable
worlds and receipt-owned lossless cold retention. Category quotas stay unchanged.
The saved-water fixture limitations are recorded in the map, never passed by
changing assertions or hiding failed candidates.
