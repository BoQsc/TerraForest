<!-- SPDX-License-Identifier: CC0-1.0 -->
# Development artifact retention

Agents may reserve, reuse and clean up managed local storage without individual
permission. This standing policy supersedes the [historical allowances](DEVELOPMENT_RETENTION_HISTORY.md).
Keep earlier ownership restrictions, recovery requirements and review pins.
Record new runs in their receipts. Do not append individual allowances here.

## Limits

| Scope | Rule |
|---|---|
| All managed developer output | 26,048 MiB maximum |
| Reports, scratch and archive together | 16,832 MiB maximum. Reports target 4,096 MiB and scratch targets 2,048 MiB. Both may borrow unused room in this pool. |
| Concurrent scratch reservations | 2,048 MiB inside the pool, shared across processes |
| Verified archive | 10,688 MiB maximum inside the pool |
| Compiler cache, import cache, registered test worlds | Separate maxima of 4,096, 2,048 and 3,072 MiB respectively |
| Free disk space after planned work | Warn below 10 GiB. Refuse below 2 GiB. |

[Admission](../tools/development_storage.py) uses logical file sizes and
counts active reservations conservatively until release. A legacy override
cannot increase a hard maximum. An over-target report or scratch category
alone never blocks work. A check must fit all applicable hard limits. Keep
private fixture worlds charged to scratch and the test-world ceiling in Places.
Reserve enough space for both loose and compressed bytes during publication.

## Run and reconcile

Use the main checkout and the smallest check that proves the requirement.
Reuse complete fixtures and builds by input hash. Use the protected
[check runner](../tools/run_godot_check.py) for Godot. It holds a reservation
through child shutdown, cache finalization and world registration.
Use [the operations helper](../tools/storage_operations.py) for custom producers.
The plain `admit()` call is a read-only forecast, useful for preflight only.

```python
from development_storage import ROOT
from storage_operations import reserve

with reserve(ROOT, owner="review/mesh", report_bytes=512*1024,
             scratch_bytes=len(payload)) as op:
    source = op.stage(payload, ".bin")
    run_review(source)  # Wait for the consumer to exit before leaving this block.
print(op.summary)
```

Declare peak growth, including logs, child output, temporary files, retries
and test worlds. Use bounded writers. The reservation coordinates cooperating
tools and cannot prevent unrelated filesystem writes. The stage helper owns
only the immutable inputs it creates. Keep writable outputs in their owning
launcher with an explicit close, reuse or verified archival path.
Release on success, exceptions, cancellation and timeout. Check reserved,
staged and removed bytes, pending items and final retained output. Report a
peak only if measured. Keep the receipt path with any unfinished cleanup.

## Cleanup and recovery

Run these commands from TerraForest. The first three are read-only.

```powershell
py -3 -B tools/development_storage.py
py -3 -B tools/storage_registry.py --verify --json
py -3 -B tools/storage_upkeep.py
py -3 -B tools/storage_upkeep.py --apply
```

- At 85% projected pool usage, attempt idle maintenance toward 75%. Rate-limit
  expensive automatic scans to one successful pass per day. Stop when eligible
  work runs out. The lower target never authorizes deleting extra files.
- The daily idle pass also rotates successful receipt-owned player logs,
  captures, traces and completed render packages, keeping two ordinary ready
  runs per family. Preserve failed, pinned and unknown material. Check the
  manifests and reconstruct every selected file before retiring loose bytes.
  Keep the existing seven-day minimum for eligible Zig objects and lookups.
  Only exact redundant report imports qualify for import cleanup.
- Before new work and during idle maintenance, recover interrupted reservations
  after 24 hours only if the owner lock is free. Recheck ordinary paths, file
  identities, digests and inherited pins. Never recursively delete a staging
  directory. Changed, linked, unowned and unfinished files stay for review.
  Use `--apply --recover-only` for this step alone.
- The [registry](RUNTIME_STORAGE.md) lists operations and review pins. Create a
  new `.retain` or `RETAIN_READY` file exclusively with
  `storage_registry.pin_data(owner, purpose, release_when, review_days=7)`.
  Overdue and legacy pins remain protected until their review owner releases
  them. Never use an expired review date as permission to delete.
- Inspect `reports/artifact_retention/operations/maintenance.json` for the
  latest local pass. Per-run evidence manifests stay beside the receipts.
  Local upkeep never uploads. Follow [backup and recovery](EVIDENCE_RELEASES.md)
  separately and restore into a fresh inspection directory.

When blocked, wait for active jobs, reuse verified inputs, run idle upkeep,
remeasure and try a smaller equivalent check. Continue independent work. Ask
for a decision only when a hard ceiling must change, protected evidence needs
review or unresolved ownership prevents required work. Keep checks that did
not run visible.

## Links from earlier studies

These links preserve earlier study references in the [historical record](DEVELOPMENT_RETENTION_HISTORY.md).

<a id="05b-empty-hands"></a>[05B empty hands](DEVELOPMENT_RETENTION_HISTORY.md#05b-empty-hands)<br>
<a id="actor-decision-reports-2026-12-15"></a>[Actor decision reports, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#actor-decision-reports-2026-12-15)<br>
<a id="actor-identity-2026-12-16"></a>[Actor identity, 2026-12-16](DEVELOPMENT_RETENTION_HISTORY.md#actor-identity-2026-12-16)<br>
<a id="anatomy-study-allowance"></a>[Anatomy study allowance](DEVELOPMENT_RETENTION_HISTORY.md#anatomy-study-allowance)<br>
<a id="block-array-comparison-2026-12-15"></a>[Block array comparison, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#block-array-comparison-2026-12-15)<br>
<a id="building-release-check-reuse-2026-12-13"></a>[Building release check reuse, 2026-12-13](DEVELOPMENT_RETENTION_HISTORY.md#building-release-check-reuse-2026-12-13)<br>
<a id="city-building-review-2026-12-28"></a>[City building review, 2026-12-28](DEVELOPMENT_RETENTION_HISTORY.md#city-building-review-2026-12-28)<br>
<a id="collision-readiness-2026-12-16"></a>[Collision readiness, 2026-12-16](DEVELOPMENT_RETENTION_HISTORY.md#collision-readiness-2026-12-16)<br>
<a id="combined-simulation-2026-12-16"></a>[Combined simulation, 2026-12-16](DEVELOPMENT_RETENTION_HISTORY.md#combined-simulation-2026-12-16)<br>
<a id="deterministic-simulation-2026-12-16"></a>[Deterministic simulation, 2026-12-16](DEVELOPMENT_RETENTION_HISTORY.md#deterministic-simulation-2026-12-16)<br>
<a id="face-and-camera-comparison"></a>[Face and camera comparison](DEVELOPMENT_RETENTION_HISTORY.md#face-and-camera-comparison)<br>
<a id="fitted-weapon-reviews"></a>[Fitted weapon reviews](DEVELOPMENT_RETENTION_HISTORY.md#fitted-weapon-reviews)<br>
<a id="fixed-simulation-costs-2026-12-16"></a>[Fixed simulation costs, 2026-12-16](DEVELOPMENT_RETENTION_HISTORY.md#fixed-simulation-costs-2026-12-16)<br>
<a id="ground-cover-fidelity-checks-2026-12-15"></a>[Ground-cover fidelity checks, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#ground-cover-fidelity-checks-2026-12-15)<br>
<a id="ground-support-replay-2026-12-15"></a>[Ground support replay, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#ground-support-replay-2026-12-15)<br>
<a id="hatchet-carry"></a>[Hatchet carry](DEVELOPMENT_RETENTION_HISTORY.md#hatchet-carry)<br>
<a id="hollow-yew-terrain-banks-and-performance"></a>[Hollow Yew terrain banks and performance](DEVELOPMENT_RETENTION_HISTORY.md#hollow-yew-terrain-banks-and-performance)<br>
<a id="independent-collision-queries-2026-12-15"></a>[Independent collision queries, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#independent-collision-queries-2026-12-15)<br>
<a id="joint-safety-replay-2026-12-18"></a>[Joint safety replay, 2026-12-18](DEVELOPMENT_RETENTION_HISTORY.md#joint-safety-replay-2026-12-18)<br>
<a id="korven-motion-review"></a>[KORVEN motion review](DEVELOPMENT_RETENTION_HISTORY.md#korven-motion-review)<br>
<a id="lab-addon-activation"></a>[Lab addon activation](DEVELOPMENT_RETENTION_HISTORY.md#lab-addon-activation)<br>
<a id="last-world-frame-recording-2026-12-14"></a>[Last World frame recording, 2026-12-14](DEVELOPMENT_RETENTION_HISTORY.md#last-world-frame-recording-2026-12-14)<br>
<a id="live-ground-checks-2026-12-15"></a>[Live ground checks, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#live-ground-checks-2026-12-15)<br>
<a id="native-view-batch-checks-2026-12-15"></a>[Native view batch checks, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#native-view-batch-checks-2026-12-15)<br>
<a id="network-and-addon-checks-2026-12-15"></a>[Network and addon checks, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#network-and-addon-checks-2026-12-15)<br>
<a id="ordered-rig-registration-2026-12-16"></a>[Ordered rig registration, 2026-12-16](DEVELOPMENT_RETENTION_HISTORY.md#ordered-rig-registration-2026-12-16)<br>
<a id="page-bindings-2026-12-15"></a>[Page bindings, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#page-bindings-2026-12-15)<br>
<a id="physics-ownership-2026-12-16"></a>[Physics ownership, 2026-12-16](DEVELOPMENT_RETENTION_HISTORY.md#physics-ownership-2026-12-16)<br>
<a id="player-views-and-h01"></a>[Player views and H01](DEVELOPMENT_RETENTION_HISTORY.md#player-views-and-h01)<br>
<a id="process-owner-traces-2026-12-15"></a>[Process owner traces, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#process-owner-traces-2026-12-15)<br>
<a id="resident-authority-2026-12-17"></a>[Resident authority, 2026-12-17](DEVELOPMENT_RETENTION_HISTORY.md#resident-authority-2026-12-17)<br>
<a id="resident-first-use-2026-12-17"></a>[Resident first use, 2026-12-17](DEVELOPMENT_RETENTION_HISTORY.md#resident-first-use-2026-12-17)<br>
<a id="resident-physical-contact-2026-12-17"></a>[Resident physical contact, 2026-12-17](DEVELOPMENT_RETENTION_HISTORY.md#resident-physical-contact-2026-12-17)<br>
<a id="resident-presentation-2026-12-17"></a>[Resident presentation, 2026-12-17](DEVELOPMENT_RETENTION_HISTORY.md#resident-presentation-2026-12-17)<br>
<a id="resident-recovery-2026-12-16"></a>[Resident recovery, 2026-12-16](DEVELOPMENT_RETENTION_HISTORY.md#resident-recovery-2026-12-16)<br>
<a id="resident-rig-library-2026-12-17"></a>[Resident rig library, 2026-12-17](DEVELOPMENT_RETENTION_HISTORY.md#resident-rig-library-2026-12-17)<br>
<a id="resident-view-independence-2026-12-17"></a>[Resident view independence, 2026-12-17](DEVELOPMENT_RETENTION_HISTORY.md#resident-view-independence-2026-12-17)<br>
<a id="resident-world-integration-2026-12-16"></a>[Resident world integration, 2026-12-16](DEVELOPMENT_RETENTION_HISTORY.md#resident-world-integration-2026-12-16)<br>
<a id="rotational-island-solver-2026-12-20"></a>[Rotational island solver, 2026-12-20](DEVELOPMENT_RETENTION_HISTORY.md#rotational-island-solver-2026-12-20)<br>
<a id="same-step-joint-loads-2026-12-19"></a>[Same-step joint loads, 2026-12-19](DEVELOPMENT_RETENTION_HISTORY.md#same-step-joint-loads-2026-12-19)<br>
<a id="saved-pose-transfer-2026-12-16"></a>[Saved pose transfer, 2026-12-16](DEVELOPMENT_RETENTION_HISTORY.md#saved-pose-transfer-2026-12-16)<br>
<a id="seed-reliability-31-december-2026"></a>[Seed reliability, 31 December 2026](DEVELOPMENT_RETENTION_HISTORY.md#seed-reliability-31-december-2026)<br>
<a id="server-browser-checks"></a>[Server browser checks](DEVELOPMENT_RETENTION_HISTORY.md#server-browser-checks)<br>
<a id="server-chat-and-controls"></a>[Server chat and controls](DEVELOPMENT_RETENTION_HISTORY.md#server-chat-and-controls)<br>
<a id="shared-survivor-glb-publication"></a>[Shared survivor GLB publication](DEVELOPMENT_RETENTION_HISTORY.md#shared-survivor-glb-publication)<br>
<a id="simulation-attribution-2026-12-16"></a>[Simulation attribution, 2026-12-16](DEVELOPMENT_RETENTION_HISTORY.md#simulation-attribution-2026-12-16)<br>
<a id="simulation-step-controls-2026-12-16"></a>[Simulation step controls, 2026-12-16](DEVELOPMENT_RETENTION_HISTORY.md#simulation-step-controls-2026-12-16)<br>
<a id="spacing-and-navigation-replay-2026-12-15"></a>[Spacing and navigation replay, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#spacing-and-navigation-replay-2026-12-15)<br>
<a id="surface-draw-sampling-2026-12-15"></a>[Surface draw sampling, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#surface-draw-sampling-2026-12-15)<br>
<a id="survivor-gait-study-allowance"></a>[Survivor gait study allowance](DEVELOPMENT_RETENTION_HISTORY.md#survivor-gait-study-allowance)<br>
<a id="survivor-pose-controls"></a>[Survivor pose controls](DEVELOPMENT_RETENTION_HISTORY.md#survivor-pose-controls)<br>
<a id="third-person-action-study"></a>[Third-person action study](DEVELOPMENT_RETENTION_HISTORY.md#third-person-action-study)<br>
<a id="third-person-crouch-study"></a>[Third-person crouch study](DEVELOPMENT_RETENTION_HISTORY.md#third-person-crouch-study)<br>
<a id="town--yard-block-expansion"></a>[Town & Yard block expansion](DEVELOPMENT_RETENTION_HISTORY.md#town--yard-block-expansion)<br>
<a id="town--yard-on-catalogue-buildings"></a>[Town & Yard on catalogue buildings](DEVELOPMENT_RETENTION_HISTORY.md#town--yard-on-catalogue-buildings)<br>
<a id="upper-torso-gaze-animation"></a>[Upper torso gaze animation](DEVELOPMENT_RETENTION_HISTORY.md#upper-torso-gaze-animation)<br>
<a id="view-planning-2026-12-15"></a>[View planning, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#view-planning-2026-12-15)<br>
<a id="voran-hand-guides"></a>[VORAN hand guides](DEVELOPMENT_RETENTION_HISTORY.md#voran-hand-guides)<br>
<a id="voran-motion-review"></a>[VORAN motion review](DEVELOPMENT_RETENTION_HISTORY.md#voran-motion-review)<br>
<a id="voran-skin-detail"></a>[VORAN skin detail](DEVELOPMENT_RETENTION_HISTORY.md#voran-skin-detail)<br>
<a id="water-boundary-and-cancellation-checks-2026-12-15"></a>[Water boundary and cancellation checks, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#water-boundary-and-cancellation-checks-2026-12-15)<br>
<a id="windows-cursor-checks-2026-12-15"></a>[Windows cursor checks, 2026-12-15](DEVELOPMENT_RETENTION_HISTORY.md#windows-cursor-checks-2026-12-15)<br>
<a id="world-hand-actions"></a>[World hand actions](DEVELOPMENT_RETENTION_HISTORY.md#world-hand-actions)
