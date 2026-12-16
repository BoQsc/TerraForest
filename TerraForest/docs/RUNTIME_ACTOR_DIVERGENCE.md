<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Actor identity and worker calibration across ticks

16 December 2026 · [Milestones](RUNTIME_MILESTONES.md#m2-simulation) ·
[Ordered step design](RUNTIME_SIMULATION_DESIGN.md#one-timeline-and-one-writer) ·
[Earlier observer](RUNTIME_ENGINE_JOB_CLOCK.md#why-the-comparison-stopped) ·
[Offline verification](#reproduction)

## Decision

**Keep the last attempt reserved.** The private engine produces different
movement even with its scheduler collector disabled. A corrected reader
recovers the second worker control in two traces. The third control fails
in both. No engine performance comparison, route benchmark or gameplay
change follows from these results.

| Question | Answer |
| --- | --- |
| Where does equality first break? | At spawn after tick 14. Slot 3 gets a different X from the cosine of the same angle. The first changed digest input is position X at tick 15. |
| Would fixing the spawn points be enough? | The observed actor states reconverge. At ticks 39 and 158, equal yaw values produce different rotation matrices. At 158, changing one matrix element in an arithmetic replay changes the requested velocity. |
| Does the difference affect gameplay? | Work counts first split at tick 224. Route work differs at 312 and cumulative damage at 458. Discarding small differences in the hash would lose a useful warning. |
| Can scheduler samples price the critical path? | Job identity now follows the task to its join. State coverage still fails. The new third delay has a 16.083 ms gap between complete observations or interval edges. |
| How close is M2? | The ownership design is defined. A complete cost bound and equivalent behavior are still missing. One of two implementation comparisons has been used. Zero of two routes qualify. |

## Architecture implications

Keep the [existing decision](RUNTIME_DECISIONS.md#m2-complete-step-design)
for one ordered simulation step. Use Steam as the behavior reference. The
private engine can expose job ordering and missing observations. It cannot
establish a performance result for Steam while outcomes differ.

1. **Keep the actor turn at its observable position.** Prepare candidates
   from versioned inputs. Commit state, motion, collision response, animation
   and damage in the existing order. Include the exact input basis as well
   as angles, transforms, contacts and guard results in parity tests. Match
   the horizontal spawn inputs and repeat equal-angle checks before pricing
   a native movement path. Preserve the existing divergence tests even if
   aggregate counts match. No new quantization, collision tolerance or
   altered input has been adopted.
2. **Track completion independently of the tick that submitted work.**
   Keep the job ID, owning generation, actual body winner, pool task and
   worker lane through completion, join and last reference. A main-thread
   win can leave a worker wrapper alive. Budget admission, cancellation,
   retirement and the remaining handoff on the ticks that actually pay
   for them. The diagnostic follows observed jobs. It makes no change to
   the engine's scheduling or to gameplay ownership.
3. **Prove the whole path before implementation comparison.** The same
   proposed design must cover all three cases below. Replaying a different
   engine, optimizing only actor dispatch or treating unsampled time as
   savings cannot close that proof.

| Original route and tick | Remaining proof | Conditional ceiling for one interval |
| --- | --- | --- |
| Settlement 1990 | Saved collision shapes through registration, activation and the first contacts | Server 2,646 → at most 1,479 µs |
| Settlement 2360 | Engine execution, task completion, actual waits and handoff | Server 3,014 → at most 1,390.625 µs |
| Apartments 3010 | Pending cancellation, replacement, transforms and final destruction | Scene 2,364 → at most 2,044 µs |

Those ceilings come from the [prior feasibility calculation](RUNTIME_SIMULATION_DESIGN.md#return-to-the-three-original-overruns).
They already assume eightfold project improvement and free probes, with
other measured costs held fixed. No such savings are established. Keep
the decreasing-roster cross-checks at 2170 and 2530. These route tick
numbers are unrelated to the headless ticks below.

## First unequal actor

Slots, byte offsets and action indices start at zero. Tick numbers use
the engine clock. Arena construction happens after empty tick 14.
Tick 15 is fixed index 0, process frame 14. All 12 actors execute in
slot order throughout the 288-step witness.

The fixture places actors on a circle of radius 3. Slot 3 uses the same
double-precision representation of π/2 in both runs. Its recorded cosine
is 6.1230317691118863e−17 on Steam and 6.123233995736766e−17 on the
rebuild. Multiplying by three, converting to a single-precision vector
and adding the player position reconstructs the requested horizontal
position exactly. It also equals the observed spawn position. Slot 9
has a similar difference. The sine differences at slots 6 and 8 vanish
when converted to the final position.

<!-- witness:spawn -->
| Slot | Common angle | Term | Steam double | Rebuild double | Axis | Steam position | Rebuild position | Changed |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 3 | 0x3ff921fb54442d18 | cos | 0x3c91a60000000000 | 0x3c91a62633145c07 | x | 0x2553c800 | 0x2553c9ca | yes |
| 6 | 0x400921fb54442d18 | sin | 0x3ca1a60000000000 | 0x3ca1a62633145c07 | z | 0x40b80000 | 0x40b80000 | no |
| 8 | 0x4010c152382d7365 | sin | 0xbfebb67ae8584ca8 | 0xbfebb67ae8584ca9 | z | 0x4049b91f | 0x4049b91f | no |
| 9 | 0x4012d97c7f3321d2 | cos | 0xbcaa790000000000 | 0xbcaa79394c9e8a0a | x | 0xa61ed600 | 0xa61ed758 | yes |
<!-- /witness -->

The first different byte is **429** within the first 32-step actor hash
input, byte **8** in slot 3 immediately after its grounded and slide counts.
The witness regenerated all nine hashes in each capture. Earlier actors
and the tick header match. On tick 15 only position X and navigation
target X differ in the final records for slots 3 and 9. The 458
representable float steps for slot 3 span about 6.1 × 10⁻²¹ world units.
This is a numerical identity check, far below visible scale.

<!-- witness:stages -->
| Stage | Tick | Slot | First field | Steam | Rebuild | ULPs |
| --- | --- | --- | --- | --- | --- | --- |
| spawn | 14 | 3 | position.x | 1.83690953e-16 | 1.83697015e-16 | 458 |
| prepared | 15 | 3 | position.x | 1.83690953e-16 | 1.83697015e-16 | 458 |
| input | 15 | 3 | position.x | 1.83690953e-16 | 1.83697015e-16 | 458 |
| return | 15 | 3 | position.x | 1.83690953e-16 | 1.83697015e-16 | 458 |
| world | 224 | world | scans | 5 | 6 | — |
| actor | 15 | 3 | position.x | 1.83690953e-16 | 1.83697015e-16 | 458 |
<!-- /witness -->

“Prepared” follows the scripted player move. “Input” and “return” surround
the original native movement call. “World” and “actor” are the bytes the
historical hash consumed, including ordered slide peers and contact
geometry, behavior strings, clip and animation time. A ULP counts adjacent
representable values. The reader retains the sign of zero when comparing
bytes. Digest equality covers the observed fields only.

<!-- witness:spans -->
| Compared bytes | First | Last | Ticks | Result |
| --- | --- | --- | --- | --- |
| digest input | 15 | 26 | 12 | different |
| digest input | 27 | 38 | 12 | same |
| digest input | 39 | 100 | 62 | different |
| digest input | 101 | 157 | 57 | same |
| digest input | 158 | 302 | 145 | different |
| all stages | 15 | 27 | 13 | different |
| all stages | 28 | 38 | 11 | same |
| all stages | 39 | 102 | 64 | different |
| all stages | 103 | 157 | 55 | same |
| all stages | 158 | 302 | 145 | different |
<!-- /witness -->

## Rotation and movement

The first mismatch disappears from the original digest input by tick 27.
All captured stages match through 28–38 and again through 103–157.
At each subsequent split the prepared actor records still match. Inspect
the orientation **before** the motor. The same angle yields a different
result even in a fresh unit rotation computed without a physics query.

Of 3,456 paired motor inputs, 2,204 have identical yaw bits. For three of
those inputs a separately constructed upright rotation differs by one
float step in its forward Z component, shown as unit ZZ. The actual
body's forward Z component also differs by one step, shown as body ZZ.
The two columns measure distinct values. The unit test omits the body's
existing transform and scale.

<!-- witness:rotations -->
| Tick | Slot | Common yaw | Steam unit ZZ | Rebuild unit ZZ | Steam body ZZ | Rebuild body ZZ | Steam X speed | Rebuild X speed | Swap changes speed |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 39 | 11 | 0xbf51574f | 0x3f2f124c | 0x3f2f124d | 0x3f2f124a | 0x3f2f124b | 0xbfab5ebc | 0xbfab5ebc | no |
| 50 | 4 | 0x4014e78e | 0xbf2f96fe | 0xbf2f96ff | 0xbf2f96fa | 0xbf2f96fb | 0x3f458d57 | 0x3f458d57 | no |
| 158 | 3 | 0x40162d88 | 0xbf3342e2 | 0xbf3342e3 | 0xbf3342cc | 0xbf3342cd | 0x3f257675 | 0x3f257674 | yes |
<!-- /witness -->

At tick 39 the two real input fields that differ are `basis_x.x` and
`basis_z.z`. Position, requested velocity, yaw, steering and the
unconstrained displacement still match. After the motor the two outputs
differ in height and rotation. The number of slides matches, their
contact points differ. At tick 50 the separate rotation difference for
slot 4 leaves its final actor bytes equal on that tick.

At 158 both engines start slot 3 from matching prepared values.
Heading, yaw and base speed agree. Facing alignment differs, followed
by speed factor, requested X velocity and animation speed. The motion
return has a different height. The post-motion contact data differ as
well. No successful step-up was recorded for these three examples.

**Single-variable check.** The offline calculation matches the
[standing pursuit arithmetic](../addons/characters/runtime/zombie.gd#L1095-L1168).
It normalizes the horizontal forward axis and heading in single precision,
takes their dot product, clamps the speed factor and reconstructs the
unguarded vector. All 6,912 recorded expressions in S1 and P1 match
bit for bit. These expressions were recomputed at the probe boundary.
They describe a possible pursuit calculation even on ticks that take
another branch. They are separate from the actual velocity passed to
the [motor](../addons/player_runtime/native/movement.cpp#L205-L335).

For each of the three rows above the horizontal expression also matches
the actual motor input. Exchange only the recorded body ZZ component in
the offline calculation. At 158 the exchange swaps X speed between
0.646338761 and 0.646338701 in both directions. At 39 and 50 speed stays
equal. This isolates a sufficient input for the **arithmetic** discrepancy.
No alternate movement, contact or physics simulation was run.

The admitted 4.7.2 source routes scalar cosine through
[the utility function](https://github.com/godotengine/godot/blob/4.7.2-stable/core/variant/variant_utility.cpp#L47-L49)
and [the double and float overloads](https://github.com/godotengine/godot/blob/4.7.2-stable/core/math/math_funcs.h#L48-L53).
The [Euler basis](https://github.com/godotengine/godot/blob/4.7.2-stable/core/math/basis.cpp#L657-L669)
and [axis-angle basis](https://github.com/godotengine/godot/blob/4.7.2-stable/core/math/basis.cpp#L841-L856)
also use the trigonometric path. The unit rotation about up isolates
the cosine component. This localizes an observable math difference.
The exact Steam compiler, floating-point options, math library and
any additional physics differences remain unverified.

<!-- witness:motion -->
| Tick | Slot | Stage | Field | Steam | Rebuild |
| --- | --- | --- | --- | --- | --- |
| 39 | 11 | input | alignment | 0.97454202175140381 | 0.97454202175140381 |
| 39 | 11 | input | speed_factor | 0.97786262760991638 | 0.97786262760991638 |
| 39 | 11 | input | velocity.x | -1.33882856 | -1.33882856 |
| 39 | 11 | input | velocity.z | 0.778932631 | 0.778932631 |
| 39 | 11 | return | position.y | 0.000133461901 | 0.000133414287 |
| 39 | 11 | actor | slides | 2 | 2 |
| 158 | 3 | input | alignment | 0.36439278721809387 | 0.36439275741577148 |
| 158 | 3 | input | speed_factor | 0.4472980758418208 | 0.44729804992675787 |
| 158 | 3 | input | velocity.x | 0.646338761 | 0.646338701 |
| 158 | 3 | input | velocity.z | 0.29025349 | 0.29025349 |
| 158 | 3 | return | position.y | 0.000399289245 | 0.000399360666 |
| 158 | 3 | actor | slides | 2 | 2 |
| 224 | 1 | input | alignment | -0.69668370485305786 | 0.14031720161437988 |
| 224 | 1 | input | speed_factor | 0 | 0.25244974053424341 |
| 224 | 1 | input | velocity.x | -0 | 0.199257836 |
| 224 | 1 | input | velocity.z | -0 | -0.346699655 |
| 224 | 1 | return | position.y | 0.000133277965 | 0.000876308884 |
| 224 | 1 | actor | slides | 1 | 2 |
<!-- /witness -->

### First unequal work

The following table starts at the last split, tick 158. It lists the
first difference per group in the original actor records through tick
224. More actors differ at tick 160. By 180 all 12 differ on that tick.
That sequence does not establish a unique cause for each later change.

<!-- witness:propagation -->
| Tick | Slot | First changed field in group | Steam | Rebuild |
| --- | --- | --- | --- | --- |
| 158 | 3 | position.y | 0.000399289245 | 0.000399360666 |
| 158 | 3 | hit[0].point.x | 0.329481214 | 0.329478502 |
| 158 | 3 | hit[1].normal.y | 0 | -1.24249368e-07 |
| 163 | 3 | animation_time | 1.7898395876089734 | 1.7898396538363539 |
| 163 | 5 | velocity.x | 1.57064962 | 1.5706495 |
| 164 | 1 | crowd_steering.x | 0.59808284 | 0.5980829 |
| 164 | 4 | rotation.y | 2.20148087 | 2.20148182 |
| 224 | 1 | slides | 1 | 2 |
| 224 | 1 | hit[1].peer | absent | -1 |
<!-- /witness -->

At 224 slot 1 is in the same chase state and clip. The Steam horizontal
velocity is zero. On the rebuild the positive factor produces nonzero
movement. The [motion guard](../addons/world_runtime/native/actor_navigator.cpp#L321-L333)
returns early for negligible horizontal directions. Five Steam and six
rebuilt motor inputs have horizontal length squared at least 0.00001.
Slot 1 is the only additional one, and has two reported slides instead
of one. The second peer code −1 means neither the player nor a listed
resident. The counters are global, so attribution of an individual ray
to a specific actor would require a per-call record.

<!-- witness:work -->
| Field | Changed steps | First tick | Steam | Rebuild |
| --- | --- | --- | --- | --- |
| residents | 0 | — | — | — |
| contacts | 306 | 224 | 17 | 18 |
| scans | 247 | 224 | 5 | 6 |
| rays | 247 | 224 | 10 | 12 |
| sweeps | 247 | 224 | 5 | 6 |
| routes | 28 | 312 | 4 | 0 |
| damage_milli | 133 | 458 | 46200 | 56400 |
| action | 3 | 212 | configure | gap |
| corpse | 0 | — | — | — |
| active | 0 | — | — | — |
| remaining | 0 | — | — | — |
| bones | 0 | — | — | — |
| awake | 0 | — | — | — |
<!-- /witness -->

This comparison covers the full 576 fixed ticks in the earlier Steam
timeline and the current private calibration. Counts overlap. The
`action` row describes saved-body service. Its first difference varies
with cooperative scheduling. S1 versus P1 has configure versus gap at
ticks 116 and 212. The earlier private and Steam pair differed at 116 in
the other direction. Hold those differences separately from actor work.
The three publications in the detailed prefix retain their identities,
shape signatures and all nine rig blocks. The first damage mismatch
amounts to 46.2 versus 56.4 accumulated damage units.

## Evidence and bounds

One isolated rebuild, two unchanged Steam prefixes S1 and S2, two
collector-disabled private prefixes P1 and P2, then one private
calibration C. Stop there. Each prefix measured 8 empty ticks and 288
fixed ticks, including three 96-tick restoration slots. C retained the
same witness for the first 288 fixed ticks and completed the original
996 measured steps. The collector was enabled only for C. Every run
used AC, Legion Quiet Mode, the protected headless runner, 60 Hz
simulation and a fixed process cadence, seed 1703, the same saved
section and the original 384 source and native input hashes.

Each witness contains 14,124 ordered records. Twelve after creation,
then preparation, input, return and final actor records for every body
plus one world record per tick. The local script calls the original
motor once per actor turn and restores it at the end of the prefix.
The payload hash covers these records. Runtime IDs and initial awareness
timers are stored separately. Neither FPS nor time spent inside the
instrumented actor path is a measure of game performance here.

<!-- witness:inventory -->
| Run | Receipt | Witness SHA-256 prefix | Bytes | Compressed | Actor blocks | Rig blocks | Changed actor steps | Changed restore steps | Contacts |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| S1 | 20261216T150916098952Z | 7274cb1a2107b239 | 3546057 | 808838 | 9 | 9 | 0 | 2 | 5336 |
| S2 | 20261216T151102344650Z | 7274cb1a2107b239 | 3546057 | 808838 | 9 | 9 | 0 | 2 | 5336 |
| P1 | 20261216T151157788968Z | 6eabaf70bffe53bd | 3545917 | 808353 | 9 | 9 | 0 | 3 | 5331 |
| P2 | 20261216T151241175362Z | 6eabaf70bffe53bd | 3545917 | 808353 | 9 | 9 | 0 | 3 | 5331 |
| C | 20261216T151315541032Z | 6eabaf70bffe53bd | 3545917 | 808353 | 9 | 9 | 0 | 2 | 5331 |
<!-- /witness -->

“Actor blocks” and “Rig blocks” count matches out of nine against each
engine's own earlier control. “Changed actor steps” counts differing work
counters against that control. The older Steam controls at
`20261216T084317455998Z` and `20261216T092733271499Z` agree on actor
digests and work. The prior private control is `20261216T105903128301Z`.

<!-- witness:pairs -->
| Runs | Different IDs | Different timers | Different settings | Common orders | First motor tick | First digest input tick | Actor work mismatches | Restore mismatches |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| S1 / S2 | 0 | 0 | 0 | 1 | same | same | 0 | 0 |
| P1 / P2 | 0 | 0 | 0 | 1 | same | same | 0 | 0 |
| P1 / C | 12 | 12 | 0 | 1 | same | same | 0 | 1 |
| S1 / P1 | 0 | 0 | 0 | 1 | 15 | 15 | 58 | 2 |
| S2 / P2 | 0 | 0 | 0 | 1 | 15 | 15 | 58 | 2 |
| S1 / C | 12 | 12 | 0 | 1 | 15 | 15 | 58 | 3 |
<!-- /witness -->

All 12 IDs and timers change between P1 and C without changing the
witness bytes. The [host forces pursuit](../addons/characters/runtime/zombie_world.gd#L220-L224)
in this fixture. General awareness, gameplay ID ordering and arbitrary
spawns are outside this conclusion.

<!-- witness:full -->
| Block | Ticks | Digests | Actors vs prior | Actors vs Steam | Different work vs Steam | Rigs vs prior | Rigs vs Steam |
| --- | --- | --- | --- | --- | --- | --- | --- |
| empty | 8 | 1 | 1 | 1 | 0 | 1 | 1 |
| fixed | 576 | 18 | 18 | 1 | 336 | 18 | 18 |
| settle | 64 | 2 | 2 | 0 | 64 | 2 | 2 |
| loaded | 16 | 1 | 1 | 0 | 0 | 1 | 1 |
| bare | 16 | 1 | 1 | 0 | 0 | 1 | 1 |
| cleanup | 16 | 1 | 1 | 0 | 0 | 1 | 1 |
| ordinary | 300 | 10 | 10 | 1 | 69 | 1 | 0 |
<!-- /witness -->

C matches all 34 original private actor digests and all per-tick actor
work counters. Against Steam, 31 of 34 actor blocks differ, including
the loaded and bare blocks with matching counts. The ordinary service
rig hashes vary with publication timing. The 16-tick cleanup block also has matching counts and unequal actor bytes.

## Cross-tick calibration

The [reader](../tools/analyze_engine_job_clock.py) now verifies the
ticket, task, worker lane, delay sequence, completion and main join.
The [packed decoder](../tools/engine_job_records.py) checks for unique
task IDs and ordered, non-overlapping thread lookups. The body winner
and the worker running the wrapper can be different. The control
belongs to that wrapper. For example, the new second control belongs to
worker 5 even though main won the job and joined its task one tick later.

<!-- witness:tickets -->
| Control | Body | Job | Task | Born | Winner | Worker / Windows ID | Delay begins | Delay ends | Pool done | Join starts | Join ends |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| prior 1 | DetermineActiveConstraints | 5125 | 5122 | 132 | W2 | W2 / 23864 | 132 | 132 | 132 | 132 | 132 |
| prior 2 | UpdateBroadPhasePrepare | 9349 | 9350 | 232 | main | W2 / 23864 | 232 | 233 | 233 | 233 | 233 |
| prior 3 | UpdateBroadPhasePrepare | 13611 | 13612 | 332 | main | W4 / 14776 | 332 | 339 | 339 | 339 | 339 |
| current 1 | UpdateBroadPhasePrepare | 5119 | 5120 | 132 | W1 | W1 / 32424 | 132 | 132 | 132 | 132 | 132 |
| current 2 | ApplyGravity | 9358 | 9357 | 232 | main | W5 / 16508 | 232 | 233 | 233 | 233 | 233 |
| current 3 | UpdateBroadPhasePrepare | 13613 | 13614 | 332 | main | W8 / 32980 | 332 | 336 | 336 | 336 | 336 |
<!-- /witness -->

For each actual delay, remove 100 µs at each end **once**. Collect
complete reads from every overlapping armed tick on the same thread.
Exclude any partial or censored lookup. Do not interpolate across
process gaps or merge observed runs across tick boundaries. Verify the
indexed result against a separate scan from birth through join, including
the fully unobserved ticks. No lookup after the delay counts towards it.

The thresholds are unchanged. Require 15 or more complete reads and
at least 70% Waiting for **every** worker delay. Known work requires
two of three passing trials with 15 or more reads per tested interval
and the four respective thresholds of 65%, 70%, 70% and 60%. The earlier
report retains its historical decision using only the birth tick.

<!-- witness:known -->
| Trace | Job | Main running | Main waiting | Main joining | Worker running | Trial |
| --- | --- | --- | --- | --- | --- | --- |
| prior | 1 | 125/125 | 164/164 | 133/133 | 133/133 | pass |
| prior | 2 | 108/108 | 81/81 | 179/179 | 179/179 | pass |
| prior | 3 | 47/47 | 170/170 | 179/179 | 179/179 | pass |
| current | 1 | 127/127 | 190/190 | 178/178 | 178/178 | pass |
| current | 2 | 165/178 | 190/190 | 179/179 | 179/179 | pass |
| current | 3 | 179/179 | 179/179 | 179/179 | 179/179 | pass |
<!-- /witness -->

<!-- witness:pulses -->
| Control | Delay µs | Birth Waiting / all | Birth | Full Waiting / all | Ready | Other | Full | Trace gate |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| prior 1 | 2996.9 | 57/57 | pass | 57/57 | 0 | 0 | pass | fail |
| prior 2 | 2251.8 | 8/8 | fail | 59/59 | 0 | 0 | pass | fail |
| prior 3 | 23706.4 | 4/4 | fail | 4/228 | 224 | 0 | fail | fail |
| current 1 | 2429.4 | 93/93 | pass | 93/93 | 0 | 0 | pass | fail |
| current 2 | 2203.3 | 5/5 | fail | 52/52 | 0 | 0 | pass | fail |
| current 3 | 16391.2 | 5/5 | fail | 5/5 | 0 | 0 | fail | fail |
<!-- /witness -->

<!-- witness:windows -->
| Control | Tick | Complete reads | Waiting | Ready | Other |
| --- | --- | --- | --- | --- | --- |
| prior 1 | 132 | 57 | 57 | 0 | 0 |
| prior 2 | 232 | 8 | 8 | 0 | 0 |
| prior 2 | 233 | 51 | 51 | 0 | 0 |
| prior 3 | 332 | 4 | 4 | 0 | 0 |
| prior 3 | 333 | 0 | 0 | 0 | 0 |
| prior 3 | 334 | 0 | 0 | 0 | 0 |
| prior 3 | 335 | 25 | 0 | 25 | 0 |
| prior 3 | 336 | 124 | 0 | 124 | 0 |
| prior 3 | 337 | 0 | 0 | 0 | 0 |
| prior 3 | 338 | 71 | 0 | 71 | 0 |
| prior 3 | 339 | 4 | 0 | 4 | 0 |
| current 1 | 132 | 93 | 93 | 0 | 0 |
| current 2 | 232 | 5 | 5 | 0 | 0 |
| current 2 | 233 | 47 | 47 | 0 | 0 |
| current 3 | 332 | 5 | 5 | 0 | 0 |
| current 3 | 333 | 0 | 0 | 0 | 0 |
| current 3 | 334 | 0 | 0 | 0 | 0 |
| current 3 | 335 | 0 | 0 | 0 | 0 |
| current 3 | 336 | 0 | 0 | 0 | 0 |
<!-- /witness -->

“Birth” and “Full” here refer to sample selection from the same raw trace.
The second control had only 8 and 5 reads in its first tick. It passes
with 59 and 52. The third still fails twice for different reasons.

* In the earlier third delay 224 complete observations report Ready and
  four report Waiting. Ready is distinct from Waiting. A sampled state
  does not measure continuous time in that state.
* In the new third delay only five complete reads fall inside the window.
  The sampler misses ticks 333–335. The first subsequent read starts
  109 µs after the delay ends in tick 336. The trace cannot distinguish
  the worker's execution, waiting and readiness during the gap.

<!-- witness:coverage -->
| Trace | Control | Complete reads | Interior µs | Largest gap µs | First post-delay read µs | Join end after delay µs |
| --- | --- | --- | --- | --- | --- | --- |
| prior | 1 | 57 | 2796.9 | 1438.3 | 6.4 | 306.3 |
| prior | 2 | 59 | 2051.8 | 384.4 | 19.0 | 322.8 |
| prior | 3 | 228 | 23506.4 | 10511.0 | — | 714.2 |
| current | 1 | 93 | 2229.4 | 24.0 | 0.0 | 140.6 |
| current | 2 | 52 | 2003.3 | 458.4 | 16.4 | 728.1 |
| current | 3 | 5 | 16191.2 | 16082.8 | 109.0 | 1780.2 |
<!-- /witness -->

“Largest gap” is the maximum distance between consecutive complete
lookup edges or a trimmed boundary and the nearest complete sample.
“First post-delay read” starts after or at the untrimmed end and must
finish by the join. A dash means no such complete read. These distances
describe coverage. No scheduler duration or game saving is inferred.

## Cost of the offline reader

The only performance measurement here is for decoding the same two
saved traces. H selects the historical birth tick and materializes
whole lanes. F follows jobs through tick windows, seeks by lookup end
and accumulates states in one pass. Each set includes all three known
trials and three worker controls. Timing excludes file reads, initial
trace validation, the independent full scan and report formatting.

Each trace had two warm unchanged batches followed by four pairs in
alternating order. Each batch contains 256 sets. On the prior trace
the baseline thread CPU spread was 15.625 ms per batch. On the new one
it was 218.750 ms. Across the four pairs the smallest CPU reductions
were 281.250 and 656.250 ms respectively. The observed spreads correspond
to 61 and 854 µs per set. Smaller regressions could be hidden by that
variation. Windows CPU accounting here advances in 15.625 ms increments,
so short differences between CPU and elapsed totals have limited precision.

<!-- witness:batches -->
| Trace | Pair | Reader | Total CPU ms | Total wall ms | CPU µs / set | Wall µs / set |
| --- | --- | --- | --- | --- | --- | --- |
| prior | base 1 | H | 484.375 | 517.252 | 1892.1 | 2020.5 |
| prior | base 2 | H | 500.000 | 497.095 | 1953.1 | 1941.8 |
| prior | 1 | H | 484.375 | 509.850 | 1892.1 | 1991.6 |
| prior | 1 | F | 203.125 | 191.076 | 793.5 | 746.4 |
| prior | 2 | F | 187.500 | 183.751 | 732.4 | 717.8 |
| prior | 2 | H | 468.750 | 492.947 | 1831.1 | 1925.6 |
| prior | 3 | H | 500.000 | 505.506 | 1953.1 | 1974.6 |
| prior | 3 | F | 187.500 | 186.503 | 732.4 | 728.5 |
| prior | 4 | F | 171.875 | 181.113 | 671.4 | 707.5 |
| prior | 4 | H | 500.000 | 502.651 | 1953.1 | 1963.5 |
| current | base 1 | H | 812.500 | 824.652 | 3173.8 | 3221.3 |
| current | base 2 | H | 1031.250 | 1019.233 | 4028.3 | 3981.4 |
| current | 1 | H | 1078.125 | 1184.335 | 4211.4 | 4626.3 |
| current | 1 | F | 359.375 | 354.444 | 1403.8 | 1384.5 |
| current | 2 | F | 312.500 | 311.710 | 1220.7 | 1217.6 |
| current | 2 | H | 1031.250 | 1041.295 | 4028.3 | 4067.6 |
| current | 3 | H | 1046.875 | 1061.861 | 4089.4 | 4147.9 |
| current | 3 | F | 312.500 | 315.009 | 1220.7 | 1230.5 |
| current | 4 | F | 375.000 | 429.705 | 1464.8 | 1678.5 |
| current | 4 | H | 1031.250 | 1035.041 | 4028.3 | 4043.1 |
<!-- /witness -->

The four timed pairs total 1,953.125 → 750.000 ms of thread CPU on
the prior trace and 4,187.500 → 1,359.375 ms on the current one.
The results describe a Python analysis tool. They confer **zero**
simulation budget credit.

<!-- witness:memory -->
| Trace | Reader | Lookups decoded | Lookup bytes | Reading objects | Live blocks | Live bytes | Peak bytes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| prior | H | 2859 | 34308 | 2859 | 354 | 19616 | 178780 |
| prior | F | 2190 | 26280 | 0 | 325 | 20104 | 73640 |
| current | H | 3647 | 43764 | 3647 | 337 | 18848 | 242900 |
| current | F | 2424 | 29088 | 0 | 314 | 19384 | 73640 |
<!-- /witness -->

One separate untimed invocation counted unpacked records and `Reading`
allocations. The indexed reader visits some records only to locate
boundaries. It consumes plain tuples directly. Python allocation tracing
records live blocks, live bytes and peak bytes for one result, excluding
the loaded input. The richer result keeps 488 and 536 extra bytes live
respectively for per-tick evidence, while peak traced memory falls in
both cases. These are neither all transient allocations nor process RSS.
The offline operation has no graphics workload.

## Return condition

This bounded investigation is complete. End the rebuild and diagnostic
series here. Keep the [existing M2 entry criteria](RUNTIME_SIMULATION_DESIGN.md#what-would-justify-the-last-attempt).
A future proposal needs an equivalent path on the intended engine, a
known-wake control or verified scheduler coverage for any wait claims,
and measured upper costs through publication, retirement, fallback,
scene completion, both physics servers and handoff. Replay the complete
costs on the retained cases including 2170 and 2530. Resolve the
comparable-clock requirement under Quiet Mode. Missing bounds, changed
work or negative margin keep attempt two closed.

Only after those conditions and separate authorization could the final
comparison run. The acceptance condition remains zero complete 60 Hz
steps over 3,000 µs on both reference routes, with the original parity,
resource and gameplay checks. The 61 FPS goal and runtime content
reserve remain unqualified.

## Reproduction

Run from `TerraForest/`. The default check verifies stored receipts,
all five streams, saved comparison decisions, both control traces,
reader measurements and the marked tables. It needs no game launch,
rebuild or restoration. The optional `costs` command measures only the
offline decoder again and writes no files.

```powershell
py -3 -B tools/analyze_actor_divergence.py check
py -3 -B tools/analyze_actor_divergence.py inspect --tick 14 --slot 3
py -3 -B tools/analyze_actor_divergence.py inspect --tick 39 --slot 11
py -3 -B tools/analyze_actor_divergence.py inspect --tick 158 --slot 3
py -3 -B tools/analyze_actor_divergence.py inspect --tick 224 --slot 1
py -3 -B tools/analyze_actor_divergence.py costs
py -3 -B tools/analyze_engine_job_clock.py check
```

Use `--left S2 --right P2` or `--left P1 --right C` with `inspect`
to change the pair. `report` prints all computed tables. Run the tests
from `TerraForest/tools/` with `py -3 -B -m unittest test_actor_witness test_analyze_actor_divergence test_analyze_engine_job_clock test_analyze_fixed_simulation`.
Synthetic tests require no captures. Evidence checks require the local
[retained store](DEVELOPMENT_RETENTION.md#actor-identity-2026-12-16).

The rebuilt executable SHA-256 starts `aa1ad89e633b0070`, the earlier
one `afa23c260f382d8d` and Steam `12310c74bdda7dcd`. Both private builds
use the same 4.7.2-stable source, prepared marker hashes, SCons 4.11.1,
llvm-mingw 20261215 x86_64 UCRT and recorded arguments. The new script
and launcher are local diagnostics. The single temporary workspace was removed after
verification. The admission is spent. The retained manifest contains
14 small records totaling 62,931 bytes, including the original probe
script and launcher as text. No engine binary, SDK or upstream source was
added to the project. Original code is 0BSD and this record is CC0-1.0.
