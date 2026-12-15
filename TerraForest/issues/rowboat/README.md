# Rowboat shape and handling

- **Status** · Improved in the test basin. Player review pending.
- **Updated** · 2026-12-15. See [the addon](../../addons/addon_boats/README.md)
  and [the Godot test](../../tests/boats_proof.gd).
- **Reported problem** · The boxy placeholder and sluggish ride made rowing
  feel unfinished.

## Images

![Original boat and crew](images/before.jpg)

Original isolated crew view. The hull, both benches and sides shared a single
brown material. The old test had no visible water surface.

![Skiff with both seats occupied and blades in motion](images/skiff.jpg)

Updated isolated crew test. The upper view shows the skiff at rest. The two
lower views show the chase camera and the oars during a stroke. The blue plane
marks the native test basin's surface at 44 m. These are different views of
the same two outfits. Both tests run from source without a world save or seed.
[Capture details and hashes](images/manifest.json).

## Changes and verification

The [editable mesh source](../../tools/bake_rowboat.py) produces the enamel,
timber and one shared oar. A tapered convex collider replaces the rectangular
box. The driver and guest keep their existing seats. Saved paint now tints only
the hull. The [adapter](../../addons/addon_boats/boat_adapter.gd) raises a new
fleet placement out of a submerged bed when the water column and collision are
available. Restored records bypass this step.

The [body](../../addons/addon_boats/boat_body.gd) keeps eight native probes and
one Godot integrator. Its lower drag along the keel preserves glide. Higher
vertical and transverse drag settle the hull. The camera follows heading and
filters height independently of pitch. Counterstrokes brake before reversing.

The [original crew test](../../reports/checks/20261215T000455390956Z/console.log)
and [new run](../../reports/checks/20261215T014003477838Z/console.log) both
applied half throttle and 20% steering for 90 ticks. Speed at the end rose
from 0.36 to 1.16 m/s, yaw rate from 0.027 to 0.172 rad/s. Vertical speed
after three seconds of settling dropped from 0.025 to 0.00018 m/s.

The [rendered run](../../reports/checks/20261215T014003477838Z/run.json)
passed 62 checks. The [headless run](../../reports/checks/20261215T014106432989Z/run.json)
passed the same 61 gameplay checks without the JPEG. Both reached 2.38 m/s
after two seconds at full input, glided 1.05 m in half a second and stopped
within 30 ticks of applying reverse. These cover the actual rigid body,
native water, missing data, two seats, parking and saved boat and fishing
state. They do not measure performance in a streamed world.

The editable bake produced byte-identical meshes on repeat. All five
`test_addon_package` checks passed. The prepared folder contains all three
mesh references and matching asset digests within the portable fixture limit.
The [native buoyancy suite](../../reports/checks/20261215T014445470491Z/run.json)
passed 31 checks and [vehicle context](../../reports/checks/20261215T014450292918Z/run.json)
passed 262. Both headless tests used the shared runner's 512 KiB log and
receipt forecast for this batch, with no new world or export.

## Remaining / resume here

Inspect the boat in a real lake, particularly near shallow banks, and get
player feedback on steering speed, coast distance and camera framing. Compare
two clients before claiming visual parity. The oars are cosmetic on the
simulated boat. The existing seated pose has no hand animation and remote
transform snapshots carry no stroke phase.

## Reproduce / history

The [first headless attempt](../../reports/checks/20261215T012030666286Z/run.json)
could not acquire the shared engine slot. No engine ran on that attempt.

![Rejected preview showing two overlapping boats](images/duplicate.jpg)

The [first rendered test](../../reports/checks/20261215T012842774175Z/run.json)
passed 56 assertions but the two lower views showed a stationary copy behind
the moving boat. Manual test admission had skipped the normal fleet refresh.
The revised test checks that the live boat is excluded from parked views
and the horizon. The updated bench ends also sit inside the hull.

From `TerraForest`, run
`py -3 -B tools/run_godot_check.py boats_proof --isolated-render --require "BOATS_PROOF checks=" -- --crew-preview --lab-exclusive-runtime`.
For a play check, use Developer → Rowboat beside open water. Board with E,
row with W, turn with A/D, coast, brake with S and hold it to back up.
Check that a second rider can still board. Exit near a clear bank.
