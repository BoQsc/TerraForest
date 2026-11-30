# Loopback and replay addon

This small development addon exercises the same authority boundary a future
transport can call. It contains no game rules, sockets or player/scene dependency.
Copy this folder alongside `tf_runtime` in `addons/`; normal project discovery
activates it. Inside a WorldContext it attaches itself to that world's command
boundary through its activation context; the game contains no per-addon attach
list. Its actual methods/signals appear in the generated API reference.

The host registers its real domain methods with `world.commands` and supplies
authoritative actor positions to the domain. Obtain this addon's provider from
`world.packages.entries("transport.adapter")`. It is already attached inside that
WorldContext. A standalone package host can call `attach()` explicitly, then use:

```gdscript
adapter.attach(world.commands) # only for a standalone package host
adapter.admit(peer_id, actor_id) # trusted host admission, outside command bytes
var packet = adapter.encode(request) # the runtime Command object
var result = adapter.receive(peer_id, packet)
```

Connect `peer_disconnected(actor)` to the host's domain cleanup (for example,
its existing seat-release method). `disconnect_peer()` releases that connection;
`admit(peer, actor, true)` explicitly resumes the host's retained command stream.
The adapter does not authenticate remote peers. Callers cannot put an actor ID
inside a command packet. Operation names and typed arguments come from the
registered methods; there is no duplicate operation list or argument schema.

`transcript()` returns an isolated record of admission, delivery and disconnect
results. Attach another instance to an equivalent fresh host/dispatcher, then
call `replay(transcript)`. Replay invokes the same handlers and stops on the first
different outcome. It does not reset a live world or promise atomic rollback.

Recording is bounded to 256 events; once full, further work is refused before
mutation. Command packets keep the runtime's 4096-byte limit. This deliberately
small proof has no frame polling. `detach()`/package disable releases its peers;
in-flight command publication defers teardown. Re-enabling creates a new adapter
while the owning host retains authoritative state and retry receipts.

Run `python tools/run_godot_check.py addon_loopback --require "failures=0"`
(see its `--help` for local runner options). It uses actual native
vehicle state in two independent headless contexts and creates no saved world.
The migration tracker retains before/after comparison evidence.

This is a networking-readiness example, not a production wire protocol. Its
bounded Godot Variant encoding is for local development/replay; authentication,
hostile-input codec qualification, encryption, replication/interest, prediction,
real network loss/reordering and population benchmarks belong to future transport
work. No network latency or 100-player capacity is claimed.

Original AI-assisted source/configuration/documentation authored for TerraForest's
M01 migration, under 0BSD. No external code or asset source was imported. The
package-local license covers these files; dependencies keep their own notices.
