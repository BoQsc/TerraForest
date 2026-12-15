# M07 two-computer acceptance

Status: **User will run guided checks on computer B after candidate qualification; no two-computer test has run for M07.**

This is the physical-device gate for [M07](COOP_GAMEPLAY_MILESTONE.md), R11/G08/S07.
It complements automated native/local-process tests. Two processes, two windows,
two containers or a simulated network on one computer do not satisfy this gate.
No device acceptance has been inferred from local launcher lab runs.

## Computer B setup — Windows, Git checkpoint

The maintainer requested committing and pushing current source for B to pull.
This shares an **incomplete M07 checkpoint**: severe final admission and the
impaired384m full return/gameplay/Save sequence still fail locally. Setup and
diagnostic runs do not pass PC01–PC12 or close those failures.

Use the same Godot build on both computers (currently4.7.2 Steam, Windowsx86-64)
and Python with the `python` command. The physical runner currently uses Steam's
default Godot installation path. For a new checkout on B:

```powershell
git clone --depth 1 --branch master https://github.com/BoQsc/TerraForest.git C:\Games\TerraForest-M07
```

If that clean clone already exists, update it instead:

```powershell
git -C C:\Games\TerraForest-M07 pull --ff-only
```

Keep local edits if Git refuses the update; do not discard them. Compare
`git rev-parse HEAD` on both computers before running. The old transfer overlay
is superseded by this checkpoint and is not needed after pulling.

Open `C:\Games\TerraForest-M07\TerraForest\project.godot` once in the matching
Godot build, let imports finish, then close the editor. Do not copy A's save,
userdata, reports or import cache, and do not generate a world on B. From the
project directory on B, start the ordinary recorded client:

```powershell
cd C:\Games\TerraForest-M07\TerraForest
python tools/coop_two_computer.py run --role client --run-id M07-Physical --device-tag computer-B --confirm-physical --max-seconds 7200
```

Use the normal browser Join dialog when A supplies its reachable LAN address,
port and one-use invitation through the normal Host UI. Keep invitations out of
chat/logs. The launcher checks source preservation and records observations;
it does not automatically pass a physical case. Follow the case/collection
procedure below and keep failed/inconclusive outcomes.

## Current launcher and procedure

`tools/coop_two_computer.py` opens the normal game browser/scene with independent
userdata. Browser, writable-host and dedicated-authority startup/shutdown smoke
checks pass locally; these are not PC01–PC12 acceptance. Controller restart,
host-to-dedicated continuity, connected observations and paired evidence still
need their local qualification before the physical candidate is frozen.

Once the candidate is qualified, use the same source/native/engine installation
on both computers. Do not copy A's save, checkpoint or cache to B. From the project
directory on A, select the existing admitted fixture and start:

```powershell
python tools/coop_two_computer.py run --role host --run-id M07-Physical --device-tag computer-A --confirm-physical --bind <A-LAN-IP> --local-client --max-seconds 7200
```

On B, which needs no fixture or local world:

```powershell
python tools/coop_two_computer.py run --role client --run-id M07-Physical --device-tag computer-B --confirm-physical --max-seconds 7200
```

Use the ordinary Host/Join UI and normal gameplay controls. Turn off **Public
server** before hosting this private test. Set A's reachable LAN
address in Host and B's Join panel. Exchange the one-use invitation privately;
never paste it into evidence, notes or screenshots. Record the receipt paths
printed by each launcher. F9 captures active gameplay only: up to four JPEGs per
device run, each at most192KiB and sharing768KiB. Menus/browser are excluded because
they can show invitations. Observed frame/input/body/draw times are local software
measurements, not hardware-input or cross-device one-way latency.

The local controller can save/stop and reopen the same owned world/cache. For
PC12, stop the host first, open the dedicated authority from that same owned
world, then open its ordinary local client. The controller displays dedicated
invitations in memory only; use the retained principal when testing profile
continuity. Finish the device run only after collecting its cases. Restarting
the entire launcher allocates another independent overlay and cannot stand in
for restarting the same test world's authority.

From a second terminal on each device, record only observed outcomes:

```powershell
python tools/coop_two_computer.py case --receipt <device-run.json> --case PC01 --outcome passed --notes "Describe actual observations from this device and the matching peer."
python tools/coop_two_computer.py collect <device-run.json> --output reports/coop_two_computer/M07-Physical/computer-A.json
```

Use `computer-B.json` on B and transfer its small evidence bundle plus referenced
captures for review. Keep failed/inconclusive attempts. `verify-pair` checks
matching candidate/run/world identities, distinct attested devices, nonloopback
routes, captures and all case outcomes. It always reports physical acceptance and
milestone completion as false: human visual/device review, fault/cost/source
checks and final preservation audits remain required. Local lab runs cannot pass
a physical case. Required addon removal/reinstall is performed only in the owned
test context and followed by a matching-candidate repeat; do not change unrelated
project packages while either device is validating.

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
  sharing a768KiB ceiling. Preserve failures and pins; exact completed output is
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

## Party and vehicle follow-up

**Pending on two physical computers.** Use the matched builds, private LAN
launchers and existing admitted fixture above. Pick a world with the optional
rowboat, a road to the mine, eligible players and a disposable quest location
with a saved original. If a prerequisite is missing, record the affected
step as untested. Keep the existing case IDs. Record actual observations on
both devices, including the first disagreement, the build ID and the time.

| Cases | Actions and expected result |
| --- | --- |
| PC02, PC07 | Equip distinct hats and shirts. A drives the stopped Ranger and B boards with **E**. Check both outfits, seated legs, headroom and camera on both screens. Try steering as passenger. Stop on clear ground, exit independently, swap drivers and repeat in the rowboat at a safe shore. Check the visible driver after late join. Disconnect the driver, then repeat with the passenger. The parked passenger can exit, reboard and drive. A passenger disconnect leaves the driver in control. |
| PC02, PC07 | Invite B with **Tab > Players**. Decline once with **N**, then accept with **Y** and check both notices. Reserve one introductory expedition. B books **Coal mine · free return ride** and boards with **E**. Verify that A cannot take the reserved seat. Stop and resume on both legs. Leave the car at the mine and board again for the return. Check both purses, a single supply grant per eligible member at activation and no extra reward. On another pickup disconnect B and verify the trader drives home. |
| PC05, PC08 | Complete and claim a regular location quest together. Put disposable blocks and contents inside and outside the boundary. Dig on both sides. Repeat normally and verify all edits survive. Try asking for a full reset as an ordinary guest. Only the host or an admin should have the option. |
| PC05, PC09 | **The next step destroys changes inside the site.** Use only the disposable site. A selects **Full reset at ?** and reserves for the party. Both see the warning. Keep A inside and try **E** at the gold **?** as B. Check the refusal and the reservation, then move A out and retry as B. Compare terrain, water, door boards, buildings, chest contents, residents, collision and the unchanged outside edits. Check one quest and one reward per participant. Save, restart and rejoin. |
| PC07–PC09 | On a further run, disconnect before the checkpoint completes, then reconnect. Record whether the operation stopped or committed. Both screens and the reopened save must agree on one complete state. Try another edit before and after the reset. Verify no partial restore, extra claim, stale inventory or missing outside edit. Repeat with the approved impairment profile. |

Use the four **F9** captures on each device for the occupied Ranger, occupied
boat, site before replacement and the same view after replacement. Record
boarding, travel, party status, pack space, reward counts, memory peaks and
any warnings in the paired notes. Keep invitation details out of evidence.
A local replay or a staged boat portrait cannot close these cases.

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
