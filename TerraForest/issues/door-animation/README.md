# Authored door opening and closing

## Firearms and occupied swings

1 January 2027. Fixed in source for the reproduced cases, user review pending. This uses the
current Walnut door. The older installation record below covers the previous rig.

On a temporary world, aim at a closed door within three metres and press E
with the pistol, then repeat with the rifle. The [first run](../../reports/checks/20270101T034055092289Z/console.log)
hit the same door and failed twice in Survivor. Original opened and closed
it with both guns. That run lacked a zombie. The [second run](../../reports/checks/20270101T034557851978Z/console.log)
also put a live zombie behind the door, then removed a wall behind it.
The hinge rejected the start and the actor stayed put. The
[settlement probe](../../reports/checks/20270101T034238189495Z/console.log)
reproduced the same veto on a second actor family.

The door previously used model editing eligibility. Survivor disables
that while a gun is equipped. Now the door uses on-foot availability.
The native hinge checks the next swept interval for movable actors. The
body controller can yield on its next simulation step. A blocked leaf
retains its last safe pose and retries. Locks, instant editor operations
and other players retain their existing protections.

The [first integrated run](../../reports/checks/20270101T041713779542Z/console.log)
operated the leaf but exposed a script error during a firearm reach.
The gesture supplies the grip itself. Its resting wrist has no palm orientation
property. The solver now skips that lookup while the gesture is active.
The [initial co-op run](../../reports/checks/20270101T041344153045Z/console.log)
also failed to remove a swinging leaf on the guest. The collision box did
not cover the whole Walnut model. The removal now includes the moving
rig's swept bounds. The [repeat](../../reports/checks/20270101T042139680374Z/console.log)
passed all 149 assertions, including the host-only pause, guest recovery
and removal during opening.

The Windows [release hinge](../../reports/door_animation_release.json)
and [actor](../../reports/entity_actor_release.json) checks passed on Godot
4.8. The protected project runs use Godot 4.7.2. The release checks use
`tools/test_native_release.py` with `--addon structures --test door_animation`
and `--addon world_runtime --test entity_actor`.

### Cost of the hinge

The [fixed replay](../../tests/door_component.gd) times four groups of 200
alternating swings of door 7, with 72 steps at 60 Hz per swing. The first
group warms the cache. Each group writes 13,800 poses, finishes byte-exactly
closed and keeps the original collision body. This measures the CPU work
of an unobstructed hinge. There is no GPU pass in this headless measurement.

| Godot 4.7.2 run | Warm thread cycles, millions | Warm CPU ms per group | Elapsed ms per group | Process static peak, bytes |
|---|---|---|---|---|
| [Before 1](../../reports/checks/20270101T033950738009Z/console.log) | 293, 242, 243 | 109, 94, 94 | 120, 97, 98 | 726,903,323 |
| [Before 2](../../reports/checks/20270101T034343029157Z/console.log) | 585, 576, 610 | 250, 234, 250 | 237, 234, 247 | 726,903,323 |
| [Hinge change](../../reports/checks/20270101T041626180100Z/console.log) | 97, 123, 107 | 31, 47, 47 | 40, 49, 44 | 726,994,873 |
| [Final replay](../../reports/checks/20270101T042328679950Z/console.log) | 108, 113, 101 | 31, 47, 47 | 46, 47, 42 | 727,062,724 |

The original allocated a box and a query on each sweep. The hinge owner
now reuses one pair and caches the full arc for the motion. The initial
group retained 80 bytes on both versions. Warm groups retained zero
bytes and zero additional objects. The whole project's static peak was
159,401 bytes higher in the final run. Baseline timings varied substantially,
but even the slowest warm replay used fewer cycles than the fastest baseline.
The final replay took 211–234 µs elapsed per swing. The same timing comparison
is unavailable for a push because the old hinge rejected that action.

### Verification scope

The [isolated world rerun](../../reports/checks/20270101T042418072202Z/console.log)
passed with the pistol and assault rifle in Survivor and Original. Both
opened and closed without ammo, equipment or inventory changes. Flight,
inventory, distance, occlusion and lock denials held. The live zombie
remained pinned at 47.6% opening until the stop was removed. Minimum
distance from its capsule axis to the leaf was 0.243 m. Both collision
owners survived and the same swing completed. The
[49 animation checks](../../reports/checks/20270101T042311185855Z/console.log)
also verified reverse contact on closing, movement in the actor store
and no guest pushes. The [17 reinforcement checks](../../reports/checks/20270101T042403504733Z/console.log)
preserved lockpicking and damage behavior. The [Last World check](../../reports/checks/20270101T042534527450Z/console.log)
verified Survivor hand contacts, support grip, recovery and player selection.

Run `py -3 -B tools/check_experience.py --run --id player.doors --id multiplayer.doors`
from TerraForest. The [world check](../../tests/door_world.gd) uses an isolated
desktop. No player save or physical input is required. Check a host and
guest approaching an occupied door together and compare blocked, resumed
and final poses before qualifying live multiplayer. No new visual approval
or installed build is claimed.

## Historical authored animation

- Status: Fixed for reproduced case; installed; source/release/package and actual main executable verified.
- Updated: 2026-11-01. Fix/build: `4eef399a`, combined with container locks in `2b89c4c9`; installed at `d154890e`.
- User review: Not reviewed. User explicitly requested the existing GLB animation.
- Symptom: E changed the native door placement immediately; the supplied GLB's
  Open/Close, handle and latch channels were discarded by the static art bake.

## Changes and verification

The unchanged `authoring/bg5/BG5.Door.Parts.glb` supplies two 1.15-second clips.
The compact runtime derivative retains both handles and the latch, and extracts
the authored 60 Hz leaf curve for native motion. Its original 105-degree range
is retargeted to the configured hinge angle, preserving the established exact
90-degree open pose and closed save bytes. Frame art remains stationary.

Idle placements stay batched. Only moving built-in doors instantiate a small
hardware rig. Native collision bodies remain registered with the same RIDs;
entering actors/vehicles/ragdolls pause the swing. Existing operating-player
overlap permission remains. A mid-animation TDR3 save retains original pose,
target, time and curve identity; settled TDR1/TDR2 saves remain compatible.
Unloaded motion pauses, and its persistent visual remains visible without
loading gameplay records. Grass exclusion refreshes once when the swing settles.

- Source animation: [26 assertions](../../reports/checks/20261101T131239049174Z/console.log).
- Release library: [26 assertions](../../reports/door_animation_release.log).
- Actual compound disk [save](../../reports/checks/20261101T125634763063Z/console.log)
  and fresh-process [reopen](../../reports/checks/20261101T125636581323Z/console.log)
  pass for both built-in and right-hinged mod doors saved mid-swing.
- Legacy component and content checks pass after importing the missing local
  Torch cache; the earlier cache-only failure remains in
  [125335940443Z](../../reports/checks/20261101T125335940443Z/console.log).
- Retained test-driver failures: initial indentation error
  [125624128214Z](../../reports/checks/20261101T125624128214Z/console.log);
  synchronous PNG capture stalled playback past the test's deadline
  [130438229900Z](../../reports/checks/20261101T130438229900Z/console.log).
  Captures now buffer at most 30 rendered FPS and encode after all interaction checks.
- [130631364237Z](../../reports/checks/20261101T130631364237Z/console.log) completes
  both clips but misses one aimed interaction after restoring the collection;
  the recorder froze the game clock between interaction assertions. The same
  ordinary test without capture passes [131753168998Z](../../reports/checks/20261101T131753168998Z/console.log),
  and the corrected recorder passes [131952201456Z](../../reports/checks/20261101T131952201456Z/console.log).
  A headless normal-world attempt could not finish
  rendering-dependent startup: [131006301918Z](../../reports/checks/20261101T131006301918Z/console.log).
- Export freshness also exposed an existing stale BG5 receipt: commit `9ceb87f0`
  changed only `detect_3d/compress_to=1` to `0` in 20 import sidecars. Each old hash
  was reconstructed and verified before refreshing those receipt hashes. The
  meshes, texture bytes, compression/mipmap settings and master remain unchanged.

- Persistent GPU model ownership passes 62 assertions in [debug](../../reports/checks/20261101T132039266926Z/console.log)
  and [release](../../reports/model_horizon_release.log), including mask/unmask
  after gameplay records unload, no duplicate leaf and no forced hydration.
- An earlier release wrapper lacked the test JSON report even though all 26
  assertions passed; the driver now writes it and the wrapper passes.

## Images

![Door opening in the ordinary game](images/opening.jpg)

Temporary forest fixture at (800, 57.725, 1307), ordinary E, 1920×1080 Forward+,
60 FPS cap and VSync retained. The native leaf and authored hardware move while
the separate supplied frame remains stationary. Camera stays fixed within each
clip; closing uses a side viewpoint to target the open leaf. This verifies door
animation, not terrain fit or an authored building location.

[Recorded Open and Close](images/opening-closing.mp4) ·
[Capture provenance and hashes](images/manifest.json). Full source frames:
`reports/door_animation_world/1793539193/`. Start, middle and endpoints inspected:
no duplicate static leaf, frame movement or endpoint mismatch observed.

Actual full-game capture frames are retained under
`reports/door_animation_world/1793538392/`; first Open completes with a stationary
BG5 frame. The subsequent Close was captured from a different, too-close viewpoint
after the restored-door test failure. These are diagnostic images, not final
matched-view acceptance. Earlier PNG-per-frame captures remain in `open/` and
`close/` directly under the same reports root; their timing is rejected.

## Remaining / resume here

Source interaction, region retirement and both direction captures pass. The
[combined PCK](../../reports/door_animation_pack/20261101T132605685756Z/run.json)
passes all four phases: motion, ordinary E, actual mid-swing save and fresh reopen.
The other chat's generated-container state also passes 11 packaged restore checks
([report](../../reports/container_lock_world/20261101T132734256039Z/run.json)).
All eight source/release building export gates pass.
[Artifact hashes and run provenance](verification.json). Main source and PCK/native libraries were installed with hash parity and a prior
package backup. The usual `TerraForest.exe` also passes the ordinary E/restore/
overlap/occlusion check: [main check](../../reports/checks/20261101T133128974770Z/run.json).
Both chats' work is preserved. No new world is needed for existing doors. Player
visual approval remains separate; dense concurrent-door frame pacing is unqualified.
Loose replacement GLBs retain their own art and use the native hinge curve;
arbitrary loose-GLB animation import is outside this change.

## Reproduce / history

```text
python tools/check_door_animation_assets.py
python tools/run_godot_check.py door_animation --headless --require "DOOR_ANIMATION checks=26 failures=0"
python tools/run_godot_check.py door_world --require "COMBINED_RESOURCE_ROUTE failures=0" --timeout 150 -- --capture-door-animation
python tools/test_native_release.py --addon structures --test door_animation --godot <engine>
python tools/check_door_animation_pack.py
```

Tests use temporary worlds or uniquely named owned fixture slots. Existing user
saves and the other chat's work remain intact. New code is 0BSD; the rig derives
from the contributor-confirmed CC0 master. See [behavior](../../docs/DOOR_CONTENT.md),
[bake provenance](../../addons/structures/door_animation/provenance.json) and
[retained notice](../../addons/structures/prefabs/BG5_LICENSE.md).
