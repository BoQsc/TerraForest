# Zombie A in the world

## Active ragdoll and blast response, 1 January 2027

A surviving standing Zombie A now uses its physical bones for the
second heavy hit during a stumble in solo play. Walking, attacks, lighter
reactions and the first stumble still use the standard controller.
The new mode is temporary. It keeps the same actor, health, pursuit
target, injuries, population identity and damage rules.

An accepted barrel explosion keeps its seven metre radius and existing
damage curve. It now identifies the hit as a blast before dispatch. A
blast of at least 54 damage can topple a standing survivor directly.
Weaker blasts use the ordinary heavy response. The launch scales with
blast strength and adds lift. A second blast can push a falling body
again. A lethal hit transfers the pose to corpse physics.

During a fall the movement capsule is disabled. The physical bones start
in the evaluated pose with inherited motion and a contact impulse. A
bounded, damped torque across the waist guides the first 0.54 s. Collisions
and gravity decide where the body comes to rest. The live actor follows
the hips and the picker reads the physical pose. Pausing also freezes the
physical bodies.

Recovery needs support beneath the pelvis, low movement and a clear
standing capsule. A short clearance check toward shoulders or feet can
resolve contact with an obstacle. A low ceiling holds the body down.
The final chest orientation picks a face-up, face-down or side rise.
The rig turns with the body on the ground, then blends the actual joint
poses into the rise. A 0.22 s blend joins the normal walk or limp.
The navigator replans from the landing.

The deterministic directional path below still serves shared encounters.
The host owns damage and uses the same timed rise as the guest. The
existing snapshot cannot reproduce individual physical joint poses.
Explicit R4 keeps its previous heavy response. No new asset or save field.
Physical multiplayer needs replicated joints and tests for joining or
returning during a fall, including under impaired network conditions.

### Verification

Run `py -3 -B tools/check_experience.py --run --id player.zombie_combat`.
The physical fixture covers a two-hit fall, collision with a wall,
strong and weak blasts, a fatal follow-up, suspension, a low ceiling,
pelvis continuity and a moving recovery. The existing network fixture
retains its checks for directional poses, timing, contacts and injuries.


### Measured cost

Compare with `d19903a0` on a flat floor at 60 Hz. Pair two shamblers
with seed 417 and targets 9 m ahead. Alternate sides and tick order.
Use the six directions below and alternate a centered 1.36 m hit with
a 22 cm offset at 1 m. Run 278 ticks. For follow-ups send 5 damage
at ticks 36 and 44, starting heavy. For blasts send one torso hit at
tick 44, previously classified as heavy. Exclude one warm-up per batch.
Each case used 12 unchanged pairs followed by 24 comparison pairs.

Mean milliseconds per resident include hit dispatch. Actor time covers
ticks 44 through 235. Whole time includes actor and world updates for
all ticks. The last column gives the paired median absolute deviation
of whole time in the unchanged runs.

| Case | Actor before / after | Whole before / after | Baseline variation |
| --- | ---: | ---: | ---: |
| Light follow-up | 27.819 / 28.956 | 57.497 / 58.824 | 1.04% |
| Blast, 18 damage | 27.686 / 27.740 | 57.818 / 58.098 | 0.50% |
| Heavy follow-up | 17.785 / 19.454 | 48.949 / 50.857 | 0.78% |
| Blast, 115 damage | 31.201 / 19.886 | 62.281 / 51.964 | 0.65% |

Each side ran 26,688 measured ticks and 144 hits. Light and fringe
responses matched in tick count and final pursuit Z within 0.003 mm.
Their paired median whole-time changes were +0.54% and +0.42%. One
light pair differed by 26.4 ms. Median extra dispatch time to start
physical motion was 1.15 ms for a heavy follow-up and 1.19 ms for a
strong blast. The latter now replaces several seconds of steering
with a fall and recovery. Simultaneous launches can concentrate that
cost in a single frame.

Process CPU including both residents, physics and warm-up was 5.56,
4.92, 5.83 and 5.81 s in table order. Native physics runs outside the
per-resident script timers. Godot static memory peaked at 168.62 MiB.
Net retained allocations were 14,828 B / 2 objects, 3,200 B / 0,
718,920 B / 0 and 7,904 B / 0 across the paired batches. The headless
comparison uses unchanged geometry and shaders. Motion was reviewed
separately in an isolated render.

## Directional landings, 1 January 2027

The second heavy hit now determines how the resident lands and stands.
This supersedes the earlier account of the fall, rise and guest playback.
The trigger, damage, stagger window and recovery times are unchanged.
The rig faces -Z. It projects the blow onto the ground and measures
how far the contact falls to either side of the posed spine. Each
metre of lateral offset turns the fall by 3.1 radians, capped at 0.98 rad.
A nearly vertical impact uses the displaced contact or the previous step.
The body follows the angle between the four main directions without
turning its pursuit heading. For example, a 22 cm offset to the right of
the spine turns a straight backward fall about 39 degrees to the right.

* From behind, the zombie pitches forward, then pushes off into a kneel.
* From the front, the hips land before the shoulders. The torso curls up,
  the knees tuck in and the boots take weight before the body stands.
* A side blow drops the hip and shoulder in the direction of the blow.
  The lower arm braces the rise and the hips come over the feet.

The prone collision capsule follows the fall. Existing clearance, damage,
pause, leg collapse and death handling still apply. The model uses the
standard Humanoid57 rig, contact solvers and crawl transition. Shared
poses are limited to the local joints of the back and two side motions
at fixed 60 Hz samples. Entry, exit, recoil and the angle remain per hit.
No asset, save choice, damage category or explicit R4 selection changed.

The host and guest use the same pose solver. For a temporary fall the
last six padding bytes of the existing 69-byte resident record carry
rise progress with limb support, the angle with the rise flag, and the
animation cursor. A zero direction code keeps the previous playback.
Guests never decide damage or clearance. The transient recoil stays
local to the combat actor.

### Verification and cost

Run `py -3 -B tools/check_experience.py --run --id player.zombie_combat`.
The fixture checks the four directions, a rotated oblique hit, opposite
sides of the body, a glancing rib hit, the low collider, continuity from
floor to get-up and the guest's evaluated skeleton. It also checks knee
clearance during a sideways rise, including a delayed one under a ceiling.

Use the 278-tick comparison below against `0f29d8df`. In addition to
the four cardinal directions, include normalized (.63, 0, -.77) and
(-.72, 0, .70). Run 24 pairs of the unchanged controller first. Exclude
one warm-up pair per batch. Mean actor response times differed by
-0.19%, -2.60% and -0.41% for early, late and light follow-ups. The
paired median absolute deviations were 1.21%, 1.05% and 0.65%.

The uncached trial added 2.24% early and 1.79% late to actor
time. Reusing the solved joints gave the following mean milliseconds
over 42 pairs per batch. Actor time includes both hit calls and ticks
44 through 235. Whole time includes both calls and all 278 ticks of
actor and world updates.

| Follow-up | Actor before / after | Whole before / after |
| --- | ---: | ---: |
| Heavy at tick 44 | 11.327 / 10.223 | 30.247 / 29.127 |
| Heavy at tick 64 | 10.607 / 9.367 | 30.148 / 28.818 |
| Light at tick 44 | 17.819 / 17.633 | 37.582 / 37.357 |

Each side ran 35,028 ticks and 252 hits. Reaction tick counts matched
in every pair. Final pursuit Z differed by less than 0.003 mm. The light
control remained within noise. Process CPU including both residents and
warm-up was 11.70, 12.41 and 14.45 s per batch. Godot static memory
peaked at 166.97 MiB. The first batch retained 5,178,188 B and
38 objects including setup, about 695 KiB above the identical-controller
run. Later batches retained 24,008 and 5,504 B and no extra objects.
These are net changes in live allocations. The headless comparison
exercises CPU work. No geometry, shader or render pass changed.
Review motion separately with an isolated render.

The moving guest replay uses 56 recorded snapshots per case, one
every four simulation ticks, and four presentations per snapshot at
60 Hz. Alternate 48 pairs after warm-up for each of the two sides,
back, front and two glancing angles. Repeating the original playback
gave mean differences of -2.82% to +0.51%. Comparing both versions over
64,512 presentations per side, mean receive and presentation time
fell from 22.14–24.42 to 14.43–16.49 microseconds per tick across
cases. Unchanged poses skip the repeated seek. Both versions together
used 0.39–0.44 s process CPU per batch. Peak static memory was
188.16 MiB. Paired batches retained at most 5,280 B and zero extra
objects. Snapshot size stayed at 70 B including the count.

A repeated face-down rise first exposed scale in the chest transform
when solving the arm. Extracting a clean rotation removed the errors.
Both guest wrists stayed within 1.4 mm of the host in 40 sampled poses
across the straight and oblique rises. This verifies local replay.
Physical devices, separate guest admission and impaired reconnection
still need the multiplayer acceptance runs.

## Knockdown on a second heavy hit, 1 January 2027

This updates the repeat-hit rule below. A heavy, cutting or firearm hit
during an active recovery step can put a surviving Zombie A on the
ground. The step must have advanced at least one physics tick. Multiple
contacts on that first tick cannot cause an immediate collapse. A light
hit, suppressed reaction or a hit after the step deals its normal damage
without knocking the resident down. The cooldown still governs the
first stagger. Aim for two torso hits with a PX9 to try it in play.

The second impact interrupts the step and adds directional recoil to
the opening of the existing fall to hands and knees. The resident
settles low at 0.89 s. At 1.38 s it tries to stand. If the standing
capsule is blocked, it waits low and checks again about every 0.12 s.
The rise uses the same poses with a separate clock, an arm brace, a
weight shift and a leading boot plant. At 2.68 s with clear headroom,
the normal controller can blend into pursuit or a limp. Attacks stay
locked for another 0.23 s and stagger for at least 0.8 s.

Further hits still damage the body. They cannot restart the recovery.
Lethal damage and loss of standing legs take priority. Knockdown alone
never records a leg injury or enables crawl attacks. Suspending the
resident pauses the sequence. No new saved fields, assets or variant.
The host sends the fall or rise cursor in two unused bytes of the
same 69-byte resident entry. Guests follow that clip and the host
transform. As with the stumble, the procedural limb and recoil offsets
run on the combat actor only. Explicit R4 keeps its previous behavior.

### Verification and cost

Run `py -3 -B tools/check_experience.py --run --id player.zombie_combat`
to exercise the commitment fixture. It covers the step cutoff, repeat
damage, suspension, guest playback, blocked standing clearance, return
to both gaits, leg collapse and death. Full physical multiplayer and
impaired recovery acceptance are separate from this local replay.

For the paired comparison against `98c213a2`, use the flat 60 Hz
shambler setup below with Godot 4.7.2, seed 417 and 278 ticks. Apply
5 torso damage at tick 36 and again at tick 44 or 64. Alternate center
and offset hits at 1.36 and 1.0 m and cycle the four directions below.
Use light melee at tick 44 for the control. Swap sides and interleave
the two residents. Drop the warm-up pair from each 25-pair batch.

Two identical baselines differed by -0.31% and +0.06% in mean actor
time across the two timings (paired median absolute deviation about
1%). Mean milliseconds for both hit calls and actor ticks 44 through
235, then the entire 278-tick encounter including host updates, were

| Follow-up | Actor before / after | Whole before / after |
| --- | ---: | ---: |
| Heavy at tick 44 | 28.324 / 18.069 | 56.994 / 47.373 |
| Heavy at tick 64 | 30.517 / 17.587 | 60.822 / 48.832 |
| Light at tick 44 | 27.885 / 27.924 | 57.647 / 57.855 |

Each side ran 20,016 measured ticks and 144 hits. Downed residents
spend fewer ticks in pursuit. These are different outcomes, so this
does not measure a navigation speedup. The control was within noise.
Process CPU for each complete candidate pair batch including warm-up
was 4.98, 5.19 and 5.64 s. Godot static memory peaked at 166.15 MiB.
Net live changes per paired batch were +14,856 B and two objects at
first use, then +3,200 B and zero objects each. These are retained
counts, not allocation totals. This was headless CPU work. No new
render passes, materials or geometry. Check motion separately in an
isolated render.

For guest playback, alternate 24 pairs of 128 snapshot, receive and
present calls at 60 Hz per pose after warm-up. Two original drivers
differed by 3.18%, -4.81% and -5.46% in mean time. Original versus
candidate means per cycle were 45.39 / 39.28 microseconds prone,
40.19 / 39.46 rising and 39.09 / 37.83 walking. The same 70-byte
single-resident packet was used throughout. The three paired batches
used 0.250, 0.234 and 0.250 s of process CPU, with zero net new live
objects per batch, 1,180 to 1,252 B retained and a 186.80 MiB peak.
The guest now holds and reverses the clip at the host's cursor.

## Directional recovery steps, 1 January 2027

For a surviving, standing Zombie A, the first accepted heavy stagger can
take a step. Keep the existing heavy, cutting and firearm categories,
the animation and reaction switches, and the 1.8 s stagger cooldown.
A second blow can still twist the pose and deal damage. It cannot reset
the footfalls. A lethal hit, leg collapse, sleeper or traversal keeps
its own transition. A nearly vertical impulse has no horizontal step.

Project the contact onto the posed spine and measure its distance
across the incoming line of force. A high, centered torso or head hit
on two sound legs can carry through for two steps (24 + 18 cm over a
0.60 s stagger). Low, limb, steep or glancing hits use the first step
and settle for the length of the existing 0.56 s hit clip. A lateral shove leads with the outward boot. A
front or rear blow moves the trailing boot first. A blocked step loses
its remaining travel. The navigator guards each moving tick and the
shared body slides once, without voluntary stair assistance. The
ordinary controller resumes pursuit, limping or attacking as appropriate.

After the short entry blend, the shared impact and leg solvers drive
the held hit pose. They plant one boot, lift the other and transfer
weight across the pelvis. A 125 ms blend returns the
legs to animation control. Stumble travel never winds the walk cycle.
The host owns the displacement. Remote display rigs still receive the
host transform and hit/walk clips, without the local procedural foot
or recoil offsets. No new asset, save field or network message.

### Reproduction and cost

Run `py -3 -B tools/check_experience.py --run --id player.zombie_combat`.
The commitment fixture covers both lateral directions, centered and
glancing blows, a wounded leg, a second heavy hit, a suppressed hit,
a vertical impulse, a wall and a ledge. For a cost replay against
`df370a92` use Godot 4.7.2 at 60 Hz with seed 417, a single shambler on
a flat floor and a forced target 9 m ahead. At tick 36 of 150 apply
5 damage to the torso from -Z, -X, +X and normalized (0.63, 0, -0.77).
Use relative points (x, 1.36, 0.10) with x alternating 0 and 0.22 m.
Repeat at y = 1 m for the low hit. Swap execution order after each pair.
Time hit dispatch, the next 50 actor ticks, and full host and actor work.

The original advanced another 19.6 cm through a frontal hit. Solving
the feet over continuous travel raised median actor response cost by
27.5% in four-encounter batches. Holding the underlying hit pose after
170 ms and disabling stair assistance narrowed that to 10.8%. Both
versions were rejected. A shorter entry and two bounded transfers
brought the two-step response back within noise. In 64 warm high-hit
pairs the original and new responses averaged 7.33 and 7.13 ms. This
uses 30 guarded ticks versus 23 in the 50-tick window. Dispatch rose
from 109 to 122 microseconds and animation work fell from 2.20 to
1.37 ms. Process CPU was 7.86 and 7.84 s over 4.99 and 4.96 s of
wall time. The shared process peaked at 166.7 MiB with zero net live
object growth. Median tracked growth was 64 bytes per encounter. One
candidate encounter grew by 231,520 bytes without a new peak.

A separate single-step run had a long outlier (85.7 ms in the response
window). To control for timing drift, replay two independent encounters
6 m either side of the origin in the same process, alternating update
order every physics tick. Swap positions and first update between
trials. With the internal profiler disabled, time each resident tick,
dispatch and world update separately. The 0.45 s version still cost
5.3% more over 48 paired single-step responses. Skipping only the last few solves
did not fix this. The final version plants through the hit clip, skips
the redundant leg solves during the planted interval and releases
into the next gait. No changes to the light-hit clock or cooldown.

In 24 unchanged pairs per height the median absolute deviation of
response differences was 1.8 to 1.9 percentage points. For 64 pairs
per condition on the final controller, mean response times in ms were
7.41 vs 6.92 for low hits, 7.77 vs 7.62 for high hits and 9.13 vs 9.19
for light hits. Full host and resident times were 34.75 vs 34.31,
36.19 vs 36.12 and 37.36 vs 37.44 respectively. The old stagger
occupied 27 ticks, the new ones 33 and 35. The extra settling time
reduces the number of pursuit ticks. Light hits occupied zero stagger
ticks and gave identical endpoints. The interleaved process peaked at
165.3 MiB. Treat sub-percent differences as noise. This measures
simulation on a flat fixture. The rendered review uses the same rig
and draw surfaces. It does not measure GPU cost or qualify an export.

## Stronger light hits during a swing, 1 January 2027

Zombie A scales light hits to 8 units per unit impulse, up from 7.
At full extension a strike now retains 64% of the torso reaction and
57% of the arm response, up from 48% and 39%. The underlying attack
clock, reach, injury conditions and stagger thresholds are unchanged.
Severe impacts and disabled limbs can still interrupt an attack.

For the comparison against `28a818f2`, replay both hooks at 60 Hz with
seed 417. Use distances 0.68, 0.85, 0.96 and 1.02 m, light hits after
15, 34, 43 and 51 ticks and 11 combinations of body part and angle.
Across the 352 cases each hook made one contact on tick 50 and ended
on tick 103. Six ticks after a blow on tick 43, mean torso deflection
for three chest strikes increased from 5.1 to 7.7 degrees. The matching
forearm hits moved the striking upper arm by 8.6 instead of 5.1 degrees.

The unmodified 352-hook runs differed by 3.54% during the response and
3.25% over the full swing. Long batches showed timing drift (7.6% in
the first comparison, 1.2% with shorter batches). To control for drift,
alternate the two residents after each individual swing and reverse
order and positions across passes. Seven warm pairs per case measured
2,464 swings and 261,184 physics ticks per version. Hit handling plus
28 active ticks averaged 1.478 vs 1.489 ms per swing. The paired changes
ranged from -1.16% to +2.20%, within the unchanged spread. Full swing
times averaged 5.158 vs 5.189 ms. The shorter batches sampled 6.44 vs
6.55 s of process CPU for 1,408 hooks each and identical 39,944-byte
tracked growth per batch. The paired process peaked at 162.1 MiB with
zero net live object growth after warmup. These are simulation timings
on Godot 4.7.2. No rendering, asset or network changes were required.

## Directional hit reactions, 1 January 2027

One impact driver reads the real contact point and the incoming direction
in the current skeleton's coordinates. The spine sets the height and
centerline for a blow, even when the resident is leaning. A chest hit
turns the ribs toward the impulse. A low hit folds the waist. The head
responds quickly to a direct blow and follows a body hit with a delay.
An arm hit deflects the struck segments. The knee turns about the current
hip-to-ankle line with a matching correction at the ankle to preserve
the boot position and orientation.

The layer settles over 0.46 s and carries any remaining deflection into
the next blow for 0.16 s. During a strike the shoulders resist some of
the force near contact. Evaluate the layer once after sampling the clip
and before testing the hand or mouth. Damage still comes from the
existing hit test. Staggers, disabled limbs, collapse, ragdolls and
explicit reaction suppression keep their existing rules. The host owns
the additive pose. Remote clients still receive the ordinary clip and
action time without the per-joint offsets.

The commitment fixture tests mirrored hits, a turned resident, limb
isolation, unchanged boot transforms, return to gait and a forearm hit
six ticks before contact. The rendered check uses the standard resident.
In the local 60 Hz replay on Godot 4.7.2, 13 contacts on each of the
alert walk and right hook were repeated 24 times per pass. Four passes
per implementation alternated the previous driver from `f45e7edf` and
the current one on the same rig. Both ran 2,496 hits and 114,816 sampled
frames. The mean time spent starting and applying each reaction went
from 194 to 177 microseconds. The shorter tail ends in 28 ticks instead
of 44. Both had zero net live object growth and shared a 164 MiB peak.
The full sampling loop averaged 1.16 and 1.13 ms per hit respectively.
Timings include variation between runs and exclude rendering.

## Standard pursuit and hit response, 1 January 2027

Worlds, Dev Spawner, population streaming and practice use the same
`zombie_a.gd` resident. One world host supplies the recipient, sighting and
native route. Fresh, awake placements face the nearest recipient with the
shambler profile. Persistent residents keep the encounter descriptor, yaw,
injuries and style from their records. Explicit R4 remains available.

- The shared pressure driver applies the encounter speed to an alert
  standing chase. Only confirmed sightings can shorten a valid route.
  Clearance across the approach keeps low obstacles relevant. The
  native step guard and character mover still own actual travel.
- A healthy standing hook can **start** at 1.15 m. The first 0.46 s of the
  swing can move the body up to 0.53 m along its initial heading. The
  **contact** test remains 1.03 m with the original hand, arc, wall and
  limb checks. The step cannot home in on a dodge. Explicit previews,
  compromised legs, crawling and door attacks get no extra step.
- Light hits add a local torso, head or arm reaction over the live pose.
  Another blow carries the remaining offset for up to 0.16 s. Severe
  hits still interrupt when the injury rules permit a stagger. The normal
  animation transition blends into the standing hit clip. New damage,
  hit timing and movement stay with the host. A replica does not run
  local attack logic.

Tune approach and step limits in `infected/pressure.gd`, the additive pose
in `infected/impact.gd`, and world collision and action integration in the
resident. Keep spawners, playtest controls and display rigs free of alternate
AI implementations. After tuning, run `py -3 -B tools/check_zombie_a.py sync`
and `py -3 -B tools/check_experience.py --run --id player.zombie_combat`.
The commitment fixture checks an early swing, short and long retreats,
overlapping blows, interrupted strikes, a denied guest spawn and remote
playback. Confirm the visual feel by crossing a group and applying two
quick body blows followed by a heavy hit.

### Group replay

On the same Godot 4.7.2 process, compare the resident and host from
`259ca090` with the standard controller using the same rig, native movers,
shared base and floor. Seed 417, fixed 60 Hz, six standing shamblers.
Alternate the order twice in each direction across still, retreat, staggered
arrival, circle, crossing, burst, chute, line, zigzag and a closed wall.
Each side completed 80,100 resident ticks. The old controller was in
attack for 3,068 of those ticks and the new one for 21,841. The closed
wall allowed no hits. Continuous retreat escaped in both versions.

Host plus actor timing averaged 197.92 and 198.14 microseconds per
resident tick respectively. The two halves measured 206.56 vs 203.47
and 189.29 vs 192.80. Whole-process CPU samples summed to 29.47 vs
29.11 s. Treat that as similar cost within replay variation. The median
live object change was 460 vs 461 and tracked memory rose by about
8.6 KiB per group. The shared process peaked at 164.3 MiB. One reusable
ray query now serves the entire roster. The headless replay measured
simulation only. Rendering and standalone export costs remain unmeasured.

## Combined character checkpoint, 31 December 2026

After the Survivor migration, the generator still expected a literal
library name on the mannequin. It now follows the production selector
through `survivor_package.gd` to `presentation.res` and fingerprints both.
The [first check](../reports/zombie_a_world/20261230T235644640838Z/console.log)
identified the previous package as stale. The
[rebuild](../reports/zombie_a_world/20261230T235706604362Z/console.log)
produced 23,099 vertices and 42,846 triangles. The
[repeat](../reports/zombie_a_world/20261230T235809744722Z/console.log)
reused the same package.

All [160 world checks](../reports/zombie_a_world/20261230T235720537869Z/console.log),
[41 character checks](../reports/zombie_a_world/20261230T235732749842Z/console.log)
and [24 legacy checks](../reports/zombie_a_world/20261230T235750834116Z/console.log)
passed on private desktops. Peak motion drift was 0.000506 mm.
The one-time checkpoint preserves the current default. Cost comparisons
below refer to the earlier packages. Repeat them with this package before
claiming a performance improvement.

The world creates Zombie A for ordinary encounters, population streaming,
authored sleepers and the **Zombie A** button in **Dev Spawner**. The
existing `zombie` spawn ID selects A. Choose **Zombie R4** in Dev Spawner
to request the legacy resident (`zombie_r4`). Both respect occupancy,
authority and placement checks. Existing switches that disable encounters
still take precedence. The standalone Zombie Lab keeps its own viewer
selection.

[Zombie A](../addons/characters/runtime/zombie_a.gd) uses Humanoid57 with all
57 original rests, parents and bone indices. Name aliases resolve the world's
anatomy and corpse attachment points. The runtime package holds 42,846
triangles split into 14 damage regions. The split preserves vertex weights.
The world uses the same navigation, health, severing, ragdoll and corpse
services for both actors. Each has a separate skin and collision cache.

The package samples A's yard gait, pursuit, wounded steps, strikes, clutch,
fall and crawl into animation tracks at 30 Hz or higher. Authored movement
advances by actual travel. Pressure controls approach speed, and the original
impact solver responds to the location and direction of a blow. Bruising,
arm disability, leg failure and recovery use the world's damage events.
A hook deals 22 HP, a bite 36 HP and a crawling bite 16 HP before world
modifiers. A held bite needs both hands to stay close and the mouth to
reach the target. A miss deals no damage. World traversal and sleeper
actions use Humanoid57 tracks with the world's action names and timing.
The optional yard vocal study remains separate from the world's sound system.

## Persistence and sessions

The existing native population and vitals layouts remain intact. Missing
`zombie_profiles_v1` data gives old saves the world default. Explicit R4
spawns retain their IDs through streaming and corpse restoration. The
optional section uses a 32-byte mask for IDs 2501 through 2756 followed
by sorted three-byte records for injured A residents. Each record has a
little-endian resident ID and one byte encoding bruises, arm function and
leg state. It contains no meshes or executable data.

Live session packets keep the existing stride. The high bit of the clip
length selects A. The high bit of the corpse visibility mask does the same
for the body replica. Unmarked packets decode as R4. Use matching versions
on both peers. Older clients may reject marked packets. Host physics and
contact remain authoritative.

## One source for Zombie A

Use the calibration yard for authoring and the world for integration.
The [yard opponent](../addons/addon_character_calibration/infected/lab_actor.gd)
owns the practice scene, player messages and exercise controls. The world
never instantiates an opponent to get its rig or to evaluate an attack.

| Change | Edit here | Consumers |
| --- | --- | --- |
| Appearance and bind pose | [Infected A](../addons/addon_character_calibration/infected/infected_a.gd) and the [production survivor selector](../addons/addon_character_calibration/mannequin.gd) | Yard and package generator |
| Body proportions, solver setup and optional studies | [Driver](../addons/addon_character_calibration/infected/driver.gd) | Yard, package generator and world |
| Distance cycle and limp | [Struggle](../addons/addon_character_calibration/infected/struggle.gd) | Live yard and sampled world motion |
| Approach speed, attack selection, timing, damage, bite pose and recovery | [Pressure](../addons/addon_character_calibration/infected/pressure.gd) | Live yard, sampled motion and world decisions |
| Bruises, limb failure, stagger, fall and ankle bite | [Injury](../addons/addon_character_calibration/infected/injury.gd) | Live yard, sampled motion and world decisions |
| Current and legacy providers for spawning, previews and replicas | [Zombie styles](../addons/characters/runtime/zombie_style.gd) | Spawner, population, world and multiplayer |
| World names, collision regions and mapping from actions to clips | [Rig adapter](../addons/characters/runtime/zombie_a_rig.gd) | Package generator and world |
| Terrain, target contacts, vitals, replication and persistence | [Resident adapter](../addons/characters/runtime/zombie_a.gd) and the existing world services | World |

Run the following command from TerraForest after changing any source above.

```powershell
py -3 -B tools/check_zombie_a.py sync
```

The [runner](../tools/check_zombie_a.py) follows the generator's literal
imports and the production survivor library. It records individual hashes
and their combined fingerprint in the receipt. The generator embeds that
fingerprint in the package. An unchanged recipe reuses the package. A
changed recipe regenerates it, then fresh Godot processes compare the
actual yard actor with playback and run the runtime and legacy suites.
A failed step stops the sequence. Run `verify` to detect stale data without
regenerating. Check the receipt's `recipe` if adding another dynamic load.

The package is generated data. Keep it with the addon and never edit it
by hand. The [sampler](../tools/zombie_a_motion.gd) converts the authored
curves to animation keys, mirrors the left strike and adapts traversal
and sleeper clips. Navigation and player collision remain host decisions.
The world uses the lab's canonical attack times for explicit requests and
varies the lead-in of automatic attacks within the yard's authored window.

## Local checks

From TerraForest, run each check through the protected wrapper. It performs
storage admission and keeps evidence under `reports/zombie_a_world`. The
approved aggregate report budget for this work is 6 MiB. No saved world,
native build, export or desktop input is needed.

```powershell
py -3 -B tools/check_zombie_a.py verify
py -3 -B tools/check_zombie_a.py runtime
py -3 -B tools/check_zombie_a.py legacy
py -3 -B tools/check_zombie_a.py rules
py -3 -B tools/check_zombie_a.py baseline
py -3 -B tools/check_zombie_a.py world
py -3 -B tools/check_zombie_a.py review
```

The packaged [character](../addons/characters/runtime/assets/ZombieA.res)
loads on ordinary startup. Only when regenerating that asset from the
[original work](../addons/characters/runtime/assets/ZombieA.LICENSE.txt)
use `py -3 -B tools/check_zombie_a.py bake` and repeat the checks. The
runtime never constructs the yard or reads a local build artifact.

## Initial promotion on 30 December 2026

The original appearance-only transfer was rejected. An intermediate
animation optimization flattened looping channels. The final sampler
preserves each changing key. The original promotion package SHA-256 was
`9aa1d927f58c16da883b0ffb0ce3a280fd14947dbd3d1e81311c85c4c35bbe4d`.

All paths below are local receipt directories under
`reports/zombie_a_world/`. Keep the failed receipts for comparison.

| Check | Receipt | Result |
| --- | --- | --- |
| Humanoid57 asset | 20261230T202211630878Z | All changing samples retained |
| In-memory integration | 20261230T202258602689Z | 146 passed, including profile round trip, staged actors, attack contact, broken hold, sleep, severing, injury, body and session replicas |
| Existing character suite | 20261230T202306283341Z | 41 passed |
| Explicit legacy gait | 20261230T202419865816Z | 24 passed |
| First two unmodified R4 baselines | 20261230T195503507654Z and 20261230T195512942149Z | 174 draws, 0.612 and 0.721 ms GPU |
| Final paired R4 | 20261230T202331001962Z and 20261230T202355777836Z | Same draw count, both pose sums 1287.264904 |
| Final paired A | 20261230T202343872867Z and 20261230T202407657700Z | Both pose sums 1177.450544 |

The joint comparison uses four times in each of walk, chase, left limp
and right limp. The maximum difference over the 912 measured joint
positions was 0.000316 mm. The render workload uses six actors and
864 animation advances after warmup. Its idle, walk and attack inputs
are the same for each model. Their movement and geometry intentionally
differ. The paired R4 control loads both providers so it also reflects
the new resident catalog's memory use.

| Six actors, repeated measurements | Legacy R4 | Zombie A |
| --- | ---: | ---: |
| Setup CPU, ms | 66.41 / 44.74 | 75.49 / 58.37 |
| Animation and joint CPU total, ms | 45.94 / 34.88 | 42.39 / 32.51 |
| Render CPU per frame, ms | 0.507 / 0.367 | 0.572 / 0.458 |
| Viewport GPU per frame, ms | 1.955 / 1.927 | 2.429 / 2.410 |
| Draw calls and primitives per frame, mean | 174 / 149,532 | 357.46 / 577,973 |
| New objects and static memory delta, bytes | 585 / 8,656,846 | 395 / 7,638,344 to 7,638,378 |
| Peak static memory, bytes | 257,612,524 | 257,612,512 |
| Video memory, bytes | 254,607,424 | 255,739,936 |

The two original baselines had lower GPU times and a peak of 228,435,320
bytes before both models were loaded. Machine timing varied, so use the
interleaved pairs to compare rendering. The user accepted the higher cost
of the full A default for this change. Sharing a single skin per archetype
allows native shape reuse after the first actor. The first unshared
six-actor setup measured 174 ms. The repeated animation loop measures
playback and bone evaluation only. It excludes AI, streaming and the
per-hit procedural response.

## Shared pipeline checks on 30 December 2026

The original unmarked package failed the freshness gate (212834453773Z).
The first playback comparison (213244724711Z) exposed up to 1.225 m
of joint drift when the sampler read global bone transforms outside the
scene tree. Sampling the actual attached skeleton fixed this. The next
comparison (213322477795Z) showed that a preceding clutch left the lab
actor's left fingers curled by 22.16 mm. Independent clips now start at
the lab actor's own ready pose, without carrying a preceding action.

The verified generator (213311028579Z) and reuse check (213356207053Z)
produced the same package hash. The baseline and subsequent runs share the
date prefix `20261230T` in `reports/zombie_a_world/`. The integration
receipt 213419227447Z records 160 checks including 1,824 joint samples
across walking, chasing, two limps, right strike, clutch, collapse and
ankle bite. Maximum position error was 0.000506 mm at the chosen key times.
The 2 mm limit is unchanged. This test compares individual clips and
contact clocks. It does not assert identical arbitrary transitions
between a live yard character and a streamed actor.

The final `sync` after centralising model selection passed with the same
inputs and generated package. The package digest and all source identities
are in the associated `run.json` files.

| Step | Receipt | Result |
| --- | --- | --- |
| Package | 214045293643Z | Reused the current asset |
| World and lab | 214424325243Z | 160 checks, same joint error as above |
| Character runtime | 214846751437Z | 41 checks |
| Legacy R4 | 215014240629Z | 24 checks |

### Pipeline measurements

The following pairs compare the promoted A before and after the shared
driver and generator changes. They precede the final change routing model
selection through Zombie styles. Run `world` twice on an idle machine to
repeat these measurements. Elapsed wait for a cooperative slot is separate
from the engine work.

| Same six actors and 864 advances | Before (211810207041Z, 211826200663Z) | After (213805745921Z, 213842096818Z) |
| --- | ---: | ---: |
| Setup CPU, ms | 62.88 / 79.19 | 48.34 / 45.55 |
| Pose CPU, ms | 35.19 / 29.77 | 30.06 / 29.70 |
| Viewport CPU, ms/frame | 0.492 / 0.433 | 0.414 / 0.408 |
| Viewport GPU, ms/frame | 0.792 / 0.786 | 0.785 / 0.786 |
| Draw calls and primitives per frame, mean | 357.46 / 577,973 | 357.46 / 577,973 |
| New objects and static memory delta, bytes | 395 / 7,642,174 | 395 / 7,633,208 |
| Peak static memory, bytes | 261,466,186 | 268,833,058 |
| Video memory, bytes | 255,739,936 | 255,739,936 |
| Pose sum | 1177.450544 | 1177.429454 |

The corrected curves change sampled joint positions. The separate
`rules` workload kept the same checksum (2233.567448), 1,200 samples,
10 attacks and 220 damage. The two original runs (211909122090Z,
211916261634Z) took 193 and 194 ms. Subsequent runs (213553732367Z,
213815135936Z, 213852402145Z) took 251, 195 and 317 ms. All added one
object. Static memory changed by −27,764 bytes before and −26,852 bytes
after. Peak usage was 191,186,315 and 191,200,246 bytes respectively.
The variation and higher peak need isolated follow-up before a performance
claim.

## Remaining checks

- Review complete-world startup, streamed crowds and frame cost on a quiet
  machine before release. If setup is still expensive,
  compare a prepared Humanoid57 collision packet against this reference.
- Compare severed seams at close range. A has its own damage partitions but
  no dedicated wound caps. Keep the legacy cap meshes on their own rig.
- The guest displays A's action clips, phase and corpse pose. Live impact
  deflections and arm injury overlays run on the host. Review those details
  in a real two-client session before claiming visual parity.
- The integration suite uses in-memory population and session data. No
  actual save, interactive Last World run or exported package was tested.
