# Zombie ragdoll stability

- The resident reference has an open 60 Hz joint stability failure. Earlier vibration and walk-over checks remain scoped to their tested builds.
- Updated 2026-12-20 with the paired-finger test on stock Godot and Jolt.
- User review: New changes and captures not yet reviewed.
- Symptom: Corpses can chatter, stretch at joints, or remain suspended after support changes.

## Paired fingers on stock Jolt, 2026-12-20

**Keep this experiment disabled.** The [33-piece comparison](../../docs/RUNTIME_M2_FALLEN_TRIAL.md)
retained hand and foot articulation. The ground pile stayed under 80 mm
on both runs. The drop failed at the left ankle at step 59 (83.658 mm).
The original right knee failed at step 53 (93.709 mm). Each stopped
at its own first failure. Later steps in those piles cannot be compared.

The right hand first lost contact at tick 24 with 45 pieces and
tick 20 with 33. At the original tick 51 stop the left knee was
86.672 mm apart and the left ankle was also open by 149.072 mm.
A 4 mm object passed through the original finger gap and hit the
paired surface. Both door swings worked. Both player walk-overs
stopped at the third approach. The 45-piece right ankle reached
204.277 mm and the 33-piece head joint reached 185.898 mm.
Keep both cases for regression checks. No extra solver changes.

| Original 45 pieces | Rejected 33 pieces |
|---|---|
| Reference grip and release (`fallen-rung-45.png`) | Paired finger grip and release (`fallen-rung-33.png`) |
| Left and right hand views. Step 60 is black because the knee failed at 51. | Same camera rules. At 15 the right hand has a different angle. At 30 the fall has separated visibly from the reference. The left ankle failed at step 95. |

These are unedited local R4 captures on Steam 4.7.2, 60 Hz, seed
1703, with the original 0.88 s release rule. Orange bars mark real
rungs. Both hands touch at release in both runs. Parts of the hands
leave frame during rapid motion. Each camera follows a hand, so image
coordinates do not give world displacement. The visible palm and
finger poses alone cannot establish grip. The right hand first lost
contact on step 20 with paired fingers and 24 in the reference.
The local archive `resident-fallen-33-20261220.archive.json` holds
both original sheets and their source manifest. Player approval and
full appearance coverage remain open.

## Articulated contact, 2026-12-20

The [private experiment](../../docs/RUNTIME_M2_ARTICULATED_CONTACT.md)
failed on actor 3's right wrist at step 41 of the elevated pile.
The 101.585 mm gap exceeds the unchanged 80 mm limit. The ground
run completed once and differed on actor 7 at step 51 on replay.
The independent head impulse completed twice, with partial activity
on steps 722 through 727. The earlier hand jumps did not recur in
those recordings. This was a numerical check. No visual review or
boot clearance claim follows.

The solver source (`joint_island_jolt.hpp`) is uncommitted
and disabled. The temporary build was removed. Use the
[offline checks](../../docs/RUNTIME_M2_ARTICULATED_CONTACT.md#offline-verification)
to reproduce the results. Keep the game on stock Jolt and require
the same contact cases for a future game-side rig. Leave this issue open.

## Coupled solver checks, 2026-12-20

The uncommitted JC2 solver (`joint_contact_jolt.hpp`)
completed both cold piles and the one-head impulse twice in the
temporary engine. It retained 360 pieces and 112 joints, slept all
120 members before the push, and stayed below 80 mm through all
1,082 steps. It handled 23 isolated active members across seven
partial steps. The original ground controls passed. The elevated
control failed at the knee, and the extra one-head control failed
at the wrist during support withdrawal.

**Keep this issue open.** Slot 4's right hand went at least 51.337 mm
inside its own torso in the ordinary ground test. The hand origin
moved 431.109 mm on step 763. On the single-head test it moved
365.441 mm on step 1,021. Both changes are present in saved physical
poses and transformed collision points. These are headless findings
without a new player or visual review. The altered response and higher
ground cost block use. Normal play is unchanged.

Run `py -3.15 -B tools/analyze_joint_contact.py --hands` from the
project directory for the two recorded hand windows. Use
`--check` for the [full measurements](../../docs/RUNTIME_M2_JOINT_CONTACT.md#offline-verification).
Before closing, preserve active component ownership and ground
support while resolving these self contacts. Verify continuous hand
motion, ordinary impulses, sleep and withdrawal, all remaining
cases and cost, and obtain visual review.

## Private solver checks, 2026-12-19

The [engine test and step history](../../docs/RUNTIME_M2_JOINT_LOADS.md)
used fresh eight-actor rooms at 60 Hz with the original shapes and
registration. Neither change to collision construction or registration
was active. The unmodified Steam and private controls matched in both
rooms. The coupled solver (`joint_load_jolt.hpp`) is disabled.

* **Elevated pile.** The original knee gap was 93.709 mm at step 53.
  The new peak was 60.426 mm, but at step 54 all 157 points of the
  right foot on actor 2 lay 230–455 mm below the floor. No body slept
  during 722 observations. The push and support withdrawal did not run.
* **Ground pile.** The original 36.578 mm peak stayed within the limit.
  The changed run reached 33.904 mm, then lost the solver after step
  569 as one head woke separately. The original solver finished the
  altered run. Its successful room result cannot qualify the change.

These are headless measurements from the direct physics poses, with
no new visual evidence or player approval. The older images below
cover different rooms. Keep this issue open until the same solve
respects joint and floor contact, supports partial wakes, and passes
the full two rooms including sleep, push, support removal and a fresh
visual review. The [saved evidence check](../../docs/RUNTIME_M2_JOINT_LOADS.md#recorded-checks)
reproduces both rejections without installing the temporary engine.

## Disabled reference checks, 2026-12-18

The [joint safety replay](../../docs/RUNTIME_M2_JOINT_SAFETY.md)
covers the first trapped ankle and a separate ledge contact.
The unchanged controls still fail. The two corrected cases stayed below
80 mm through settling, a push and a 120 mm floor withdrawal. The wider
sequence stopped on a different impact in the elevated pile. No change
was enabled in the installed game. The collision construction and
registration candidates remain separate.

These are unedited views of the actual R4 character in temporary rooms,
seed 1703, local `4c90dcdc` with changes, Steam Godot 4.7.2, Forward+,
Jolt at 60 Hz. Each sheet shows two simultaneous orthographic views of
one world. The upper half covers the fall and the lower half concentrates
on the feet. Read the step numbers left to right. Blank panels after the
first failed solve are intentional. The displayed pose can trail the
physics server by one step. The images document appearance only.
The local archive `resident-joint-review-20261219.archive.json` retains
these four sheets and the manifest with hashes and capture IDs.

| Far origin, two-hand attack | Cold ledge, idle |
|---|---|
| Far-origin unchanged control (`resident-far-m.png`) | Ledge unchanged control (`resident-ledge-m.png`) |
| M stopped at step 59. The sole already intersects the floor. | M stopped at step 19. The failing server pose had yet to reach the camera. |
| Far-origin support response (`resident-far-s2.png`) | Ledge support response (`resident-ledge-e2.png`) |
| S2 completed step 841. The shoe still disappears partly below the floor as the ankle moves, especially around steps 54–64. | E2 completed step 841. The feet stay near the upper face through the initial impact and follow the lowered slab. Part of the resting actor leaves the fixed frame. |

Every authoritative record matched its headless counterpart. The views
show no obvious launch in the sampled images. They do not cover the
separate crawl contact, every angle, a reload or the installed build.
The [foot measurements](../../docs/RUNTIME_M2_JOINT_SAFETY.md#results-of-the-separate-reference-checks)
still show 121.6 mm of collision geometry below the floor at step 62
in the translated attack. At ledge step 15 the measured depth increased
from 41.1 to 80.3 mm. These distances measure penetration independently
of joint separation. Boot clipping, full visual review and player
acceptance remain open.
The [separate heavy impact check](../../docs/RUNTIME_M2_JOINT_SAFETY.md#h1-result-and-stopping-decision)
was rejected. The wrist reached 143.099 mm at step 68 in the eight-body
drop. No image documents this last case. The gap comes from the direct
physics state. Preserve the first impact, the full hand contact set and
the 80 mm rule when reassessing how the solver distributes the load.

## Open resident reference case, 2026-12-17

The [unchanged M control](../../docs/RUNTIME_M2_CONTACT_IMPLEMENTATION.md#first-safety-failure)
exceeded the 80 mm rule at 60 Hz. In the far-origin room the
left ankle of the two-hand attack pose reached 82.121 mm on step 59.
A second control reproduced the first failure. The physics server and
direct state agreed. The scene still showed the preceding step. The older
packaged checks below sampled at a different cadence and remain scoped
to those builds.

Use the [retained replay](../../docs/RUNTIME_M2_CONTACT_IMPLEMENTATION.md#reproduction)
to inspect the stopped state. Neither replacement ran in that room.
Require a safe reference on every solve, unchanged earlier behavior and
a visual check around that frame before closing the case. This original
capture was headless. See the later images above.

## Current correction — 2026-10-28

### Streamed static contacts — 2026-11-02

The real coal-mine rifle/exit test exposed a stale physics RID while its native
collection owner remained alive (`reports/frontier_expedition/20261102T090258910289Z`).
Owner validity alone was insufficient. Contact classification now reads live
PhysicsBody properties; server-owned static support uses a short fresh world ray,
never a layer query against the old contact RID. Support loss still releases rest.
Source debug/release libraries rebuilt; 33 support checks and four-direction
corpse walk-over pass in `reports/checks/20261102T090817955755Z_zombies`.
Matching package repeats support/walk-over checks at
`reports/checks/20261102T094000735287Z_zombies_pack`. Actual installed executable
clears thirteen mine residents, walks out and drives home without the stale-RID
error (`reports/frontier_expedition/20261102T093348769676Z`). Artifact identity is
in [Frontier evidence](../gameplay-expansion/frontier-evidence.json).
This closes the reproduced streamed-contact error, not repeated endurance or
universal ragdoll stability.

- Built-in Jolt now uses 16 velocity / 8 position steps at the unchanged 60 Hz
  physics tick. Unsupported joint softness/ERP and shape-bias overrides are skipped.
- Removed repeated per-limb velocity/gravity suppression. Normal solver integration
  keeps the rig coherent under player load. Engine sleepers qualify for group
  rest; actual impacts and freshly verified support loss restore active dynamics.
  Expired contact owners are ignored; gentle player top loads are not new hits.
- Players can step over verified-resting corpses with at most 55 cm swept lift.
  Ordinary stairs remain 30 cm. Head/forward/landing sweeps and collision remain;
  active ragdolls are rejected. No moving-platform limbs, deleted joints, animation
  motors, self-collision exemptions or changes to health/dismemberment balance.

All ten packaged fixtures pass settle, impulse and 12 cm support-withdrawal phases.
Maximum separation includes every phase; the strict limit remains 80 mm.

| Fixture | Maximum separation | Initially settled |
| --- | ---: | ---: |
| Flat | 34.2 mm | 60/60 |
| Slope | 35.0 mm | 60/60 |
| Stairs | 35.2 mm | 60/60 |
| Rubble | 43.0 mm | 60/60 |
| Wall/corner | 45.2 mm | 60/60 |
| Ledge | 36.5 mm | 60/60 |
| Drop pile | 73.6 mm | 120/120 |
| Severed chains | 34.7 mm | 60/60 |
| Far origin | 56.2 mm | 60/60 |
| Ground pile | 31.2 mm | 120/120 |

[Matrix](evidence/queued-pack-stress.json), [build/command](evidence/queued-pack-stress-run.json).
Packaged support passes 31 checks; physical hit/severing regions pass 39; anatomy,
awareness, geometry reuse, behavior and step/slope contracts pass. Four-direction
actual-capsule walking reaches every destination without jumping, keeps joints
below 80 mm and returns all 15 bodies to rest after each crossing.
[Walk](evidence/queued-walk.json), [support](evidence/queued-support-run.json),
[regions](evidence/queued-regions-run.json).

Rendered ground-pile/stairs/severed fixtures pass with every body asleep.
Actual streamed forest contact, landing, loot-pause/resume, explicit wakes and
external impulses pass all 15 phases; 14 joints remain and 15 bodies sleep afterward.
[Rendered matrix](evidence/queued-graphical-stress.json), [forest](evidence/queued-forest.json).
Player movement/stance, doors, vehicle exit and real driving/suspension/parked-car
collision checks pass. Vehicle package evidence:
`reports/checks/20261028T082918413737Z_queued_pack/vehicle_physics_compatibility/`.

![Settled ground pile](images/ground-pile-jolt.png)
Installed Jolt package, 60 Hz, eight intact corpses: 120/120 asleep. Isolated
fixture without a world seed; not matching poses with the older comparison.

![Settled severed chains](images/severed-jolt.png)
Four intentionally severed death poses: 60/60 asleep. Detached pieces are not
joint explosions. Separate fixture, no world seed.

![Forest after interaction tests](images/forest-jolt.png)
Seed 1703 temporary streamed forest after all 15 phases; 15 bodies asleep.
Tree shadows darken the corpse. Different view/pose from older captures.
All three images inspected; motion is established by traces, not still pictures.
[Sources/hashes](images/2026-10-28.json). Player acceptance remains separate.

### Remaining / resume here

- Alternative **30 Hz physics** still fails four strict gates in pile/far-origin/
  ground-pile tests. This is not render FPS or the shipped 60 Hz tick.
  [Retained result](evidence/queued-30hz-unqualified.json), [run](evidence/queued-30hz-run.json).
  Do not offer lower physics rates without passing the same limits.
- Endurance, moving vehicle/door impacts, larger piles, lower-end CPU cost and
  player feel remain unqualified. Return with reproducible full contact/support/
  rendered evidence; no user save was changed.
- One region rerun expected the removed custom integrator despite six sleeping
  fragments. The corrected assertion requires normal integration and retains
  CCD/support-loss gates. [Original](evidence/queued-regions-old-integrator-assertion.json).
- One forest harness missed the immediate impulse sample: it saw 0.0988 m/s after
  damping and falsely rejected a moving corpse. Measuring authoritative state
  before the first wait records 0.320 m/s. Speed, displacement and articulation
  limits are unchanged. [Original](evidence/queued-forest-missed-first-sample.json),
  [corrected run](evidence/queued-forest-run.json).
- Earlier per-limb-freeze walking trials stretched joints and were rejected;
  their local logs remain. Current forest checks cover loot suspension, not a new
  fresh-process corpse-persistence qualification; historical persistence below
  predates this solver change. Captures used offscreen non-activating windows
  without requesting cursor capture.

Reproduce: `python tools/check_zombie_ragdolls.py --pack` includes corpse walking.
The results below retain the previous solver's failures; the new default matrix
supersedes them and their old task list, not arbitrary hardware/timestep behavior.

## Historical changes and verification — 2026-10-26

- A reproduced 12 cm support withdrawal left rotated resting parts floating. The
  old half-metre centre ray incorrectly accepted the lower floor as support.
  Cached real contact anchors now use a 5 cm verification segment. Wall contacts
  cannot qualify as ground; resting contact separation is checked too.
- Native contact islands now span different zombie anatomy owners, not just a
  corpse and its own detached limbs. Work runs once per physics frame, with a
  10 Hz support/settling graph, hashed body ownership and expired-body cleanup.
  Disabled/frozen subtrees are excluded. Joints remain connected throughout rest.
- Grounded passive damping is stronger; original airborne damping, gravity
  integration and CCD return when support disappears. No velocity cap, automatic
  death timeout, deleted joints, extra animation motor or collision exemption.
- Shared health, limb health, dismemberment balance, live AI and save schemas are
  unchanged. Test worlds are disposable; player saves are not modified.
- The new regression checks small support edits, rotated shapes, a three-owner
  stack, restored airborne settings and gravity. The stress matrix covers four
  death poses on flat ground, slope, stairs, rubble, a wall, a ledge, eight-corpse
  ground/drop piles, severed chains and far-origin coordinates. It retains strict 8 cm
  anchor, 120 rad/s angular and 2.5 m anatomy-radius gates.

## 60 Hz packaged headless stress results

Peak initial-settle joint separation; sleep count at the end of the settle window.
Each case also checks impulses and a 12 cm support withdrawal. Four corpses per
case, eight in the drop pile; all three phases must pass for a case to pass.

| Fixture | Peak anchor error | Settled bodies | Result |
| --- | ---: | ---: | --- |
| Flat | 66.6 mm | 60/60 | Pass |
| 20-degree slope | 53.4 mm | 60/60 | Pass |
| Stairs | 60.5 mm | 60/60 | Pass |
| Rubble | 70.1 mm | 60/60 | Pass |
| Wall/corner | 73.1 mm | 60/60 | Pass |
| Ledge fall | 86.7 mm | 60/60 | Fails initial 80 mm gate |
| Drop pile | 452.5 mm | 0/120 | Fails impact and rest; peak 261.3 rad/s |
| Severed chains | 58.3 mm | 60/60 | Pass |
| Far origin (1550,45,1550) | 80.4 mm | 45/60 | Fails initial/wake/support-edit gates |
| Ground-level pile | 70.7 mm | 15/120 | Bounded but fails rest deadline |

[Raw final matrix](evidence/pack-stress-final.json),
[exact command/hashes](evidence/pack-stress-run.json),
[failed assertions](evidence/pack-stress.log).
The earlier nine-case matrix at original damping failed 14 gates; the same nine
cases with final tuning fail 7. Adding the ground-level pile gives 8 failed gates.
That is improvement, **not** closure. In particular, do not round the far-origin
80.4 mm result down to a pass. Rejected trials and earlier results stay archived.

Passing ordinary interaction tests does **not** close the failing stress cases.
Instrumented physics timings include observer/spawn cost, not an uninstrumented
gameplay benchmark; another development task briefly ran graphical tests too.

Native debug/release compilation, 50 release health/anatomy checks and 31 release
awareness checks pass. Source regression suites pass anatomy, awareness, geometry
reuse (30), behavior (18), physical hit/severing regions (39), capsule step/slope
contracts and all 15 corpse reactivation phases. Final packaged equivalents pass;
the first package runner's anatomy/awareness **report-directory errors** were
retained and fixed by writing external-driver reports outside the read-only PCK.

The final support regression passes 31 checks, including airborne damping/CCD
restoration, native rest across three anatomy owners and expired-group cleanup.
Early stack assertions mistakenly read a stale `RigidBody3D.sleeping` scene
property after native-server sleep. The corrected test reads authoritative native
statistics; those earlier assertions are harness failures, not proof of suspension.
The contact-anchor-cache trial did not cure dense-pile chatter and was reverted.

Targeted flat/severed runs fail four gates at 30 Hz and pass at 120 Hz. These are
alternative **physics tick rates**, not render FPS measurements. The game remains
at its normal 60 Hz; do not lower that setting as a performance workaround.

Graphical forest interaction passes all 15 phases. Fresh-process packaged corpse
save/reopen passes 18 build / 9 reopen checks, including visible target selection,
rest and physical reactivation. It uses its own `gather_lifecycle_*` slot.
Graphical stairs/severed fixtures remain bounded but each leaves one corpse awake
at the eight-second settle deadline: those two failures remain open, despite the
headless passes. Captures are not evidence of zero motion or player approval.

The final graphical flat case passes, with 60/60 bodies asleep. The ground pile
fails rest (0/120 asleep) and its impulse-phase anchor gate. Actual held-tool combat,
shared/limb health, severing and world corpse restoration pass all 43 world checks.
The initial world-test launch omitted gameplay mode, leaving encounters disabled;
the runner now requests that required mode explicitly rather than bypassing spawn
admission. Its earlier failed launch remains in the local run history.

Hardware: i5-12450H (8 cores / 12 threads), RTX 4050 Laptop GPU, Windows 10,
Godot 4.7.2, 1080p graphical captures. Native/runtime identity is in the archived
run manifests; no new global solver iterations or GPU passes are introduced.

## Images

![Final flat fixture](images/flat-final.png)
Final packaged 60 Hz, isolated flat fixture: all 60 bodies asleep. No world seed.

![Unresolved ground pile](images/ground-pile-unresolved.png)
Final packaged 60 Hz ground pile: 0/120 asleep. This remains a failed case.

![Fresh-process corpse restoration](images/corpse-reopened-final.png)
Seed 1703, owned test slot, final packaged read-only reopen; intact visible corpse.

![Forest contact regression](images/forest-contact.png)
Earlier verified packaged link, temporary seed 1703 forest after all 15 interaction
phases. Different view/pose from the reopen; not a matching before/after pair.

![Earlier stairs failure](images/prior-stairs-window.png)
Earlier 60 Hz graphical stairs: bounded but 45/60 asleep at eight seconds.

![Earlier severed-chain failure](images/prior-severed-window.png)
Earlier 60 Hz severed chains: 45/60 asleep at eight seconds. White diagnostic
materials/camera differ from final gray fixtures. These failures are not erased.

Sources, hashes and build identity: [image manifest](images/manifest.json).
All images were inspected; user visual/motion approval is still required.

## Historical remaining work — superseded by current default results

- Diagnose initial-impact joint stretch and persistent contact chatter in the
  retained failing cases. The drop pile falls into a small area from up to 12.6 m;
  this is deliberately more severe than an ordinary ground-level death group.
  Return with reproducible frame/bone traces and compare solver/body geometry,
  not wider assertion tolerances or blanket collision suppression.
- Simple mass/angular/joint substitutions worsened other cases, so a constraint/
  geometry investigation is needed rather than shipping those trials. Retained
  failing fixtures and their existing gates are the prerequisite for that work.
- Require the full stress matrix, existing contact/loot/restoration regressions,
  and reviewed rendered motion before claiming broad ragdoll stability.
- Long-session piles, moving vehicles/doors against corpses, extreme speeds,
  lower-end hardware and aesthetic/player acceptance remain unqualified.
- [Earlier contact/save repair](../../docs/evidence/zombie_corpse_contact/README.md)
  retains its original failures, captures and narrower passing evidence.

## Reproduce / history

Run from the project folder:

```powershell
python tools/check_zombie_ragdolls.py
python tools/check_zombie_ragdolls.py --checks zombie_ragdoll_stress --stress-case pile
python tools/check_zombie_ragdolls.py --checks zombie_ragdoll_stress --stress-hz 30
python tools/check_zombie_ragdolls.py --pack --graphical --checks zombie_ragdoll_stress --stress-case stairs --stress-case severed
```

The complete campaign intentionally exits nonzero while any stress gate fails.
Pack checks require a fresh export with matching external native DLLs. The runner
retains commands, script/native/engine/PCK hashes, logs and every failed check.
Report folders are local and ignored; selected evidence is archived here.

Rejected trials: doubling terminal masses, reducing angular recovery to 0.05,
cone wrists/ankles, hinge substitutions and contact-anchor caching did not pass. Some substantially
worsened high-impact behavior; none is shipped. Their failed results are retained.

Code: [native anatomy](../../addons/world_runtime/native/zombie_anatomy.cpp),
[support regression](../../tests/zombie_rest_support.gd),
[stress matrix](../../tests/zombie_ragdoll_stress.gd),
[campaign runner](../../tools/check_zombie_ragdolls.py).
