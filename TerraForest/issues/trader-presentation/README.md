# Trader and vehicle occupants

Implemented on 1 January 2027. The shopkeeper, civic preview and vehicle
occupants use the shared selection in normal play. The default is Survivor.
Original remains available by explicit choice. Visual acceptance by the
user and a two-machine playtest remain open.

## Reproduce

Start a Survivor world and approach the shop. Compare the shopkeeper,
the civic building preview, both seats on a trader ride and a shared
vehicle against the player. On `9024bda1` the shop, preview and every
seat construct R11 directly, including both boat benches. The player's
saved selection has no effect on those models.

## Images

The [fixed scene](../../tests/human_presentations.gd) uses no saved world.
The comparisons use the protected Windows renderer and a 38° camera. See the
[image manifest](images/manifest.json) for provenance.

![R11 shopkeeper](images/before-idle.jpg)

Baseline at the counter with the woven outfit and all layers visible.

![R11 occupants](images/before-seated.jpg)

Baseline passenger and driver. The test removes the vehicle shell to
show the seated pose, fittings and separate clothing IDs.

![Survivor shopkeeper](images/after-idle.jpg)

The same shopkeeper in the 301–303 outfit, using the player's shared skin.

![Survivor in motion](images/after-walk.jpg)

Walking toward the vehicle with the boots and hood attached.

![Early seated comparison](images/early-seated.jpg)

In the first fitting the driver's hands sat too low on the wheel.

![Seated Survivors](images/after-seated.jpg)

The revised hand targets bring the palms up to the rim. The trail outfit
belongs to the passenger. The seated pose is static and has no steering
animation or finger grip.

The [110° cabin view](images/interior.png) and
[55° exterior](images/exterior.png) use the actual SUV and an unequipped
passenger. [Capture receipt](../../reports/checks/20270101T104542125522Z/run.json).

## Implementation and reproduction

[View selection](../../addons/player_runtime/view_selection.gd) resolves
the current human provider. [Human display](../../addons/player_runtime/human_display.gd)
attaches the existing Survivor mesh library or the explicit Original model.
One resident is parked during streaming. The
[seat adapter](../../addons/player_runtime/trader_seat.gd) also handles
restored vehicles, both shared boat benches and replicated car riders.
The [civic viewer](../../reviews/civic_buildings/viewer.gd) uses the same
factory. A provider change replaces only the rig. The player keeps their
camera and movement settings, including the local H01 override.

Run from TerraForest. The default path is exercised without a provider flag.

```powershell
py -3 -B tools/run_godot_check.py human_presentations --isolated-render --timeout 150 --require "HUMAN_PRESENTATIONS failures=0" -- --lab-exclusive-runtime --paired-humans
py -3 -B tools/run_godot_check.py human_presentations --isolated-render --timeout 200 --require "HUMAN_PRESENTATIONS failures=0" -- --lab-exclusive-runtime --paired-humans --gpu-humans
py -3 -B tools/run_godot_check.py game_session_controls --isolated-render --timeout 200 --require "ISLAND_RIDE_OK" -- --lab-exclusive-runtime --island-ride --vehicle-fleet --passenger-check
```

## Checks and remaining work

The [first harness](../../reports/checks/20270101T102610851239Z/run.json)
mistook the original controller's empty body field for a lab rig.
The [camera-mask case](../../reports/checks/20270101T102808590898Z/run.json)
submitted zero standing trader draws when layer 20 was excluded. Its GPU
times cannot serve as a visible comparison. The [visible baseline](../../reports/checks/20270101T102723771267Z/run.json)
failed both mesh identity assertions. Ride [state](../../reports/checks/20270101T102646918747Z/run.json)
and [payments](../../reports/checks/20270101T102918627942Z/run.json)
passed separately. Verify at the counter, in motion and in a vehicle with
the same fixture. Keep actual restart, remote peer review and visual
acceptance distinct from the fixed scene.

The [civic interaction](../../reports/checks/20270101T104223343417Z/run.json)
and [rowboat](../../reports/checks/20270101T104338504769Z/run.json) checks
passed, including loss of line of sight, unchanged stock on re-entry,
distinct outfits and cleanup. The [first island launch](../../reports/checks/20270101T104424880217Z/run.json)
omitted the vehicle fleet and could not book a journey. With
`--vehicle-fleet`, the [protected island](../../reports/checks/20270101T104942060478Z/run.json)
passed all 11 assertions. The trader shared the player's actual torso,
walked through the door, used another departure bay and boarded. The
driver replaced the standing visual with the same outfit. The fixture
remained unchanged. The runner reported a 4.38 GiB RAM warning.

The [final island check](../../reports/checks/20270101T105932707849Z/run.json)
also attempted an unavailable selection and changed from Survivor to
Original and back through the real player controller before boarding.
All 14 checks passed. The fixture remained unchanged. The RAM warning
was 4.24 GiB. This check ends at boarding.

The [selection check](../../reports/checks/20270101T105354057476Z/run.json)
exercised both preferences and Last World. The
[Survivor session](../../reports/checks/20270101T105739286933Z/run.json)
passed 258 assertions, including both host and guest seats, denied flight
and return to the offline controller. This run included setup timers and
predates the cap material change. The
[explicit Original session](../../reports/checks/20270101T105951160218Z/run.json)
also passed 258 assertions. Both sessions used the protected read-only
island, with RAM warnings of 4.35 and 4.33 GiB respectively.
The [final civic check](../../reports/checks/20270101T105958051794Z/run.json),
[boat check](../../reports/checks/20270101T110111597778Z/run.json),
[ride state](../../reports/checks/20270101T110658752980Z/run.json) and
[payment check](../../reports/checks/20270101T110749152386Z/run.json)
passed 10, 61, 48 and 39 assertions after the shader change. The earlier
[co-op run](../../reports/checks/20270101T103309428213Z/run.json) had 179
passing assertions but its inputs changed during verification.

## Cost comparison

Godot 4.7.2, Forward+, RTX 4050 Laptop, 1920 × 1080. The fixed scene
retains the player and tool visuals, advances the same 120 ticks per phase
at 1/60 s after 24 warm-up ticks, and records every interval. Comparison
inputs are the installed package and the woven and trail outfits. Each
receipt lists the build, native libraries and arguments. Compare the
[initial R11](../../reports/checks/20270101T102723771267Z/console.log),
[repeat](../../reports/checks/20270101T103002442156Z/console.log),
[second repeat](../../reports/checks/20270101T104146297442Z/console.log)
and [shared display](../../reports/checks/20270101T105825675190Z/console.log).
Setup measures elapsed microseconds, net static bytes and live object
growth. Tick cost includes pose, skin and clothing updates. Static peak
covers the whole engine. It does not isolate a single character.

| Work | R11 | Survivor |
|---|---:|---:|
| Resident setup in µs | 5,513–6,401 | 848 |
| Resident bytes and objects | 901,513 / 132 | 201,662 / 35 |
| Two seats setup in µs | 23,188–34,719 | 1,738 |
| Seat bytes and objects | 1,930,214–1,930,278 / 288 | 337,200 / 94 |
| Idle CPU in µs per 120 ticks | 16,829–23,810 | 9,373 |
| Walking CPU in µs per 120 ticks | 29,377–45,583 | 22,270 |
| Stationary seat loop in µs per 120 ticks | 29–51 | 30 |
| Draws and primitives per standing frame | 23 / 19,369 | 21 / 47,230 |
| Draws and primitives per seated frame | 53 / 39,430 | 37 / 95,052 |
| Static peak in bytes | 299,462,412–299,572,382 | 299,627,610 |
| Longest frame interval in µs | 16,799–17,877 | 19,293 |

The [first fitting](../../reports/checks/20270101T104121932957Z/console.log)
and [alternating providers](../../reports/checks/20270101T104341508912Z/console.log)
took 21.8–34.8 ms to prepare the resident. An outlier also distorted the
old walk CPU mean. [Setup timing](../../reports/checks/20270101T104931853980Z/console.log)
and [wardrobe timing](../../reports/checks/20270101T105444959699Z/console.log)
isolated 19.4 ms in the first outfit change. The existing hidden surface
shader replaces the transparent cap override on passive people. All three
fixed captures match the previous fitting byte for byte.

The paired test uses two independent full-size viewports and reverses the
order. Four 120-frame samples per pose gave mean GPU milliseconds of
1.854 / 1.778 idle, 0.933 / 0.983 walking and 2.112 / 2.497 seated
(R11 / Survivor). Seat render submission fell from 0.153 to 0.130 ms,
but GPU time increased in all four seat samples. Timing includes waits.
The [earlier paired run](../../reports/checks/20270101T105444959699Z/console.log)
also had higher average seated GPU time. Keep this result alongside the
CPU and allocation savings.

The [uncapped comparison](../../reports/checks/20270101T110109450477Z/console.log)
held the same 1/60 s simulation step, viewport size and content, removed
the frame limiter for the paired samples and used 48 warm-up frames.
Two R11/R11 control pairs and eight alternating R11/Survivor pairs ran
360 frames each per pose. Resident and seat setup took 747 and 1,949 µs.

| Pose | GPU ms for R11 | GPU ms for Survivor | Submission ms for R11 / Survivor |
|---|---:|---:|---:|
| Idle | 0.3664 | 0.3615 | 0.1462 / 0.1268 |
| Walk | 0.4702 | 0.4573 | 0.1516 / 0.1321 |
| Two seated | 0.4720 | 0.5147 | 0.2129 / 0.1787 |

Seat control differences were +0.018 and −0.001 ms. Every Survivor seat
pair cost 0.041–0.045 ms more in both orders. The smaller standing
differences fall within the observed control variation. These are viewport
measurements on this laptop. They include synchronization, and clocks
were not locked. The matching setup gains, lower draw counts and unchanged
captures do not clear the seated regression.

## Resolving the two-seat regression

On 1 January 2027 the unchanged trial reproduced the excess in
[two](../../reports/checks/20270101T111112132866Z/console.log)
[runs](../../reports/checks/20270101T111241308675Z/console.log).
The seated pairs averaged 0.4676 / 0.5089 and 0.4514 / 0.4920 ms
(R11 / Survivor). Each of the 16 pairs added 0.039–0.046 ms.
The largest R11 control difference was 0.015 ms.

[Component profiling](../../reports/checks/20270101T111256936347Z/console.log)
isolated the dense head, hands, limbs and clothing. Runs that hid parts
or produced material errors were diagnostic only.
[Distance levels](../../reports/checks/20270101T111546335690Z/console.log)
helped. [Freezing the bends](../../reports/checks/20270101T111716827776Z/console.log)
still cost more with full geometry. Keep both poses on the shared rig.

The [asset publisher](../../tools/asset_pipeline.gd) generates distance
levels for the arms, relaxed hands, pelvis, head and eyes from the same
verified Survivor package. Both seats share one set of meshes. They keep
the player's surface materials, torso, pose solver and clothing. The
first-person hands and character controls are unchanged. Compare the
close [face](images/face-full.jpg) and [wheel](images/wheel-full.jpg)
with the [face](images/face-detail.jpg) and [wheel](images/wheel-detail.jpg)
in the [first distance study](../../reports/checks/20270101T112552391314Z/run.json).

The first body-only [publication](../../reports/checks/20270101T112818777372Z/run.json)
and [headless check](../../reports/checks/20270101T112919719121Z/run.json)
covered 11 assets and 14 outputs. Discard the
[overlapping sample](../../reports/checks/20270101T112923935848Z/run.json)
for cost decisions. The [clean repeat](../../reports/checks/20270101T113115123537Z/console.log)
dropped from 95,052 to 34,502 primitives with both outfits visible.
The mean seated GPU times were 0.4549 / 0.4481 ms. The
[60 Hz comparison](../../reports/checks/20270101T113122392752Z/console.log)
gave 1.4710 / 1.3544 ms, with individual differences from −0.513 to
+0.227 ms. These capped measurements include waits and cannot resolve
a 0.04 ms difference. The
[wide cabin](images/early-cabin.png)
showed an angular cap brim on the passenger without a hat. The fixed
two-outfit case alone would miss this.

Compare the [closer crop](images/cabin-detail.png) from the
[detail study](../../reports/checks/20270101T113639059294Z/run.json).
It uses the same camera. A 0.18 bias for the head, eye and upper arm
surfaces preserves the cap edge and eyelids. The remaining distance
meshes keep 0.10. These are geometry instance settings, with no global
quality, draw distance, garment, shadow or camera change.

## Earlier activation failure

The [normal activation probe](../../reports/checks/20270101T110737832306Z/run.json)
failed both shared torso assertions before the change. Keep
these assertions in the experience gate. A temporary Git index containing
only the migration passed the staged asset and deprecation checks. The
staged experience run was blocked by a different working structures DLL.
The gate reported missing and stale evidence and open reviews. The
unrelated native build and shared Git index were left alone.

## Normal gameplay verification

The [normal island check](../../reports/checks/20270101T115033608500Z/run.json)
passed 18 assertions with the vehicle fleet. It selected a clear departure
bay, rejected an unavailable presentation, switched to Original and back
at the shop, followed the trader and restored the driver after the car
was removed and readmitted. The player then boarded the same car in a
separate socket. The protected fixture was unchanged. The runner reported
a 4.26 GiB RAM warning. This exercises the admission path in one session.
Fresh-process journey completion remains separate.

![Current two-seat fixture](images/shared-seated.jpg)

The [cabin](images/shared-interior.png) and [exterior](images/shared-exterior.png)
show the actual vehicle in the [normal candidate](../../reports/checks/20270101T115203585347Z/run.json).
The wide camera preserves the bare cap brim and eye detail.
The windscreen pillar partly obscures the driver at this exterior angle.

The [contemporary R11 control](../../reports/checks/20270101T114931514889Z/console.log)
failed both expected torso checks. Its resident took 5,357 µs, 901,553
net static bytes and 132 objects. Two seats took 29,340 µs, 1,930,238 bytes
and 288 objects. The 120 idle, walk and stationary samples took 18,774,
32,600 and 51 µs. Its whole-engine static peak was 301,254,833 bytes.
The first control and island attempts waited out the exclusive runtime
reservation before launch. The replacement controls and island ran in
isolation.

The [capped comparison](../../reports/checks/20270101T115406337860Z/console.log)
averaged 1.1831 / 1.0905 ms seated and 0.1636 / 0.1429 ms submission.
The walk average rose from 0.7868 to 0.8504 ms, driven by one +0.265 ms
pair. Resolve that timing uncertainty with the same-frame uncapped
samples below. The [first run](../../reports/checks/20270101T115229219705Z/console.log)
and [repeat](../../reports/checks/20270101T115821132710Z/console.log)
use the proposed normal code without a provider override. Both use the
same 1/60 s simulation steps and reverse viewport order. Exclude the
[interrupted repeat](../../reports/checks/20270101T115516233099Z/run.json).
An unrelated test changed in its runtime mount.

| Work per viewport | R11 GPU ms | Survivor GPU ms | Submission ms for R11 / Survivor |
|---|---:|---:|---:|
| Idle | 0.3600 | 0.3575 | 0.1329 / 0.1171 |
| Walking | 0.4444 | 0.4362 | 0.1376 / 0.1208 |
| Two seats | 0.4539 | 0.4493 | 0.1363 / 0.1204 |

Each row covers 16 paired samples of 360 measured frames. The runtime
monitor found no competing jobs in either run. The two seated means were
0.4569 / 0.4521 and 0.4509 / 0.4465 ms. All 16 differences fell between
−0.007 and −0.003 ms rounded. The two submission orders averaged −0.0035
and −0.0057 ms. The R11/R11 controls differed by up to 0.021 ms.
This resolves the former repeatable +0.04 ms increase. Smaller differences
remain within the scale of control variation. The paired walking results
also show no repeatable increase. The fixed seat frame now draws 41 calls
and 36,396 primitives, against R11's 53 and 39,430. Standing counts stay
at 21 and 47,230.

The two runs prepared the resident in 918–924 µs and both seats in
5,600–5,843 µs, including the first load of the 639,533-byte resource.
That is an extra 112,380 net static bytes and eight live objects over
the unoptimized seated trial, for 449,580 bytes and 102 objects total.
The resident stayed at 201,662 bytes and 35 objects. The 120 idle, walk
and seat samples used 9,858–10,095, 18,895–19,434 and 40–42 µs respectively.
The static peak of 301,245,746 bytes was already reached before boarding.
The full paired harness peaked at 1,121,099,776 bytes working set and
941,510,656 bytes dedicated GPU memory, matching the earlier paired
trial's dedicated peak. Longest intervals in the initial 60 Hz samples
were 16,984 and 17,379 µs. See each log for the full interval sequence.
These results cover the fixed presentation work on this device.

The staged gate accepted all 19 affected automated probes. After the
cabin adjustment the [shared display](../../reports/checks/20270101T120323531197Z/run.json),
[boats](../../reports/checks/20270101T120051692954Z/run.json),
[shop](../../reports/checks/20270101T120533492770Z/run.json),
[payments](../../reports/checks/20270101T120607470197Z/run.json) and
[ride state](../../reports/checks/20270101T120625782495Z/run.json) checks
passed 17, 61, 10, 39 and 48 assertions. The
[Survivor](../../reports/checks/20270101T120140362004Z/run.json) and
[Original](../../reports/checks/20270101T120408081638Z/run.json) sessions each
passed 258 assertions and kept the island unchanged. Both included local
host and guest seating. The [authority check](../../reports/checks/20270101T114444789099Z/run.json)
passed 119 assertions.

The [checkout after activation](../../reports/checks/20270101T120734945620Z/run.json)
also passed all 17 fixed-scene assertions with no trial flags.

Seven [broader reviews](../../docs/REGRESSION_STATUS.md) remain open.
They cover physical devices, joining and recovery, a complete Last World
round trip, progression, movement and full journeys with both providers.
Keep release qualification and user visual acceptance separate.
