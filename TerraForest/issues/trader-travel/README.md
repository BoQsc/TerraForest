# Trader rides between settlements

- Status: Installed / complete generated-world trip and return reproduced in
  source; packaged booking/departure and paid reload pass 38 scoped checks.
- Updated: 2026-11-01. Requested: destination selection, both occupants travelling
  by car on roads, and trader returning after the player gets out.
- User review: Not reviewed. No visual/gameplay acceptance claimed.

## Manage world

2026-12-15. The permanent Blackridge options previously appeared among the
trader's quest choices. Select a local save in **My worlds** and choose
**Manage world** beside the play button. Review or cancel without starting
a session. **Update & play** sends that slot, mine and checkpoint to a single
solo launch. The [owner walkthrough](../../docs/MULTIPLAYER_HOST_JOIN.md#blackridge-on-an-existing-island)
covers the combined update and the separate stop for an extended mine.
Regular quest reservations, resets and rides stay with the trader.

The badge counts available updates after the selection settles. The
browser checks one save on its catalog worker. The checklist separates
Last Shift and the road stop. The [town supplies](../held-item-colors/README.md#owner-choice)
option is also independent. New choices default to checked unless specified
otherwise. The browser records changes by world and update ID in
`update_choices.cfg` beside the saves. Cancel remembers those preferences
without opening the world. The game verifies the selected checkpoint,
checks the requested changes and makes one final save for the group.

### Checklist checks, 2026-12-15

The [local checklist capture](../../reports/checks/20261215T082835008789Z/first_ui.png)
shows two available changes on the disposable world_09, both checked,
with the fallback photograph. The local checkout includes a separate
town stocking feature. Builds without it only offer the mine options.
The rendered and headless browser checks passed 102 and 101 assertions
(`20261215T082835008789Z`, `20261215T082901963549Z`). The earlier panel
grew too wide in `20261215T082513869681Z`. The current-world check failed
in that run and `20261215T082644551643Z`, `20261215T082701113815Z` until the
fixture closed the file before the worker read it. The first UI check
`20261215T082813417165Z` and quest offers `20261215T082918316788Z` passed.

The island check initially missed the shortcut door in
`20261215T082032214889Z`. The fixture now uses the normal loading barrier
and checks that the gate is resident before testing the bell. The
[island run](../coal-mine/README.md#local-evidence) passed with both
options (`20261215T082331367082Z`) and with `--blackridge-mine-only`
(`20261215T082424513999Z`). Both reported a RAM warning near 4 GiB.
The second left the road stop available. The pinned save stayed unchanged.

### Earlier dialog checks

The browser and read-only worker live in `demo/worlds.gd` and
`demo/world_library.gd`. Reproduce the rendered check from TerraForest with
`py -3 -B tools/run_godot_check.py world_browser_responsiveness --require "WORLD_BROWSER_RESPONSIVENESS failures=0" --timeout 85 --isolated-render -- --lab-exclusive-runtime --manage-preview`.
The first dialog grew beyond the window in `20261215T074744439727Z`.
The body now scrolls independently of the buttons. The
[reviewed image](../../reports/checks/20261215T075526221868Z/first_ui.png)
shows both actions on the disposable world_09 road loop with the bundled
fallback photograph. These local images use the check archive lifecycle.
The check covers five built-in layouts, cancellation, stale selection and
checkpoint rejection, a single launch and a current save with no action.

The rendered check passed 80 assertions. The headless run
`20261215T075701353863Z` passed 79 and `quest_offers` passed 107 in
`20261215T075714067240Z`. The [island check](../coal-mine/README.md#local-evidence)
passed 15 in `20261215T075544591090Z`. Loading rejected the confirmation
on the pinned read-only island. The separate migration used a disposable
baseline store. The existing general_world.png export warning was present.
Real writable save and reopen, packaged UI, two-computer hosting and
player review remain open.

## Blackridge island rides

2026-12-15. [Owner and party steps](../../docs/MULTIPLAYER_HOST_JOIN.md#blackridge-on-an-existing-island).

The saved 1703 shop is about 27 m from the pickup. Its old road graph
rejected a bend of about 103 degrees, so the closest legal return stop
left a longer walk than walking from the counter. The service graph now
fits a continuous bend inside wide, nearly level junctions. Ordinary road
queries keep the old turn rule. A stop needs an outbound trip and a
forward return from the arrival direction. Never draw a road through
unprepared terrain to bring the car closer to the mine.

The trader walks via the prefab's public entrance. An occupied first
pickup can use a nearby bay with ground support, a clear departure and
a safe place to stand. The rider still needs to follow the trader.
A rolling check can divert around a closed segment when another forward
route exists. The driver brakes and retries when there is no way round.
A player-built wall can still block a door or the only road. Choose the
walking option at the counter or clear the obstruction. The trader car
has a single customer seat.

### Local reproduction

From TerraForest, run each check through
`py -3 -B tools/run_godot_check.py` with these arguments.

- `trader_road_journey --require "TRADER_ROAD_JOURNEY checks="`
- `expedition_plan --require "EXPEDITION_PLAN checks=" --timeout 150 -- --island --plan-seed=1703`
  and repeat for 1704 and 1705. This uses the production steering commands
  and a fixed-step bicycle model over each generated road footprint.
- `game_session_controls --require ISLAND_RIDE_OK --timeout 600 -- --lab-exclusive-runtime --island-ride --vehicle-fleet --island-full-trip`.
  The pinned island opens read-only. The passenger starts at the counter
  and then beside the parked car. All trader walking and vehicle travel
  use the live scene. Omit `--island-full-trip` for the blocked-bay case.
- `quest_offers --require "QUEST_OFFERS checks="`,
  `trader_ride_payment --require "TRADER_RIDE_PAYMENT checks="` and
  `trader_ride_state --require "TRADER_RIDE_STATE checks="`.

### Evidence

Receipts live in `reports/checks`. Use retained archives when needed.
The occupied bay initially exposed a route behind the counter in
`20261215T021819559152Z`. The first 1704 survey had no useful stop in
`20261215T021347625661Z`. New plans may survey other hillsides. An
existing-world update always preserves the mine and all roads.

The 14 checks on each generated plan passed in both directions. The
distances below are outbound road length and straight line from the
stop to the mine marker. The walk can be longer in the actual terrain.

| Seed | Drive | Walk estimate | Run |
| --- | ---: | ---: | --- |
| 1703 | 565 m | 228 m | `20261215T022952271099Z` |
| 1704 | 1360 m | 441 m | `20261215T022918959875Z` |
| 1705 | 111 m | 128 m | `20261215T023027398369Z` |

The supporting checks passed on 2026-12-15. Quest offers covered 108
assertions (`20261215T023112278961Z`), road journeys 52
(`20261215T023122897966Z`), ride payments 39 (`20261215T023130445601Z`)
and ride persistence 48 (`20261215T023141264286Z`).

The 1703 scene test in `20261215T022320358505Z` passed. The driver
walked through the shop entrance, boarded and drove from (782, 47, 892)
to (498, 53, 663). Both stops allowed a passenger exit. After reboarding
at the mine stop, the trader drove the return loop, parked and walked
back to the counter. The saved island matched its original hashes on exit.
The stop was installed in memory, reopened from the region snapshot and
checked for duplicate installation and unchanged road geometry.

In `20261215T024111019549Z`, a physical obstruction remained in the first
bay throughout the walk. The alternate pickup was about 5 m away. The
trader passed the public entrance and boarded at the new location.

For the two-PC check, confirm the update solo, reopen as host, invite a
guest, reserve once and let the guest book. Observe the same seated driver
and rider on both machines. Have the other player activate the mine and
check both journals. Reboard at the same stop and check the trader returns
to the counter. Repeat with the host booking. Real writable saves,
two-PC play, installed builds and visual acceptance remain open.

## Door choice follow-up — 2026-11-03

The trader's walker previously animated every permitted closed shop door within
three metres, even when that leaf was unrelated to the trip. This explains the
private-stockroom opening after accepting the quest. The shared quest/paid-ride
walker now requires the door to be ahead of both its current native steering
and walking goal, with a clear ray to the actual door leaf. It requests at most
one swing per retry and waits for ordinary clearance. Seated traders skip door
interaction. Native planning, actor motion and door swing obstruction remain
unchanged; this is bounded shop interaction, not a new navigation planner.

A private saved-world fixture begins with both the stockroom and entrance shut.
Source report `reports/trader_ride_world/20261103T004650996510Z` passes 20 checks:
private door stays closed, entrance opens, trader walks to and seats in the car,
and no fare is charged on the walk. Actual executable
`reports/trader_ride_world/20261103T004838731997Z` also passes all 20 checks with
zero diagnostics/captures and sampled memory within budget. Packaged wall-frame
p95 is 17.664 ms and worst 59.310 ms; no sustained performance claim. Export gates
and smoke pass. Exact hashes/commands and preserved failures are in the
[door-choice record](door-choice-verification.json).

![Private door after boarding](images/door-choice-private-door-closed.png)
Closed native state retained; oblique inspected view. Door/frame fitting is unchanged.

![Entrance after boarding](images/door-choice-entrance-open.png)
The trader opened this entrance before walking through it and seating in the car.
Inspected packaged view; user acceptance remains separate.
An initial literal next-segment ray opened too late for the safe swing and
failed the walk (`20261103T004126208727Z`, 17 checks / 1 failure). Direction-only
lookahead still hit the entrance wall before the route's turn; diagnostic runs
`20261103T004404779550Z` and `20261103T004522569544Z` were stopped after reproducing
that hold. The final visible-leaf approach opens before entering the swing area.
These trials remain retained. This fixture uses the paid booking UI and the
shared walking implementation; it does not newly exercise quest acceptance.

## Return obstruction follow-up — 2026-11-03

The reported expedition return was reproduced in a private copy of the recent
player save. The car was stopped about 5.5 metres behind the return route's first
point. Live road, chassis and wheel checks were clear; the native follower's
endpoint distance was reported as a road obstruction. Service braking had allowed
slow downhill creep while waiting.

The service now parks the real chassis after it stops at a waiting phase.
Existing interrupted returns can retain up to 32 original outward approach
segments when they match the return endpoint and the current forward direction.
Recovery requires less than one metre lateral error, at most 12 metres from the
endpoint, compatible height and the existing archive bound. It keeps normal
road-footprint, readiness, obstacle and wheel guards. No car/player pose is moved
by recovery. The original save is never opened by these test drivers.

Source recovery and complete homecoming pass in
`reports/trader_ride_world/20261103T003132223513Z` (17 assertions). That report
precedes the added waiting-park regression; final source/package checks below
qualify the finished patch. Initial diagnostic reports under
`reports/trader_return/20261103T002749Z` retain the original blocked state;
the first diagnostic also retained an exit-leak warning. Final source `20261103T003340554322Z` passes 18/18 and strict
resource/diagnostic gates, including waiting-park verification. Actual executable
`20261103T003700445135Z` completes all 18 functional assertions, the entire return,
safe exit and walk home, with zero pointer captures and sampled resources within
budget. Its overall runner result is retained as failed for two ObjectDB instances
leaked at exit; this cleanup cause is not established by this patch. Export gates
and smoke pass; installed PCK is
`9b4d7cc15e0e0f6582822c99a96d60cef75e1a1305804a1aacf564d669845e1d`.
Original save bytes are unchanged. Exact hashes, resources, frame metrics and
retained warnings: [recovery record](return-recovery-verification.json).

![Recovered return in the installed game](images/return-recovered-package.png)
Inspected packaged view after the interrupted return resumes on the saved road.
User review and inherited visual limits remain separate.

Reproduce using `python tools/check_trader_ride_world.py --source-slot <slot>
--stage return-recovery`; it creates and runs only a new owned copy. Add
`--executable` for the installed package.

## Changes and verification

Native published-road graph, road-distance quotes, heading-constrained departure
and bounded controls pass 27 debug and 27 release assertions. The optional
vehicle callback is unset in normal play and retains the existing native chassis
integrator. The actual-car fixture passes nine checks: ordinary W/A/handbrake,
two autonomous corners, stopped arrival and hold while S/R keys are pressed.
Maximum centre-line deviation is 2.006 m; this is not a complete chassis-clearance
claim. Existing policy parity (3,600 samples) and motion parity (240) also pass.

Exact sources, hashes, scope and retained outcomes:
[verification record](verification.json), [physical report](logs/physical_final.json),
[physical log](logs/physical_final.log), [debug](logs/native_debug.log) and
[release](logs/native_release.log). These are retained foundation results, not
evidence that the later service implementation completed a production ride.

The current integration adds the menu, mobile shopkeeper, two seated views,
passenger controls, atomic fare/refund, reserved identity, compound service save
and bounded remote terrain/model/block/tree/boulder interests. The updated graph
passes 30 debug/release checks and routes the captured generated world to the
other town (1,507 m) and back (1,691 m). Five-metre approach roads and half-cell
street endpoints were previously excluded. The shop's original footprint now
explicitly authorizes ordinary animated door opening, without bypassing its
native obstruction checks.

Current scoped checks: service archive 35 per variant; fare/refund 15 per variant;
navigation residency 14; model paging 26; block paging 31; existing trader
inventory, cross-inventory transfer (29) and native quests (53 per variant).
The generated-world run passed both the trader's counter-to-car walk and the
player's physical walk. The first boarding attempts safely rejected payment:
the goods-exchange API requires nonempty goods both ways. A new atomic aggregate
commodity transfer fixes fee-only payment and refunds. Actual paid boarding,
fresh-process reboarding without another fare, all 1.5 km outward, stopped safe
exit, all 1.69 km back, and the trader's walk to the counter pass. The player and
terrain focus remain in the destination town. Repeat booking uses the same car;
early disembarkation physically stops and refunds the exact fare.

[Integrated evidence](integration_verification.json) records exact native hashes,
reports, resources and retained failures. The long journey passes 16 functional
assertions but retains its overall failure for a final offscreen pointer-capture
assertion. The mouse helper now explicitly denies offscreen capture; the later
27-check cancellation run passes with zero captures. A repeat-booking run retained
one UI assertion sampled before host publication; the harness now waits for that
update. Final UI/cancellation passes 30/30 and unoccupied return/refund reload
passes 11/11. Original failures remain retained rather than relabelled as passes.

The actual root executable with PCK
`4295d8f9717cda70175cba36671fc10b259f39e0b8b6454f2fed6211d3a14afe`
now passes 24 booking/departure and 14 paid-reload checks. The fresh private world
charges 42 coins once (10,001 to 9,959), preserves vehicle 1, restores both seated
occupants and passenger controls, and resumes physical road travel without a
second charge. Both closes are durable, both runs have zero pointer captures,
all 14 native libraries match the export, and PCK/executable hashes remained
unchanged afterward. This short package gate does not repeat the full trip/return.

Retained integrated runs:

- `reports/trader_ride_world/20261101T171755385121Z`: unrelated concurrently added
  mine icons were not yet imported; cancelled owned process, then re-imported.
- `reports/trader_ride_world/20261101T172118627580Z`: 11 menu/world checks passed;
  inspected 1920×1080 menu layout, before the other-town graph fix.
- `reports/trader_ride_world/20261101T172240556220Z`: trader and player walks pass;
  fee-only exchange rejection prevents boarding. No payment was lost.
- `reports/trader_ride_world/20261101T172527802066Z` and
  `20261101T172846042960Z`: unpaid reservation reload/boarding diagnostics retain
  the failure; final reach, selected body and scene ray all pass.
- `reports/trader_ride_world/20261101T175017950478Z`: 22 paid departure, obstacle,
  pause and durable save checks pass.
- `reports/trader_ride_world/20261101T175223024902Z`: complete paid reload/outward/
  exit/remote return/home walk pass; overall 16 pass/1 failure for pointer capture.
- `reports/trader_ride_world/20261101T180138538968Z`: 27 cancellation/refund checks
  pass with zero captures after the explicit offscreen mouse guard.
- `reports/trader_ride_world/20261101T180310509234Z`: same returned car can be
  booked, driven and cancelled; refund and zero captures pass. The premature
  help-publication assertion remains as a recorded failure.
- `reports/trader_ride_world/20261101T182542058854Z`: final source UI/cancellation
  30/30 pass; fitted seats inspected, exact refund, zero captures.
- `reports/trader_ride_world/20261101T182722483062Z`: 11/11 fresh-process unoccupied
  return/refund checks pass; same car travels again, player stays on foot, no duplicated refund.
- `reports/trader_ride_world/20261101T185229667074Z`: actual executable, 24/24
  booking, obstacle/payment, seated UI, over 30 m departure, pause and save checks.
- `reports/trader_ride_world/20261101T185356591401Z`: actual executable, 14/14
  fresh-process paid reload, exact wallet/car, both occupants, UI, over 20 m road
  travel and save checks. These use one owned `TraderRide_e81539eb1514` copy.

Initial graph test: 18 assertions passed in
`reports/checks/20261101T163427413803Z/engine.log`.
The first physical fixture [failed four of five assertions](logs/physical_initial_failure.log):
the follower retained the old segment while rounding a corner. It now switches
when the adjacent segment is closer. A later fixed two-second player-brake
[fixture assertion failed](logs/player_brake_fixture_failure.log); using the
existing bounded eight-second braking convention passes at 0.06756 m/s, with no
production braking changes. Original runs remain in
`reports/checks/20261101T163642775038Z/` and `20261101T164241440094Z/`.
Fixture results do not establish production-world travel or performance.

## Images

![Packaged town selection](images/packaged-destination-menu.png)
Actual executable and exported PCK: 1.5 km, 42 coins, charged on boarding.
Unedited 1920×1080 capture inspected; user approval remains separate.

![Packaged paid reload](images/packaged-paid-reload-seats.png)
Actual executable after reopening the paid ride: both fitted occupants and ride
status restored. Inspected; inherited garment fitting and opaque exterior glass
remain separate limitations. The source and rejected comparisons below are retained.

![Town selection](images/destination-menu.png)
Seed 1703, private generated-world copy, source 1920×1080: another town is quoted
at 1.5 km and 42 coins. Inspected; player approval separate.

![Actual arrival](images/destination-arrival.png)
The same car stopped at the selected town after a paid fresh-process reload.
Inspected source view; the old top-line “Driving” telemetry was subsequently
changed to “Passenger”.

![Final fitted seats](images/fitted-seats.png)
Actual world, source 1920×1080: both seated characters fit within the cabin;
passenger hands rest above the lap and the driver faces the visual wheel. The
earlier blocked-boarding notice remains briefly in this immediate diagnostic view.
Inspected; existing garment fitting remains [a separate limitation](../woven-clothes/README.md).

![Rejected earlier seating](images/rejected-high-seat.png)
Rejected earlier pose: occupants intersected the roof. Fitting now lowers/scales
the views, places arms within the cabin and supplies original visual seat/wheel
fittings. Final proof is shown above. Existing garment
fitting and opaque exterior glass remain separate from ride functionality.

Unedited screenshot sources, captions and hashes: [manifest](images/manifest.json).
Long-run Godot process-delta sampling: p95 19.09 ms, worst 133.31 ms, peak private commit
3.84 GiB and dedicated GPU 1.40 GiB. World active policy was 60 FPS despite the
launch requesting 30; earlier frame-record wording is explicitly corrected in
the evidence. These earlier deltas are not independent wall-clock frame intervals;
the final short runner measures those explicitly (p95 19.11 ms, worst 51.84 ms).
Startup is excluded, harness sampling included. Two sampled tight-
corner road-footprint holds recovered; home walking waited for publication. This is
fixture evidence, not universal performance or world-quality acceptance.

The packaged departure/reload runs record wall-frame p95 17.634 / 17.232 ms and
worst 66.310 / 47.187 ms at the world's active 60 FPS policy. Startup/player
fixture walking are excluded and harness sampling is included. Peak private
commit is 3,728,101,376 bytes and dedicated GPU allocation 1,472,753,664 bytes
across both runs; complete sampled telemetry stays within configured limits.
The 66.31 ms departure maximum is retained, not presented as sustained 60 FPS.

## Remaining / resume here

Exact flow, dependencies and closure evidence:
[travel contract](../../docs/TRADER_TRAVEL.md). The requested physical trip and
return now complete in source, including the short help/refund-return reload checks.
Combined native artifacts and the packaged booking/paid-reload gate are complete.
The full package journey was not repeated; source evidence retains that scope.
User visual approval, inherited clothing fit and every possible edited/generated road network
remain separate. A blocked/unpublished road stops controls; cancellation refunds
the fare without teleporting or inventing a U-turn.

## Reproduce

Run `python tools/check_trader_ride.py` and again with `--release` for isolated
debug/release native checks. `--state`, `--payment`, and
`--plan reports/trader_ride_world/<run>/plan.json` cover service archives, atomic
fares/refunds, and the actual published intertown road graph. The owned world
runner is `tools/check_trader_ride_world.py --source-report
reports/player_survival_world/<owned-run> --stage depart`, followed by `--stage
complete --resume-report reports/trader_ride_world/<departure-run>` to reopen the
paid trip in a fresh process. Alternatively use
`tools/run_godot_check.py trader_road_journey --headless --timeout 60
--require "TRADER_ROAD_JOURNEY checks="` for graph/control contracts and
`tools/run_godot_check.py trader_ride_physics --headless --timeout 90
--require "TRADER_RIDE_PHYSICS checks="` for the real chassis on an isolated flat
road fixture. These checks do not touch player saves.

For the short packaged gate, add `--executable` to `--stage depart`, then reuse its
report with `--stage paid-resume --resume-report reports/trader_ride_world/<departure-run>`
and the same `--source-report`. `--pack` uses the configured Godot executable;
`--executable` uses the existing root `TerraForest.exe` without replacing it. Both
require matching exported native libraries, explicit `dist/TerraForest.pck`, and
external assertion drivers while gameplay resources resolve inside the PCK.

New code/tests are original AI-assisted 0BSD work for this request. Existing car
code/visuals retain their notices; no imported assets or new license exception.
