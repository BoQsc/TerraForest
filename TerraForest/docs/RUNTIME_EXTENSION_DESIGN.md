<!-- SPDX-License-Identifier: CC0-1.0 -->
# Adding content without adding a game loop

15 December 2026 · [Frame plan](RUNTIME_FRAME_PLAN.md) · [Addon workflow](ADDON_WORKFLOW.md) · [Modding acceptance](MODDING_PERFORMANCE_STANDARD.md)

**Keep the current package host, authoritative owners and transport.
Make a new kind of content pay for one shared implementation. Adding
another instance, variant or pack of that kind should normally require
only data.** The scarce resources are simulation time, visible geometry,
synchronization, memory and bandwidth. Counting installed packages is a
poor proxy for any of them.

This proposal builds on local experiments. The
[registry comparison](RUNTIME_NETWORK_SELECTION.md) reduced preparation
time for identical packets in six workloads. The [palette proof](#a-data-only-pack-through-the-real-owners)
regrouped content without changing transmitted bytes. The
[delivery check](RUNTIME_NETWORK_CAPACITY.md) exposed limits on
packet count and credit even with identical content. The experiments
are off in ordinary play. The game still misses the [frame targets](RUNTIME_FRAME_PLAN.md#frame-budget-and-content-reserve).

**Keep representation part of the feature contract.** A pack can
provide different art or behavior intentionally. Regrouping that same
content, changing its owner or adding networking must preserve its
visible detail, timing and interactions. Require the [same checks as
the base game](RUNTIME_FRAME_PLAN.md#preserve-presentation-and-play)
for a locally installed pack, a joining guest and restored state.
The owner supplies one reusable test scene and action sequence per
behavior. Variants supply their definitions and expected results.
The [cover comparison](RUNTIME_COVER_FIDELITY.md) pairs raw images
with authoritative identities. Equivalent packet bytes alone would
have missed the appearance timing issue.

## What the author should have to write

| Change | Author supplies | Existing or shared owner |
|---|---|---|
| Another material, plant, vehicle type or palette supported by a consumer | Namespaced definition, dependencies, assets, version and provenance. No frame method or RPC. | Prepare at installation or selection. Existing native material, scatter or fleet code does the repeated work. See the [boat manifest](../addons/addon_boats/module.json). Some current kinds still need an adapter. |
| A menu or HUD widget | Client package and view bound to events or an already prepared state. | [HUD slots](PLAYER_HUD.md), package scope and lifecycle. No simulation authority. |
| A new rule on an existing owner | Trusted handler for a bounded event with a revision precondition. Declare who may use it and which result is durable. | [World dispatcher](../addons/tf_runtime/engine/command_dispatch.gd) and the existing owner transaction. Use a native batch if it scales with entities. |
| A new simulated component family | One native owner, stable record description, optional durable state, explicit interest and access policy and a small adapter. | Existing registry and session, reused by all definitions and all instances of that family. |
| An editor tool or native engine extension | Keep the authoring tool out of gameplay. For native code specify the supported build, ownership, restart and compatibility rules. | [Pinned GDExtension build](NATIVE_DEVELOPMENT.md) and existing package lifecycle. New external binaries need separate intake. |

“Mod”, “module”, “addon” and “plugin” do not need four loaders.
Use the [existing manifest](../addons/tf_runtime/engine/package_manifest.gd)
for packages. Keep single-player use direct, with no background
network work. An editor plugin may prepare resources. An optional
gameplay package contributes definitions or binds a capability.
An extension with new native behavior has a restart boundary. Do not
promise live replacement of compiled code.

## What to preserve and what to change

At `7d5dec96` the 26 top-level addon manifests declare 21 shared and
five client packages, 17 live and nine restart policies. Eighteen
specify an entry. Four providers are declared directly in manifests.
These counts exclude registrations made by code. A manifest can
remain declarative while a trusted feature implements its behavior.

1. **At preparation**, use the existing dependency and role checks.
   Resolve selected definitions into an ordered, validated table.
   Precompute stable ID to dense index mappings, resource dependencies
   and content fingerprints. A dense index is valid only for this table
   generation. Save the original stable identity or its verified mapping.
   Never store a row number from a reordered catalog as world identity.
   Reject conflicts and unknown required semantics before publishing.
2. **At activation**, let the [package host](../addons/tf_runtime/engine/package_host.gd)
   restore state before exposing prepared owners. Bind actual methods
   and native descriptions once. One declaration per capability, one
   handler per operation, one source per family. No manually repeated
   method list in the transport. Keep the existing limits of 64 packages,
   32 declared providers per manifest and 32 active registry families
   distinct. Multiple data packs must be able to share a family.
3. **At a fixed step**, use the world's single authoritative clock.
   The owner validates ordered actions, changes its own state and records
   the affected identities once. The scene, save and replication consumers
   each retain their own last applied revision. One reader must never
   clear another's outstanding work. Use an existing dirty list or
   revision cursor first. Add a bounded history only when a consumer
   needs it. On overflow, rebaseline replaceable state and stop or apply
   backpressure for required ordered events. No silent loss.
4. **For presentation**, consume the newest compatible completed state.
   Batch transforms, collision changes, uploads and release. A renderer
   may use a coarser representation than the interaction owner, subject
   to the [rendering contract](WORLD_RENDERING_CONTRACT.md). Nothing in
   this design enables streamed occlusion or defers title preparation.
5. **At disable or replacement**, stop admission, retire session bindings,
   drain owned work and reject replies from an old activation. Preserve
   opaque optional sections and refuse missing required owners. Reuse
   stable package identities on reinstall. Give the new binding a fresh
   session family number. A pending removal must be visible to the caller
   if an occupied vehicle, transaction or required world view prevents it.

Keep GDScript for setup, UI, low-rate events and scene publication.
Move work proportional to records, regions, peers, packets, contacts
or entities into bounded native operations. A script that forwards one
call per object still pays per object. Data-only workers receive immutable
inputs and version tags. The active scene remains on its owner thread.
Do not add a universal event bus, second command framework or second
source of simulation truth.

## What must scale independently

An author adding a hundred definitions should not have to understand
packet pacing. A feature owner implementing a new behavior must know
how much work each active instance creates. The foundation should
expose that cost once per owner, with no recurring work just because
a new package exists.

| Variable | Permit growth in | Keep fixed when testing | Current evidence and return trigger |
|---|---|---|---|
| Installed and disabled packs | Discovery metadata and dependency checking at lifecycle boundaries | Active data, render resources, handlers and frame callbacks | 40 inactive packs preserved the values in the palette proof. Measure idle-time CPU, memory and cold discovery before a cost claim. |
| Active data packs in one feature | Preparation and validation against one shared table | Total records, native owners, logical visibility and payload | 1–8 active packs used one feature, one source and one save section. Test equivalent-content load, frame and teardown costs. |
| World area and dormant objects | Indexed durable storage, local residency and bounded retirement | View, contacts, active agents and nearby changes | Dense and sparse selection differed by orders of magnitude. Hold near membership fixed while increasing distant records. Reject unbounded resident growth. |
| Active records within range | Native iteration and changed output | Peers, family policy and physical update rate | The 256, 512 and 1,024-record moving tests retained output and reduced preparation time. Include application, allocations and rendering before assigning capacity. |
| Independently scheduled families | Preparation of policy and due batches | Logical values, disclosure, ordering and authority | The [64-value comparison](RUNTIME_NETWORK_CAPACITY.md#a-practical-limit-with-the-same-content) exposed a packet-count limit. Avoid a family per pack. A family must have one safe delivery policy. |
| Connected viewers | Per-view interest, receipts and actual traffic | Content, frequency, authorization and receiver rules | One to 16 synthetic views exercise scheduling. Real guest input, delivery age, loss and complete frames determine the supported count. |
| Content churn | Bounded dirty records, application and retirement | Resident density, visibility and result semantics | Test movement, first use, edits, concurrent save and disconnection. Charge the worst overlap, including cancelled work and release. |

A small, high-value next step is a preparation report generated from
actual descriptors, native record sizes and policy. Show selected and
inactive counts, estimated bodies per update, bytes and credit by
family, peak pending work and the first binding limit. For a new
definition with no consumer, explain the missing capability before
loading the save. For a costly addition show whether the cost is due
to visible geometry, active simulation, initial loading or traffic.
Compare the estimate with measurements from the running owner. The
installer does not yet include this proposed report.

### When two contributions can share a family

Share only when one trusted owner can represent the same authority,
privacy, visibility, frequency, version, replacement semantics and
retirement. Keep original definition and entity IDs. Never combine
private inventory with a public marker, silently merge a reliable
change into replaceable movement or let a missing fragment retire an
entity. A full update for one slice must remain meaningful if another
slice is delayed. Preserve separate bindings otherwise.

The [native queue experiment](RUNTIME_NETWORK_CAPACITY.md) reached
a practical limit even at fixed content. For 16 viewers of 64 public
values, switching from 16 to four compatible families cut the nominal
credit charge by 368,640 bytes/s. Under a hypothetical single drain
per tick it reduced replacements from 12,704 to zero in four seconds
on the public profile. Immediate sending still delivered fresher data.
On the ordinary profile even three viewers of that full stream exceeded
the configured credit. **Keep the real flush policy.** Give the next
feature a way to join a compatible owner and measure active changes
instead of requesting a larger bandwidth limit.

## A data-only pack through the real owners

The [test-only consumer](../tests/package_lifecycle.gd) interprets
`lab.beacon_tint`. This name has no meaning in normal gameplay.
Here is the complete data shape for one definition in the experiment.
A distributed pack also needs its own [provenance](../CONTRIBUTING.md).

```json
{
  "schema": 2, "api": 2, "id": "lab.palette.00", "version": "1.0.0",
  "role": "server", "activation": "live",
  "requires": {"example.session_beacon": {"min": "1.0.0", "before": "2.0.0"}},
  "providers": [{"capability": "lab.beacon_tint", "id": "lab.tint.00", "rgb": "00ff63"}]
}
```

The feature already exists in the project. Its [trusted entry](../addons/addon_session_beacon/entry.gd)
owns a native value, a [saved state](../addons/tf_runtime/api/state_provider.gd)
and a [replication binding](../addons/tf_runtime/api/replication_source.gd).
The extra pack declares a color. It needs no script, codec, timer,
transport registration, save handler or player case. The test reads
the definitions once at activation, validates a maximum of 16 colors
and compiles them to one packed array. The operator selects a color.
An ordinary game action would also need the proper authority check.
The guest receives the resulting value. It has the trusted feature
and none of the server palette packages.

The [first attempt](../reports/checks/20261215T114520840200Z/run.json)
failed nine storage assertions. The test assumed a fresh world had a
restored epoch. The save store correctly starts at −1. The
[corrected run](../reports/checks/20261215T114550733683Z/run.json)
restored an empty in-memory world at epoch one, then also reopened its
saved sections at epoch two in a separate world with the feature absent.

| Check | Observation |
|---|---|
| One pack versus 1, 2, 4 or 8 active packs in reverse registration order, alongside 40 inactive packs | Same 16 definitions after ordering, one source family, one receiving owner. No change to session, player or dispatcher code. |
| Ordinary and experimental collectors | All eight comparisons matched the reference byte for byte. Sixteen 56-byte payloads, 896 bytes total. An immediate collection after each receipt was empty. |
| Authority and privacy | Guest edits were refused. The save had one private package section. The public world projection omitted it. |
| Disable, restore and reinstall | Contributions retired with their dependency. The old owner refused edits. The restored owner could not reuse the previous family number. A new baseline reproduced the final packet. A new world without the provider retained the same opaque bytes until activation. |
| Invalid definitions | A duplicate provider failed activation. The consumer refused a malformed RGB table after the host accepted its metadata. Production selection must validate the candidate before replacing a live table. |

The full stream's SHA-256 was
`b38986ceaab121324dc0ef7695c97f16d17fbb068bb9ca6c3bc9f2d6e5337fd2`.
The [repeat with the batch-capable runtime](../reports/checks/20261215T120222419692Z/run.json)
on the private desktop produced the same hash.
The two contexts communicated through native records in memory.
No socket, real save file, visual projection, dependency download,
per-frame performance comparison or remote machine was involved.
The check tests equivalent values, lifecycle and storage. It does
not certify arbitrary packages or frame cost at 40 inactive packs.

## The next native boundary

The [session publisher](../addons/addon_game_session/session_service.gd)
currently loops over sources for input and simulation and over active
peers and families during publication. It chooses the last finite
interest position and greatest declared radius for a peer, evaluates
family rate and calls the native collector per due family. That is a
real multiplication of script calls as the game grows. It does not
prove that dispatch is the largest cost. The [collector test](RUNTIME_NETWORK_SELECTION.md)
reduced work inside this boundary first.

The [one-call experiment](RUNTIME_NETWORK_SELECTION.md#one-batch-per-peer)
matched all 159,102 bodies while rotating family order. The three-viewer,
four-family case with changing values saved only 5.3 µs per round,
inside the control variation. At 16 viewers and 32 changing families
the paired saving was 271 µs. Five cases were inconclusive and three
had longer worst rounds. Keep the experiment local. Give priority to
record selection and the actual cost of transport and application.

Keep the existing policy as the control. A narrower per-family radius
could change gameplay. Treat it as a different proposal. For a second
experiment use a prepared native list of admitted families and requested
rates in **existing enumeration order**. Refresh only at the current
catalog and connection transitions. Keep policies and actual actor
bindings with the trusted providers.

| Boundary | Smallest useful change | Proof before integration |
|---|---|---|
| World to session | Separate intent producers, fixed-step owners, passive state and presentation once at binding. Permit a passive binding to do no recurring script work. Keep the legacy path for undeclared behavior. | Same order, tick hashes, authorized view, input age and receipt ages. Include optional source activation and replacement mid-step. |
| Session to native registry | Pass the tick and bounded numeric peer views together. Resolve due families and prepare packets in one native pass, respecting the existing packet and queue limits. | Every packet, sequence increment and failed admission must match the old loop. No per-peer cloning of all canonical state. |
| Registry to transport | Reuse the current [native queues](../addons/tf_runtime/engine/replication.cpp). Keep independent credit for controls, inputs, replaceable motion and bulk. | Compare actual transmission age, application, retry, queue bytes and memory under loss and reconnect. Do not equate packet preparation with delivery. |
| State to presentation | Give the consumer changed IDs and one batch. Keep full, partial and private projections distinct. | No stale replicas after departure. Partial snapshots must never masquerade as complete sets. Preserve [receiver rules](RUNTIME_FRAME_PLAN.md#d-content-saves-and-connected-play). |

A script adapter currently [flushes accepted motion immediately](../addons/addon_network_peer/network_peer.gd)
when outside polling. Batching may change pacing, replacement opportunities
or the time at which a disconnect is observed. Preserve that boundary
until the same real peers, overload, loss and send failures agree.
Cap each temporary batch to one peer. The present 32-family limit and
1,168-byte bodies imply at most 37,376 body bytes before array and
framing overhead. Count that scratch against the aggregate allowance.

## Useful precedents and limits

| External reading | Decision for TerraForest |
|---|---|
| [Factorio mod lifecycle](https://lua-api.factorio.com/latest/auxiliary/data-lifecycle.html) and [package metadata](https://lua-api.factorio.com/latest/auxiliary/mod-structure.html) | Separate preparation and runtime, use stable identities and dependency order. Keep TerraForest's live activation transactions and native records. |
| [Unreal Replication Graph](https://dev.epicgames.com/documentation/en-us/unreal-engine/replication-graph-in-unreal-engine) | Share candidate work where it stays valid. Try a stateless merge first. A persistent per-view list also needs invalidation, privacy and memory accounting. |
| [Netcode for Entities snapshot limits](https://docs.unity.cn/Packages/com.unity.netcode@1.4/manual/ghost-snapshots.html) | Handle partial delivery explicitly. A packet-sized selection is valid only for a receiver that merges keyed changes or assembles a complete revision. |
| [Godot channels](https://docs.godotengine.org/en/4.7/classes/class_multiplayerpeer.html) | Retain separate traffic classes and their existing policies. Native scheduling and receive work still need a shared time and memory limit. |
| [GDExtension](https://docs.godotengine.org/en/4.7/engine_details/engine_api/gdextension/) and [Godot threading](https://docs.godotengine.org/en/4.7/tutorials/performance/thread_safe_apis.html) | Use the existing native boundary. Keep rendering and scene ownership explicit, and measure publication as part of the frame. |

These sources inform the design. No external code, runtime, content,
protocol implementation or tool was imported. New original code is
0BSD. Original text and example metadata are CC0-1.0, AI-assisted
from this project's source and tests. Existing licenses and
[inventory exceptions](LICENSE_INVENTORY.md) remain in effect.

## How to reproduce and what remains

From `TerraForest`, run the [in-memory test](../tests/package_lifecycle.gd)
with the ordinary registry. Expect four comparisons, 896 bytes and
the packet hash above. It covers the 1, 2, 4 and 8 pack cases with
40 inactive packs. The eight comparisons in the historical result
also included the separate local `--palette-trial` fixture and
[experimental registry](RUNTIME_NETWORK_SELECTION.md#reproduce).
The headless check reserves 512 KiB for logs and its receipt, writes
no game save and keeps two ordinary runs ready.

```powershell
py -3 -B tools/run_godot_check.py package_lifecycle --headless --timeout 90 --require 'PALETTE_PROOF failures=0 variants=4 bytes=896 sha256=b38986ceaab121324dc0ef7695c97f16d17fbb068bb9ca6c3bc9f2d6e5337fd2' -- --palette-proof
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from maintain_homestead_captures import maintain; maintain(apply=True,player_logs=True,only_family='package_lifecycle')"
```

Before exposing a new extension point, let another feature use the
same path. Compare identical content with no extras, unselected packs
and multiple active packs. Measure preparation, cold start, invalidation,
switching, failure recovery, shutdown and real travel. Re-run the
[existing live addon check](../tests/game_session_addons.gd) with two
guests, public and private state, missing required content, loss,
disconnect, save and rejoin. No hardcoded transport additions or
manual duplicate API reference. Return a specific failure to the author
for a dependency, budget, identity or codec conflict.

Require at least five alternating pairs for equivalent-content cost
and the existing [movement and headroom checks](RUNTIME_FRAME_PLAN.md#execution-and-acceptance).
Report p95 and p99 for the complete connected step alongside every
late frame. At 1× the uncapped target is 10 ms. At 2× qualify a mixed
workload below 13.1148 ms with an active guest and working interactions.
Use 4× to locate the first failure. Both load and player count must be
stated. A faster simulation cannot subsidize a slower packaging path.
