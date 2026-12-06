# Shared-session entry view obstruction

- Status: Scoped initial-entry correction verified. Updated:2026-12-05. Broader validation remains open.
- User review: Not reviewed. The original view is rejected; the new initial-entry capture passes scoped engineering inspection.
- Symptom: A large green shape obstructs the client camera immediately after normal public-world admission.

## Images

![Rejected client entry view](images/before.jpg)

Rejected/unreviewed entry view: actual empty-client browser Join into saved Island_1703_720fdf74, seed1703, Godot4.7.2 Forward+,1280x720, same candidate as production receipt062711Z. Terrain/buildings restore, but a large green shape obstructs the foreground immediately after actor admission. Cause is pending; host/player overlap is not yet isolated.

Exact source/hash/retention provenance is in [the image manifest](images/manifest.json).
The original completed capture and all logs remain hash-restorable; no save was copied into the issue.

## Changes and verification

Post-draw receipt111911Z proves identical host/client positions with the actual
local player baseline present. The earlier110953Z separation assertion sampled
before remote presentation and cannot qualify the view; both receipts remain.

NativePlayerReplica now selects at most25 nearby candidates using real support,
floor angle, capsule clearance, collision readiness and existing native actor
occupancy. It refuses unavailable/unsupported space without moving the candidate
or an already integrated body. The bridge requests this admission placement;
the existing native owner remains the only movement integrator.

The original player controls remain53/24/7 passing. The new native/ownership and
original session/overlay batch passes356 assertions at [reports/coop_gameplay/s01_entry_owner_after/20261205T112807Z/run.json](../../reports/coop_gameplay/s01_entry_owner_after/20261205T112807Z/run.json).
The actual normal host/empty-browser client entry passes at [reports/coop_gameplay/s01_production_session/20261205T113306Z/run.json](../../reports/coop_gameplay/s01_production_session/20261205T113306Z/run.json).
Its strict result retains any separately recorded pre-existing shutdown warning;
functional/visual initial-entry evidence is not a clean whole-project shutdown.

![Inspected initial-entry correction](images/after_native_spawn.jpg)

Actual normal empty-browser Join after native spawn selection: local and remote positions are distinct in the rendered frame; foreground obstruction is absent in this inspected capture. Broader walking/reconnect and physical-device validation remain open.

## Remaining / resume here

Initial spawn overlap has scoped native and rendered proof. Normal walking,
retained reconnect, dedicated authority and both physical computers still require
the final same-candidate matrix. User visual review remains unreviewed. No frame
performance or universal visual acceptance follows from this screenshot.

## Reproduce / history

Run the admitted `python tools/run_coop_session.py --client-verbose` ensemble
against the existing protected island. It uses an immutable source and owned host
delta/client cache, not personal-save writes. Capture immediately after admission.
Receipt062711Z preserves source/save/work guards and the rejected image above.
