# Developer spawn catalog

## Multiplayer passenger seats

**December 15 · Mine return trip.** Reserve the expedition as one player.
Have a teammate book the free round trip from Quests, board and get out at
the mine. Try taking the seat with a different player. Resume both legs
after stopping. Check balances, arrival at home and departure while the
car waits. The [quest test](../../reports/checks/20261215T000925661655Z/run.json)
covered eligibility and the shared reservation. The [ride test](../../reports/checks/20261215T000915831329Z/run.json)
passed 39 checks on a short synthetic road, including saving during the
return. The [route service](../../addons/player_runtime/trader_ride.gd) keeps
the seat with the booking player. Compare full journeys on two computers.

**2026-12-15 · Trader trips.** Try a paid town trip as a guest. Check the
quoted fare at the [counter](../../addons/player_runtime/trader_panel.gd).
Try a competing reservation and an attempt to board the trader’s car with
a different player. Board with the original player and compare both views.
The [payment test](../../reports/checks/20261214T230046699629Z/run.json)
uses a short synthetic route and a clear-road fixture. Its 28 checks cover
the guest counter, booking, competing customers, fares and autosave state.
The [service](../../addons/player_runtime/trader_ride.gd) owns the steering
and charges at boarding. Compare arrival, an early stop and disconnect.
Restart a saved server during the drive and check that the host does not
inherit the passenger. Full routes, obstructed pickup, a full pack at
refund time and the return walk still need two-computer testing.

**2026-12-15 · Local checks.** Previously a second player always found the
driver's seat occupied. With matching builds, press **E** near a stopped
Ranger or rowboat while another player drives. Check that the passenger
can get out without parking the vehicle. Board again and disconnect the
driver. The vehicle should park and the passenger should be able to exit.

The [seat authority](../../addons/tf_vehicles/vehicle_world.gd) reads the
adapter's capacity. The [shared session](../../addons/addon_game_session/world_activity.gd)
sends the whole seating arrangement when it changes. Only the driver
controls movement. Both players use the existing chase camera. A seated
pose replaces each hidden walking avatar. Each player wears their own equipped
clothing. Compare both cabin positions and the two boat benches with
two players, including a late join and the driver's departure.

The [first exterior view](../../reports/checks/20261214T230359936193Z/server_hud.jpg)
showed the open pack and opaque windscreen. That run also failed a later
placement check. The [seated view](../../addons/player_runtime/trader_seat.gd)
now clears the glass tile on occupied Rangers and restores the original
material on exit. The camera check hides the HUD and restores the player's
position after capture. The [follow-up](../../reports/checks/20261214T232445912904Z/run.json)
passed 224 checks with a 4.50 GiB RAM warning, including placement, both
seating perspectives, glass restoration, the separate NPC driver and
delayed motion after parking. The [guest view through the windscreen](../../reports/checks/20261214T232445912904Z/server_hud.jpg)
shows both players on the read-only island in the local session fixture.
**Outfit and bench follow-up, December 15.** The host reads the three
equipped garments at boarding. The seat message omits inventory data.
The [new guest view](../../reports/checks/20261215T000458633421Z/server_hud.jpg)
shows a hood and hat through the windscreen. The [island check](../../reports/checks/20261215T000458633421Z/run.json)
covered late arrivals, invalid slots and host equipment with a 4.42 GiB
private memory warning. The [rowboat view](../../reports/checks/20261215T000455390956Z/crew.jpg)
shows the two poses on the actual benches in the isolated boat scene.
All [50 boat checks](../../reports/checks/20261215T000455390956Z/run.json)
passed. Compare both views in motion on two computers.

The [older transport assertion](../../reports/checks/20261215T003010483684Z/run.json)
expected a roster with no clothing field. The [updated loopback check](../../reports/checks/20261215T003114587277Z/run.json)
passed 227 checks. It compares distinct outfits across the broadcast and
late replay, then checks the passenger keeps their outfit when the driver
leaves. Run `python -B tools/run_godot_check.py game_session_transport --require "ENet broadcasts and replays one complete vehicle roster"`.

The [island test](../../reports/checks/20261214T220511077987Z/run.json)
passed with a 4.38 GiB RAM warning. It covered boarding with **E**, two
moving actors, refusal to exit at speed, parking after disconnect, stale
updates and camera recovery. [ENet loopback](../../reports/checks/20261214T220514683965Z/run.json)
checked both seats on replay. The [rowboat](../../reports/checks/20261214T220550617630Z/run.json)
rejected a third rider. See also the [spawn](../../reports/checks/20261214T220759447593Z/run.json),
[item](../../reports/checks/20261214T220555650018Z/run.json),
[physical drop](../../reports/checks/20261214T220631599552Z/run.json),
[G key](../../reports/checks/20261214T220720395462Z/run.json) and
[focus](../../reports/checks/20261214T220745449861Z/run.json) regressions.
On two computers swap roles, board after a distant stop, join during a ride,
disconnect each player in turn and check the rowboat exit at a shoreline.

## 2026-12-13 · Defeated zombies and parked cars

In `b85d5850`, a targeted zombie search takes priority over a vehicle
within boarding range. The [shared search checks](../coop-item-input/README.md#searching-defeated-zombies-in-shared-play)
cover the transition from a live zombie to a searchable body and the
guest's first withdrawal. Verify the prompt from both sides of a parked
vehicle on two computers.

## 2026-12-13 · Driving camera and wheels

The shared driver assigned an on-foot eye pose every frame. This restarted
the camera movement near the roof. After `e2eca40d` the camera follows the vehicle
independently of the player transform until exit. Parking restores the
saved local camera. The Ranger's frozen copies previously received only
the chassis transform. Each new motion sample can include four spring
heights and two steering angles. Each wheel turns by the signed distance
its hub travels, including in reverse.

Drive on open ground, turn, stop, reverse and switch drivers. Watch from
the second player, then check the driver's view on exit. The
[rendered controls](../../reports/checks/20261213T113718710505Z/run.json)
checked camera clearance for the host and a simulated guest, restoration on
exit, rolling, steering, suspension and delayed motion after parking. The
[ENet check](../../reports/coop_gameplay/s06_observer_fx/20261213T113922Z/run.json)
sent a full eight-vehicle frame with the extra wheel data. Close obstacles
can still shorten the chase distance. A visual comparison on two computers,
including slopes, reverse travel and close obstacles, remains open. The
tests used existing art and recorded transforms, without new screenshots.

## 2026-12-12 · Shared driving and zombie behavior

The original spawn messages described only the starting transform.
Since `af63b7e3`, the listen host runs the live vehicle and the existing
zombie navigator.
It distributes driver changes reliably and replaces old motion samples
with newer ones. The native motor change in `bf6be9e2` keeps prediction
and authority attached to the vehicle during a seat lease. A player on foot
can become the target even when another player owns the server.

Use the [shared controls](../../docs/MULTIPLAYER_HOST_JOIN.md#driving-zombies-and-item-actions-on-a-listen-server).
Request the same seat from both machines. Drive past the other player,
stop, swap drivers and disconnect the driver. Compare the parked pose
and rider visibility on reconnect. Approach a zombie from opposite sides
and verify movement, attack animation and who receives its hit notice.

Local checks use the real Ranger, a second native actor, a separate client
presentation and a loopback connection. The initial driver check measured
distance from the host's starting point, which also included ordinary
on-foot movement. It now checks the two distinct control streams and actual carrier
bindings. The client test includes stale motion arriving after parking
and a full resident retirement. The rendered receipt
`20261212T193213714122Z` passed 52 checks. Receipt `20261212T193323773760Z` passed
171 ENet checks, including independent full-size motion frames. No new
screenshots or user visual acceptance are claimed.

## 2026-12-12 · Host and client spawn reliability

Improved in `31e8b33c`. User review is pending. Reproduce in a shared world by
granting an admin via F1, standing away from the host, then opening **Tab >
Dev Spawner**. Try a vehicle with sky aim and a zombie with blocked ground
in front. The previous vehicle request could wait indefinitely and the search
for supported zombie ground covered only the front arc. Model waits now time
out after 15 seconds. The host checks catalog membership, actor placement
and admin access, including after an asynchronous load. Zombie requests
try additional directions around the requester and require clear support.

The first host check `20261212T184147705720Z` exposed a missing result revision.
The host had already created the zombie before the dispatcher refused the
receipt. The corrected host test `20261212T185118869975Z` passed 28 checks,
including an actual resident, a parked vehicle, their presentation copies,
materials, a carried table and refusal after revocation. Real ENet control
delivery passed in `20261212T185212473376Z`. No new creature or vehicle
art was imported. Earlier tile images remain catalog evidence only.

The earlier stationary previews were superseded by the shared motion work.
Recheck a
distant admin, late joins, populated saves, loaded and unavailable packs,
and blocked placements on two computers. Capture both views and compare
positions, identity counts and save/reload behavior before closing this issue.

## Earlier catalog review

- Status: Implemented; six scoped suites pass their strict gates. Desktop user review pending.
- Updated: 2026-12-02. Fix: `feat: turn Dev Spawner into a searchable grid catalog`.
- User review: Pending.
- Symptom: Dev Spawner exposes a zombie button and a vehicle picker instead of the searchable tile catalog used by other developer pages.

## Changes

Dev Spawner now has a three-column grid, an automatically focused search field,
All / Vehicles / Creatures filters, match counts and an empty state. Search
matches every entered term against names, stable IDs and provider module IDs.
Returning to the page selects its query; ordinary refreshes preserve selection.
Tab closes focused search and reopening inventory still starts on Backpack.

Every accepted vehicle provider gets its own tile. Live provider notifications
add, update and remove tiles without clearing filters or recreating unchanged
buttons. Loading disables duplicate vehicle requests and labels the busy tile;
failed resources show an unavailable state. Zombie remains the current creature
entry; a general addon-creature spawn contract is outside this change.

Tile clicks call the existing spawning actions. Vehicle requests still load the
chosen model asynchronously, spawn nearby without aiming and close inventory.
Zombies still require supported ground, use persistent population identities and
remain frozen while inventory is open. Existing active/developer population
limits and save formats are retained. The session-menu compatibility entry point
hands control to the visible inventory catalog.

## Images and provenance

![Developer spawn catalog](images/catalog.jpg)

Inspected 1920×1080 isolated-desktop UI fixture: production inventory/catalog
controls, Zombie plus Ranger/Rowboat provider metadata, focused search and All
selected. It allocates no world and loads no vehicle scenes; this image qualifies
the UI layout rather than world rendering. Rowboat uses the generic vehicle
fallback image. [Original capture and SHA-256 provenance](images/manifest.json).

Ranger reuses its existing inventory image. Providers can supply an optional
`icon` texture path, resolved relative to their manifest for package-local paths.
Missing images use cached original SVG silhouettes embedded in
[`developer_spawn.gd`](../../addons/player_runtime/developer_spawn.gd). New source
is original AI-assisted 0BSD work; the code-built fallback image outputs are
CC0-1.0. No external material was imported or existing license changed.

## Verification

All six final suites pass their strict gates, totaling **1,563 assertions**.
Each report is under `reports/checks/<timestamp>/run.json`, with console/engine
logs and storage declarations retained alongside it.

| Suite | Assertions | Report timestamp |
| --- | ---: | --- |
| Production catalog UI fixture, isolated render | 3 | `20261202T103942756709Z` |
| Actual-world catalog and spawning, isolated render without captures | 26 | `20261202T104703531413Z` |
| Actual-world search/input across all three developer pages | 32 | `20261202T104337608000Z` |
| Universal-item drop | 1,273 | `20261202T104534296043Z` |
| Physical-item drops | 196 | `20261202T104619824887Z` |
| G-input standard, isolated render without captures | 33 | `20261202T104737789313Z` |

Actual-world coverage includes catalog membership,
filter combinations and empty states, optional/fallback images, live provider
changes, unchanged UI resources, loading state, actual vehicle/zombie creation,
population snapshot restoration and rejected unsupported spawning. Search checks
cover all three developer pages with real viewport clicks and typed M/G input.

Retained failed attempts: `reports/checks/20261202T102905645777Z` omitted the
fleet required by the older vehicle fixture and subsequently timed out after a
null activation access. `20261202T103143239557Z` supplied fleet mode but omitted
the fixture's gameplay-construction mode (three assertions fail). Both setup
requirements are now explicit process-local fixture arguments.

`20261202T103509212410Z` passes 16 catalog assertions but fails strict rendered
qualification because existing world asset bakes produce null image-array
errors in `structures/render_bake.gd`. Its diagnostics remain available; the
lightweight UI capture does not claim to resolve those world-rendering errors.
The same diagnostics affect the earlier 26-assertion headless run at
`20261202T103358727607Z`; it remains a strict failure. The later actual-world
repeat at `20261202T104703531413Z` passes all 26 assertions with zero diagnostics
after the concurrent asset-bake correction. No asset-bake changes are included
in this catalog commit. A functional assertion total alone is not a strict pass.

## Reproduce / remaining

1. Tab > Dev Spawner: type immediately to find an entry.
2. Combine search with Vehicles or Creatures; clear it to restore all entries.
3. Click a vehicle tile to spawn nearby, or Zombie to add a supported resident.
4. Close with Tab and reopen: Backpack appears.

Run the scoped checks with `tools/run_godot_check.py developer_vehicle_spawn`
(headless actual-world behavior), `text_input_focus`, and the required universal,
physical-item and isolated-render G-input regressions. Use
`developer_vehicle_spawn --isolated-render -- --catalog-only` for the one-image
UI fixture. Runs declare bounded output and zero saved-world allocation; capture
retention keeps two ordinary ready sets and preserves failed receipts/logs.

Desktop user review and other resolutions remain pending. The zero-diagnostic
actual-world repeat closes the asset-bake-related verification gap for this
catalog change; earlier failed receipts remain visible. Additional addon creature
types require a separate provider contract and are outside this change.
