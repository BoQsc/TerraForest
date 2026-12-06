# M07 two-computer acceptance

Status: **User will run guided checks on computer B after candidate qualification; no two-computer test has run for M07.**

This is the physical-device gate for [M07](COOP_GAMEPLAY_MILESTONE.md), R11/G08/S07.
It complements automated native/local-process tests. Two processes, two windows,
two containers or a simulated network on one computer do not satisfy this gate.
No device access, export, world transfer or runtime action is performed by planning.

## Preconditions and isolation

- Record two distinct physical computers A/B with anonymous device tags, OS,
  CPU/GPU, engine version, exact source/build/native identities and required addon/
  content/codec hashes. No hardware serial numbers, account names, invitation or
  reconnect secrets in evidence. A failure to obtain device B remains a blocker,
  not an automatic pass. The initial supported target is compatible Windows
  builds; cross-platform physics/native compatibility is not inferred.
- Use one existing compatible game installation/build artifact per device; reuse
  by hash. Each computer has independent userdata, session cache and personal
  worlds. No shared writable save directory, mapped drive or synchronized cache.
  Do not seed B with A's target world/checkpoint/sidecars. Installation of required
  game code/assets is allowed separately; it is not automatic world delivery.
- A mounts its existing protected island as a read-only immutable fixture base.
  Test mutations and real completed saves go to an admitted, receipt-owned native
  overlay. B receives public data through the production network path into its
  owned cache. Both devices hash their original saves before/after. Verify the
  overlay's real compound persistence, not a fake save callback or disabled save.
  If this fixture cannot be made valid, resolve the mapped prerequisite before
  capture; do not generate/copy another world or mutate a personal save silently.
- Freeze the test site/resource identities and expected costs/yields from actual
  native owners; choose a usable inland and shoreline case. No free inventory
  grant may substitute for gathering that funds the accepted building placement.
- Both devices pass storage admission before output. Forecast per device2MiB
  reports/128MiB scratch, including changed records/cache and at most four JPEGs
  sharing a1MiB ceiling. Preserve failures and pins; exact completed output is
  cold-retained with reconstruction hashes, at most two ordinary ready generations.
  No quota increase, full export/source copy or save eviction follows from this plan.
- Start with a reachable LAN address and normal Host/Join UI. Record bind/address/
  port without publishing credentials. Internet testing requires a separately
  reachable authorized route; LAN success is not a NAT/matchmaking/Internet claim.

## Required runs

| ID | Ordinary user action | Both sides must prove |
| --- | --- | --- |
| PC01 | A hosts; B selects Join from the world browser with no local world open, target-world cache or saved copy | No dummy world generation, same connection through lobby-to-scene handoff, host offer/compatibility, public-only bounded transfer, same lineage/generation, real terrain/model/water view and collision readiness before body admission; cancel returns to the browser and B's personal worlds stay unchanged |
| PC02 | Both walk, sprint, jump, crouch and look; move apart beyond the initial region | Distinct players and responsive prediction; region requests/fences; no phantom host body or falling through unavailable terrain; relevant changes appear on re-entry |
| PC03 | Both equip tools; mine/gather the same resource concurrently | Server validates reach/tool/cadence/revision, attributes native yield to the correct profile, consumes depletion once, preserves wear/overflow and publishes matching terrain/collider/affected water |
| PC04 | Use G on the gameplay belt and drag-drop a stack; race to collect one pickup | Every catalog item supports metadata-preserving transfer; host alone owns physical drops; exactly one winning collection; capacity/refusal leaves original stack intact; menus/text entry never drop |
| PC05 | Open one ordinary chest on both machines and transfer its last stack | Authorized contents only, revision-safe winner, no duplicate, no lost wear/water metadata; unrelated/private inventories never broadcast |
| PC06 | Use the existing stone-to-brick recipe, then build a normal block and a published addon variant using gathered materials | Host resolves canonical recipe costs/outputs; each requester pays its own inventory once, with no free grant; valid catalog fingerprint, reach/permissions/clearance; preview/collision matches the committed result; rejected placement refunds atomically |
| PC07 | Disconnect B during an accepted action/transfer, then reconnect | Defined accepted/applied/saved state, stable profile, fresh view and receipts; no duplicate yield, starter loadout, pickup, payment or ghost player |
| PC08 | A keeps editing while B joins late or resumes interrupted/corrupt cache download | Pinned baseline plus bounded catch-up, hash/refusal/retry, removal/tombstone delivery, no mixed generation; player/action streams progress during bulk |
| PC09 | Both use Save; stop and restart A's authority; B joins again | Real saved checkpoint contains coherent world/profile/inventory/overflow/receipt state; fresh authority epoch; old credentials/intents follow declared resume policy, no automatic old mutation replay |
| PC10 | Remove/reinstall a permitted item or building addon around a quiescent save/rejoin | Original records/metadata retained, unknown items use existing fallback, incompatible required collision/codecs refuse entry clearly, reinstall restores behavior without router changes |
| PC11 | Perform inland and actual shoreline mining, save and reopen | Both machines agree on terrain/collider, quantities and affected water; no gaps/walls/cache corruption, matching ground impacts, no swallowed save failure; retain current failures instead of bypassing shore/cache |
| PC12 | A runs the dedicated data/physics authority plus an ordinary client; B uses another normal client | Two client players across two computers, same world/action owners without authority HUD/camera dependency; no phantom authority player, correct costs and fresh-process restore |

Run the core PC01–PC11 sequence under the frozen candidate with normal link
conditions. Repeat contention/reconnect/bulk cases under declared network
impairment (RTT0/50/100ms, jitter0/20ms, loss0/1/5%, duplicates/reorder and bounded
blackout) with actual applied-profile counters. Complement this with automated
fault tests. A role swap is useful when B already has its own authorized existing
fixture; record it separately, never promote a received cache into a personal host
save implicitly. Public Internet reachability is separately recorded if exercised.

## Evidence and judgment

One run ID ties two independently generated receipts together. Each receipt records:

- Device/role/build/content/codec identity, source commit, fixture/public generation,
  before/after protected-data hashes, actual cache state and storage admission.
- Matching action IDs, stable anonymized player/profile IDs, source revisions,
  terminal outcomes, inventory/resource totals and final checkpoint hashes.
- Actual transport bytes/retries/queue peaks, publication/collider readiness,
  complete-frame samples and local input/body/draw plus action-to-view timings.
  Use per-process monotonic clocks; report cross-device clock uncertainty rather
  than subtracting unrelated clocks and claiming one-way latency.
- Captioned captures from both actual rendered clients/host showing held tools,
  gathering, shared construction and shoreline results. Inspect relevant images
  before claiming visual success. Synthetic counters do not replace normal controls.
- Exit/engine diagnostics, precise failing labels, collection of both receipts,
  and hash-verified cold-retention manifests after processes exit. Redact secrets
  at source rather than deleting inconvenient diagnostic evidence afterward.

Each PC case is `not_run`, `passed`, `failed`, `inconclusive` or `blocked`, with
both receipt paths and a reason. Missing device/output/fixture/telemetry is not
`passed`. A source/build change invalidates affected rows until repeated. A working
LAN connection proves that route only; it does not qualify public authentication,
encryption, NAT traversal, platform invitations,100 players or general WAN capacity.

M07 S07 cannot close while a required PC row is missing/failed/inconclusive or while
an affected gameplay/save/shoreline regression remains unresolved. Record unrelated
pre-existing failures independently without repairing or hiding them. A later
implementation commit requires the actual device evidence, not this checklist.
