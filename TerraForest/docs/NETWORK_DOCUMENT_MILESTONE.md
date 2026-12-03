# M04 — Authoritative building document over a real transport

Status: S00–S07 required scoped proofs complete; final589-assertion integration,
script/API/native and preservation gates pass. The containing commit delivers M04.
M03 is committed as `92416def`.
M03 and M04 keep separate implementation commits.
The bounded codec and real native-command delivery are qualified for the stated
localhost slice. Native document replication and same-authority reconnect pass.
Authority restart, package lifecycle, rendered interaction and the frozen warm
local-cost slice now pass. Broader networking and performance remain future work.

## Current checkpoint — 2026-12-03

The paragraphs below retain the original storage-blocked checkpoint as history.
The current integration receipt is
`reports/network_document/s07_qualified/20261203T103106Z/run.json`: all589
assertions pass with strict diagnostics clear, exact tested inputs, no external
working-file revision and full protected-data comparison. Final readiness and
the exact35-path candidate also pass:863 tested inputs, six reused core paths
and6,255 protected entries are unchanged. The containing implementation commit
delivers this scoped M04 milestone.

The user authorized the remaining M04 work, then requested a TerraForest-wide
storage investigation after its fresh S04 baseline was refused before engine
launch: 1.42 GiB free versus 2.01 GiB required, including the unchanged 2 GiB
reserve. Free space subsequently fell further. No M04 runtime code, native
binary or personal save was changed during this attempt, and no new check is
claimed to pass. The last qualified batch remains the 326-check S03 receipt.
Its 852 input identities were inspected: the only difference is the M03 test
launcher's later building-phase addition in `tools/check_building_addon.py`.
This does not constitute a fresh M04 baseline.

Storage recovery is now verified: all 452 saved-world root hashes match and
normal admission passes without limit changes. See [the recovery record](DEVELOPMENT_STORAGE_RECOVERY.md).
The approximately 6.82 GiB reclaimed is a storage result, not a new networking
check pass. Report/archive logical headroom remains tight.

Resume S04: rerun the bounded baseline, then
prove a fresh authority process, rejection of old-epoch pending requests, and
installed-adapter disable/remove/reinstall while native document data remains.
Rendered interaction, impairment/paired costs and final qualification follow.
The storage investigation preserves saves, source, changes and regression
evidence; it does not raise admission limits to make the check run.

## Accepted slice

One headless authority and two separate localhost clients share an existing
native building document. The admitted writer adds/erases blocks through the
existing authoring operation. The observer sees committed changes; its competing
edits are refused by the existing single-writer rule. Duplicate requests have one
effect. Disconnect/reconnect restores exact state and ordered request progress.
Adapter disable/removal retains the document and local authoring capability.

Use the existing command dispatcher, actor admission, native document, state
provider and addon lifecycle. Reflection supplies actual method signatures; it
does not grant remote permission. Initial/recovery snapshots are bounded native
bytes; normal block edits use bounded changes rather than retransmitting the
whole document. No new native renderer or terrain work belongs to M04.

## Execution and regression gates

| Stage | Change | Before | After | Status |
| --- | --- | --- | --- | --- |
| S00 | Preserve current work/saves; freeze inputs and limits | Inspect existing command, authoring, package and persistence ownership | Run unchanged authoring, loopback and package/save controls;184 assertions passed, source inputs and protected saves unchanged | Complete |
| S01 | Bounded wire codec and socket adapter | Existing command validation and S00 controls | Codec23 and real-process33 pass; existing184 controls pass before/after | Complete |
| S02 | Actual document commands | Native edit/owner/revision baseline | Native add/erase, stale/competing input, duplicate/conflicting retry and exact restoration pass | Complete |
| S03 | Initial state and committed changes | Complete native roundtrip/metadata baseline and184 unchanged controls | Real three-process replication/reconnect66 and deterministic packet/native faults20 pass; current codec23, transport33 and unchanged184 controls also pass | Complete for the bounded slice |
| S04 | Recovery and addon lifecycle | Fresh326-assertion baseline; full current protection snapshot | Actual authority process restart56 and installed disable/remove/reinstall40; combined422 pass | Complete |
| S05 | Usable rendered client | S04 integrated422;13 source syntax checks | Two rendered native clients42; writer commit, observer refusal, explicit resync and cleanup; both captures reviewed | Complete for the small proof client |
| S06 | Fault and cost qualification | Frozen fault limits and five paired CPU/memory gates | Real ENet impairment35 and five alternating native cost pairs90; all pass again in final589 integration | Complete for declared conditions |
| S07 | Final qualification and separate commit | Final589 source-bound checks pass; all13 Godot-generated UIDs verified | All1813 scripts compile; automatic API and16 native signatures pass; exact candidate/preservation guard enforced before the focused commit | Complete in containing commit |

Code may be developed and explicitly tested in an inactive addon folder before
M03 closes. Publish its manifest only after M03's commit and the transport checks,
so incomplete networking does not activate in ordinary gameplay or enter M03's
generated package API. This is a temporary development boundary, not a second
package directory or installed-package convention.

## Limits and evidence

Reuse the 4,096-byte command limit and 1 MiB native authoring-document limit.
The first socket implementation is restricted to localhost, two peers and one
pending command per client. Normal bodies are at most 4,096 bytes plus a 24-byte
envelope; snapshot chunks are at most 16,384 bytes. Polling admits at most 32
application packets or 2 ms per callback (the engine's ENet poll is measured
separately, not claimed to obey that callback budget). Connection/response timeout
is five seconds. ENet bandwidth is 128 KiB/s per host direction. These are proof
limits, not a 100-player capacity claim or a bound on all ENet internal memory.
Replication limits, frozen before S03: at most two host snapshots and one client
candidate, each at most1MiB; one unacknowledged chunk per peer, chunks at most16KiB
including their four-byte offset. Snapshot transfer expires after30seconds.
Changes queued during a snapshot are bounded to32 messages/128KiB per peer;
overflow discards that transfer and schedules a fresh snapshot, not document data.
Revision and transfer IDs fit unsigned32bits. Native state is validated and
published only after complete length/hash verification. Stale transfers are
ignored; unexpected gaps request resynchronization without applying a partial edit.
Reconnect needs a new explicit host grant and preserves the dispatcher's actor
receipts; a new authority epoch requires a fresh snapshot and rejects old commands.
Decode lengths/types/counts before allocating; never instantiate
Objects from received bytes. The localhost proof uses host-created admission
records and an authoritative actor mapping, not actor identity supplied by a
command. Public Internet authentication remains outside this slice.

Use the main checkout and bounded, receipt-owned scratch roots; no new world,
source checkout, export or personal-save writes. Baseline output admission is
1 MiB reports and 8 MiB scratch. Capture unchanged personal data before/after.
Retain at most two ordinary ready outputs per family using the existing lossless
archive lifecycle. Never raise quotas silently or remove regression evidence.
Runtime tests use the shared reservation; source work continues independently.

Measure at least five valid paired short scenarios when qualifying equivalent
content cost. Report dispatch CPU, bytes, queue depth/oldest age, snapshot cost,
memory and latency under declared conditions. Do not equate localhost results
with WAN, 100-player, complete-game replication or Linux release qualification.
Keep unrelated failures visible without repair.

New original code is 0BSD. Use existing native resources and admitted fixtures;
no new external code or assets are required. Godot generates matching UIDs.
File dispositions and current execution evidence live in
`NETWORK_DOCUMENT_FILE_MAP.json`.

S00 evidence: `reports/network_document/s00_before/20261202T220809Z/run.json`.
Authoring49, loopback32, lifecycle63 and save-retention40 passed with strict
diagnostics clear; protected data and tested inputs match before/after. The two
earlier admission refusals happened before engine launch and remain recorded.

S01/S02 scoped evidence: `s01_wire/20261202T220932Z` passes23 codec assertions;
`s01_transport_cleanup/20261202T221353Z` passes33 assertions in three independent
processes. Actual native edits, competing-owner refusal, duplicate/conflicting
requests, subscriber isolation, exact native restoration and local authoring
after adapter stop pass. Saved data and tested inputs remain unchanged. The first
transport attempt passed33 functional assertions but failed strict shutdown
diagnostics; retain `s01_transport/20261202T221037Z`. The cleanup correction is
within this addon. The unchanged184 authoring/authority/package/save controls also pass after the
step (`s01_after/20261202T221458Z`), with stable inputs and protected data.

Repeated runs may reuse this family's identical protection snapshot with
`--reuse-protection`, after a fresh full comparison. This avoids copying364,558
identical report bytes per run. Source and working-file identities now use exact
compressed manifests. With reused protection, the forecast is64KiB plus16KiB per
selected driver:192KiB for the eight-driver qualification batch, whose complete
evidence uses137,570bytes. Shared storage limits remain unchanged. The S00
protection baseline stays pinned; superseded completed output uses verified
receipt-owned cold retention.

S03/reconnect evidence (2026-12-03):
`reports/network_document/s03_qualified/20261202T224108Z/run.json` passes326
assertions: codec23, transport33, replication/reconnect66, packet/native faults20
and unchanged controls184. Strict diagnostics, input identity, full protected
data comparison and working-file preservation pass. The existing brick cottage
and unknown metadata cross real ENet in42,628-byte native snapshots. Three edits
produce six small changes across two clients; ordinary edits do not retransmit
the document. Corrupt initial snapshots preserve each prior document and recover.
After the writer's actual receipt is dropped, both clients disconnect, the
authority edits while they are absent, and both reconnect to exact current state.
Retry returns the retained original receipt with no second mutation; the next
ordered request succeeds. Native save/restore and transport stop preserve bytes.

The20 deterministic packet tests exercise the production replica and real native
owner with a packet harness: truncation, bounds, offsets, integrity, native
validation, duplicate/gap/stale/old-epoch changes and expiry. They are not a claim
of equivalent network impairment coverage; controlled network delay/reordering,
restart and five paired cost runs remain S04/S06 work. Functional runs may coexist
with an explicitly identified different-project Godot instance; ambiguous
processes and shared native builders still block. No performance qualification is
inferred from these runs.

Retain both failed attempts: `s03_replication/20261202T223637Z` passed65 of66
replication assertions because its test corruption switch also affected new
connections, contrary to its six-snapshot assertion. The switch is corrected;
the assertion is unchanged. `s03_recovery/20261202T223927Z` passed all326 functional
assertions but exceeded its128KiB per-run report estimate by6,346bytes before the
final full save comparison. It remains failed; the corrected192KiB batch above
is the qualification. No storage cap was increased, save removed or unrelated
failure repaired.


S04 fresh checkpoint — 2026-12-03: original protection reuse refused before any
engine launch because 16 empty `.trw.lock` files had been added by storage
maintenance. All original 6,239 protected entries still match; no entry was
changed or removed. A new immutable 6,255-entry protection snapshot is pinned at
`s04_current_protection/20261203T091136Z/protected.json.z`. Its first metadata-only
128 KiB payload estimate refused before publication; the admitted 512 KiB
forecast captured 364,606 compressed bytes under unchanged limits. No personal
data was restored or rewritten. Fresh baseline
`s04_before_current/20261203T091307Z/run.json` passes all 326 assertions.

Explicit caller-captured epochs now bind both adapter and replica submissions.
`network_restart.gd` keeps both clients alive while the first authority process
exits and a new process restores its native archive. The new native revision
intentionally collides with the unresolved old command precondition. Both public
submission boundaries refuse that old intent before ENet sends bytes; fresh
grants, a complete new snapshot and a new-session command work normally. The
first authority's lost response never causes an old cell to be overwritten after
restart. Four-process proof `s04_restart/20261203T091914Z/run.json` passes 56
assertions with strict diagnostics, inputs and full protected-data checks clear.
Installed package lifecycle, rendered clients, impairment/cost and S07 remain.


S04 integrated closure checkpoint — 2026-12-03:
`s04_after_monitor/20261203T093202Z/run.json` passes all 422 assertions: original
326 plus actual authority restart56 and installed-package lifecycle40. Full
protected data, source identities and existing working files match. The earlier
`s04_lifecycle/20261203T092438Z` test-only inferred-type parse error remains
failed. The first combined run `s04_after/20261203T092854Z` stopped when the
M04-owned output-size monitor re-statted a test barrier after its atomic rename;
its preceding142 assertions passed but the run is unqualified. The monitor now
uses Windows directory-entry size metadata, and the complete repeat passes.

S05/S06 source is being prepared after that S04 checkpoint. The optional client
factory uses the actual native preview and reflected mutation identity, binds
intent epochs, retains unresolved edits, shows authoritative refusal and offers
explicit refresh. Its two-client rendered proof is not yet run. Normal admission
for384KiB of bounded image/log reports and8MiB scratch refused at planned report
usage4,295,252,688bytes versus the unchanged4,294,967,296-byte cap. No cap was
raised and no evidence discarded. Source work and admitted parse-only checks
continue independently; rendered qualification is still required.

Frozen S06 controls before measurement: real ENet delivery will lose one command
and one receipt, delay/reorder normal changes by80ms and duplicate those changes.
The test-only queue is bounded to32 messages/128KiB; the scenario expects at most
2 messages/8KiB, drains completely and never exceeds the existing5s timeout.
Production wire/dispatcher/replica logic is unchanged by fault injection. Native
bytes, duplicate suppression, exact convergence, real receive order, queue age,
wire bytes, snapshot size, dispatch time and receipt latency must be recorded.

Five equivalent local native-dispatch pairs alternate addon-absent and
addon-active/idle order over identical existing prefab/metadata inputs. Each
mode warms64 edits, then measures10,000 reflected native edits. The launcher
brackets phases using Windows process CPU and memory counters; wall time and
system load are retained separately. The frozen scoped gate is median CPU ratio
<=1.05, not all five candidate phases slower by more than15.625ms, median private
memory delta<=1MiB, and all exact native bytes and idle node counts unchanged.
This warm local cost proof does not qualify cold startup, connected UI frame
pacing, whole-game FPS, WAN latency or capacity. New transport activation alone
must continue to own no socket or recurring callback.

## S05–S07 integrated qualification — 2026-12-03

Final functional receipt:
`reports/network_document/s07_qualified/20261203T103106Z/run.json`.
All589 assertions pass: unchanged controls184, wire23, transport33,
replication66, packet/native faults20, actual restart56, installed lifecycle40,
rendered clients42, real ENet impairment35 and paired costs90. Strict diagnostics
are clear. Full current protected data, tested inputs and existing working-file
identities match. Both final writer/observer captures were inspected; their
native previews show the same cottage and their controls show commit/refusal.
The small optional client uses event-driven native previews and explicit
retry/discard/refresh. The full local workshop remains the existing owner.

The impairment repeat drops one command and one receipt, delays six changes by
at least80ms, duplicates all six and proves receipt-before-change ordering.
Its queue peaks at two messages/196bytes, oldest age82ms, and drains to zero.
Each client applies exactly three changes and one8,300-byte native snapshot.
Authority wire totals are18,436sent/1,420received bytes. Writer receipt times
are289.357,390.504 and12.460ms, including the deliberate loss/retry intervals.
Authority maximum dispatch is0.716ms; engine poll0.284ms; complete callback5.099ms.
The2ms check limits admission of additional packets; a single native operation,
snapshot or subscriber can overrun it. A hard callback/connected-frame latency
bound is unqualified and requires measured scheduling work in a later scope.

All five alternating local cost pairs pass the frozen gates. Final median CPU
ratio is1.02216 with zero median private-memory increase; the independent strict
S06 repeat is1.00563. Individual pair variance is retained. These results qualify
only the declared warm native-dispatch workload with the addon absent/active-idle;
they do not establish universal zero overhead or an FPS gain.

Earlier failed attempts remain failed: the installed-lifecycle inferred-type
parse error, combined-run atomic-barrier monitor race and first cost run's
transient empty test-barrier JSON diagnostic. Their corrections are confined to
M04 tests/launcher. The original90 cost assertions and thresholds are unchanged.
The strict repeated cost and final integrated run both pass. The first UID helper
called an unsupported `.gd` ResourceSaver UID setter and created no sidecars;
Godot's ResourceUID creation/registration plus FileAccess sidecar publication
then generated and verified all13 matching resource identities. Both receipts
remain under `reports/network_document/s07_uid/`.

Normal rendered admission recovered through verified cold retention of an older
completed unpinned walking run's two logs:3,375,937 ready bytes became15,508 cold
bytes, with exact reconstruction. Final compiler/API retention also required
lossless recompression of512 existing archive chunks, recovering898,040bytes.
Raw content hashes, manifests, sources, saves, pins and limits are unchanged.
See `reports/network_document/archive_recompression_20261203T103555Z/run.json`.
No failed evidence or personal data was evicted to qualify M04.

Unrelated water/input/drop/shutdown failures, stable61 and the30-second cold-load
target remain recorded in the existing trackers; this milestone does not repair
or close them. Next networking work requires its own bounded contract: broader
domain admission, authentication, representative latency/frame scheduling,
interest, movement/prediction and production recovery. No100-player goal blocks
this document preparation slice.

## Final readiness and commit boundary

`reports/network_document/s07_readiness/20261203T104341Z/run.json` passes: all1813 managed GDScripts compile with no errors,
all16 debug/release native source/DLL signatures are current, and automatic API
generation/freshness discovers the addon, captured epoch argument and client
factory from their actual defining sources. API identity: `659dd10c3d1dceac2eb89d461674f3097d6815ae4e748afa70e276d5491d08a9`.
The reference contains378 scripts and115 native classes. No manual method schema or
reference definition was introduced. All13 new script UIDs are generated and
verified. Protected data matches again after readiness. The final candidate gate
must compare tested source identities, all affected reuse paths, UIDs, the exact
Git index and unrelated working-file hashes before creating one focused commit.
The implementation commit containing this record is the M04 delivery; no push is
authorized. Earlier pending checkpoint paragraphs are retained history.
