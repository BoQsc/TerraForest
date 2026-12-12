# M07 — Join the host's world and gather/build together

Status: **Execution authorized; S00 baseline and decision gates in progress.**

Planning baseline: `6dc685ad84b5a97c4f3bfcc8a669f3b36aecd200` (committed M06).
Execution baseline: `077820f0c8f71f1f8daf71daef47b333e8c33764`. Production entry and scoped actual terrain/water replay are implemented; general cooperative gameplay and final qualification remain incomplete. Preserve existing
changes, personal saves, pins and retained evidence. No subagents. The execution
checklist is [COOP_GAMEPLAY_FILE_MAP.json](COOP_GAMEPLAY_FILE_MAP.json); the final
physical-device gate is [COOP_TWO_COMPUTER_VALIDATION.md](COOP_TWO_COMPUTER_VALIDATION.md).
Planning checks are not S00 execution or new gameplay qualification.

## Current execution checkpoint

<!-- M07-REPLAY-CHECKPOINT -->

M07 remains in progress. The maintainer requested committing and pushing current Git so computer B can pull it. This sharing checkpoint does not complete M07 or pass its final gates. Severe admission, full impaired route, final affected/cost checks and actual two-computer acceptance remain open. The earlier checked transfer overlay is superseded; source, saves and original user changes are preserved.

Retained fixes and checks: native required-terrain windows now request their authenticated missing products through the existing bounded priority scheduler without payload reads or a new queue. The original code reproduces166pass/1newfail121840; corrected overlay/scheduler/transfer/cancellation786 strict checks pass122159. Spatial model88 and atomic view/catch-up339 controls retain their scopes. Scene destruction before/during injected walking safely cancels and releases input (7 controls), and actual failed far runs have no freed-scene errors. All16 debug/release signatures were current121948; full1910-script compiler79ce2973 and automatic reflected APIa3fedf3d pass133051. No duplicate manual API definition. Original render-bake14 fidelity controls pass114237 and raw launchers use its ordinary automatic preflight.

Actual current failures: severe123307 reaches terrain7/7+collision9/9 and the writer enters, but observer final admission expires. Severe124536 receives all8 source definitions and reaches ready but its response misses the host deadline. A narrow transfer-return lane retest passes791 native checks but severe125952 still fails with5/8 source entries; the production and added routing-test edits were restored byte exactly, and original783 strict checks pass130619. No routing experiment or larger production deadline is retained.

Impaired384m cases131342 and133310 complete the outward journey but not the full return/shared gameplay/Save sequence. The first stops at the host300s watchdog; the second uses one-time host gameplay phase accounting after real peer admission and still fails the unchanged outer360s limit. Latest22host/142writer/15observer pass lines do not qualify completion. Both runs preserve all7462/catalog/source/work guards and have no script/engine errors. The far hill/vegetation/held-pickaxe frame was inspected; its1FPS HUD is not performance qualification or a diagnosed hardware cause. Production5s admission/120s bootstrap/120s scene, per-leg12s, queues, budgets and source/readiness fences remain unchanged.

Earlier normal384m/shared gameplay371, moderate247, warm save/reconnect343 and strict inland terrain/tree/ground+water replay105 remain separate scoped proofs. Inland replay is not shoreline acceptance. Source audit corrects prior wording: fault_phase denotes when impairment starts; the fault driver restores the link at the end of gameplay/blackout, not automatically on scene entry. Historical receipts/code identities retain their exact scopes; no universal timing, capacity, performance or device closure is inferred.

Remaining: severe admission and repeated reliability; impaired full outward/return+play+Save within original outer bound; T135/T140/T143/T145/T149/T150 and attributed follow-ups; final affected addon/model/lifecycle/conservation/refund/Save/crash matrix; five matched whole-world cost/fairness/startup/action-view pairs; connected physical-launcher/controller restart/switch; final source/API/native/UID/notices/save/index audit; PC01–PC12. All8 stages still require acceptance. Production defaults stay canonical/full; partial-water/source modes remain explicit test options. Baseline shutdown leaks, shoreline2cm, stable61 and30s loading are recorded without unrelated fixes. All invalid, failed, archived and rejected evidence remains available.

Sharing-checkpoint audit140929 passes:606 mapped paths/88 changed paths/0 unmapped, all16 native signatures current,1910-script compiler/API identities valid, all UIDs and tracker mirrors exact,7462 protected entries unchanged, both user-authored files unchanged and index empty. All34 retained credit notices match. These checks authorize the requested source-sharing checkpoint, not final M07 acceptance.

<!-- M07-REPLAY-CHECKPOINT-END -->

Earlier failed and superseded observations remain in the canonical file map execution notes and exact retained receipts. No partial check authorizes the final commit.

## Playable outcome

Computer A hosts an existing island. Computer B has the same compatible game and
required addons, but no copy of that saved world. B joins through the normal menu,
receives the required world data, and enters when its visible terrain and collision
are ready. Join is available from the world browser before opening or generating
any local world; B must not need a dummy world to reach Multiplayer. Both players
equip tools, mine terrain, gather renewable/depletable
resources, drop and collect items, transfer items through an ordinary chest, and
craft through existing recipes and spend their own materials on normal
construction and published building variants. The existing stone-to-brick recipe
must fund a real paid block; a free grant cannot replace that loop.
They see relevant changes, held tools and action feedback. A late joiner catches
up; leaving restores the client's personal world. Save, host restart and reconnect
restore the host world and each player's own inventory without loss or duplication.

This milestone covers the first cooperative gather/build loop. A subsequent
[listen server extension](MULTIPLAYER_HOST_JOIN.md#driving-zombies-and-item-actions-on-a-listen-server)
adds driver seats, zombie behavior, private reloads and barrel placement.
The [gameplay follow-up](../issues/coop-item-input/README.md#shared-gameplay-follow-up)
also covers PvE, health, respawn, water, map access and the trader. These
checks are separate from the original qualification gates. Full combat,
PvP, animals, other NPCs and new survival and crafting systems remain outside
the original milestone.
Existing water consequences of accepted terrain edits are included. Unsupported
actions remain explicitly unavailable through component policy. Existing offline
versions of those actions must continue working. Do not repair unrelated failures,
redesign settlements, chase stable61 or raise a player limit to close this milestone.

## Committed starting point and gaps

M06 supplies one ENet connection, authoritative movement and prediction, basic
remote avatars, fixed-step ownership, interest/budgeted native component records,
matching prepared-checkpoint admission, retained reconnect, safe Leave, and M05's
shared authoring domain. Its independent beacon source proves addon composition.
All25 planned M06 controls have scoped passing receipts;1863 scripts compile and
16 native profiles were verified. These remain M06 evidence, not M07 passes.

The current Join opens a local pinned save and checks exact checkpoint/content/
physics/codec identity. It does not deliver a missing host world. The player driver
hides the HUD and disables inventory/pickup/combat/actor/vehicle paths. The mining
reward bridge currently attributes edits to one local HUD. M05's placement service
uses a bounded granted site, roles1–3 and a configured inventory; that proof service
must not silently become every player's unrestricted construction authority.
Current inventory/container/drop APIs already own native metadata-preserving
transactions. Reuse those owners and the real gather/build paths.

## Architecture and ownership

1. **One session, several component families.** Extend the existing game session
   with a bounded public-world bootstrap service and an optional prefixed
   `addons/addon_coop_gameplay/` package. Keep all packages together in `addons/`.
   No second socket, second physics integrator, per-object networking node,
   scene-tree polling serializer, new top-level engine or framework migration.
2. **The host owns the world; the client owns a session cache.** Negotiate a pinned
   immutable host generation, recipe/native/content/codec compatibility, public
   component manifest and baseline watermark. Request only missing canonical
   records for the initial collision/view region, then page by interest. Use
   native archive/region readers and native hashing/validation/application, with
   bounded script lifecycle bridges. A seed alone is not a saved world; edits,
   placements, depletion, pickups and water quantities must be represented.
   Legacy monolithic archives need a read-only native adapter, not an in-place
   migration or full mutable archive copy. Do not weaken M06's identity comparison:
   the mounted downloaded view must validate against the negotiated generation.
   A public view has its own versioned manifest digest, bound to world lineage,
   authority epoch and baseline watermark. It cannot equal the raw compound-save
   digest after private sections are removed. Negotiate that explicit view profile
   and validate all of its native records; retain M06's exact prepared-checkpoint
   comparison for its existing mode. Never clear a hash mismatch to admit a client.
   A persistent session owner opens the connection during lobby bootstrap and
   hands that same connection to the prepared scene. No temporary second socket,
   fake scene/HUD or disconnect/reconnect to switch phases. Bound pending bootstrap
   admission separately; do not spawn a player body or start its reconnect lease
   until the required world/collision view is ready. Cancel/timeout releases its
   pins, queues and reserved slot and returns to the original browser/world.
3. **Manifest visibility is explicit, discovered once.** Actual registered owners
   supply their codec/version and replication binding. A component declares public,
   owner-private or authorized-container visibility once. Reflection cannot infer
   privacy or authority. Never send the raw compound save, arbitrary paths,
   backups, player credentials, all personal inventories, or an unknown section by
   default. Optional unknown data remains preserved by its owner, not exposed.
   Required addon code/collision definitions must be installed compatibly; receiving
   world data never authorizes executing downloaded scripts. Automatic executable
   addon installation, asset distribution and a new package manager are excluded.
4. **One gameplay API, local and remote bindings.** Extract the narrow existing
   interaction boundary; offline calls still invoke their native owners directly.
   The session binding submits validated intent through the existing dispatcher.
   Register actual callables and generate API/reference from them and native
   codec descriptions. No duplicate manual RPC/property list, per-item network
   permission flag, player/weapon case list in the transport, or scattered
   `is_server` branches through ordinary gameplay. Authority, reach, cadence,
   rate limits and interest remain explicit component policies.
5. **Persistent player identity is not a peer number.** Bind host-issued, resumable
   credentials to a stable player profile within one world lineage. Store only
   the credential verifier on the host; keep secrets out of logs/manifests.
   Bind the current connection principal to that profile after admission. Inventory,
   tool wear, reward overflow and required existing reward progression belong to
   that profile. Grant starter items once. Never import a client's offline inventory
   or let a client select another profile by supplying an ID. Platform accounts,
   host migration and public Internet authentication/encryption are separate work.
6. **Actions are validated transactions.** The server derives target/reach from
   accepted player state and validates equipment, revisions, ownership, readiness,
   cooldown, recipe and capacity. Clients cannot supply authoritative yield,
   inventory snapshots, transforms, native commands or arbitrary callable names.
   Duplicate/stale/reordered intents cannot debit, reward, harvest or place twice.
   A failed action changes neither owner. Preparation may be asynchronous; its
   final publication revalidates the captured revisions and actor generation.
   Crafting resolves an existing recipe identity on the host and calls its real
   native exchange operation; clients never provide trusted costs or outputs.
7. **Reuse canonical native state.** Inventory/container records keep every item's
   quantity, wear and water volume, including future package items and fallback
   drops. Only the owner receives the private inventory projection. Equipment and
   relevant loose pickups have small public records. The host alone integrates
   physical drops; clients draw received states. Preserve existing64-proxy limits,
   fallback art, authored dimensions, pickup handles and immutable schema history.
8. **World edits include their consequences.** Attribute terrain edit tickets and
   native yield receipts to the initiating profile, not a local HUD/global last
   player. Retain the native overflow inbox. Capture depletion, structural/model
   changes, affected vegetation/cover and resulting water state as a coherent
   committed generation. Respect existing collider/view fences before dependent
   player or pickup motion. Client water meshes are projections, not independent
   quantity simulations. Offline harvesting/terrain algorithms stay canonical.
9. **One coherent save boundary.** Capture world mutations, inventories, pending
   reward/payment state and receipt watermarks at a consistent compound checkpoint.
   Reuse existing revision-checked native transactions. Add a narrow native commit
   primitive only if S00 demonstrates a missing cross-owner atomic boundary; do
   not introduce a general transaction framework speculatively. Distinguish
   accepted, applied and saved acknowledgments. A completed Save is durable;
   unsaved work may roll back to the last coherent checkpoint on a crash, never
   leave only its debit or reward. A restarted authority changes epoch and sends
   a fresh baseline; clients do not automatically replay old mutations/payments.
10. **Construction uses each player's materials.** The cooperative binding uses
    normal catalog recipes and the existing native placement/preparation core.
    Authoring permissions remain distinct. Preserve M05's legacy site/role defaults;
    do not silently charge its shared site inventory, remove its bounds, or create
    a second placement algorithm. Built-in blocks and published addon variants
    must both pass cost, clearance, refund, duplicate and reconnect checks.

## Decisions that S00 must resolve before dependent implementation

| Gate | Required evidence/decision | Blocked work if unresolved |
| --- | --- | --- |
| G01 public bootstrap | Trace real archive/provider families, private sections, legacy reader, immutable generation pin and native missing-record importer | Download/mount and relaxed local-world prerequisites |
| G02 live consistency | Freeze lobby-to-scene connection ownership, deferred body admission, baseline watermark, concurrent-edit catch-up, removals/tombstones, view/collider fences and cache ownership/retirement | Early entry, late join and moving through changed terrain |
| G03 player transactions | Trace current native transfer/reward/payment paths; prove actor attribution, atomic rejection and coherent checkpoint or map the narrow missing primitive | Inventory, drops, gathering and paid placement |
| G04 identity/privacy | Specify stable world/player/connection identities, credential storage, scoped catalog and container disclosure, one-time starter policy | Persistent inventory and reconnect admission |
| G05 terrain/water | Establish usable saved-world shoreline/bucket/barrel fixtures; classify exact existing failures and affected resource/cache/collider paths | Promoting terrain gathering near water |
| G06 ordinary controls | Trace HUD, attack-contact callback, G/drop, E/collect, storage UI, tool wear and Construction; bind supported actions centrally | Re-enabling ordinary HUD/actions |
| G07 budgets/retention | Freeze workload, payload/window/queue limits, fair bulk credit and performance/noise policy; pass normal storage admission on each device | New captures, caches or world transfer |
| G08 physical devices | Record two distinct available computers, compatible build/content, independent userdata/cache, LAN route and operators/evidence procedure | Claiming two-computer acceptance or S07 completion |

An unavailable second computer does not prevent independent implementation, but
cannot be replaced with localhost proof or waived at S07. Gates are planning
decisions now; none is marked as a newly passing runtime test.

## Stages and regression checks

Each stage freezes source/native/UID/fixture identities and preserves existing
work/saves before its change, runs the affected original controls, implements
only mapped work, then repeats the affected slice plus new feature checks.
Failed, incomplete and inconclusive receipts remain visible. A new failure in an
affected path blocks promotion until attributed or corrected; unrelated failures
remain recorded without repair. Map any newly necessary path before editing it.

| Stage | Work | Before / after acceptance |
| --- | --- | --- |
| S00 | Reconcile M06 baseline, ownership trace, G01–G08, old-save fixtures, budgets and device procedure | Original session, inventory/drop/gather/build/archive/input/shoreline controls; freeze exact limitations and policies |
| S01 | Public world offer, bounded native manifest/records, missing-data download, mounted session cache | M06 identity/lease controls; empty-client join, legacy/current archives, corruption/refusal/resume, privacy and save protection |
| S02 | Stable host player profiles and local/remote gameplay binding | Existing inventories/reward inbox/command receipts; two isolated players, private disclosure, reconnect, one-time starters, atomic failure |
| S03 | Equip, G/drag drop, E pickup and ordinary chest transfers | Universal/physical/original-size/input/drop-save controls; contention, bounded host physics, metadata, owner views and exact-once transfers |
| S04 | Pickaxe/hatchet and ground-resource gathering, world consequences and yield ownership | Original gather/mining/harvest/terrain/cache/shoreline controls; simultaneous hits, no double yield, rejected edits, near-water collider/quantity agreement |
| S05 | Normal HUD/tool feedback, existing crafting and paid blocks/published variants | M05 authoring/placement and ordinary Construction/input controls; earned stone-to-brick-to-block, per-player costs, visible held tools/actions, chest use, refund and geometry fences |
| S06 | Cold/late join, moving apart, loss/jitter/duplicates, source withdrawal, save/restart, cost/fairness | Frozen S01–S05 candidate; background bootstrap cannot starve movement/actions, no duplicate durable result, addon item/variant absence/reinstall |
| S07 | Final same-candidate matrix, actual two-computer runs, API/UID/native/notices/source/save/index audit | All required gates pass; two physical devices and retained screenshots/results; one focused implementation commit only after execution is authorized and qualified |

## Required proof families and performance

The file map enumerates R00–R11 original and planned controls. Planned test names
are not files or passing checks yet. Keep original tests' expectations; adapt
only audited fixture I/O/readiness/ownership at the launcher boundary and retain
the original source/driver identities. Old launchers that generate fresh worlds,
write `user://` indirectly or export copies cannot be invoked unchanged merely
because they are called regression tests.

The acceptance workload is a listen host plus a remote player on two computers,
and the same native services under a dedicated data/physics host. Cover empty and
warm client caches, edited regions beyond the initial view, concurrent updates
during baseline, normal and full inventories, contention and source lifecycle.
Use actual ordinary controls and native publication, not only fake transport sinks.

Preserve M06 movement/control reservations. Retain its scoped stream p95≤1ms /
p99≤2ms and added full-frame p99≤2ms / worst stall≤8ms comparison targets against
an equivalent warmed local gather/build workload; include decode, hashing, import,
subscribers, collider and renderer work. Report host/client work and full frame
walls separately. The active-idle/absent five-pair CPU median ratio≤1.05 and
median private-memory delta≤1MiB remain starting targets; freeze control/control
noise and a bounded repeat/inconclusive policy before candidate measurements.

S00 freezes the supported join workload and critical-region bytes, cold/warm
time-to-control and catch-up targets before implementation. Measure them against
the same fixture/local-loading baseline, and record actual wire bytes, retries,
queue peaks and disk/memory residency. Do not promise30s generation or stable61.
M06's128KiB/s small-session setting is not proof of acceptable world delivery;
any separately admitted bulk rate/window must preserve motion/control reserves,
bounded queues and the original profile defaults. No unconditional full-world
download or unlimited reliable backlog before entering play.

Run declared0/50/100ms RTT, jitter0/20ms, loss0/1/5%, duplicates/reorder and
interrupted-transfer cases. Local input/animation feedback need not wait for RTT;
inventory/world authority does. Report client input/body/draw and complete
action-to-committed-view latency with clock uncertainty. A cosmetic effect is
never evidence that the mutation was accepted. No100-player, secure-public-server,
Internet matchmaking or universal performance/capacity claim is in scope.

## Frozen bootstrap workload and policy (execution S00)

Read-only receipt `reports/coop_gameplay/s00_public_products_layout/20261204T204830Z/run.json`
inspects the actual protected island through native owners:8834 products,
39,124,052 bytes total. The256m terrain/building window plus the existing water
owner's complete canonical startup state needs30,366,723 bytes before the public
root/manifest. Nine native codec samples match. Water regions are individually
compressed products; lazy water scene hydration is not claimed. Source enumeration
was253.0ms in one observation, not a frame or join qualification.

Before optional bulk changes: use a64MiB client cache, at most two pending joins,
4MiB/s physical-session bandwidth with a2MiB/s aggregate application target,
64/128KiB peer/global native credit bursts,256KiB application window per pending
peer,64 incoming jobs/256KiB buffered input, and4096-byte data spans. Preserve
legacy128KiB/s bandwidth,12/24KiB bursts, existing frame/queue maxima, lane order
and fast-lane reservations unless the public bootstrap profile is explicitly chosen.
The same physical connection persists through preparation; the new stream has no
player body or document role. Renderer/local-storage work still needs qualification.

Freeze time-to-control targets relative to the matched local read-only startup p95:
+30s clean LAN, +50s at100ms RTT/20ms jitter/5% loss; warm cache +3s. Catch-up p95
adds at most RTT plus two30Hz authority ticks to the equivalent local commit/view
workload. Bootstrap watchdog120s, no verified-progress timeout15s; legacy limits
stay unchanged. Existing stream/frame/idle targets still apply. Use five matched
alternating pairs and one identical repeat for an invalid/noisy pair; inconclusive
blocks promotion. These are unrun gates, not measured promises or permission to
raise budgets. Per-device128MiB work/2MiB report forecasts remain; a local
three-process ensemble may declare192MiB aggregate work before normal admission.

## Preservation, storage and known failures

Planning compares the current protected data with the M06 record:4579 entries,
including the pinned `Island_1703_720fdf74` fixture. Earlier5943 missing entries
remain missing/unrecovered. Never restore an older baseline over current data.
The M06 test-owned9024-byte escape incident and its correction remain retained;
M07 launchers must cover indirect native/worker storage, not just string literals.

Future mutation proofs must mount the protected fixture as an immutable base and
write only admitted receipt-owned overlays/checkpoints/cache/private profiles.
Prove that this storage-root adapter executes the real normal save/reopen paths;
it must not mock durability or disable saves. No full world/project clone, new
generated island, export or personal-save writes are authorized by this plan.
If the existing archive cannot support a valid bounded overlay, revise/map that
fixture prerequisite before execution rather than writing into the protected base.

Planning forecasts128KiB reports and zero scratch/worlds. Future control families
propose512KiB reports/16MiB scratch headless; integrated per-device2MiB reports /
128MiB scratch, including bounded changed-region overlay and session cache, with
zero separately generated worlds. Source/native incremental builds reuse existing
profiles/toolchains and declare exact output prospectively. Two ordinary ready
generations per family; failed evidence/pins remain recoverable through verified
receipt-owned cold retention after exit. Existing report/scratch/archive/compiler/
import/save quotas stay unchanged. These forecasts grant neither storage nor
cleanup permission: every device/run must pass normal admission first.

M06's lamps, parked transforms, water clock/persistence, offscreen focus,
third-person fixtures, outdated API-unit expectation and saved-water fixture limits
are carried forward. The ordinary shoreline run retained9 of10 exact pre-M06
failure labels; water persistence retains three historical failures. These are
not passing terrain/water evidence. G05 must separate invalid fixtures, existing
defects and new regressions. Any failure affecting M07's promised gathering/save/
shoreline behavior blocks that feature's acceptance; do not silently exclude
shorelines or disable the failing cache to make the gate green. Unrelated failures
remain separate. Loading, stable61 and rejected settlement quality stay open.

## Planning completion and later execution

Planning is complete only when mapped paths/dispositions, UID companions,
regression links, preservation/source hashes, tracker/requirements consistency and
preview interactions pass their documentation checks. No runtime claims follow.
No source moves or unconditional removals are planned. Conditional paths require
their named S00 decision before edits. New original code will be0BSD; new original
assets, if separately authorized, requireCC0 provenance. No new dependency or
third-party material is admitted here.

An implementation request must authorize S00–S07 separately. A later implementation
commit requires the actual two-computer evidence and all required affected checks;
an unattended localhost run cannot silently complete that gate.

## Planning verification — 2026-12-04

The documentation audit passes427 mapped paths, eight unstarted stages, eight
decision gates, twelve regression families,110 original-control references and
sixteen planned controls. All six source/native/config trees retain M06's exact
identities; all4579 current protected entries are unchanged. Existing changes,
prior milestone records and the earlier tracker bodies are preserved.

Preview checks pass88 journey/stage combinations,427 file selections and twelve
physical-device case selections, retaining all1215 earlier file records and23
historical failure records. This is data/DOM/interaction verification, not a
browser-layout, gameplay or physical-device pass. No M07 execution is authorized.
Receipt: `reports/coop_gameplay/planning/20261204T175933Z/planning_checks.json`.


## Rejected delivery experiment — historical contract

Status: rejected and removed after actual clean regression and severe failure. Source, matched binaries, original controls and generated API are restored. The following contract is historical evidence; it is not the active implementation plan.

Actual severe123827 misses both original deadlines; warm334 restores correctly. Native water admission is deliberately complete: water_region_store.hpp session_records marks all canonical products critical and unpack_generated_snapshot requires every indexed region. terrain_backend._water_storage_sections expands it before native scene restore. Reflagging products alone would break restore; no water readiness change is proposed. Direct16-channel sample improves only a small observation and does not qualify whole-world routing.

Opt-in NativeSessionTransfer delivery offer profile3 encapsulates the UNCHANGED profile1 canonical NativeSessionWorld manifest and record frames (explicit manifest_profile1). Original sender default1/receiver behavior stays exact. Old receiver rejects unsupported offer3 before data/player admission. Source/session codecs, CAS payload hashes, lineage, cache blobs, save formats and complete water critical readiness are unchanged; no NativeSessionWorld public manifest/API extension. Reserved rejected profile2 is not reused.

Native SessionDatagram helper provides bounded selective fragment ACK/retry and independently ordered native message streams. A native manifest-derived integer key identifies each opaque product; manifest uses key0. Full ordering is retained per product; no global head-of-line delivery queue. Native frame decoding resolves keys once, never a GDScript copy of framing fields. Fixed1024-byte fragments,64 outstanding fragments,200ms retransmission, monotonic injected clock, duplicate/reorder validation, exact parent-message reconstruction. Existing NativeSessionTransfer core still owns request/ACK/commit/hash/cache semantics. Only active outstanding fragments cause worker retry wakes; idle transfer has none.

Original64 input jobs/256KiB input,32 product requests,256KiB native record credit,64MiB cache, bandwidth/queue maxima,120s admission and15s verified-progress timeout remain. Helper has64KiB in-flight payload, one existing64KiB output batch and<=256KiB reconstructed/reordered native frames; <=128KiB fixed per-product counters for16384 keys, measured as active-transfer overhead. These are bounded helper allocations, not an increase to input/credit/storage budgets or an idle/performance pass. Raw lossy overflow drops/counts without publication; reliable legacy overflow remains an error. No new world/source copy/export/media.

One reflected generic DATAGRAM_BULK lane on the existing physical connection. It shares existing total peer/global bulk bounds and comes after control/input/motion reservations; no per-gameplay code. Existing reliable CONTROL/BULK behavior is unchanged. Raw stream ports expose the enum through existing reflected constants; non-stream document domains retain reliable rules. Both endpoints negotiate enough ENet channels; incompatible profile refuses before sending data. Do not copy framing definitions into scripts.

Add optional delivery_profile to NativeSessionTransfer.configure_sender, default1; receiver strictly validates offer3/manifest_profile1 before allocating helper. Shared canonical world owner supplies a private C++ record ordinal lookup, not a reflected duplicate schema. Wrapper feeds exact native frames through SessionDatagram and preserves original core. Worker passes monotonic time only while active, chooses reflected generic DATAGRAM_BULK lane from native state and counts bounded drops. Keep receiver-ready/source-release fence, canonical owner pins/drain and cache handoff. Test-only start_sender can opt into3; public source opt-in occurs only after native originals, fault/resume/lifetime controls and direct/worker actual diagnostics pass.

SessionDatagram queues whole opaque messages with(uint32 key,per-key ordinal), fragments them with nonce,global packet ID,total/offset/payload length and individual fragment ACK ID. TX keeps<=64 unacknowledged fragments and one64KiB message batch. ACKed fragments may release their slot independently of older holes; receiver reconstructs messages inside256KiB and delivers in ordinal order ONLY within that key. Completed per-key counters prevent late duplicates from becoming new messages. Receiver accepts future messages only inside the bounded native window, reserves full message bytes before ACK and never evicts acknowledged data. Wrong nonce/reserved/header/range/duplicate contents refuse; overflow is counted loss with no ACK. Original native frame verifies key/nonce/hash again before parent-state mutation. ACK-only packets are not reliable/in-flight themselves; data retries elicit repeat ACKs. Close clears all volatile state and preserves owned CAS/partial-cache lifecycle.

Original751 transfer/manifest/scheduler/transport/catch-up controls plus affected player/profile/pickup/inventory transport originals before/after; new fake-clock loss/reordering/duplicate/corruption/late-ACK/warm/resume/bounded-input/native-lifetime controls; matched tf_runtime+world_runtime debug/release and all16 signatures; full managed compiler and automatic reflected API; direct/worker actual fault diagnosis; actual clean/moderate/severe cold and warm/late/live/shoreline/save/lifecycle/durability; five matched cost/fairness pairs; all12 physical cases and final7462/source/work/UID/index audits.

Keep only if original correctness/bounds and required actual affected acceptance pass. If this candidate fails, remove its unused production API/policy and restore prior source/binaries while retaining exact failure evidence. No deadline, bandwidth, validation or water-readiness waiver.
