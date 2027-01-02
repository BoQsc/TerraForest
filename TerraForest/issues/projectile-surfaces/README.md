# Projectile impacts and window damage

Enabled by default, 1 January 2027. The first shot cracks glass. The
second breaks it and continues at reduced damage. See the [feature cost
comparison](#feature-cost-on-the-normal-shooting-path) and [session checks](#window-restore-and-fleet-checks).
Independent device and player reviews are still open.

The default-on candidate `6486bbbff334034a684d10032544ea171d1e5666`
passed the staged automated gate with all 21 required probes current.
The [47 in-world checks](../../reports/checks/20270101T212604024298Z/run.json)
verify startup without arguments and switching off and on. The
[42 surface checks](../../reports/checks/20270101T213107966283Z/run.json),
[19 reconnect checks](../../reports/checks/20270101T213041371690Z/run.json),
[258 session checks](../../reports/checks/20270101T212648695639Z/run.json)
and [119 authority checks](../../reports/checks/20270101T213152614158Z/run.json)
passed with the same staged game files.

The original shot sweep stopped at the first contact. The window had a single
solid proxy for the timber and the glass. The quad pool deliberately excluded
trees, vehicles and doors to avoid leaving marks in midair.

## Reproduce

From TerraForest run the protected check below. It uses the native door,
window, model batch and block queries in a disposable scene. The fixed camera
faces a window backed by a concrete block. No saved game is required.

```powershell
py -3 -B tools/run_godot_check.py projectile_surfaces --isolated-render --timeout 120 --require "PROJECTILE_SURFACES failures=0"
```

**Player → Bullet marks, breakable glass and penetration** starts checked.
Clearing it for the session restores the previous shot behavior and clears
temporary marks. Existing window damage stays in the world.
The host controls whether hits can break glass and shots can penetrate cover.

With empty hands or a melee tool, aim beside the wooden rail and attack
twice. The first hit cracks the glass and the second shatters it. Shots and
swings share damage. A swing through an empty pane costs no tool wear.
The host sends the glass impact once, including to the player who swung.

Shoot through the glass beside the central rail, repeat at
the same window, then fire through the opening. Check the rail and the
outer frame from both directions. Test a rotated half-width placement,
then a protected window. Open a marked door, remove it and leave the area.

## Scope and return criteria

* Both the stock window and Bracken House's Twelve light casement share
  one glass damage state per placement across both sides. A crack stays
  inside the struck light. The next glass hit removes the glazing and
  leaves the bars, frame and hardware. Timber still blocks movement.
* To reproduce the original casement failure, hit its wooden dividers
  three times with a hatchet for 30/120 remaining, then hit the glass.
  Check that the glass cracks and the frame keeps its remaining 30 points.
  Existing frame damage stays in the save. Casement records use negative
  keys so a stock window with the same positive placement ID stays separate.
* Keep actor movement, crafting, door locks, native durability and firing
  permissions unchanged. Developer placement edits must retire the matching
  projection. Administrative protection takes precedence over glass damage.
* Verify a single reduced payload, no extra trigger action or XP, host-only
  damage and idempotent guest replay. Follow a public snapshot through a
  real reconnect. Compare identical costs before normal activation.
* Keep the original in-game effect choices, including particles off.
  Existing cues, window surfaces and effects are reused. The new runtime
  geometry, simulation and checks are original AI-assisted 0BSD code.

## Images and measurements

The [first baseline](../../reports/checks/20270101T150720628052Z/run.json)
and [repeat](../../reports/checks/20270101T152440570902Z/run.json) both
missed 12 assertions. The [view after two shots](../../reports/checks/20270101T150720628052Z/broken.png)
shows both tinted panes still present. The shooter aimed at the right half
from one metre. Both captures used the native window, seed 802 and a fixed
1920 × 1080 camera on a private desktop.

| Fixed operations | Baseline A | Baseline B | Trial |
|---|---:|---:|---:|
| 4,800 mark placements, µs | 20,347 | 14,792 | 10,487 |
| 1,200 updates, 96 marks, µs | 45,555 | 56,193 | 589 |
| 2,400 classifications, µs | 9,716 | 9,388 | 10,328 |
| Pool objects / static byte growth | 96 / 534,636 | 96 / 534,636 | 96 / 533,748 |
| Peak engine static bytes | 235,941,061 | 235,939,773 | 237,150,735 |
| Intact / first / second hit, GPU ms | .393 / .396 / .395 | .405 / .408 / .397 | .406 / 1.059 / .735 |
| Peak private commit, MiB | 1,185 | 1,182 | 1,290 |
| Peak dedicated GPU memory, MiB | 375 | 375 | 384 |

These are elapsed operation clocks and viewport render timings. The baseline
fixture left an unattached effects node at shutdown, corrected in the test
after the comparison. The [first trial](../../reports/checks/20270101T152507709391Z/run.json)
failed to compile the fracture lines. The [next trial](../../reports/checks/20270101T152530511930Z/run.json)
met the assertions but failed on duplicate signal bindings. The revised pool
shares a connection for marks on the same batch.

The [rendered trial](../../reports/checks/20270101T153449304910Z/run.json)
passed the native fixture. Inspect [the initial view](../../reports/checks/20270101T153449304910Z/intact.png),
[first hit](../../reports/checks/20270101T153449304910Z/cracked.png),
[break](../../reports/checks/20270101T153449304910Z/broken.png) and
[frame hits](../../reports/checks/20270101T153449304910Z/frame.png).
The trial adds a fourth capture, vegetation, boulder and reinforcement checks.
The process peaks therefore include different work. Do not infer the cost
of a single decal from those figures.

The projectile keeps its original owner, epoch, ammunition and remaining
segment. The second glass hit retains 45% of damage. Rifles can instead
cross one 12.5 cm timber panel or a normal unreinforced wooden door at a
near-normal angle with 30% damage. The glass and timber allowances never
stack. An open window takes no energy. The frame and rail stop shots.
Presentation uses the closest 32 damaged windows within the native hidden
placement budget. The public save section holds up to 4,096 records.

## Follow-up comparison

Run the protected cost comparison with and without the final two arguments
to compare simultaneous and sequential views.

```powershell
py -3 -B tools/run_godot_check.py projectile_surface_cost --isolated-render --timeout 120 --require "PROJECTILE_SURFACES failures=0" -- --paired-views
```

In the [warmed viewport](../../reports/checks/20270101T153721303032Z/engine.log)
the original two marks took 83–121 µs to set up. The first fracture took
519–1,023 µs and the broken frame with a backing impact took 107–113 µs.
GPU medians over 100 samples ranged from 0.749 to 2.415 ms for the original
marks, 0.777 to 0.802 ms for cracks and 2.291 to 3.432 ms for broken glass.
The [paired viewports](../../reports/checks/20270101T154023783386Z/engine.log)
reversed the order of the two targets. With 96 samples per order, median GPU
deltas in milliseconds were −0.018/+0.022 for intact, −0.421/+0.504 for a
crack and −0.801/+0.252 for broken glass. The sign follows the target order.
The extra setup work and the mixed GPU results prevent default activation.

The [menu trial render](../../reports/checks/20270101T154540434181Z/run.json)
passed 39 native fixture checks, including standard impacts and switching off
with a broken window. The placement, tick and classification runs took
9,357 / 546 / 10,738 µs. The pool used 96 new objects and 529,416 bytes.
Peak engine static allocation was 237,453,589 bytes and process peaks were
1,198 MiB private commit and 375 MiB dedicated GPU memory. Measured GPU time
for intact, cracked and broken windows was 0.391 / 0.398 / 1.464 ms.

The [restore-order reproduction](../../reports/checks/20270101T154845213613Z/engine.log)
failed one of 46 checks. Replaying a cold window placement in the save store's
actual provider order discarded its damage. Register the damage section
immediately after structures so the native placement exists before its glass
is restored. The check replays one placement using the world registrations.
It does not reload a complete world archive or reconnect another process.

After the registration fix, all four focused role contracts passed on the
working checkout. The protected headless runs covered [seven mark checks](../../reports/checks/20270101T154939508512Z/run.json),
[46 world and effects checks](../../reports/checks/20270101T155027143961Z/run.json)
and [39 surface checks](../../reports/checks/20270101T155105771401Z/run.json).
All three receipts confirm a private desktop and a zero exit code.

The first wider staged attempt was blocked. The working native libraries
differed from the staged libraries. The [isolated attempt](../../reports/checks/20270101T154425759486Z/run.json)
ran into the shared output limit before launch and the runtime inputs changed
while the menu was added. Later results are recorded below.

## Reconnect and mark lifetime

The [first ENet run](../../reports/checks/20270101T155836187832Z/engine.log)
established a local client, received a first crack, disconnected and used a
single-use return offer. The guest still saw cracked glass after the host
had destroyed it during the disconnect. Two assertions failed. An active
peer outside hearing range already received glass damage silently.

The activation step now sends a window snapshot on the reliable control
lane. Each message contains at most 224 records of 17 bytes. The next page
waits for the normal publication tick. A refused write keeps its cursor.
The guest checks the complete snapshot before replacing any records and
keeps live hits that arrived between pages. This path does not emit effects
or invoke damage. The ENet driver uses two separate placement sets on one
computer, with the terrain checkpoint already prepared. A physical two-PC
join and independent application restart require separate evidence.

The [19-check reconnect run](../../reports/checks/20270101T161202592766Z/engine.log)
passed. The guest recovered the break with no duplicate effect, retained a
newer hit during a 226-window transfer and could not clear host history.
The follow-up also requires a counted refusal on the host.

The [full Survivor session](../../reports/checks/20270101T160516105945Z/engine.log)
also caught a missing age field on retained impact entries. The script
stopped before restoring its shot callback and the remote fire clip check
failed. The inspection list now maintains ages while callers hold entries.
Normal mark expiration still uses the ordered ring.

The [Original player view](../../reports/checks/20270101T161017815993Z/engine.log)
passed 258 assertions with retained ages. [Admin authority](../../reports/checks/20270101T160904039146Z/engine.log),
[movement](../../reports/checks/20270101T160808399715Z/engine.log) and
[resynchronization](../../reports/checks/20270101T160845264520Z/engine.log)
also passed on the working libraries. The Original run confirmed the
remote fire clip once the observer reached its cleanup.

```powershell
py -3 -B tools/check_experience.py --run --id multiplayer.projectile_surfaces --id multiplayer.presentation --id multiplayer.movement --id admin.authority
py -3 -B tools/run_godot_check.py projectile_surface_cost --isolated-render --timeout 160 --require "PROJECTILE_SURFACES failures=0" -- --shot-pairs
```

The fixed-camera comparison uses four alternating pairs for each case.
The cases are an intact view, one shot at glass, two shots at glass and one
shot at the centre rail. A break adds a single contact with the backing
block for eight damage. All other cases require zero backing damage.
Each arm records all 80 frame intervals, render submission time, GPU time,
allocation deltas and elapsed shot time. Compare the last 64 frames for
steady rendering. Include all frames when looking for stalls. The check
runner collects GPU clock samples for this mode.

## Paired shot measurements

The [first comparison](../../reports/checks/20270101T161308216601Z/run.json)
and [repeat](../../reports/checks/20270101T161346264779Z/run.json) both
sampled 780 MHz throughout the timed sequence. These runs precede the
shared crack pattern, flat frame marks and shared tracer resources.
Each run measured 32 arms and 2,560 intervals, including the first
post-impact frame of each arm. Values in the table are medians of four
arm medians per run. Setup is elapsed time for complete shot delivery.

| Case | Default GPU ms A / B | Trial GPU ms A / B | Default setup ms A / B | Trial setup ms A / B |
|---|---:|---:|---:|---:|
| Intact | .920 / .920 | .920 / .920 | <.002 / <.002 | <.002 / <.002 |
| First shot | .917 / .924 | .934 / .934 | 7.36 / 9.51 | 11.27 / 11.06 |
| Both shots | .923 / .923 | .760 / .760 | 8.87 / 8.99 | 9.24 / 9.90 |
| Timber rail | .925 / .926 | 1.022 / 1.022 | 7.36 / 9.51 | 10.68 / 8.16 |

The original trial allocated 5 / 10 / 5 objects and 229,178 / 253,658 /
125,490 bytes for the three non-empty cases. The controls allocated
4 / 8 / 4 objects and 123,906 / 142,830 / 123,906 bytes. Peak private
commit was 1,201 / 1,197 MiB and dedicated GPU allocation was 384 MiB
in both runs. Complete process samples inside the comparison used
2,813 ms CPU over 6.82 s and 2,625 ms CPU over 6.19 s. The two
first-hit peaks of 27.41 and 23.68 ms and the 0.097 ms rail GPU increase
were repeatable concerns. Broken windows had one extra draw and used less
GPU time with the transparent surface gone.

## Addressing the first-shot stall

The [first shared-pattern run](../../reports/checks/20270101T162720662308Z/run.json)
and [repeat](../../reports/checks/20270101T162746763561Z/run.json) shared
the tracer mesh and material, reused a rotated fracture fan and bound the
existing quad shader to flat timber. The centre rail is recessed 2 cm.
Angled, scaled or ambiguous trim still uses projection. The original
per-hit procedural fan can be compared by appending `--uncached-cracks`
to the shot-pairs run.

Both runs sampled 780 MHz. Rail GPU time fell to .923 / .924 ms
against .923 / .925 controls. First-shot peak intervals fell to 11.78 /
9.66 ms. No interval in these two sequences exceeded 16.39 ms.
First cracks still cost .008 ms more GPU time than their controls.
Activation took 24.91 / 20.27 ms and allocated four objects and 279,647
bytes. The performance issue moved into preparation. Reusing the tracer
also changed the warm control's resource lifetime, so compare CPU time
within each pair, not across the old and new processes.

The [next comparison](../../reports/checks/20270101T163258714389Z/run.json)
and [repeat](../../reports/checks/20270101T163327566263Z/run.json) pass
the transparent fracture material directly to the mesh and skip the
redundant depth pass. Activation took 10.82 / 9.59 ms and allocated three
objects and 163,195 bytes. First-shot median setup was 236 / 228 µs versus
307 / 283 µs for standard fire. Two-shot medians were 447 / 453 µs versus
498 / 392 µs. The trial allocated 2 / 5 / 2 objects and 9,948 / 24,176 /
11,860 bytes for crack, both shots and rail respectively. Sampled GPU
clocks were 2,130–2,535 MHz. These runs cannot establish a GPU speedup
against the 780 MHz runs.

The same pair added 32 simultaneous marks to a moving test body. The
body used a fixed opaque box and a sinusoidal path over 96 updates.
Before sharing the tracking transform, 96 updates took 11.46 / 9.76 ms
in the first run and 5.06 / 5.90 ms in the repeat. Moving marks added
.04–.05 ms GPU time versus the unmarked box. These measurements include
the new effect. They do not establish parity with zero projected marks.

The revised [crack](../../reports/checks/20270101T163233377031Z/cracked.png)
and [frame marks](../../reports/checks/20270101T163233377031Z/frame.png)
were inspected from the fixed front view. The [full Survivor replay](../../reports/checks/20270101T162939481147Z/run.json)
passed all 258 checks. The [reconnect refusal](../../reports/checks/20270101T163109164846Z/run.json)
also passed with the explicit host rejection count.

## Isolated candidate checks

The focused staged checks used Git tree `b56f136b9bd69f33acd463d7f3b999b3ad463f75`
and the native libraries from the index. All nine protected receipts
recorded a private desktop and a zero exit code. The 849 assertions include
repeated outcomes in the two player views and the admin-only run.

| Probe | Assertions | Receipt |
|---|---:|---|
| Mark pool | 7 | [Headless](../../reports/checks/20270101T163729047180Z/run.json) |
| World impacts, effects and restore order | 46 | [Headless](../../reports/checks/20270101T163821648708Z/run.json) |
| Survivor session | 258 | [Rendered](../../reports/checks/20270101T163923520924Z/run.json) |
| Player replication | 91 | [Headless](../../reports/checks/20270101T164131567099Z/run.json) |
| Player resync | 11 | [Headless](../../reports/checks/20270101T164236609215Z/run.json) |
| ENet return and missed damage | 19 | [Headless](../../reports/checks/20270101T164304551327Z/run.json) |
| Native projectile fixture | 40 | [Headless](../../reports/checks/20270101T164329890132Z/run.json) |
| Authority | 119 | [Rendered](../../reports/checks/20270101T164353641239Z/run.json) |
| Original session | 258 | [Rendered](../../reports/checks/20270101T164516462818Z/run.json) |

The [next 13 probes](../../reports/checks/20270101T171646211879Z/run.json)
on tree `e0630b4d34bbb25865ce73fc1f499e6235a07023` recorded 799 more
passing assertions. These include [co-op construction](../../reports/checks/20270101T171736626501Z/run.json),
[co-op controls](../../reports/checks/20270101T171810948058Z/run.json),
[rendered doors](../../reports/checks/20270101T172022806926Z/run.json),
[server discovery](../../reports/checks/20270101T172521090549Z/run.json)
and [ride state](../../reports/checks/20270101T172645632378Z/run.json).
All 13 used a private desktop and exited cleanly. The [replication](../../reports/checks/20270101T173636576410Z/run.json),
[resync](../../reports/checks/20270101T173703365236Z/run.json) and
[authority](../../reports/checks/20270101T173724186933Z/run.json) repeats
passed too. The gate takes the newest result for each probe. Other builds
changed those inputs and a [later verification](../../reports/checks/20270101T175426124853Z/run.json)
stopped when the Woodcraft kit changed. Keep those attempts separate.

The consolidated staged check exited successfully against tree
`5e93583636f46a36b4884a9561ca87e86306cf78`. It accepted all 21 required
automated probes across 15 workflows. Six matching results were reused.
The [15 refreshed probes](../../reports/checks/20270101T183733264428Z/run.json)
recorded 965 passing assertions on private desktops, including
[co-op controls](../../reports/checks/20270101T183835753343Z/run.json),
[rendered doors](../../reports/checks/20270101T184005832207Z/run.json),
[replication](../../reports/checks/20270101T184202395125Z/run.json),
[resync](../../reports/checks/20270101T184225639168Z/run.json) and
[authority](../../reports/checks/20270101T184312376468Z/run.json).
The Original player view is an additional comparison. Seven broader
reviews remain open for admin persistence and reset, independent devices,
join and recovery under impairment, combat and continuing a saved game.
Automated success alone does not qualify default activation.

## Host restart with two live clients

The [first restart](../../reports/game_session/s04_projectile_restart/20270101T170910Z/run.json)
passed the 43 process assertions but failed the working-file guard during
unrelated changes. The [repeat](../../reports/game_session/s04_projectile_restart/20270101T182843Z/run.json)
passed the same assertions and all preservation checks. The production
session started a new host process with a new epoch over the same read-only
checkpoint. Both clients rejected stale admission, rejoined with fresh
invitations and resumed input. The original host, two clients and new host
exited with 8, 13, 13 and 9 passing assertions respectively.

The headless `check_game_session.execute` run used `game_session_restart`
with the [current protection receipt](../../reports/game_session/s00_protection_reconciliation/20270101T182825Z/run.json).
Two additional test settings brought the inventory to 4,640 files.
All previous hashes and all 4,265 pinned fixture members matched. No
saved files were rolled back. This check used the working native libraries
on one computer. It exercises session admission and input across a host
restart. The window-specific ENet test covers missed damage on guest
return. Loading a saved broken window after a full application restart,
independent computers and [physical multiplayer review](../../docs/REGRESSION_STATUS.md)
remain open.

## Earlier moving-body comparison

The [rendered fixture](../../reports/checks/20270101T165702797611Z/run.json)
and both [moving-group comparison A](../../reports/checks/20270101T165741380501Z/run.json)
and [comparison B](../../reports/checks/20270101T165817642761Z/run.json)
passed their functional checks. One pool-owned parent now tracks the
transform of each moving body. All 32 marks followed the same path and
disappeared on retirement. The following times include the 96 update calls.

| Metric | Run A | Run B |
|---|---:|---:|
| Clock samples during shot pairs, MHz | 780–810 | 780 |
| Enabling the trial, ms | 14.10 | 9.40 |
| First shot off / on, µs | 436 / 293 | 328 / 245 |
| Both shots off / on, µs | 467 / 417 | 472 / 505 |
| First shot off / on, GPU ms | .900 / .910 | .923 / .925 |
| Broken window off / on, GPU ms | .900 / .742 | .923 / .759 |
| Rail off / on, GPU ms | .902 / .902 | .925 / .924 |
| Moving group, 96 updates per arm, ms | 3.02 / 2.88 | 3.47 / 3.21 |
| Moving body with no marks, 96 updates, ms | .99 / .90 | .88 / .79 |
| Unmarked body GPU range, ms | .889–.899 | .900–.901 |
| Marked body GPU range, ms | 1.041 | 1.048–1.051 |
| Peak private commit / dedicated memory, MiB | 1,239 / 384 | 1,198 / 384 |
| Process CPU ms / complete sampled seconds during pairs | 2,516 / 5.56 | 1,891 / 4.96 |

Each comparison recorded 1,472 trial intervals and 1,472 controls. The
worst trial intervals were 11.57 and 8.87 ms. One control took 17.29 ms.
Peak engine static allocation reached 249,012,720 bytes. The two moving
groups allocated 67 / 65 objects and 369,536 / 217,592 bytes. Each took
1.31–1.75 ms to bind. Grouping reduced measured update work despite the
slower GPU clock, but the GPU comparison across those clock regimes is
inconclusive. In both new runs, projecting 32 marks adds about .15 ms of
GPU time versus a plain body. The second-shot CPU comparison also changes
sign. These earlier runs prompted the separate concrete, glass and fleet
comparisons below.

## Feature cost on the normal shooting path

The [unchanged run](../../reports/checks/20270101T193546464314Z/run.json)
and [repeat](../../reports/checks/20270101T193757946396Z/run.json) gave
two-shot medians of 707 and 492 µs with glazing enabled. The repeated
trigger sequence allocates five objects. The final implementation keeps
one visual per damaged placement and changes the crack overlay into the
existing frame mesh on a break. It restores the full frame bounds and
shadows. This removes one allocation and the deferred overlay deletion.

The [low-clock run](../../reports/checks/20270101T194004527216Z/run.json)
and [second run](../../reports/checks/20270101T204105116072Z/run.json)
each recorded 40 shot cases and four moving-body runs. Compare off / on
within each column. The hardware ran at different clocks between columns.

| Fixed case | 780 MHz | 2,400–2,535 MHz |
|---|---:|---:|
| Unchanged concrete hit, µs | 354 / 272 | 331 / 248 |
| Timber rail, µs | 326 / 261 | 322 / 313 |
| First shot at glass, µs | 585 / 294 | 355 / 289 |
| Two shots including the secondary contact when enabled, µs | 413 / 671 | 623 / 448 |
| Unchanged concrete hit GPU ms | .922 / .922 | .356 / .353 |
| Rail GPU ms | .924 / .923 | .356 / .359 |
| First shot GPU ms | .923 / .925 | .355 / .357 |
| Broken window GPU ms | .922 / .760 | .358 / .305 |
| Additional GPU ms for 32 projected marks | .14 | .04 |
| Process CPU ms / sampled seconds | 2,344 / 6.28 | 2,016 / 2.48 |
| Peak private commit / dedicated memory, MiB | 1,206 / 384 | 1,201 / 384 |
| Enabled p95 / p99 / maximum interval, ms | 3.28 / 3.83 / 11.70 | 1.95 / 3.73 / 11.68 |
| Enabled worst 60-interval mean, ms | 2.22 | 1.04 |

The [feature comparison](../../docs/FRAME_HEADROOM.md#feature-work)
separates like-for-like work from new contacts. Idle and one-hit cases
retained their draw counts. Median setup for a direct concrete hit and
for the rail stayed below the controls in both runs. The GPU differences
there were within .003 ms. A direct hit allocated two objects and 10,792
bytes versus four and 20,044. Peak engine static allocation was 248,480,682
bytes. One-time impact preparation took 39.9 / 40.0 ms during setup.
Re-enabling in play took 33 / 24 µs and created no new objects.

The break delivers three contacts for two rounds, including eight damage
to the backing block. That action allocated four objects and 20,864 bytes
versus eight and 38,968 for two ordinary impacts. Its setup medians went
in different directions, so there is no two-shot speedup claim. The first
break peaked at 5.88 ms of shot processing. Projecting 32 marks took
1.37–2.94 ms to bind and 2.95–4.98 ms total over 96 updates. No enabled
interval out of 3,584 missed the 13.11 ms reserve or the 16.39 ms deadline.
These measurements cover the fixed shooting scene. Whole-world travel is separate.

## Window restore and fleet checks

The [fixed scene](../../reports/checks/20270101T204803538060Z/run.json)
shows the [intact window](../../reports/checks/20270101T204803538060Z/intact.png),
[crack](../../reports/checks/20270101T204803538060Z/cracked.png),
[open frame](../../reports/checks/20270101T204803538060Z/broken.png)
and [later impacts](../../reports/checks/20270101T204803538060Z/frame.png).
The crack and frame captures matched the earlier render hashes after
the overlay reuse change.

In the [first fleet run](../../reports/checks/20270101T204139848464Z/run.json)
32 simultaneous chassis contacts filled the audio channels ahead of an
isolated wood impact assertion. The fleet sequence now runs after
the individual audio checks. All original assertions remain in place.
The [repeat](../../reports/checks/20270101T204838791839Z/run.json)
passed 50 checks. A real fleet vehicle carried 32 hits through movement
and parking. Raycasts and contact delivery took 4.52 ms combined and the
96 transform updates took .975 ms.

A [fresh engine process](../../reports/checks/20270101T204936222000Z/run.json)
accepted the previous process's public window section, hid the intact
pane on the matching placement and passed the next shot through without
dealing another hit. The [ENet repeat](../../reports/checks/20270101T205030261234Z/run.json)
also passed. These checks cover one computer. A complete Last World
round trip on separate devices and player visual acceptance remain open.

To repeat from TerraForest, pass the first run's printed `WINDOW_SECTION`
value into the second run. The value below is from the linked fleet run.

```powershell
py -3 -B tools/run_godot_check.py firearm_impacts --headless --timeout 180 --require "FIREARM_IMPACTS checks=" -- --vehicle-fleet
py -3 -B tools/run_godot_check.py firearm_impacts --headless --timeout 180 --require "FIREARM_IMPACTS checks=" -- --window-section=AQAAAAAAAAACABiuPgAAgD8=
```
