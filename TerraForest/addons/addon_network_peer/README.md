# Localhost building-document addon

`example.network_peer` is an optional live package in the ordinary `addons`
directory. Activation registers its entry without opening sockets, creating a
pump or changing local authoring. An explicit owner starts a transport session.
The M04 integrated batch passes589 assertions, including184 unchanged authoring,
authority, package and save controls. This is a bounded networking preparation
slice, not a complete multiplayer game.

`network_peer.gd` carries existing `Command` requests to the existing dispatcher.
The host registers an actual callable, as in `commands.register(document.edit,
document.revision, &"building")`; reflection supplies its name, types and defaults.
This registration grants remote access. General API discovery does not grant
permission to invoke every reflected method remotely.

Activation opens no socket. An owner explicitly calls `start_server(parent, port)`
or `start_client(parent, port, grant)` and owns the adapter until `stop()`. A server
creates one-use grants for admitted actors with `grant(actor)`. The current proof
binds localhost only and permits two peers. A client cannot supply an actor in
its command. Reconnection requires a new host grant with `resume=true`; public
Internet authentication is outside this proof.

The codec checks framing, lengths, nesting, values and counts before allocation;
it never deserializes Objects or loads resources. A normal body is at most 4 KiB
plus a 24-byte envelope. Clients retain one pending command, with at most two
explicit retries, separated by 250 ms, within a five-second timeout. There is no
application command queue. The dispatcher owns duplicate receipts and revision
checks. Poll callbacks admit at most 32 packets or 2 ms of application work;
engine ENet poll time is recorded separately. Host bandwidth is 128 KiB/s per
direction. These limits do not certify all engine-internal receive allocations.

Run the unchanged controls first, then the explicit proof drivers through the
bounded launcher (each command performs storage admission and takes the runtime
reservation):

```text
python -B tools/check_network_document.py --stage s00_before
python -B tools/check_network_document.py --stage s01_wire --tests network_wire
python -B tools/check_network_document.py --stage s01_transport --tests network_document
python -B tools/check_network_document.py --stage s03_recovery --tests network_replication network_replica_bounds
```

The transport driver starts three independent headless processes. Only test
barriers/readiness use receipt-owned files; actor admission, commands and receipts
use real ENet sockets. It checks actual native block edits, observer refusal,
stale requests, duplicate/conflicting retries and local authoring after transport
stops. `network_replication.gd` sends a complete existing cottage and unknown
metadata in native snapshots, then projects committed edits through the actual
registered callable. Both clients recover after corrupt initial snapshots and a
disconnect with a lost edit response. A retained retry has no duplicate effect.
`network_replica_bounds.gd` adds deterministic malformed/gap/stale/epoch packet
checks against the real native owner. The S03 qualification is in
`reports/network_document/s03_qualified/20261202T224108Z/run.json`.

Bind `document_replica.gd` with `configure(adapter, document, document.edit,
&"building", is_server)`. Client submissions require `ready`; `revision` is the
authority cursor, separate from the local native owner's revision. Initial and
recovery transfers validate length, hash and native format before publication.
Normal changes carry bounded committed arguments through the existing dispatcher.
Reconnect needs a new explicit host grant with `resume=true`. Capture
`replica.authority_epoch()` when creating an intent, then use
`replica.submit(command, captured_epoch)` for its first attempt and any retry.
Keep that epoch with the command; fetching a new epoch to replay an old intent
would change its meaning. A fresh authority process rejects retained old-session
edits even when a restored native revision happens to equal the old precondition.
`stop()` preserves document data, while
`close()` releases the replica's connections and projection owner.

`create_document_panel(replica, document)` creates an optional native preview and
small add/erase client. The owner adds it to its scene and frees it on exit.
It shows authoritative refusal, retains a pending edit with its captured epoch,
offers explicit retry/discard/refresh and updates only on document events. It
does not replace the complete local building workshop.

The current integrated receipt is
`reports/network_document/s07_qualified/20261203T103106Z/run.json`: codec23,
transport33, replication66, packet/native faults20, actual process restart56,
installed removal/reinstall40, rendered clients42, real ENet impairment35,
five paired local cost scenarios90, and unchanged controls184. Both client
captures were reviewed. Five alternating absent/active-idle native workloads
pass the frozen local CPU/memory gate; this does not qualify connected UI frame
pacing, cold startup, whole-game FPS, Internet authentication, WAN or capacity.
See `docs/NETWORK_DOCUMENT_MILESTONE.md` for readiness and retained failures.

Original code is 0BSD. No external implementation or assets were copied into this
addon. It uses the project's existing Godot engine and native authoring owners.

M05 reuses `state_transfer.gd` for bounded chunk/queue/resync ownership; the
original `document_replica.gd` remains its compatible standalone adapter.
`addon_shared_building` composes that transport with complete authoring and paid
native sites through actual reflected callables. It uses the transport's exclusive
document lease, so receivers cannot compete on an unlabelled snapshot stream.
No parallel RPC schema or manually maintained API reference is introduced.

Network1.2 also supplies a single game-session owner with independent control,
input, motion and bulk lanes. Logical domain ports reuse that socket and pump;
native credits, coalescing and bounded queues protect live streams. Snapshot
refresh captures one immutable native generation for its recipients and
revalidates owner revisions and peer retirement across callbacks. Original
standalone document behavior and wire defaults remain covered by their controls.
The game session and its measured scope are documented in `addon_game_session`.
