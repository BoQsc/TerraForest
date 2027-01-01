# Trading while watching the shop

Updated 2 January 2027. Press E at the trader to open the illustrated counter.
Use the normal world browser or Last World. No special lighting, player pose,
lens, teleport or saved-world conversion is part of the dialog. The live
toolbelt stays accessible below the panel.

New E2 trading posts use the standard furnishing recipe. It keeps the original
25 attachments and adds 27 once, including a bookcase, tools, stock and one
rear floor lamp. The gap between tables stays clear. Loading an older world
preserves the furniture stored there, even if the room predates this recipe.
The customer can watch the shopkeeper step forward in solo play. In a shared
world the host owns the actor.

![Illustrated panel in the furnished Island shop](images/illustrated.png)

The check used the pinned generator 38 island in memory. The original island
held all 1,021 shop cells. The test applied the 27 missing pieces from the
normal recipe through native placement for the rendering comparison. Game
code never fills gaps in an existing save. The character, real pickaxe, HUD,
generated lighting and ordinary 75 degree lens remain visible.

## Using the shop

The service cards, wallet, 12 illustrated goods, contour pattern, painted
selection and receipt come from the approved design. See the [art notice](../../addons/player_runtime/counter_art/NOTICE.md).
The panel requests Impact and Bahnschrift from the OS when available and
uses the engine font as a fallback. The shop keeps the catalog's order, item
IDs, prices, finite stock, single-tool rules, current balance and trade
controller. Other goods use the existing inventory icons. Use the magnifier
or / to search. Escape dismisses a focused search, backs out of the service
or leaves from the main choices. Tab closes the window directly. F switches
sides and holding Space allows looking around. Text entry has priority.

Use `--original-trader` to compare the original panel and static greeting.
Both presentations use the same physical navigation radius and world recipe.
The earlier split UI-only and furniture launch switches are no longer needed.

## Integration evidence

### What changed and what it costs

The supplied island was read-only. Two launches with the ordinary panel
and no trader switch opened on a three-metre interaction ray. Buying three
tins took the purse from 128 to 92 coins. Selling three left 104. Closing
the panel brought the same merchant home. All 4,265 protected files matched
the pinned inventory afterwards.

On the RTX 4050 Laptop GPU at 1920 × 1080 with Forward+, the full trade
view measured as follows. Each run used 40 warm frames and 150 samples.
The driver held the eye position and aim. Outdoor streaming continued.

| Run | Render CPU median / p95 ms | GPU median / p95 ms | Draws | Peak private MiB |
| --- | ---: | ---: | ---: | ---: |
| A | 7.32 / 8.93 | 8.55 / 9.98 | 4,016 | 4,390 |
| B | 5.61 / 8.15 | 8.74 / 9.94 | 4,028 | 4,429 |

Each steady trade interval grew by 0.04 MiB in static memory with zero
net object growth. The earlier paired furniture measurement below isolates
the cost of adding the room contents. Those 27 pieces cost 369 additional
draw calls, including the rear lamp. These samples cover stationary use on
this machine. They do not predict frame rates while travelling.

A separate control ran the same inventory with the original and illustrated
panels in one process. It opened each, refreshed 14 times, selected 150
rows, held the three-tin quote for 90 frames and closed it. Two original
runs preceded the alternating samples. The illustrated panel created 236
nodes on opening and 924 during the operations. The original created 847
and 10,164. Median refresh time across runs ranged from 5.97 to 21.49 ms
for the illustrated panel and 49.95 to 88.41 ms for the original. The
isolated panels used 156 and 197 draws respectively. Static memory peaked
at 238 MiB across the session. These node counts measure scene-tree
allocations. They exclude the engine allocator's internal calls.

In the isolated recipe test, each of six batches built 12 shops. The
original 25 transforms were identical in both layouts and applying the
recipe twice left the same resource. With props cold, preparing the 27
additional attachments took 540 to 649 ms per shop and 0.76 to 0.94 MiB
per preparation. The native transaction on the already loaded island took
about 2.7 ms. Keep recipe preparation on the building path.

Booking and the five-per-second walking scan previously requested a
furnished shop for the entrance, home transform and bounding box.
Both now read the E2 shell once per service and still query live doors.
Three sets of six calls in each implementation produced identical values.
The furnished path constructed 18 resources, taking 760 to 1,155 ms per
query in the isolated cold test. The shell path used one resource, taking
2.44 ms on first access and 1 to 17 µs afterwards. The first six shell
queries added about 30 KiB at most. The test process peaked at 191 MiB.
These are resource lookup timings outside the live island.

### Verification scope

The [default panel](../../reports/checks/20270101T211140166980Z/console.log)
passed 47 checks. [Furniture](../../reports/checks/20270101T210323939384Z/console.log)
passed 148, including all four rotations and the rear lamp. A [fresh
process](../../reports/checks/20270101T205221956028Z/console.log) restored
the retained fixture with the same transforms and identities. The [walk
test](../../reports/checks/20270101T211212033518Z/console.log) passed 26
checks, including movement ownership, camera stability and door bounds.
The [original presentation](../../reports/checks/20270101T204354729817Z/console.log)
passed 28 trade checks and its [walk](../../reports/checks/20270101T204414582116Z/console.log)
passed 20. The [centered approach](../../reports/checks/20270101T204454282094Z/console.log)
also passed. A separate [quest check](../../reports/checks/20270101T210740075930Z/console.log)
passed 107 assertions. The presentation studio exposed an actor teardown
after the ride service was freed. Retirement now checks the service lifetime.

Seed 1703 has no returnable paid town on the original plan. A read-only
driver labelled a stop on the existing mine survey at (498.35, 53.09,
663.06) as a temporary destination. The normal Rides panel issued a
565 m, 22-coin quote. The merchant walked out through the public door.
Boarding charged once. The rider got out at the destination, the car came
back empty and the merchant returned to the counter. The reservation was
released. The parked heading prevented another quote, with no second
charge. All 6,966 road segments and the protected world remained unchanged.
The test did not add a town or edit the mine fare in the game.

A second temporary stop at (714, 52, 986) cost 14 coins. The passenger
arrived, but the return car stopped on a failed braking sweep near
(669, 52, 1121) and the test timed out. The first proposed stop was
closer than the home town and was excluded by the ordinary service rules.
Route selection, braking, obstacle handling and fares were left unchanged.
These results verify the shop handoff on a traversable route. They leave
obstructed returns and immediate repeat bookings open for road testing.

Both [default](../../reports/checks/20270101T230356204120Z/console.log)
and [Original](../../reports/checks/20270101T230749735505Z/console.log)
session controls passed 258 assertions each with the pinned world unchanged.
They exercise host authority, guest range, stale quotes, shared inventory
and ride ownership with a simulated guest.

The [two-process run](../../reports/coop_gameplay/s05_hud_scene/20270101T224650Z/run.json)
used the Original player selection, two private desktops on the same PC and
the full 138-model catalog. The normal launch compiler previously rejected
the result under its 32 MiB cap. The [compiler change](../../tools/compile_render_bake.gd)
in fd5d4605 reuses external textures in the separate worker. The catalog
passed the [geometry and material checks](../../reports/checks/20270101T225221004782Z/console.log)
and the two-process preflight at 11,113,248 bytes.

The guest joined, received separate stock and private expedition state,
and passed 205 assertions. The host failed its remote mining sound and
particle assertion. The protected inventory, test inputs and render catalog
matched afterwards. The working checkout changed during the run, so the
entire run remains unqualified. The guest receipt verifies stock delivery.
Trading against that stock, stale requests and payments are covered by the
session controls above. A two-machine trade, reconnect, both player
selections on separate processes and complete transport review remain open.

## Earlier comparisons

### UI-only observations on 1 January

Two private-desktop runs on the pinned Island 1703, generator 38, opened
the standard shop with the trader at (781, 47, 865.1), camera FOV 75°
and 25 existing attachments. No placements or lighting edits were made.
Each temporary pack started with 128 coins and three tins. Buying three
left 92 coins and six tins. Selling three left 104 coins and three tins.
The camera and actor stayed in place. The fixture digest was unchanged.
The island reported no connected return ride and no repeatable job.

The final illustrated trade panel passed 46 trade checks in each trial and
the original passed 27. Interaction passed 10 checks, quest offers 107 and
payment 39. In the separate interior walk test both the original and the
UI-only run stopped at (7.47532, 1.001, 9.401849) on the way to the door.
The test predated the clearance fix below.

The four full-viewport trade samples used 40 warm frames and 150 measured
frames each at 1920 × 1080 on the RTX 4050 laptop GPU. All ran in the same
protected session with the same native binaries. The first UI run used
3007d99d, the other three used d19903a0. Both earlier pre-edit runs on
0f29d8df exercised the separate greeting trial. Do not mix those results.

| Trade view | Median render CPU ms | Median GPU ms | Draws | Primitives | Objects | Peak private MiB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| UI only A | 4.37 | 8.26 | 3,647 | 5,164,161 | 39,801 | 4,401 |
| UI only B | 4.68 | 8.09 | 3,647 | 5,104,939 | 39,909 | 4,389 |
| Original A | 6.65 | 7.63 | 3,683 | 5,122,629 | 40,991 | 4,393 |
| Original B | 4.41 | 8.08 | 3,683 | 5,122,629 | 40,871 | 4,392 |

All four steady trade intervals had zero net object growth and about
0.04 MiB static memory growth. These are whole-view measurements, with
varying scene geometry and no separate allocation trace. The greeting
used 3,527 draws versus 3,505 in the original. Lower trade draw counts
alone do not establish lower cost. These UI-only measurements did not qualify the combined layout.

## Where the layout comes from

The normal E2 expansion passes the trader shell through House Furnishings
once during construction. Picking a different UI cannot change a building.
Older comparisons below describe the intermediate art, layout and flags
at the time of each measurement.

## Ownership

The previous panel left a large blank area over the player’s view.
[Counter controls](../../addons/player_runtime/trader_counter.gd) inherit
the [existing controller](../../addons/player_runtime/trader_panel.gd).
It owns quotes, inventory commits, reach checks, revisions, quest roles,
party reservations, server requests, and booking. A drag from stock goes
to Buy. A drag from the pack goes to Sell. Belt sales and returning gear
to the backpack still use the same validated inventory actions.
[Trader world](../../addons/player_runtime/trader_world.gd) keeps the
selected human, resident lifecycle, ride service and input ownership.
The camera stays where the player stands.

[House furnishings](../../addons/structures/house_furnishings.gd) adds
supported furniture only to trader_t1. It reserves the original resident
anchor before checking placement. The original shell, windows, doors,
tables, chests, stock and public approach remain in place. Lamps use the
same item definitions and shared resident light pool as player furniture.
The shop uses no capture backdrop, fixed actor pose, vendor-only models,
light nodes, camera lens changes, generated forest overrides or save upgrade.

## Geometry and movement

The staged reference placed the customer at local Z 10.756, the front
edge of the table at 10.65 and the clerk at 9.385. A 34 cm standing body
needs Z ≥ 10.99 at this table. The reference customer overlapped it by
23.4 cm. Direct shape checks still hit at 10.97 and were clear at 11.02.
The clerk was valid at the reference point. A ray can hit the surface of
the clerk's capsule even when the centre is slightly beyond three metres.
There is no reason to extend the interaction ray.

The back of the first bookcase design crossed the clerk's reserved
clearance by 15 mm. The radio and bottle overlapped by 14 mm. Moving
the shelf toward the wall and rearranging the sideboard, crate and bag
preserved the reservation, solid geometry and support tests. The tool
board also checks for wall backing. All of these are existing items.

The idle shopkeeper can make one bounded approach after an authorized
solo opening. The ride service uses its existing navigator, grounded
motor and walk cycle. A close requests a return, even during the approach.
An accepted booking takes control from the current body position. A
rejected request keeps the conversation. The greeting grants no door
access. A remote or shared conversation cannot steer the merchant.
The resident keeps its home and saved ride data during the greeting.

The small navigation envelope was a real error. The planner selected a
point at Z 9.50 for a table starting at 9.75. Its 24 cm radius fit, but
the trader needs 34 cm. The original controller stalled near 9.40 in
[the unmodified shop](../../reports/checks/20270101T142532324918Z/console.log).
The trader uses the standing human profile for planning and the live
motion guard. Existing zombie profiles keep their original dimensions.
The [navigation standard](../../docs/NAVIGATION_STANDARD.md) records the
profile. Both panels now use this clearance.

## Generated island 1703

The approved layout removes the floor lamp from the gap between the customer's
tables. One catalog floor lamp remains behind the trader. Generated room
lights retain their normal placement, shadow settings and capacity.

![Generated island trading post](images/generated.png)

![Generated island trade page](images/generated-trade.png)

![Original island dialog](images/generated-original.png)

These are private-desktop captures of the actual game, HUD, equipped
pickaxe and starting balance on generator 38. The pinned island already
contained all 1,021 E2 blocks, 25 original attachments and two room lamps.
The runner added only the 27 missing trial props in one native transaction
in a temporary, read-only session. It did not regenerate the island or
write objects to an existing world. Both runs verified all 4,265 protected
members after shutdown.

An earlier placement failed because the tire stack at (2.10, 1, 14.95)
intersected the generated room lamp at (1.50, 1, 15.50). The authored
boxes overlapped by 28.84 mm along X and 78.84 mm along Z. Moving the
tires to X 2.25 leaves 121.16 mm clear. A regression probe checks the two
generated lamp sites against all placed model collections. The validator
and collision tolerances are unchanged.

### Stationary rendering

The [frame measurements](generated.csv) use the RTX 4050 Laptop GPU,
Godot 4.7.2 Forward+, 1920 × 1080, the standard 75-degree vertical field
of view, and 150 samples per view after 40 warm-up draws. The normal player
motor was stopped for a repeatable camera. Services continued running.
Each full comparison added the furnishings to the same live scene after
the panel measurement. The visible shopkeeper reached the same position
in the paired open views. Timing is in milliseconds per frame, with the
two runs kept separate.

| Dialog | Render CPU median | GPU median | Draw calls | Frame p95 |
| --- | --- | --- | --- | --- |
| Original | 4.36 / 3.92 | 8.16 / 7.96 | 3542 / 3505 | 11.54 / 10.19 |
| Side panel and greeting | 3.94 / 3.96 | 7.95 / 8.10 | 3526 / 3514 | 10.15 / 13.74 |
| Panel, greeting and furnishings | 4.36 / 5.65 | 8.49 / 8.11 | 3895 / 3883 | 10.78 / 12.48 |

The furnishings added 369 draw calls, 1,158,067 rendered primitives,
75 live objects, seven nodes, one active light and about 0.63 MiB of
static memory in the dialog in both pairs. Peak process private memory
through the trade page reached 4,407 and 4,361 MiB. The native placement
took 2.20 and 2.68 ms. These are measurements of adding the missing
objects to a loaded shop. Full generation, travel, transient allocation
counts and render/simulation synchronization remain unqualified. The two
original launches and two trial launches used identical native libraries.
An unrelated Places commit landed between the launch groups and outdoor
streaming totals varied. Use the same-process panel and furnishing pairs
for attribution. These earlier samples isolate the extra drawing cost of the new furniture.

One extra run inserted 26 objects, then the remaining lamp in a separate
native placement. They added 345 and 24 draws respectively. The lamp uses
the fourth slot of the existing resident pool with shadows off. The 27
source meshes total 92,107 indexed triangles before batching and multiple
passes. The draw counts include the full viewport. Clock variation was
higher in this run.

### Travel and multiplayer

The original island offered zero paid town journeys before and after the
furnishings. One of eight nonlocal towns had no outward route. Seven had
outward routes but no legal forward return from the arrival heading.
All seven reversed paths were reachable in a diagnostic query with a
zero heading. No booking used that query.

The pinned save lacks the first-visit quest. The test used the standard
island-trip mine survey and free reservation in memory. All 6,966 roads
were unchanged. From the normal shop interaction the trader walked around
the new counter, used the public door and left the private door closed.
The customer walked to the car. Boarding, ride-state serialization,
mine arrival, both exits, the return drive and the walk home succeeded.
The same car and trader returned with the customer balance unchanged.
The next quote failed. Starting at the parked location or the nominal bay
with the return path's final heading, the native planner reports
`disconnected`. A heading-free diagnostic from the actual parked location
returned a 564 m outbound route and a 1,074 m return. Investigate actual
turnaround space and pickup selection before changing any route guard.

The [rendered session control](../../reports/checks/20270101T150501522098Z/console.log)
passed 258 assertions with the trial, including owner payment, range
refusal, finite guest stock, stale offer rejection, resale, party reservation,
passenger appearance, delayed service motion and Leave. This is a local
authority test with a simulated guest. The separately queued headless
control timed out waiting for the runtime and did not launch.

After moving the tires, the [147 furnishing checks](../../reports/checks/20270101T162445060895Z/console.log),
the [offset](../../reports/checks/20270101T162304813088Z/console.log)
and [centered](../../reports/checks/20270101T162355129186Z/console.log)
walks (24 each), and the [39 payment checks](../../reports/checks/20270101T162643141623Z/console.log)
all passed on private desktops. The independent host and client preflight
on the live checkout stopped at the render catalog's 32 MiB guard.
Neither peer launched during that attempt. The [preflight log](../../reports/coop_gameplay/s05_hud_scene/20270101T162255Z/render_bake/console.log)
does not distinguish oversize output from failure to reopen the new file.
The existing 32 MiB limit remains unchanged.

The [separate peer retry](../../reports/coop_gameplay/s05_hud_scene/20270101T171306Z/run.json)
used the verified multiplayer view based on f07a96a6 with the trial code
and the established pack list. The runtime view verified 817 files and
passed render preflight. Both processes ran with the trial flag. The host
and client each passed 26 preliminary checks before the host's gathering
diagnostic tried to inspect `human.meshes` on Survivor. The current view
uses `held_visual` and the hand-action controller. An independent peer run needs gathering checks that support the selected character. Input, protected data, render cache and working file
guards passed. A separate Original retry timed out waiting for the
shared runtime before either process launched. No two-device claim.

### Earlier room images

Isolated Godot 4.7.2 Forward+ renders of the E2 room with the standard
Survivor in woven clothes, using the base world sky and sunlight settings,
native furniture placement and resident lights. No world save, seed,
generated exterior, independently generated room lights, combat or HUD
in these captures. The field of view is 75 degrees unless labeled otherwise.
The smaller records are downsampled during capture. See the
[image manifest](images/manifest.json).

![Old dialog](images/before.png)

Original view from the customer side. The panel covers most of the room.

![Rejected dark trial](images/dim.png)

First pass. Two shaded table lamps left the trader's face dark.

![Intermediate arrangement](images/standing.png)

Intermediate arrangement. The left floor lamp competed with the desk lamp.

![Trial dialog](images/counter.png)

Earlier native side panel before the shopkeeper could approach.

![Trial menu](images/trade.png)

Three tins at twelve coins each. The displayed balance comes from the
same finite inventory and current bid or asking price as the exchange.

![Opening the dialog](images/arrival.png)

The initial view with the merchant at the published shop anchor.

![Two-lamp room study](images/approach.png)

The trader in this earlier study walked up using the actual motor. The camera has
kept its original aim and field of view. The customer is at (6.52, 1, 11.02).

![Close framing](images/portrait.png)

Same position and character with the player's aim lowered slightly and
the ordinary field of view set to 55 degrees. The distance between the
characters is 1.811 m. The reference aimed for 1.79 m.

![Alternative framing](images/alternate.png)

Moving the customer 33 cm to the right and choosing 58 degrees brings
the crate stack and tool board into view. The actor is 1.886 m away.

![Buying from the shopkeeper](images/exchange.png)

The Trade page preserves the live view during selection and confirmation.

## Reproducing the checks

Run from TerraForest with a protected runtime and the pinned fixture.

```powershell
py -3 -B tools/check_experience.py --run --id player.economy --id multiplayer.merchant --id player.human_displays --id multiplayer.presentation
py -3 -B tools/run_godot_check.py trader_counter_walk --headless --require "TRADER_COUNTER_WALK checks=" -- --counter-centered
py -3 -B tools/run_godot_check.py trader_counter_walk --headless --require "TRADER_COUNTER_WALK checks=" -- --original-trader
py -3 -B tools/run_godot_check.py trade_all_items --isolated-render --require "TRADE_ALL_ITEMS checks=" -- --original-trader
```

The following dated results preserve the earlier studies, including failed
cases. They refer to the layout and switches used at the time.

## Native approach measurements

The unchanged trial before navigation repair failed all 15 isolated
starts in each of two runs. The corrected trial reached the interior
approach in 15 of 15, with 338–373 physics ticks per route. See the
[route evidence](routes.csv). In each run the player stood at Y 1,
Z 11.02. The start points represent the home position, partial returns
and approaches. The fixture cleared the navigator between starts and
used ordinary boarding movement toward (6.5, 1, 15.2) with the normal
three-second no-progress rule. This stops short of the hinged door.
Small changes in a starting position can pick a different path. Some
individual early diagonal conversations did reach the door area even
with the wrong radius. A successful placement or one walk did not
establish clearance.

The [diagonal](../../reports/checks/20270101T143712930356Z/console.log)
and [straight](../../reports/checks/20270101T143751091562Z/console.log)
checks each passed 24 assertions with a real conversation, a refused fare,
a reservation against a fixture vehicle ID and an interior walk in both
directions. The positions after greeting were 1.965 and 1.765 m from
the customer. Motion guards allowed 33 steps in each run, taking 1.155
and 1.521 ms in aggregate. The two 70-tick opening windows added about
5.1 MB of static memory and 335 live objects, including UI initialization.
Peak static memory was 235.4 MB. Live counts do not measure all temporary
allocations. The interior departure used 347 and 350 ticks and 103.7 and
106.8 ms of total walker CPU time. The return used 395 and 388 ticks
and 134.1 and 136.5 ms. The blocked default run ended early, so its
elapsed time cannot be treated as the cost of a completed route.

The trial passed [40 trade checks](../../reports/checks/20270101T143829236826Z/console.log),
[39 payment checks](../../reports/checks/20270101T143845882503Z/console.log),
[146 furnishing checks](../../reports/checks/20270101T143859067639Z/console.log)
and [107 quest checks](../../reports/checks/20270101T144058792575Z/console.log).
The shared navigator also passed [14 sampling checks](../../reports/checks/20270101T144110103028Z/console.log)
and [12 stair checks](../../reports/checks/20270101T144124985958Z/console.log).
The [regional route](../../reports/checks/20270101T144139028723Z/console.log),
[interaction](../../reports/checks/20270101T144205040839Z/console.log) and
[ride state](../../reports/checks/20270101T144221252703Z/console.log) probes
passed another 18, 10 and 48 checks, respectively. All of these receipts
used a private desktop.

## Render cost of the new layout

The Windows debug and release builds both compiled the navigator
and regional graph. The rendered test used the debug runtime with
the E2 fixture, 1920 × 1080 Forward+, two stock lamps and 53 attachments
instead of the original 25. The customer at (7.10, 1, 11.02) started
with 128 coins. Use the same aim and 75 degree lens, open the dialog,
advance 78 fixed physics ticks, then select three tins of beans. Each
timing window sampled 90 frames after 18 settling frames. Values below
are median viewport times in milliseconds and median draw counts.

| View | Original CPU, two runs | Trial CPU | Original GPU, two runs | Trial GPU | Draws, original → trial |
| --- | --- | --- | --- | --- | --- |
| Counter before movement | 0.342 / 0.314 | 0.484 | 1.400 / 1.400 | 2.472 | 131 → 233 |
| Conversation | 0.325 / 0.316 | 0.530 | 3.904 / 3.575 | 4.095 | 131 → 233 |
| Trade | 0.486 / 0.500 | 0.625 | 4.755 / 4.533 | 4.699 | 302 → 335 |

The fixture used 389 nodes instead of 1,033, with 4,043 live objects
instead of 5,263 on the trade page. Peak static memory reached 281.1 MB
against 276.4 MB. The trial spent 10.25 ms in the scripted 78-tick
driver and residency window with 34 active greeting ticks. The stationary
original took 2.56 and 2.44 ms for the same window. No further peak growth
was observed during these 78 ticks. The two original runs used the earlier
runtime and the checkout advanced while testing. Timings varied even
between views with identical draw counts. GPU clocks and transient
allocation totals were not independently measured. The extra drawing
is real, but these tests cannot assign all of the observed time difference
to the new shop. These were early samples with different props.

## Earlier measurements

Godot 4.7.2 Forward+, Windows, RTX 4050 Laptop GPU, 1920 × 1080. The first
two UI checks used the original presentation, then the trial ran with the
same fresh stock and five owned goods. Each refreshed both inventories
14 times and selected 150 rows. The median refresh took 74.6 and 55.6 ms
in the original runs and 8.6 ms in the trial. The trial used 193 nodes
versus 850 in the UI fixture, with static memory peaks of 194 and 215 MB.
These are exploratory measurements. The batch wrapper did not qualify
exclusive timing, other work was running and the checkout advanced while
testing.

For the earlier room fixture the original had 25 attachments, the trial 51.
Of the trial's 26 additions, two are stock floor lamps. The trade view
increased from 326 to 350 draw calls. One original sample had median
viewport GPU time of 1.45 ms, the first trial with two shaded table lamps
3.94 ms, the intermediate three-lamp trial 2.48 ms and the first standing-lamp trial
1.92 ms. These are isolated interior comparisons, not full-world frame
budgets. The trial does not qualify as a general performance improvement.

The room fixture checked native placement, a clear three-metre interaction
ray, buy and sell of three tins, switching sides, hiding and restoring the
panel, and closing. The first sell fixture selected Metal offcuts by row
index. Selecting the intended item by stable ID corrected the assertion.
An early headless drag test failed at the drop and therefore also failed
three dependent assertions. See the [original result](../../reports/checks/20270101T133735554698Z/console.log).

The trial passed [107 quest assertions](../../reports/checks/20270101T133320448241Z/console.log),
[39 payment assertions](../../reports/checks/20270101T133459991371Z/console.log)
and [146 furnishing assertions](../../reports/checks/20270101T134831535474Z/console.log).
The last includes native placement in four orientations, the unchanged clerk
and ride anchor, both lamp positions, capsule clearance on each side and a
byte-identical storage round trip. The original controller passed its
[27 trade checks](../../reports/checks/20270101T134946848663Z/console.log).

Sending the drag in viewport coordinates after layout fixed the simulated
drop. The [next run](../../reports/checks/20270101T134501949266Z/console.log)
exposed a stale quantity preview after a single tool became selected. The
counter now remembers the stack amount separately and synchronizes the
SpinBox editor when the listing changes. The final [40 trade checks](../../reports/checks/20270101T140458602369Z/console.log)
passed on a private desktop, including the actual GUI drop, single-item
limit, restored amount, sale quote, stale-offer rejection and HUD return.
