# Zombie A limb and floor contact

Improved in the calibration lab baseline on 2026-12-28. The player
approved the new stance and strength. Floor contact review remains open.
The first physics falls showed a
reaching hand inside the player, a boot pulling away from its joint
and pieces of clothing below the lab slab.

## Images

All five sheets use the standalone F1 yard, seed 417, no world,
Forward+ at 640 × 480 and 24 samples from two six-second bouts.
Top to bottom, the first two rows show punch then hatchet and the
last two show a low chop then punch. These are pinned local receipts.
See [capture hashes and sources](images/manifest.json).

![First pose sheet](../../reports/checks/20261228T062817361773Z/impacts.jpg)

Rejected first pass. The side view hides part of the landing.
The cap reached 35 mm below the rig origin in the second fall.

![Wrist and boot adjustment](../../reports/checks/20261228T063622395095Z/impacts.jpg)

Rejected intermediate pass. The camera now circles the landing.
The left knee went 0.83 radians past straight in the first bout.

![Revised hinges](../../reports/checks/20261228T064000185504Z/impacts.jpg)

Intermediate build with corrected limits, slightly wider at rest. The two
falls now stay within 0.40 to 2.44 radians of knee flexion. In the
first fall the lowest cap vertex is still 21 mm below the rig origin.
The second has 18 mm at the trousers. The rig starts 4 mm above the slab.

## Changes and verification

The [arm solve](../../addons/addon_character_calibration/infected/impact.gd)
folds the reach at the player capsule. Using the same discrete step
for every [rigid part](../../addons/addon_character_calibration/infected/impact_body.gd)
and fitting knee and elbow limits in the hinge's direction reduced
peak joint separation from 185 mm in the [earlier run](../../reports/checks/20261228T063415789791Z/console.log)
to under 28 mm in the [revised run](../../reports/checks/20261228T064000185504Z/console.log).
The skin keeps its bone lengths. The [live tests](../../reports/checks/20261228T064036657888Z/console.log)
also cover pausing, a second impulse and fatal hits during a fall or crawl.

Increasing the punch height too far missed both targets in 064547025860.
With a smaller adjustment, turning through the punch changed its lateral
impulse from +1.61 to −0.96 N·s. This exposed a 160 mm ankle separation
in [064639798266](../../reports/checks/20261228T064639798266Z/console.log).
Keep these trials for comparison. All used the same local setup.

![First rounded toe](../../reports/checks/20261228T064812365157Z/impacts.jpg)

Rejected. The joint gap shrank but the body was still active after
the first fall and a boot went 34 mm below the rig origin.

![Heavier box sole](../../reports/checks/20261228T064915046117Z/impacts.jpg)

Rejected. The left foot separated by 375 mm in the first landing.
Reducing friction in 065034105730 left 206 mm of separation.
The [next check](../../reports/checks/20261228T065130347656Z/console.log)
combined a larger rounded toe with less knee flexion. It kept the
gap under 25 mm across four falls. In a consecutive replay without a
fresh lab, one body remained active after 3.8 seconds and the wake test
could not confirm movement of the nominal wrist. Separate the takes
with the same fresh lab as the encoder and measure the actual struck
link, as another limb can cover the wrist.

[Watch the revised falls](../../reports/checks/20261228T065416467753Z/impacts.mp4)
in the same F1 study at 1056 × 704. The higher punch hits the jaw.
The second bout includes a change of heading through the punch.
The two bodies slept after 107 and 174 skin updates. The [measurements](../../reports/checks/20261228T065416467753Z/console.log)
show 24.2 and 23.2 mm peak joint separation. A boot still intersected
the floor by up to 28 mm and the trousers by 22 mm. These colliders
approximate the skin. This is a local engineering check pending review.

The [alternate angle test](../../reports/checks/20261228T065311882848Z/console.log)
still had one active body at the six-second cut. The [extended check](../../reports/checks/20261228T065614585779Z/console.log)
keeps that cut intact and observes up to three more seconds off camera.
The pelvis drifted 0.015 mm over another 28 ticks before Jolt slept.
The exposed left forearm moved 33.3 mm after a fresh impulse in the
next bout. Exact resting poses vary between physics setups.

The clip precedes the final boot clearance adjustment. The prone
check in [065751647995](../../reports/checks/20261228T065751647995Z/console.log)
found a boot 30 mm below the rig origin. Correcting a single sole corner
in [070013182457](../../reports/checks/20261228T070013182457Z/console.log)
left a 29 mm intersection. [Vertex diagnostics](../../reports/checks/20261228T070153737925Z/console.log)
also found a rolled shoe resting on the cuff, and a 49 mm toe
intersection in a different pose. The visible shin now rotates by
at most 0.115 radians to clear the toe, heel and cuff, without
changing the physics body or foot attitude. The [first revised run](../../reports/checks/20261228T070313787333Z/console.log)
measured both boots between −4 and +7 mm relative to the rig origin
at the two alternate landings, during collapse and after prone death.
Small clothing and hand intersections remain visible in the measurements.
Review the adjustment on a future admitted capture or in the live yard.
The [full encounter retest](../../reports/checks/20261228T070407754309Z/console.log)
passed the same prone check, with the left and right boots at 5 and
8 mm relative to the rig origin.

## Remaining work and reproduction

Use the [yard controls and checks](../../addons/addon_character_calibration/infected/README.md#directional-impacts-and-ragdoll).
Repeat the two bouts with `--civilian-force-sheet`. Use `--civilian-force-film`
for the higher aim and turn. With the baseline rig, refine the
boot, head and trouser collision surfaces against
the final mesh. Recheck clearance on both sides, over varied impact
directions and from the prone pose. Verify sleep, joint separation and
cost again. Keep the encounter in the lab until visual and performance review.
