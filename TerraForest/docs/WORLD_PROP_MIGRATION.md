# World props and SUV 06

The [retirement register](DEPRECATIONS.md) covers five BG5 objects and the
Ranger art. This migration keeps geometry separate from persistent identity.
The existing provider, chest store, lock state, salvage rules and furniture
keys stay intact. The SUV uses the original driving controller. Steering,
suspension, roll and driver door state follow gameplay instead of the GLB
showcase loop. Clyoan's safe remains a separate source.

## Reproduction

Run in TerraForest from the shared checkout. The builder is offline and
requires the [pinned authoring files](../authoring/clyoan/catalog.json).
Validate their hashes before publishing. The parked builder uses the live
controller transforms. Rebuild the parked artifact after changing the
controller, scene, baked materials or consolidation tool.

```powershell
py -3 -B tools/run_godot_check.py bake_world_props --isolated-render --timeout 150 --require "WORLD_ART baked 12" -- --publish
py -3 -B tools/check_door_animation_assets.py
py -3 -B tools/run_godot_check.py bake_parked_suv --require VEHICLE_PROTOTYPE_BAKE
py -3 -B tools/run_godot_check.py bake_item_icons --isolated-render --require "ICON_BAKE failures=0" -- --icons-only --refresh-current
py -3 -B tools/run_godot_check.py bg5_runtime --isolated-render --require BG5_RUNTIME_CHECK
py -3 -B tools/run_godot_check.py world_props --isolated-render --require "WORLD_PROPS failures=0" -- --lab-exclusive-runtime
py -3 -B tools/run_godot_check.py door_animation --require failures=0
py -3 -B tools/run_godot_check.py storage_prefab --require failures=0
```

The game and tools now use the same resources. No command-line switch is
needed. The historical comparison used `--clyoan-world` for the replacement
and `--baseline` for the original fixture. Each run uses
eight identical rows, 40 placements, one frozen live vehicle and one parked
vehicle. In 144 fixed ticks, eight doors open then close. The wheel controller
receives the same steering input and forward speed. Timing ends before
captures, lid interactions and physical ray probes. The object counter measures net live Objects. Total allocator calls are unavailable. The Godot memory monitor
excludes graphics driver allocations.

## Check record

Receipts live in `reports/checks`. A stale Ranger receipt caused
`20261231T082812153680Z` to fail. The two unchanged controls use the real
32-part parked fallback and check every physical placement.
The first saved-pose run `20261231T083748332144Z` completed but changed
source files invalidated comparison. The first builder attempts
`20261231T083526193276Z` and `20261231T083652910264Z` caught a scene
lookup error and missing glTF nodes. No partial bake qualifies for use. The corrected build
`20261231T084218396813Z` and parked bake `20261231T084723863465Z` passed.
The [manifest](../addons/structures/props/manifest.json) records the source catalog,
native hinge timing and all 12 output hashes. The [parked receipt](../addons/tf_ranger/assets/SUV.parked.bake.json)
records 10 inputs, 15 live parts and two distinct glazing surfaces in a single mesh.

### Fixed workload

Godot 4.7.2 Steam, Forward+, 1920 × 1080, RTX 4050 Laptop, 60 Hz simulation.
The initial controls used the unchanged runtime. The last two used identical
fixture hash `1f50895ce2cd04` with `--lab-exclusive-runtime` and no other
observed jobs. Both completed 1,088 moving hinge updates, the same placements
and 144 wheel updates. The geometry and the parked part count differ by design.

| Receipt | Mode | Setup ms | Tick CPU total ms | GPU mean ms | Render CPU mean ms | Draw calls | Primitives | Peak bytes | Extra live objects |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 20261231T083145055932Z | Initial | 448.074 | 112.749 | 1.690 | 0.496 | 284.43 | 308348 | 227837782 | 73 |
| 20261231T083358245097Z | Initial | 450.969 | 96.114 | 1.909 | 0.409 | 284.43 | 308348 | 227836878 | 73 |
| 20261231T084948529747Z | Trial with failed chassis probe | 316.864 | 111.587 | 1.702 | 0.375 | 134.03 | 133131 | 227669596 | 41 |
| 20261231T085310273246Z | Isolated control | 287.626 | 75.936 | 1.836 | 0.325 | 284.43 | 308348 | 228243529 | 73 |
| 20261231T085431435012Z | Isolated trial | 221.964 | 73.799 | 1.656 | 0.264 | 134.03 | 133131 | 228163177 | 41 |

Initial variation was 16.635 ms in total tick cost and 0.219 ms in GPU time.
The small timing differences in the isolated pair fall inside that range.
Setup allocated 220 versus 118 net Objects and grew the monitored heap by
5,285,999 versus 3,771,012 bytes. The paired 95th percentile frame times
were 17.070 and 17.204 ms. Maxima were 17.885 and 17.938 ms. Draw counts
and primitive reductions were repeatable. This fixture alone cannot settle
cost in a streamed world. The first probe disabled collision by disabling
node processing. The rerun kept the physical body active and checked both
bumper positions. Both the native chest and raised lid answered rays.
The table, chair and case registered 5, 6 and 11 physical boxes respectively.

### Interaction and appearance

* `20261231T084719600003Z` passed 39 hinge tests including hardware, blockage,
  mid-swing persistence, neighboring shared shapes and exact closed pose.
* `20261231T084941878154Z` passed 20 prototype tests. Five of 2,073,600 pixels
  exceeded three levels of channel difference at 8 m. The 40 m and 180 m
  views had zero and eight such pixels.
* `20261231T084749051268Z` verified deformation for 10,175 vertices with zero
  maximum measured positional error. `20261231T085029123753Z` passed all
  65 exit-facing checks.
* [Furniture](../reports/checks/20261231T085431435012Z/moving.jpg),
  [lid](../reports/checks/20261231T085431435012Z/lid.jpg) and
  [driver door](../reports/checks/20261231T085431435012Z/open.jpg)
  use the actual native placement and car scenes. Use receipt-owned recovery
  once these views move to cold storage.

The vehicle retains gameplay's single chassis collider. The driver door,
its glazing and its mirror move together. The demonstration-only passenger
doors, handwheel and liftgate stay at rest. The game has no new controls for
them. The chest's base remains a solid native container. The additional lid
body is local to the person using the storage UI. Shared inventory authority
is unchanged. Each viewer opens a local lid on a confirmed shared open. A low
ceiling or stacked crate leaves the lid closed while inventory stays usable.
A separate client observing someone else opening a chest does not animate
a lid. No additional replicated state or independent inventory is created.

* `20261231T084957930006Z` passed 32 furnished storage checks including
  rotation, independent contents, rejection of obstructed placements and
  snapshot round trips.
* `20261231T085013121510Z` expired waiting for the runtime slot without
  launching Godot. `20261231T090531018732Z` passed all 24 braking checks at
  60 Hz and 120 Hz, including ground support, forward and reverse stopping,
  and re-enabling acceleration.

* `20261231T090514226551Z` passed the 28 sign checks including reuse of
  the seventh prepared title.

### Travel verification

Both 30-second Wild Forest
saved-pose trial runs completed about 308 m with no in-engine validity errors.
The harness rejected `20261231T085544771998Z` and `20261231T090423216558Z`
because files in the character calibration addon changed during each run.
The apartment trial `20261231T090017173551Z` was valid with unchanged source,
308.71 m, median 9.183 ms, p95 14.291 ms and 51 critical frames. It did
not qualify for the frame budget. No matching route cost conclusion follows
from this sample. The trial routes kept occlusion off.

The later runs below shared source identity `2b98ce27`. Both apartment
controls and both trials built 312 collision shapes while crossing the same
frontage. The controls created 2,204 and 2,209 bodies. The replacements
created 2,152 and 2,228. The most expensive paging samples involving
the five objects were 343 and 398 µs on the controls and 285 and 366 µs on
the replacements. Peak samples can include unrelated work. Frame counts
vary under uncapped rendering. These runs check downstream behavior and
do not establish a frame-rate guarantee or a clock-matched GPU speedup.
The fixed workload above measures the changed system directly.

| Route | Receipt | Metres | Median ms | p95 ms | p99 ms | Worst ms | Critical frames | Median draws |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Apartments, control | 20261231T101408784709Z | 308.86 | 11.527 | 14.753 | 17.050 | 21.696 | 32 | 2593 |
| Apartments, control | 20261231T101642503875Z | 308.51 | 11.287 | 15.574 | 18.880 | 27.001 | 74 | 2589 |
| Apartments, replacement | 20261231T095319221327Z | 308.60 | 8.858 | 13.442 | 17.290 | 24.869 | 44 | 2522 |
| Apartments, replacement | 20261231T101844292100Z | 308.73 | 10.977 | 13.976 | 15.975 | 23.243 | 20 | 2520 |
| Saved, control | 20261231T094050836734Z | 308.96 | 19.059 | 40.392 | 57.322 | 74.880 | 978 | 5342 |
| Saved, control | 20261231T102658149188Z | 308.65 | 14.650 | 19.122 | 22.955 | 29.068 | 323 | 5336 |
| Saved, replacement | 20261231T102927028609Z | 308.47 | 15.329 | 25.507 | 33.675 | 47.326 | 595 | 5124 |

On the saved route, median GPU time was 6.410 and 5.547 ms for the
controls and 5.579 ms for the replacement. Median render CPU was 6.750 and
5.484 ms versus 5.727 ms. No item-level paging peak was attributed to
these five meshes on this route. The measurements support the art change,
with the overall frame budget still missed. Occlusion remained off.

```powershell
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --sprint-jump --seconds 30 --pacing uncapped --diagnostic --wait-idle
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --sprint-jump --seconds 30 --pacing uncapped --diagnostic --wait-idle
```

### Default migration

The previous hardware rig failed the close-motion and latch reset assertions
in `20261231T095554334609Z`. The old parked receipt also failed freshness.
The replacement retains native hinge timing and storage identifiers. The
old door override manifest maps to the built-in leaf. Source hashes, author
notices, historical capture records and the pre-content door packet remain.
The registry tracks six retired IDs. The 42 listed files and 30 import
sidecars are absent. The developer package includes all 12 published
resources, the offline parked mesh and the new receipt. The icon atlas
records the five meshes, both wood materials, SUV scene, paint and glazing.

### Verification with the retired files removed

On 1 January 2027 the staged source checks ran on a private desktop against
the indexed DLLs. The isolated runtime includes the three additional
recipe inputs required to verify the parked mesh (the builder and both
native source files) and the builder UID. To repeat from a staged change
run the following in TerraForest.

```powershell
py -3 -B tools/check_experience.py --run --staged --isolated-index
py -3 -B tools/check_experience.py --staged
```

All 13 automated checks passed. The first receipt is
`20270101T033149620256Z` and the last is `20270101T033415693720Z`.
They cover storage and rejected inventory actions, concurrent container
views, locks, doors and loose overrides, placement, vehicle damage,
braking, exit direction, parked appearance, persistence and the fixed
scene. The fixture checks raised-lid and bumper contacts, obstruction by
a shelf and two independent UI views of a restored seven-item stack.
The human review of inventory behavior after a reconnect remains open.

The December default fixture runs `20261231T103506709668Z` and
`20261231T105522823884Z` took 147.761 and 141.632 ms in the tick loop.
They also preloaded the extra inventory UI before sampling. The January
harness loads that UI after the timing window. The cause of the earlier
timing variation is unresolved. The following three runs kept the same
40 placements, 1,088 moving hinge updates, 15 live vehicle parts, one
parked part, 134.03 mean draws, 133,131 mean primitives and 41 additional
live objects. The indexed run used 3,749,230 bytes of setup growth. Its
heap peak includes the larger test script. No frame-budget qualification
is claimed.

| Receipt | Setup ms | Tick CPU total ms | GPU mean ms | Render CPU mean ms | Peak bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| 20270101T032904078492Z | 322.122 | 84.232 | 1.654 | 0.287 | 229281268 |
| 20270101T033049741016Z | 230.568 | 77.212 | 1.868 | 0.276 | 229281252 |
| 20270101T033415693720Z | 228.971 | 74.715 | 1.438 | 0.274 | 229279728 |

The legacy door packet and asset check passed 44 checks in
`20261231T105204495580Z`. The neighborhood fit and coal mine passed in
`20261231T104001757119Z` and `20261231T104229926300Z`. Hollow Yew's
regional path passed 127 checks in `20261231T105032755095Z`.
The standalone fixture originally counted two mirrored hinge aliases
as meshes. Baking the 16 canonical models while registering all 18 keys
passed 312 checks in `20270101T032824021751Z`.

The separate tabletop checks passed. The wider item presentation test
still reports a 4.918 mm palm gap for item 230, a water bottle.
The two focused package checks passed. The full bundle suite still
reports missing dependencies for project.godot, wearables and character
calibration. These remain open outside the six retired assets.
