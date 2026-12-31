# Co-op toolbelt and world interaction

## Solo and shared playtest follow-up

**2026-12-15 · Partial.** [The parity checklist and run receipts](../../docs/COOP_PLAYTEST.md)
cover the missing survey action, hold-E wheel, guest-owned pickup and
deployment, and the private F1 report path in `b5458ecd` and `039d90ab`.
To reproduce the remaining delay, use the 200 ms profile with 2% packet
loss and dig beside the lake as a guest. One attempt had a 695 ms gap in
predicted movement. All four link profiles and restart subsequently passed.
The 100 ms run still recorded a 523 ms prediction interval while its longest
physics frame gap was 41 ms. On `f8dba78f` the longest dig prediction
interval across all four profiles was 205 ms. The restart also passed.
Compare timestamps for the last predicted step,
view replacement, baseline and first new step during repeated guest digs.
Two-computer play and player visual approval remain open.
Evidence comes from local Godot test logs. No new player images were used.

## Lakeside dig and guest movement

**2026-12-15 · Fixed for the reproduced cases. Internet play and player visual review remain open.**

`bebbde0d` handles wet replay. `faaa4a5f` covers block and boulder
updates. `f58a8d42` covers the map, party and trader.

In the host's rotating action log for `e8eae460`, edits 17 and 18
reached the next movement confirmation after about 4.3 seconds each.
Edit 19 published at 837.202 s. Both players reported being stuck and the
session ended with a committed-world encoding error. The old message
didn't identify which input failed. Reproduce by digging next to
water as the guest and continuing to move while the host mines a
boulder or the guest places a row of blocks.

- The resident water transaction supplied a region list. A wet edit
  finished through ordinary settlement could have no list, which
  aborted replay. The committed settlement now authorizes capture
  of changed water regions, including receivers. The host still waits for wet
  settlement and publication. An uncommitted wet ticket still fails
  closed. `session.host_capture_failed` distinguishes field, regions,
  water encoding and packing.
- Single block and ground changes keep the existing input stream.
  They retain ordered journal delivery, scene acknowledgment and
  collision checks. Compound structural changes retain their fence.
  Guests use a separate visual damage owner for boulder strikes and
  finish the fracture when the matching removal installs. Both
  peers need the updated ground replay envelope.
- Both maps share the survey. The guest starts work
  during loading without an extra admission barrier. The alternate
  map draws party numbers from the existing party-only samples.
  The trader has a persistent map label and a navigation button.
  A new shared player without a starting quest gets first-visit
  directions, leaving private progress and existing routes intact.

### Evidence

Run `tools/run_godot_check.py coop_world_replay --headless --require failures=0`
and `tools/run_coop_session.py` separately with `--live-replay` and
`--profile-session --shot-feedback`, using the current verified protection
receipt. Check identifiers below are UTC under `reports/checks` and
`reports/coop_gameplay`. Older output may be receipt-archived.

- Checks `20261214T222544344175Z` and `20261214T223331523807Z`
  reproduced the settlement abort, missing final fracture and extra
  movement resets. Two intervening fixture comparisons checked a
  full pending save instead of the selected regions. The corrected
  test compares both region products and the total quantity.
  `20261214T223435215628Z` passed 123 replay checks.
  `20261214T223442437868Z` passed 148 construction checks.
- Island 1703, `s01_production_session/20261214T223113Z` had
  matching native bytes and collision but the original 11 m surface
  probes exceeded the five-metre query limit. The preparation guard
  stopped `20261214T223735Z`. In `20261214T223910Z` both processes
  passed with 5 m probes, including a guest pickaxe hit. The
  aggregate guard correctly flagged concurrent checkout changes.
  The guest's first M took 559 ms to obtain a base texture and the
  trader had no marker. No protected saves changed.
- In `s01_production_session/20261214T230007Z`, 43 host and 82
  guest checks passed. The two host edits matched on all 50 surface
  probes including 17 then 12 wet samples. The second exercised
  missing resident metadata. Guest left click then changed the
  shoreline, charged one tool use and confirmed movement on the
  original connection. The guest advanced 85 times over 1.547 s
  with no blocked input frames and a 155 ms peak gap. Save and
  reload matched. M opened with the base ready in 32 ms. Concurrent
  changes to unrelated tests, tools and the issue index invalidated
  the checkout guard. These are measurements from two local
  processes and do not establish Internet latency or frame rate.
- `s05_hud_scene/20261214T224632Z` caught live survey reads before
  page availability and early sampling while toggling the HUD.
  `20261214T225343Z` verified party markers, trader, zero failed
  reads and paid block placement. The next terrain pick sometimes
  ran before the collected ground owner finished updating. The test
  now measures input continuity through that publication before
  aiming at the exposed floor.
- Checks `20261214T224252723819Z` and `20261214T224443362402Z`
  passed 59 HUD and 123 gathering checks. `20261214T225028652800Z`
  reached 89 catch-up assertions but failed wrapper validation
  because a concurrent edit broke the world session autoload.
  Rerun `20261214T230444712300Z` passed all 89 with no diagnostics.
- The verbose profile `s05_hud_scene/20261214T230951Z` verified all
  requested controls including consecutive digs and paid building,
  with no blocked input frames. Three guest feedback checks and one
  host mark check on the placed block failed. The first three HUD
  attempts reported a leaked RefCounted at client shutdown. The
  verbose trace identified no owner.
- Additional shoreline checks `s01_production_session/20261214T231644Z`
  and `20261214T232348Z` passed the original guest checks. The first
  found no targetable natural boulder in range. The second aimed
  through the test boulder at the terrain. The repeat places one
  intact resident boulder on the measured surface in both test
  scenes. Files coordinate when to swing and when to continue.
  The game alone carries the impacts, exclusion and scene receipt.
- In `s05_hud_scene/20261214T232935Z` a 5,597 ms gap between
  guest predictions with zero refused steps left the last of two
  host digs awaiting terrain publication at the check deadline.
  The host logged eventual confirmation. Guest monitoring now
  distinguishes consecutive physics frames from movement updates.
  The cause of this one gap was not isolated.
- `s05_hud_scene/20261214T233710Z` passed 60 host and 254
  guest assertions with a 93 ms maximum input gap through both
  excavations. The same zero-reference shutdown warning failed
  the run. Closing M now releases incomplete guest survey reads
  and checkpoints. `20261214T234819Z` passed all 60 host and
  255 guest checks including clean exits and unchanged saves,
  inputs and render catalog. The guest had one map build and
  opened M in 97 ms. During host excavation, 665 movement steps
  had a maximum gap of 94 ms. Paid placement took 296 ms with
  one debit and a 33 ms maximum gap. Both had zero blocked
  frames. A 294 ms physics gap occurred during the guest's own
  digs. These checks do not certify smooth frame pacing.
- The checkout guard stopped `s01_production_session/20261214T233619Z`
  before launch. In `20261214T234325Z` a nearby plant intercepted
  the host's pick. The test now searches for an exposed face and
  uses the native identity range for that cell. The same run
  exposed party shutdown requesting a direction from a detached
  camera after the newer party changes. The guide now waits for
  both the camera and the player to be in the scene.
- `s01_production_session/20261214T235448Z` passed 48 host and
  87 guest checks, including real save and reload and all checkout
  and protected-file guards. The guest matched all 50 probes, wet
  and dry, and dug with one tool use in 1.489 s. Both the dig and
  boulder break had zero blocked frames. Peak input gaps were 137
  and 36 ms respectively. The host used the regular picker and
  harvest code with staged aim. The guest received stages 1, 2
  and 3 over the game connection and acknowledged the removal.

### Captures

The [guest frame](../../reports/coop_gameplay/s01_production_session/20261214T235448Z/client.jpg)
shows visible fragments on the beach, water at the excavation and
trader directions. Its counter shows 16 FPS in that frame. The
[host after reload](../../reports/coop_gameplay/s01_production_session/20261214T235448Z/host.jpg)
shows the shoreline after the transient effect ends. Both are from
the isolated Island 1703 test on this computer. These captures are
different instants. The receipt archive owns both images.

### Still to verify

Repeat with both computers on the same updated build, using the
Servers list and the player's usual Internet connection. Check the
same guest hole and a second hole, host boulder hits, consecutive paid
blocks, both maps and trader guidance. Keep the two action logs and
a short video of any stall, cubic water or missing fragments. Compare
surface and movement timing against the same edit. The old host log
cannot reconstruct the exact hole or the guest's screen. Surface
probes verify published height and presence. Moving water still
needs visual review. Close after both players confirm the visuals and no
repeated input or publication gap is observed.

## Guest stuck after a door and a dig

**2026-12-14 · Local checks passed. Two-computer verification open.**
`ff8f6c0f` fixes the blocked world update. `5b24b27c` preserves the
second dig until the host is ready. Both players need the updated game.

On `1119dbf7` the
rotating host log for process 1640 recorded a door opening at 422.232 s.
The host published its first excavation at 423.220 s with the guest
37.12 m away. Clyoan reported missing holes and being unable to move.
The host continued to update 50. Guest reports repeatedly showed
`stage=model` with both history and scene at 18. The confirmation wait
ended only when the guest left after 984.040 s. The old stage combined
drawing and collision, so this log cannot identify the exact model or
prove which condition failed. Chat and the log timings are the evidence.

The [guest replay](../../addons/addon_coop_gameplay/world_source.gd)
required a collision body for the entire change even if the native
selection radius or the budget for nearer bodies excluded it. The
player could then need to move to finish an update that prevented moving.
Keep canonical installation and render publication for the entire change.
Check collision in the affected part of the 8 m neighbourhood of the
player. The motor still checks the swept region on every move.
The [session](../../addons/addon_game_session/session_service.gd)
distinguishes `model_render` and `model_collision` in the wait reports.

Run `python -B tools/run_godot_check.py coop_construction --headless --require failures=0`.
The [door regression](../../tests/coop_construction.gd) uses the real hinge
journal and independent native guest collision. In `reports/checks/`,
`20261214T205604223286Z` used the wrong space for collision focus and
is inconclusive. With local coordinates, `20261214T205654693532Z` failed
at 37 m with nearer doors filling the body budget and at 96 m outside
the selection radius. Both stopped at 5 of 6 with drawing ready.
`20261214T205859958532Z` passed 138 checks. Both guests acknowledged
exactly once and obtained collision on approach. At 3 m, the guest still
waited until the delayed body existed.

The strengthened check transfers that journal through the native host
and guest catch-up streams. The host retains one byte in flight until the
guest publishes the change. It then advances by exactly one update with
zero bytes in flight, before the distant guest approaches. A large
changed region overlapping the guest still waits for nearby collision.

On the protected island, run
`python -B tools/run_godot_check.py game_session_controls --isolated-render --require "PASS remote dig leaves guest movement available" -- --guest-replay`.
The [guest scene](../../tests/game_session_controls.gd) receives a closed
hinge pose and the first dig in the same batch, then three more edits
including one 384 m away. The headless check passed at
`20261214T210757441214Z`. The two rendered runs used identical tests,
verified 580 runtime files per tree, and left the island unchanged.
At 104.08 m from wooden door 19 the pushed runtime in
`20261214T211042154672Z` was still at 0 of 2 after 8,011 ms, waiting at
`model`. With only the replay and session scripts changed, the guest in
`20261214T211515487287Z` reached 2 of 2 in 86 ms and confirmed subsequent
edits in 36, 262 and 30 ms. These are local replay observations.

The candidate runtime tree `87ba828d7543` also passed 724 checks with
the committed native libraries. Receipts under `reports/checks/` are
`20261214T211837314252Z` (construction and door receipts),
`20261214T211917975678Z` (world replay), `20261214T211931786624Z` and
`20261214T211942913482Z` (catch-up), `20261214T211952518312Z` (transport),
`20261214T212008394562Z` (input recovery) and `20261214T212019414011Z`
(controls). The first post-check cleanup selected the wrong family.
The receipt records passing engine checks. Retention uses the player logs.

### Two-process reproduction

Use the pinned island protection receipt with
`python -B tools/run_coop_session.py --profile-session --shot-feedback --runtime-tree <full Git object ID>`.
The [launcher](../../tools/run_coop_session.py) uses the working tests
with a verified runtime for both peers and a matching render catalog
in the receipt-owned scratch directory. The [host](../../tests/coop_fixture_world.gd)
starts the actual hinge through its owner so the host can dig beside
the guest while the door is 102 m away. The [guest](../../tests/coop_join_client.gd)
joins through the browser, compares the final pose, journal cursor and
terrain bytes, then makes two rapid pickaxe clicks. The comparison file
only supplies expected results. The actual changes use the game connection.

In `reports/coop_gameplay/s05_hud_scene/` the following runs used two
processes on one PC.

- `20261214T212439Z` reproduced the freeze on `1119dbf7`. The client
  displayed the door pose but stalled at 2 of 6, with both digs missing,
  no collision body, a 7,385 ms movement gap and `stage=model`. The host
  showed one byte left in flight. This failed run also had a mismatched
  render catalog and unrelated checkout changes during the test, so
  the separate rendered replay is the controlled before/after comparison.
- `20261214T213313Z` used the corrected catalog and the replay fix.
  The guest reached 6 of 6, matched both digs and the door pose, and
  recorded a maximum 99 ms movement gap in the same interval. A later
  check failed. The guest buffered two clicks but the host rejected the
  second with “Finish the current swing”. Wear increased once.
- `20261214T214235Z` used both fixes with the subsequent party-chat
  changes on `9f947595`. [The receipt](../../reports/coop_gameplay/s05_hud_scene/20261214T214235Z/run.json)
  records 60 host and 239 guest checks passing. The guest reached 6 of 6,
  matched the final door pose and terrain bytes and recorded a maximum
  91 ms input gap during the host's drop and digs. The host received
  guest input after 114 and 77 ms for the two edits. Requests 26 and 27 both
  landed. Wear and yield each went from 1 to 3. Movement and tool input
  continued on the same connection. The longest gap between input steps
  during the guest's own digs was 335 ms. All 4,603 protected entries,
  the input files, checkout contents and the test catalog were unchanged.

The [host](../../addons/addon_coop_gameplay/gameplay_domain.gd) keeps
its authored recovery and reports the remaining duration with the
[private contact](../../addons/addon_coop_gameplay/gather_feedback.gd).
The [guest](../../addons/player_runtime/player_driver.gd) holds the
explicit follow-up until that duration, terrain publication and input
confirmation are satisfied. Movement stays independent. The
[gathering checks](../../tests/coop_gathering.gd) cover a fast view,
late or reordered feedback, recovery, cancellation and repeated delivery.

The combined runtime tree `06c472f067c4` passed 864 assertions across
eight checks in `reports/checks/`. Construction, replay, catch-up and
streaming receipts are `20261214T214607104697Z`, `20261214T214701701535Z`,
`20261214T214717955408Z` and `20261214T214733121085Z`. Transport,
resynchronization, controls and gathering receipts are
`20261214T214746737113Z`, `20261214T214805451057Z`,
`20261214T214821387208Z` and `20261214T214838398745Z`.
The 19 Python launcher and retention tests also passed.

## Guest waits and missing animations

Changes in `321381a0` cover movement, world replay and consecutive digs.
`3a543b55` covers placement and `0bac0052` covers remote presentation.
Update both players together because the live tree record changed.

**2026-12-14 · Two-computer review open.** In host process 9004 on
`c305218f`, Clyoan reported a missed second dig, a pause when either
player opened a door, and pauses around item drops and actions. Both
players reported blocked construction. In the rotating host log, five
`session.host_view` samples still showed publication after five seconds
with no transfer outstanding. Input resumed after 5.497 to 9.527 seconds.
View 47 resumed at the time of the second dig report. Repeated door
operations took about 1.5 to 1.7 seconds. The drop and action reports
both occurred in view 209, without another view transition.

The [replay owner](../../addons/addon_coop_gameplay/world_source.gd)
reserves a gap between water batches. Dry digs still capture the native
dirty water owners. The [session](../../addons/addon_game_session/session_service.gd)
keeps the previous movement stream during capture and replaces it at a
committed cursor. Local collision checks still run on both motors. Hinge
updates wake the same reliable history stream and preserve active inputs.
Placement of a solid model still invalidates aim immediately. The first
[scene run](../../reports/checks/20261214T192810895154Z/run.json) lost
that guarantee. Publishing inside the placement callback then
[broke the save barrier](../../reports/checks/20261214T193042839379Z/run.json).
Separate invalidation and publication [passed the scene check](../../reports/checks/20261214T193315416801Z/run.json).

The [construction reproduction](../../reports/checks/20261214T192544941022Z/run.json)
rejected three touching faces. The [clearance check](../../addons/structures/construction_target.gd)
uses a 2 mm inset for building contacts and keeps full player clearance.
The [112 checks](../../reports/checks/20261214T195203959534Z/run.json)
cover touching, penetration, players and guest door corrections.
[World replay](../../reports/checks/20261214T192804281356Z/run.json)
also checks a live native tree fall from the removed trunk. The session
envelope carries the host direction. Saved harvest patches stay unchanged.

The [guest rig reproduction](../../reports/checks/20261214T193032166091Z/run.json)
found just 0.001 radians of leg motion over 16 frames with an axe, hammer
or shovel. [Composing the held pose with the walking gait](../../addons/characters/runtime/human_view.gd)
gave [0.823 radians](../../reports/checks/20261214T193258075541Z/run.json).
The scene check also samples the falling zombie between network poses
and verifies the last pose with the authoritative search point intact.
A [separate guest replay](../../reports/checks/20261214T193025531070Z/run.json)
covers nearby, distant and repeated terrain installations.

A [quick reselect](../../reports/checks/20261214T194310941194Z/run.json)
lost the next equip animation before the outgoing clip ended. The
[returning clip check](../../reports/checks/20261214T195213036219Z/run.json)
now passes. The [pickup view](../../addons/addon_coop_gameplay/pickup_source.gd)
counts elapsed frame time. Using the session tick as seconds had caused
the periodic refresh to run every frame.

The first [listen host and guest](../../reports/coop_gameplay/s05_hud_scene/20261214T193910Z/run.json)
passed 56 and 233 checks. The [first delayed pair](../../reports/coop_gameplay/s06_writer_probe_moderate/20261214T194551Z/run.json)
then exposed a second cause of missed digs. Both clicks cost wear, but
only one changed the terrain. The host hit a grass clump exposed by the
first hole. For up to five seconds after recovery the host remembers one
successful excavation for that player, slot and world. A second pickaxe
swing on the same line can pass through that grass only when it still
reaches the same patch of terrain. The [targeting checks](../../reports/checks/20261214T195155723514Z/run.json)
cover ordinary grass harvest, turning away and a rock behind the grass.

On the [next run](../../reports/coop_gameplay/s06_writer_probe_moderate/20261214T195358Z/run.json)
the guest test clicked again after the tree was already gone. It now
checks for the last removal after aiming and waits for a busy cover owner
before choosing an item to pick up. The [next delayed guest](../../reports/coop_gameplay/s06_writer_probe_moderate/20261214T195719Z/run.json)
made both holes but the host returned `Model collection unavailable` for
a prefab. The [construction handler](../../addons/addon_coop_gameplay/construction_actions.gd)
keeps the original request for up to 1.5 seconds when a native model
region is loading or retiring. It rechecks the player, site, inventory
and aim before starting native preparation. All collections still
participate in collision checks.
The [119 construction checks](../../reports/checks/20261214T200105113123Z/run.json)
include a pending region, an aim change, a timeout and a paid placement
after the region finishes loading.

A [later run](../../reports/coop_gameplay/s06_writer_probe_moderate/20261214T200209Z/run.json)
measured a 1,129 ms gap between guest steps and lost the buffered click.
The host now starts terrain transfer on the preceding movement view and
uses the active guests' applied history cursors before changing that
view. After 1.5 seconds it falls back to the existing full confirmation
path. Native scene installation is still required. [108 replay checks](../../reports/checks/20261214T200529785249Z/run.json)
include both paths, alongside [89 history checks](../../reports/checks/20261214T200536682212Z/run.json)
and [26 stream checks](../../reports/checks/20261214T200542332707Z/run.json).

The [next delayed run](../../reports/coop_gameplay/s06_writer_probe_moderate/20261214T200649Z/run.json)
reduced that movement gap to 255 ms and placed the prefab but still
lost the second click. The command arrived between a successful hit
and input being confirmed on the new view. [Guest contact feedback](../../addons/addon_coop_gameplay/gather_feedback.gd)
now remembers the view on which a successful dig began. The
[input driver](../../addons/player_runtime/player_driver.gd) waits for
a changed view and acknowledged input before sending the buffered
swing. In the [late reply case](../../reports/coop_gameplay/s06_writer_probe_moderate/20261214T201043Z/run.json)
the second request left before the first result arrived. Tracking now
starts when sending the request. The [118 gathering checks](../../reports/checks/20261214T201355087726Z/run.json)
cover both arrival orders, old replies and ordinary hits. A follow-up
dig can wait at most six seconds from the first request. A change of
item, a menu, a turn, moving away or leaving play cancels it.

**Current local evidence.** The [dedicated session](../../reports/coop_gameplay/s06_writer_probe_moderate/20261214T201534Z/run.json)
passed 30 host and 199 guest checks. Use
`python -B tools/run_coop_session.py --dedicated-session --fault-profile moderate --fault-phase gameplay`
with the current verified protection receipt. After joining through
Servers, gameplay had 50 ms round-trip delay, 20 ms jitter, 1% packet loss
and 2% duplication. The guest saw two terrain revisions, two rewards
and two wear increments. The longest interval between guest steps was
284 ms while digging and 29 ms during a drop. Both recorded zero frames
with movement controls disabled. The guest also recovered from 2.7
seconds of lost outbound traffic on the same connection with private
inventory, equipment and progression intact. These measurements do not
guarantee uninterrupted motion under other conditions.

The [first host drop test](../../reports/coop_gameplay/s05_hud_scene/20261214T201928Z/run.json)
failed before it produced an item. The fixture now uses a real spare
item from the host's starting inventory. The [player-host run](../../reports/coop_gameplay/s05_hud_scene/20261214T202559Z/run.json)
with `python -B tools/run_coop_session.py --profile-session --shot-feedback`
passed 57 host and 235 guest checks. The guest verified the exact hatchet
dropped by the host, host walking and crouching, a live falling tree,
two digs of its own and real paid construction. No sampled frame blocked
movement input. The longest step intervals in the guest log were 179 ms
during the host drop and digs together, 436 ms during guest digging,
26 ms for the guest drop, 35 ms during equip and reload, and 24 ms
and 19 ms during the two action checks. The full view cycle elsewhere
in this session still reached 1,418 ms on the host. A view cycle
includes network acknowledgements and does not measure rendered freezes.

The inspected [guest frame](../../reports/coop_gameplay/s05_hud_scene/20261214T202559Z/client.jpg)
shows the placed block and the nearby host. The [host frame](../../reports/coop_gameplay/s05_hud_scene/20261214T202559Z/host.remote.dig1.jpg)
shows the guest holding the pickaxe at the road. Both are local fixture
captures. Their run receipt identifies the archived files after rotation.

The [nine-control suite](../../reports/coop_gameplay/s04_guest_inputs/20261214T202936Z/run.json)
passed 843 assertions on pickups, replay, construction, gathering,
input, prediction, resync, replication and transport. All three final
multiplayer receipts report protected files and test inputs unchanged.
The checkout included an existing local structures debug DLL used by
the separate rendering trials. It has not been included with these fixes.

**Additional controls.** [The rendered toolbelt](../../reports/checks/20261214T203251763525Z/run.json)
identified a missing right-click explanation on unsupported furnishings.
[Restoring the notice](../../reports/checks/20261214T203410739819Z/run.json)
left five failing color comparisons. The rendered window was 1776 × 999,
giving a distance of 88.8 physical pixels between reference copies.
Aligning them at 89 pixels produced zero channel error on all five
icons with the original tolerance. The [toolbelt check](../../reports/checks/20261214T203457883479Z/run.json)
and [G input](../../reports/checks/20261214T203122477192Z/run.json),
[universal item](../../reports/checks/20261214T203029011878Z/run.json)
and [physical drop](../../reports/checks/20261214T203112807175Z/run.json)
checks cover the ordinary controls. The [rendered session](../../reports/checks/20261214T203148741748Z/run.json)
passed with a 4.24 GiB RAM warning.

**Remaining verification.** The same-view freezes during drops and
action feedback did not recur here. Their original cause is unconfirmed.
Repeat on two computers with the same revision, through Servers. Repeat
rapid digs, open and close a door from each side while the other player
moves, place touching blocks, drop an item each way and cycle equipment.
Compare the original guest's walking, crouch, tree and body falls and
end-of-animation timing against simultaneous host and guest recordings.
For a stall, compare [input and capture events](../../docs/MULTIPLAYER_HOST_JOIN.md)
against the chat time. No guest video was available for this review.

## Door motion in shared play

**2026-12-15 · Reinforcement and lighting.** Join by an untouched reinforced
door. Look at it with **F** enabled and have another player look up and
down. Compare both beams, then damage the reinforcement one stage at a time,
rejoin and unlock the door. The [board test](../../reports/checks/20261214T225020759921Z/run.json)
covers a busy channel, partial pages, late arrival, changing counts and unlock.
The [avatar test](../../reports/checks/20261214T224331537201Z/run.json)
checks the aimed light and its off switch. Review light direction, shadow
differences and the actual rendered boards on two machines.

**2026-12-14 · Fixed in the local reproduction.** In a shared game,
aim at a wooden door within three metres and press **E**. Watch from the
other side, then close it from the second player. The old shared action
skipped directly to the end pose. The guest received the model transform
without the hinge state needed for the Close prompt. The
[previous test](../../reports/checks/20261214T165946915316Z/run.json)
passed all 80 checks while expecting that immediate change.

The [shared action](../../addons/addon_coop_gameplay/construction_actions.gd)
now starts the [same native swing](../../addons/structures/door_interaction.gd)
as solo play after the host checks aim, locks and nearby players. The
[world journal](../../addons/addon_coop_gameplay/world_source.gd) sends
the hinge and matching pose on start, obstruction, resume and finish.
Each side animates between updates. Joining players receive the saved
hinges. The lock ledger stays private.

The [construction test](../../tests/coop_construction.gd) runs separate
host and guest owners with serialized commands, the native journal and
independently stepped physics clocks. The [first run](../../reports/checks/20261214T170425655612Z/run.json)
sent a batch before the guest collision update finished. Waiting for the
applied cursor [passed 99 checks](../../reports/checks/20261214T170516102611Z/run.json).
The [removal test](../../reports/checks/20261214T170909903736Z/run.json)
then exposed the guest rig's hidden leaf blocking a destruction update.
The retry releases the temporary visual mask while native removal
protections remain active. [All 102 checks passed](../../reports/checks/20261214T170951454259Z/run.json),
including handle and latch motion, intermediate collision, a host-only
obstacle, a delayed guest, Close, exact closure, unlock ordering and removal.

The [default replay launch](../../reports/checks/20261214T170558177754Z/run.json)
exceeded the report forecast. The separate saved-fixture runner refused a
changed protection manifest before launch. The in-memory scripts used the
existing headless log-only allowance and receipt retention. Checks passed
for [replay](../../reports/checks/20261214T171031026460Z/run.json),
[public sections](../../reports/checks/20261214T170857210677Z/run.json),
[controls](../../reports/checks/20261214T171118801822Z/run.json),
[hinge animation](../../reports/checks/20261214T170457402375Z/run.json),
[collision](../../reports/checks/20261214T171044185672Z/run.json) and
[reinforcement](../../reports/checks/20261214T171104433273Z/run.json).
These headless checks used the local debug library during concurrent
native work. No binary or asset changes belong to this fix.

**Open for visual review.** No screenshots or two-machine run. Test
both directions on matching builds, join during an obstructed swing,
then save and reconnect. Verify the prompt, handle timing and passage
on both machines. Also check the initial boards and damage stages on
reinforced doors. The unlock test seeds the guest's lock separately.
Sharing the visible reinforcement condition requires a separate public
view that excludes private lock data.

## Host movement and the FPS readout

### Delayed walk comparison

**2026-12-14 · The cache trial failed the frame-time check.** The host
gained 3.92 FPS in the slowest 60 draws. The working goal is 5 FPS.
The guest lost 3.24 FPS in its slowest window and had 77 more draws
over 20 ms. The performance code stays local and uncommitted.

The [delayed walk](#guest-terrain-cache-trial) uses
`--host-walk --walk-trace`. This time the [trial](../../reports/coop_gameplay/s06_host_walk/20261214T100740Z/run.json)
ran before the [control](../../reports/coop_gameplay/s06_host_walk/20261214T101407Z/run.json).
Each passed 29 host and 61 guest checks with the same Island 1703 save,
two rendering windows and a fresh guest cache. The host waited 15 s
then walked 329.84 m with 15 jumps. The host measurement covers the
60 s of movement. The stationary guest measurement covers all 75 s.
The median sampled GPU clocks were 2280 MHz in the trial and 2295 MHz
in the control. Blender was absent at all process samples. There was no
power plan change. This pair does not establish matched CPU clocks.

| Metric | Host control | Host trial | Guest control | Guest trial |
|---|---:|---:|---:|---:|
| Draw intervals | 3486 | 3550 | 4499 | 4488 |
| Mean FPS | 58.11 | 59.18 | 59.94 | 59.78 |
| Slowest 60 consecutive intervals, FPS | 36.11 | 40.02 | 56.57 | 53.33 |
| p95 interval, ms | 23.08 | 21.10 | 22.51 | 24.06 |
| p99 interval, ms | 30.62 | 27.33 | 24.42 | 25.36 |
| Worst interval, ms | 49.97 | 47.09 | 33.62 | 33.67 |
| Intervals over 20 ms | 399 | 282 | 565 | 642 |
| Intervals over 33.33 ms | 20 | 12 | 1 | 2 |
| Peak private commit, MiB | 4737 | 4737 | 4112 | 4094 |

The host's worst window ended 1.98 s into the control walk versus
1.50 s into the trial walk. Both guest low points occurred during the
initial wait, at 9.25 and 9.79 s respectively. The trial guest also
had more draws over 20 ms after that wait (467 versus 421).
Guest worker elapsed for completed meshes fell from 26.88 to 15.52 s.
Cache counter deltas went from 969 writes and 212 evictions to 119 writes
and zero evictions. Both hosts had all 64 terrain roots from the first
measured interval. Full guest coverage arrived at 21.48 s versus 10.81 s.
Neither process subsequently lost a root or enabled viewport occlusion.
These counters cannot prove moving visual parity.

The trial delivered 117 guest meshes in seconds 10–15, compared with
eight in that interval in the control. Investigate how much main-thread
work those completions trigger and whether it can be spread across draws
without slowing collision, edits, or coverage. The guest slowdown began
before that burst. Its cause is still open. Stop this candidate here.
Before accepting a replacement, repeat both multiplayer starts and the
[required paired full-quality routes](../../docs/FRAME_HEADROOM.md#delivery-order-and-return-criteria)
at comparable clocks, with interaction and moving visual checks.

#### Rechecking the saved draws

From TerraForest with the retained reports available, run

```powershell
python -B tools/compare_coop_walk.py 20261214T101407Z 20261214T100740Z
```

The [offline checker](../../tools/compare_coop_walk.py) reads the original
intervals in draw order and recomputes the summary for each process.
It divides 60 million by the largest sum of 60 consecutive microsecond
intervals, includes the last window and checks nearest-rank percentiles.
It reads archived log chunks in memory. The earlier walks lack the
ordered intervals required for this calculation.

Both runs used `59636bfe` plus local edits. The recorded sources include
the same timing probe and differ only in `terrain_backend.gd`.
The manifest omits `derived_cache.gd`. Both files were independently
checked by SHA-256 when switching versions. The following prefixes
identify the tested files, in control then trial order.

| File | Control | Trial |
|---|---|---|
| terrain_backend.gd | `b834f55da95d` | `9c5b2dd7ed76` |
| derived_cache.gd | `9967bdd900bf` | `043f1d8a0d85` |

The offline checker and its four unit tests do not alter game behavior.
The local recording probe is needed for new captures. The 23 walking
performance unit tests, [script compilation](../../reports/project_script_compilation/6958cdda129d01606dabee82fb4aed300d444f6c9586acc75d0cb6539b671ed8/run.json)
and API reference check passed as well.

### Guest terrain cache trial

**2026-12-14 · Mixed result, kept local.** From TerraForest run the local
`python -B tools/run_coop_session.py --host-walk --walk-trace` on
Island 1703. These runs used `TF_COOP_PROTECTION_PATH` pointing to the
[reconciled save inventory](../../reports/coop_gameplay/s00_protection_reconciliation/20261213T214747Z/protection.archive.json).
Keep the save checks enabled. Both windows rendered. The guest joined with a fresh cache
and waited at spawn. The host stood for 15 seconds then walked about
330 m and jumped 15 times. Both the [control](../../reports/coop_gameplay/s06_host_walk/20261214T092943Z/run.json)
and [trial](../../reports/coop_gameplay/s06_host_walk/20261214T093736Z/run.json)
passed 29 host and 61 guest checks. Blender was absent at the process
samples. Neither run tests a second computer.

| Measurement | Control | Trial |
|---|---:|---:|
| Guest entry | 28.80 s | 28.74 s |
| Guest mesh completions during observation | 162 | 169 |
| Guest worker elapsed across completed meshes | 23.94 s | 14.67 s |
| Guest regional build calls, elapsed | 13.59 s | 13.13 s |
| Guest regional cache write calls, elapsed | 1.885 s | 0.004 s |
| Guest published cache counter deltas, writes / evictions | 1,020 / 239 | 0 / 0 |
| Host draws over 33.33 ms, stationary / walking | 47 / 9 | 20 / 11 |
| Host walking FPS, mean / slowest one-second bin | 58.49 / 39.40 | 59.15 / 35.47 |
| Host walking p95 / p99 / worst, ms | 22.35 / 28.84 / 39.34 | 21.52 / 27.14 / 36.78 |
| Guest worst interval, ms | 44.58 | 52.92 |
| Peak private commit, host / guest, MiB | 4695 / 4114 | 4818 / 4104 |

The [worker](../../addons/volumetric_terrain/terrain_backend.gd) used
to write optional geometry and surface records during play even after
the 8 MiB guest cache had filled. Small meshes could also be written
twice under different keys. The local trial shares the existing 256
record and 8 MiB allowances across the visit, including hits and headers.
It drains new records during idle slices. Reads still check dependencies
and refresh lighting. The trial had 80 writes by the start of observation.
The cache totals are the last published snapshots. Regional replies
separately recorded seven hits in the trial and zero in the control.

The [probe](../../tests/coop_capture.gd) groups completed work by tile
size. Other queries run between parts, so worker elapsed includes more
than the measured building and writing calls. The guest completed 39
large 256 m tiles during control observation and 34 in the trial.
The different mix and start times prevent attributing the full change
to writes. Guest CPU use over seconds 15–30 went from 1.34 to 0.64
logical processors, but stayed above two in both opening intervals.
The worst host control gap was at 3.23 s. The next save completion
was around 10.5 s based on log creation and game elapsed time. Later
saves continued near 60 FPS. This does not isolate save costs.

In the trial, one guest frame took 51.71 ms at 7.07 s, including
22.91 ms delivering a surface batch. Another took 52.92 ms at 12.70 s,
including 43.74 ms in scene callbacks but only 0.02 ms receiving terrain.
Time the individual scene callbacks and any blocking waits. Neither
spike establishes the cause of the earlier 548 ms pause.

The [focused check](../../reports/checks/20261214T094311116530Z/run.json)
used two fresh native fields, generator 38, and an in-memory cache.
All mesh channels and near collision faces matched. A local block edit
invalidated both sizes. It also checked that filling the cache exactly
does not schedule eviction until a new write requires room. This last
accounting fix followed the stationary trial. The [first check](../../reports/checks/20261214T094055985946Z/run.json)
expected collision on a distant 64 m tile. The [near repeat](../../reports/checks/20261214T094218735203Z/run.json)
and [diagnostic](../../reports/checks/20261214T094244409888Z/run.json)
exposed an empty generator 5 fixture. The corrected test requires
nonempty terrain, collision at 32 m and visual geometry at 64 m.

With `--host-walk` alone the host moves immediately. Compare the
[earlier walk](../../reports/coop_gameplay/s06_host_walk/20261214T002415Z/run.json)
and [new walk](../../reports/coop_gameplay/s06_host_walk/20261214T094611Z/run.json).
Both passed 28 host and 61 guest checks. These are separate runs with
different clocks and additional test instrumentation in the newer one.

| One minute of movement | Earlier | Trial |
|---|---:|---:|
| Guest entry | 30.64 s | 29.78 s |
| Host mean FPS, first 15 s / whole minute | 30.8 / 50.81 | 40.2 / 54.02 |
| Host slowest one-second bin, FPS | 25.91 | 33.80 |
| Host p95 / p99 / worst interval, ms | 35.27 / 46.67 / 66.77 | 30.45 / 35.89 / 48.89 |
| Host over 33.33 ms, first 15 s / whole minute | 185 / 205 | 63 / 70 |
| Host draws spanning multiple physics steps | 501 | 361 |
| Guest over 33.33 ms / worst interval | 9 / 76.77 ms | 2 / 67.06 ms |

All 173 guest mesh completions in the new minute landed in the first
15 seconds, including 12.33 s inside regional build calls. At this
point the guest used approximately 2.10 logical CPUs and the host 1.48.
In the last 30 seconds the guest used 0.58 and the host 1.19. Host
physics callbacks averaged 7.17 ms per draw early versus 2.90 ms late.
The host still had to catch up at 60 ticks per second. No simulation
step, collision requirement or view distance was removed. The host
and guest screenshots from the stationary trial showed the street,
vegetation and visible avatar in the guest view. They cannot establish
moving parity.

The [two-epoch gameplay test](../../reports/coop_gameplay/s06_warm_rejoin/20261214T095139Z/run.json)
used `--profile-restart --warm-rejoin`. All 380 checks passed. After
gameplay changes and a server restart, the returning guest reported
87 local cache hits, 200 misses, 12 writes and 10 evictions at entry.
On the first visit it reported 0 hits, 579 misses, 87 writes and no
evictions. Both snapshots had zero corrupt records and write failures.
The transfer receipt measured 14,008,420 then 1,630,085 bytes received
and 30.86 then 23.58 seconds to entry. Network reuse is independent
of the local mesh cache. The time difference cannot be credited to
the new write policy alone.

Keep the performance change uncommitted. Reduce the remaining cold
geometry and scene callback spikes before repeating both walking cases,
including warm joins and a separate guest computer. Require matching
terrain coverage, edit responses, memory and moving views under the
[frame acceptance criteria](../../docs/FRAME_HEADROOM.md#delivery-order-and-return-criteria).
The local probe and cache policy are outside the recorded Git revision.
No new images have been copied out of the retained reports.
The [script compilation receipt](../../reports/project_script_compilation/a11aae9e8bc88029679ee71d064cae7d7ee10505394338f7ff35abb8bdb0c939/run.json)
and all 23 walking performance unit tests passed. The API reference
was stale after source changes and passed verification after regeneration.

### CPU spikes after joining

**2026-12-14 · Reproduced on one laptop.** Both first-person windows
rendered Island 1703 on `33def385` with local HUD, camera and test edits.
Blender was absent at all five-second process samples. Legion Quiet Mode
was unchanged. The guest stayed at spawn during host measurement.
The [first run](../../reports/coop_gameplay/s06_host_walk/20261214T002415Z/run.json)
used the local `--host-walk` probe. Times below start when the guest was
ready for the walk. Durations are means per completed host draw.

| Elapsed | Host FPS | Over 33.33 ms | Physics ticks per draw | Physics callbacks | Scene updates | Drawing | Delayed GPU |
|---|---:|---:|---:|---:|---:|---:|---:|
| 0–15 s | 30.8 | 185 | 1.95 | 10.75 ms | 5.84 ms | 14.09 ms | 6.49 ms |
| 15–30 s | 53.4 | 19 | 1.13 | 4.13 ms | 3.25 ms | 9.83 ms | 7.31 ms |
| 30–60 s | 59.5 | 1 | 1.01 | 2.96 ms | 2.73 ms | 8.14 ms | 7.27 ms |

The largest host gap was 66.77 ms at 4.95 s, following a 53.93 ms gap.
Three physics ticks took 23.27 ms together. The largest took 8.17 ms.
Session work accounted for 14.12 ms inside physics. Scene updates took
12.74 ms and drawing 27.52 ms. These are elapsed intervals including
waits. GPU time overlaps CPU work. Across the minute, session updates
accounted for 54% of physics callback time. Timed zombie updates were
about 30% of session time. The 60 Hz simulation had to run multiple ticks
after slow frames, leaving less time for rendering.

During the opening 15 seconds the guest terrain worker reported mesh
work at 144 of 147 checks. The host worker did so at 9 of 79. Over the
final 30 seconds the guest worker was idle at all 301 checks. Process
CPU seconds divided by wall seconds gave 2.14 then 0.57 logical CPUs
for the guest and 1.46 then 1.21 for the host. Together that is about
30% then 15% of the 12 logical processors. These approximate OS samples
were taken in memory. The 94% busy reading in the first five seconds
applies to the host main thread alone.

For the [stationary control](../../reports/coop_gameplay/s06_host_walk/20261214T003331Z/run.json),
add `--walk-trace` to the same local command. This adds a test-only
15-second observation before the full minute of movement. The host
travelled 0 m in that interval, finished zero meshes and still logged
66 gaps over 33.33 ms at 41.1 FPS. The guest completed 28 meshes,
followed by another 131 in the next 15 seconds. The terrain replies
reported 26.77 seconds of worker elapsed time and no geometry cache hits
for 872 regional parts. This includes other work serviced during mesh
jobs. It does not measure pure CPU time. The final 45 seconds had no
guest mesh completions and no host intervals over 33.33 ms.

The guest's worst gap at 13.53 s was 547.70 ms. Scene callbacks occupied
541.80 ms of wall time, with 1.77 ms in physics and 3.47 ms drawing.
The main thread accumulated 25.4 million cycles in that interval versus
35.6 million on average in the other frames of the same five seconds.
This suggests waiting or descheduling. The blocking site is unknown.
The host's 75.84 ms peak crossed the transition to test input, outside
the timed walk. Its longest interval during the walk was 42.96 ms.

The [terrain scheduler](../../addons/volumetric_terrain/terrain_stream.gd)
continues planning detail after admission and can refill work at a fixed
focus. The [worker](../../addons/volumetric_terrain/terrain_backend.gd)
checks available public data, prepares mesh results and returns them for
publication. The local test counts completions using `work_measured` and
samples worker state every sixth draw. The two processes share hardware,
so the measurements establish overlap, not sole causality. Compare
separate machines and matched cold and warm runs with identical views,
profile waits inside the guest scene callbacks, and preserve readiness
and quality under the [performance criteria](../../docs/FRAME_HEADROOM.md#delivery-order-and-return-criteria).
Full logs follow the [retention policy](../../docs/DEVELOPMENT_RETENTION.md#server-chat-and-controls).
Both runs passed their gameplay checks. Neither establishes stable 60 FPS.

### First-person motion between physics ticks

**2026-12-14 · Local correction, long frames still open.** Use the same
Island 1703 host walk described below. Keep both game windows rendering.
The host follows the road with the guest present. In the latest repeat
the guest also moves and jumps after the minute, then waits for the
authority to acknowledge release. Neither camera is player-reviewed.

The listen host previously drew the latest body position each frame.
At 60 simulation ticks per second, multiple draws can share a tick or
one draw can follow multiple ticks. Either changes the distance travelled
on screen. The local trial in `addons/player_runtime/player_driver.gd` and
`addons/addon_game_session/player_bridge.gd` brackets the local movement
step and interpolates its displacement at draw time. Translation can
trail physics by up to one tick (16.7 ms at 60 Hz). The camera keeps
current look input, uses the existing collision check and ignores stale
or discontinuous positions. Guest reconciliation remains separate.
The trial makes no changes to simulation frequency, network frequency,
image quality, input sampling frequency or background caps.

* The [initial profile](../../reports/coop_gameplay/s06_host_walk/20261213T233413Z/run.json)
  averaged 29.69 FPS with another renderer active on the laptop. For
  725 intervals longer than 33.33 ms, physics callbacks averaged 18.38 ms
  including 9.46 ms of session work. The draw interval inside those frames
  averaged 18.18 ms. This load differed from later runs.
* In the [first camera trial](../../reports/coop_gameplay/s06_host_walk/20261213T234326Z/run.json)
  the body repeated 11 positions while moving and the eye repeated none.
  At steady speed, mean absolute horizontal displacement error against
  simulation time fell from 8.82 mm at the body to 0.077 mm at the eye.
  Against actual draw spacing the corresponding errors were 13.98 and
  13.32 mm. This comparison uses the same 3,083 straight intervals for
  both positions. The first 15 seconds averaged about 34 FPS while the
  second half was close to 60. The full minute averaged 51.48 FPS and
  included 149 intervals longer than 33.33 ms. Different background loads
  prevent a throughput comparison with the initial profile.
* A [repeat under load](../../reports/coop_gameplay/s06_host_walk/20261213T235041Z/run.json)
  lost the connection after a 4,320.58 ms guest draw gap. It reached
  22.42 s on the guest. The fixture then tried to read statistics from
  the released adapter. It now exits with a failed test and the session
  reason if the connection ends early. The cause of the gap is unresolved.
* [Repeat](../../reports/coop_gameplay/s06_host_walk/20261213T235951Z/run.json)
  covered 329.75 m and 15 jumps, with six repeated body positions and
  zero repeated moving camera positions. Across 2,794 straight intervals,
  simulation-time error averaged 7.67 mm for the body and 0.081 mm for the
  eye. Error relative to real draw intervals barely changed (14.42 and
  14.33 mm). The guest matched all 93 moving view samples and settled
  after acknowledgement. All 4,596 protected entries were unchanged.
  The host averaged 46.66 FPS, with 349 intervals over 33.33 ms and a
  91.09 ms peak. Its first three five-second sections averaged 21.1,
  23.5 and 20.5 FPS. The final six ranged from 57.6 to 60.0 FPS.
  Blender was running at the start and exited during the walk. The
  guest used about two CPU cores initially and about half a core late
  in the walk, sampled from process CPU time. The host main thread
  recorded 84–85% busy time during the first 15 seconds. These
  observations do not isolate the cost of the guest's remaining work
  from external load or time spent drawing on the host.
* [Player presentation checks](../../reports/checks/20261213T234010772766Z/run.json)
  passed for jumps, repeated draws, invalidation, collision and correction.
  The [rendered control run](../../reports/checks/20261213T235601156470Z/run.json)
  passed 140 assertions with a 4.34 GiB RAM warning. The
  [script check](../../reports/project_script_compilation/5f27fa229543121349198e925b2aea865b1d46830b43562da1feaa8070d0c023/run.json)
  compiled 1,932 scripts.

The logs report time between engine draw callbacks. `EYE_MOTION` compares
movement against horizontal speed multiplied by elapsed time on straight
sections. `HOST_PHASE` records five-second sums in microseconds. The
session is part of physics and the delayed GPU and render CPU counters
overlap other timings. A [retained host still](../../reports/coop_gameplay/s06_host_walk/20261213T234326Z/evidence.archive.json)
in `host.remote.walk.jpg` shows the first local camera trial on Island
1703 at the end of the eastward pass. See [provenance](images/manifest.json).

![Host after the walk](../../reports/coop_gameplay/s06_host_walk/20261213T235951Z/host.remote.walk.jpg)

Island 1703, first-person listen host at the end of the repeat. This
frame shows the road and live HUD after the host released forward input.

![Guest after walking](../../reports/coop_gameplay/s06_host_walk/20261213T235951Z/client.jpg)

Same session, guest looking towards the host after release and server
acknowledgement. Both stills were inspected for layout and scene context.
They cannot demonstrate motion quality.

**Return criteria.** Keep these edits local. Check travel and input on
separate machines and review the first-person view on turns, jumps and
near walls. Isolate the slow opening stretch before accepting any
frame-time change under the [comparison rules](../../docs/FRAME_HEADROOM.md#delivery-order-and-return-criteria).

### Frozen multiplayer counter

**2026-12-14 · Counter fixed locally for the reproduced case. Smoothness open.**
The host reported a first-person view that felt uneven while moving and
jumping with a 60 FPS label. No player review of the revised HUD yet.

The walk probe and HUD changes are local to the development checkout.
With that probe, run `python -B tools/run_coop_session.py --host-walk` with the current
protection receipt in `TF_COOP_PROTECTION_PATH`. The two rendered windows
share one computer. After joining, the guest waits while the host uses
ordinary forward input, turns after 78 m on the clear road and jumps
every four seconds for a minute. The fixture samples camera translation,
physics ticks and HUD text at draw completion. It does not measure monitor
scan-out or physical input latency.

* [Before](../../reports/coop_gameplay/s06_host_walk/20261213T223937Z/run.json)
  on `77797494` with the walk probe failed both HUD checks. Host text stayed
  at 57 FPS, guest at 37. Draw rates averaged 51.49 and 59.91 respectively.
  The host covered 329.6 m with 15 jumps and no blocked samples. Its slowest
  complete window averaged 26.46 FPS. Of 3,088 intervals, 125 exceeded
  33.33 ms and 502 included multiple physics ticks. All 16 repeated moving
  camera positions coincided with zero new physics ticks.
* `demo/world.gd` returned from the multiplayer path before refreshing
  the status label. Both paths now refresh it. The existing draw signal
  in `demo/controller.gd` feeds the meter in `addons/presentation/frame_pacing.gd`.
  Each window uses the actual elapsed time for at least one second of
  completed intervals and preserves the longest gap in that window.
  The FPS sample publishes independently of vegetation readiness and
  the half-second interval used for other HUD details.
* The [initial HUD trial](../../reports/coop_gameplay/s06_host_walk/20261213T224718Z/run.json)
  matched 60 samples on both sides, but averaged 49.44 FPS on the host
  with 203 gaps above 33.33 ms. The guest had one 377 ms gap. This trial
  also ran offline building diagnostics that enumerate chunks and bodies.
  The final HUD keeps those scans out of multiplayer. The run did not
  establish that these scans caused the slow frames.
* [Repeat](../../reports/coop_gameplay/s06_host_walk/20261213T225525Z/run.json)
  matched 60 host and 64 guest HUD samples, including the guest waiting
  for the host. The host moved 329.7 m with 15 jumps and 3,599 ticks over
  59.96 s. Its 2,787 draw intervals averaged 46.48 FPS. The slowest window
  averaged 20.20 FPS near (803, 46, 892), looking east. The 95th percentile
  was 39.39 ms and the peak was 75.62 ms. Of those intervals, 279 exceeded
  33.33 ms, 701 spanned multiple ticks, and all 11 repeated moving views
  occurred with no new tick. The guest averaged 58.51 FPS facing the sky.
  The views and loads differ. These single runs confirm the readout fix,
  but the repeat was slower and does not establish a performance improvement
  or rule out a regression. The runtime changes remain local pending matched
  comparisons. All 4,596 protected entries were unchanged. The final
  [script check](../../reports/project_script_compilation/05b2e7a89e1450582006bf8f5a6edb7608ebbe6f616458e53e849377b124f08c/run.json)
  compiled 1,932 scripts without errors.
* [Timing checks](../../reports/checks/20261213T225029610928Z/run.json)
  verified an 80 ms hitch at a synthetic 60 FPS average, a window overrun
  and real reduced redraws with a 60 Hz simulation. The [first launch](../../reports/checks/20261213T224313977637Z/run.json)
  was refused before engine startup under the generic 256 MiB forecast.
  The log-only run used the runner's 16 MiB contract forecast.

[Archived original guest counter](../../reports/coop_gameplay/s06_host_walk/20261213T223937Z/evidence.archive.json)
(`client.jpg`) and [initial host trial](../../reports/coop_gameplay/s06_host_walk/20261213T224718Z/evidence.archive.json)
(`host.remote.walk.jpg`).

Island 1703, original guest view after the host walk. The 37 FPS text
stayed fixed during the run. The two logs establish the timing mismatch.

[Archived live host counter](../../reports/coop_gameplay/s06_host_walk/20261213T225525Z/evidence.archive.json) (`host.remote.walk.jpg`)

Island 1703, live first-person host at the end of the repeat. Different
views, for HUD inspection only. See [image provenance](images/manifest.json).

**Remaining work.** Profile slow views and turns with aligned render,
simulation and streaming times. Repeat with the guest on a second computer
to isolate local contention. Keep the current physics, collision and image
quality requirements and apply the [performance gates](../../docs/FRAME_HEADROOM.md#delivery-order-and-return-criteria)
before accepting a timing change. Verify the player's view in motion.

## Players disappearing during terrain edits

**2026-12-14 · Partial fix, host investigation open.** See the
[host digging repeat](#host-digging-while-a-guest-watches). Both directions
now have explicit checks. The host retained the guest on Island 1703.
The reproduced losses occurred in the guest window. The two-second
workaround described in the original evidence below has been superseded.

**2026-12-13 · Reproduced in motion playback.** Join a listen server
and stand within view of the other player. Clear natural cover and dig
the ground with the pickaxe. Watch the other character while the terrain
updates, then move or turn. The same avatar should remain visible and
resume from the new motion sample with its facing intact.

The earlier fix in `3144d9b7` cleared old interpolation samples and kept
the last drawn transform. The guest still advanced the display clock
while waiting for the new collision data. After 12 ticks, about 200 ms
at 60 Hz, the native presenter could hide the actor. A delayed first
sample could also be considered stale against that advanced clock.

The [original playback](../../reports/checks/20261213T213034738150Z/run.json)
failed three assertions. The [repeat](../../reports/checks/20261213T213137666866Z/run.json)
held the visible pose on 45 consecutive simulated frames across a 750 ms
edit, displayed the first replacement immediately and handled a second
edit. The guest now holds its clock during a changed world view for at
most two seconds from the last accepted motion tick. Repeated view
announcements cannot renew this time. The first advancing sample anchors
a new clock without counting the pause as network jitter.

Normal stale-motion expiry, the three-tick extrapolation limit and
explicit retirement still apply. The change grants no movement or
action authority during the wait. The [resynchronization](../../reports/checks/20261213T213149858822Z/run.json)
and [prediction](../../reports/checks/20261213T213156865001Z/run.json)
checks cover input acknowledgements, old packets and replay.

The [first Island attempt](../../reports/coop_gameplay/s05_hud_scene/20261213T213624Z/run.json)
stopped before digging. The joined client's building package failed at
the directory rename during installation. The protection check passed.
This attempt provides no evidence about visibility. The same test was
rerun with unchanged installation and validation rules.

### Two-player visibility check

The [Island 1703 repeat](../../reports/coop_gameplay/s05_hud_scene/20261213T213954Z/run.json)
passed 51 host checks and 218 guest checks. The guest gathered natural
cover, hit actual terrain with the pickaxe and placed a paid block.
Both processes advanced from world view 5 to 21. Before each draw, the
test checked the original character and at least one visible world-layer
mesh other than equipment.

| Observer | Frames checked | Waiting for fresh motion | Missing character |
| --- | ---: | ---: | ---: |
| Host watching guest | 851 | 0 | 0 |
| Guest watching host | 1,219 | 174 | 0 |

All 4,596 entries in the [save comparison](../../reports/coop_gameplay/s00_protection_reconciliation/20261213T213004Z/run.json)
matched at shutdown. The updated Wild Forest save was included as found.

![Guest swinging the pickaxe in the host window](../../reports/coop_gameplay/s05_hud_scene/20261213T213954Z/host.remote.jpg)

Host view during gathering on the repeat. The [capture record](images/manifest.json)
identifies the build and image hash. This image shows one swing. The
per-frame counts measure scene visibility, independent of where the
camera is pointing. Repeat with the host digging and a guest watching
on a separate computer to check apparent motion, especially when
terrain updates or packet delays exceed the two-second hold.

### Guest stuck after digging

**2026-12-14 · Reopened after `8b90d36f`.** The second live host session
recorded a nearby terrain edit at 148.365 s and a guest report of waiting
for the world update at 170.125 s. In the rotating Windows game log,
process 12720, guest 1001, view 3 remained at journal cursor 0 of 1 for
53.993 s until departure. Chat kept working. The [native transfer](../../addons/world_runtime/native/session_catchup.cpp)
reserves the final byte of credit until scene application. This narrows
the failure to the last part of the transfer or installation. The log did
not capture which guest dependency was pending.

- A [nearby dry edit](../../reports/checks/20261214T184118452184Z/run.json)
  could wait for an unrelated water mesh after its own collision was ready.
  The [water owner](../../addons/volumetric_water/lake_world.gd) hands the
  next gap between mesh batches to a waiting guest edit. After installation
  the [guest](../../addons/addon_coop_gameplay/world_source.gd) waits for
  urgent water publication and local terrain collision. [100 checks](../../reports/checks/20261214T184510165688Z/run.json)
  include unfinished terrain, missing collision, water changes and teardown.
- On the read-only Island 1703, [two nearby digs](../../reports/checks/20261214T183520460856Z/run.json)
  applied after [correcting the test's starting revision](../../reports/checks/20261214T183326509572Z/run.json).
  An [edit 384 m away](../../reports/checks/20261214T183825206194Z/run.json)
  installed but never obtained a fine collider in eight seconds. That run
  had a 4.11 GiB RAM warning. The guest now checks collision near the
  player after resident terrain publishes. The native motor still checks
  each movement. The [rendered repeat](../../reports/checks/20261214T184310525682Z/run.json)
  confirmed two close edits, the far edit and another close edit in 35,
  23, 192 and 25 ms respectively. Reproduce with
  `python -B tools/run_godot_check.py game_session_controls --isolated-render --timeout 160 --require "PASS remote dig leaves guest movement available" -- --guest-replay`.
- [89 control checks](../../reports/checks/20261214T184411295821Z/run.json)
  cover the negotiated, rate-limited wait report. It grants no input.
  [26 stream checks](../../reports/checks/20261214T184417574134Z/run.json),
  [91 movement checks](../../reports/checks/20261214T184456899392Z/run.json)
  and [213 transport checks](../../reports/checks/20261214T184436353404Z/run.json)
  passed. The [first movement launch](../../reports/checks/20261214T184423254523Z/run.json)
  looked for the wrong completion text.
- The [two-process run](../../reports/coop_gameplay/s05_hud_scene/20261214T184855Z/run.json)
  passed 56 host and 205 guest checks on the same PC. The host received
  new input in 278 and 350 ms after its two digs and 188 ms after the
  guest's dig. The guest gained a resource and spent one point of tool
  durability. The [save comparison](../../reports/coop_gameplay/s00_protection_reconciliation/20261214T183631Z/run.json)
  included current graphics settings and all current player files. All
  4,603 protected entries matched after the test. Run
  `python -B tools/run_coop_session.py --profile-session --shot-feedback`
  with `TF_COOP_PROTECTION_PATH` set to the matching archived guard.

These are local reproductions. The distant case alone cannot explain a
nearby guest's freeze. The original internet pair still needs the repeat
described below. Use the [host-side wait stages](../../docs/MULTIPLAYER_HOST_JOIN.md)
to identify any remaining owner before changing its readiness rules.

**2026-12-14 · Reproduced locally under queue pressure. Field verification open.**
The player's server chat screenshot reports a guest unable to move or
swing again after hitting terrain. The right-click warning concerns a
different action. The screenshot remains in the player's report.

The host's rotating log for the `75e571a8` launch shows the guest active
18.526 s after requesting entry. Six nearby terrain updates appear between
202.559 s and 266.754 s into the run. The peer count fell to zero at
367.630 s. The old log shows the host's character observations but cannot
identify the last update installed by the guest.

The [session service](../../addons/addon_game_session/session_service.gd)
used to continue sending the rest of a collision update if its reliable
queue refused a message. Refusing the final message left the guest waiting
indefinitely. Both movement and tool actions require a complete update.
A collision domain could also publish to the journal without waking the
sender. The [first test](../../reports/checks/20261214T175042678153Z/run.json)
failed nine assertions. [Adding rapid edits and an idle sender](../../reports/checks/20261214T175255711286Z/run.json)
exposed two more failures.

The host retains only the unsent part of the newest update per peer.
The guest retries confirmation and fresh baseline requests without
reusing the prior view. Domain changes wake the existing history sender.
The [input driver](../../addons/player_runtime/player_driver.gd) preserves an
already held dig through the movement acknowledgment and explains which
button gathers. Releasing the button still cancels repetition.

- [85 catch-up checks](../../reports/checks/20261214T180254829863Z/run.json)
  include refusals at each update step, reader creation, a superseding edit,
  disconnect, stale acknowledgments and the two wait logs.
- [91 movement checks](../../reports/checks/20261214T175751980077Z/run.json)
  cover the native guest baseline, input and one resumed swing with a tool
  probe. [11 resynchronization checks](../../reports/checks/20261214T180556119137Z/run.json)
  and [24 prediction checks](../../reports/checks/20261214T180604538882Z/run.json)
  passed. [107 gathering checks](../../reports/checks/20261214T175702824266Z/run.json),
  [26 stream checks](../../reports/checks/20261214T175919474258Z/run.json) and
  [92 world replay checks](../../reports/checks/20261214T175926034983Z/run.json)
  cover the corresponding owners separately.
- [121 co-op controls](../../reports/checks/20261214T180312945154Z/run.json),
  [187 transport checks](../../reports/checks/20261214T180324822143Z/run.json)
  and [161 rendered session checks](../../reports/checks/20261214T175946366086Z/run.json)
  passed. The rendered check retained the original fixture and reported a
  4.23 GiB RAM warning. The [first transport run](../../reports/checks/20261214T175712844094Z/run.json)
  had the wrong required completion text.
- [Universal drops](../../reports/checks/20261214T175208791543Z/run.json)
  and [physical drops](../../reports/checks/20261214T175216804699Z/run.json)
  passed. The [headless G test](../../reports/checks/20261214T175226094869Z/run.json)
  had no captured mouse. The [isolated desktop](../../reports/checks/20261214T175439145956Z/run.json)
  passed all 33 checks. Storage admission declined the additional
  [disk persistence test](../../reports/checks/20261214T175322219588Z/run.json)
  before launch. No save format or inventory transaction changed.

To close, repeat on the original internet pair with both games updated.
Alternate several close digs, walk and swing after each, then release the
button during an update. Compare [the new logs](../../docs/MULTIPLAYER_HOST_JOIN.md)
at the same revision if either control stays blocked. The local queue test
does not identify the original guest's exact wait or establish visual acceptance.

### Host digging while a guest watches

**2026-12-14 · Reopened after 2bc46ed9.** The player reported losing
sight of the guest in the host window after two excavations. The
character returned after a pause or movement. The previous Island test
only exercised digging from the guest window. A guest-side hold cannot
affect the host's own guest model, which is attached to its physical
body. The reported Wild Forest session stayed connected through both
excavations.

The [new host reproduction](../../reports/coop_gameplay/s05_hud_scene/20261213T215412Z/run.json)
used two actual host pickaxe excavations on Island 1703. The host kept
the same physical guest in 236 sampled frames. On the guest, the host
disappeared in 136 of 414 frames. The first loss came 291 ms after a
motion sample, before the next reliable world update arrived. The gap
reached 3.755 s. During later guest mining it reached 27.508 s and the
action-readiness check failed. This reproduced a failure in the opposite
window. Scene visibility alone also missed camera and renderer coverage.

The host advances the collision version when an edit commits. Its
movement packets can reach the guest before the reliable terrain update.
Previously the client rejected an entire batch on a version mismatch
and discarded movement throughout installation. It also drove the
presentation clock from acknowledgements for its local physics body.

The native player source now selects poses and removals for already
admitted remote characters of the same generation while collision is
pending. The registry still checks sequence order and acknowledges only
the selected rows. A newer pose starts a new interpolation history and
a later matching terrain update leaves that history intact. Local
prediction, input and actions still require the appropriate collision
version and a fresh baseline. The display clock follows accepted server
samples independently of the local player's input acknowledgements.

The [mixed native test](../../reports/checks/20261213T221722847690Z/run.json)
advances two world versions over four seconds with the host turning.
It checks malformed and reordered rows, separate receipts, resumed
prediction and retirement during installation. [Prediction](../../reports/checks/20261213T220823915222Z/run.json),
[resynchronization](../../reports/checks/20261213T220913654443Z/run.json)
and [transport](../../reports/checks/20261213T220921004319Z/run.json)
also passed.

The [first paired repeat](../../reports/coop_gameplay/s05_hud_scene/20261213T220540Z/run.json)
placed the guest beside both holes in the host's line of sight. During
the swings the runner checked the actual body mesh, the camera mask,
the projected chest and the rendering server's spatial query in 154
frames. The original guest moved at most 5 mm between frames. The guest
saw the host in all 350 sampled frames, with up to 145 ms
between accepted movement updates. The later guest gathering sequence
had no hidden frames and a maximum gap of 182 ms. All 56 host and 203
guest checks passed, including returning control after the edits.
The two runs used different dig positions. These timings describe each
run and do not establish a general latency bound.

The [longer repeat](../../reports/coop_gameplay/s05_hud_scene/20261213T221344Z/run.json)
kept the host camera on the guest for three additional seconds. All 350
camera checks passed. The guest lost the host in 23 of 517 frames during
a 594 ms gap between packets in a ready world, then in one more frame
during gathering. The local clock had inferred over 12 ticks of server
time from elapsed wall time alone.

The display clock now advances at most three ticks past the last
accepted server sample. This replaces the two-second edit workaround.
An individual missing actor still expires after 12 ticks as other server
samples advance. A complete stream stall holds the last bounded pose
until fresh state or session teardown. Explicit interest removal and
retirement still remove the model. The [updated clock test](../../reports/checks/20261213T221722847690Z/run.json)
covers all five observed pauses from 280 ms to 27.508 s and loss of
one actor while the other continues to receive movement.

The [final local session](../../reports/coop_gameplay/s05_hud_scene/20261213T222139Z/run.json)
repeated the same host swings and kept looking at the guest for another
180 physics ticks. The guest saw the host in all 538 sampled frames
despite a 732 ms motion gap. The original guest stayed visible in all
366 host frames, including 341 checks against the camera and rendering
server. Both nearby terrain revisions showed an unobstructed chest in
frame at publication and again after the short delay. A spatial query
does not measure pixels. The two host viewport captures below provide
direct visual evidence for two frames. All 56 host and 223 guest
checks passed. The wider host observation covered 2,252 frames including
the host digs. The guest watched a further 1,910 frames during gathering.
Neither observation recorded a hidden body. All 4,596 protected save
entries matched.

![Host looking past the chest at the guest during the first dig](../../reports/coop_gameplay/s05_hud_scene/20261213T222139Z/host.remote.dig0.jpg)

Island 1703 on the modified 2bc46ed9 checkout. First excavation with
the guest on the right, using the normal first-person camera.

![Guest on the left beside the second host dig](../../reports/coop_gameplay/s05_hud_scene/20261213T222139Z/host.remote.dig1.jpg)

Same session and settings, second excavation. The HUD overlaps the top
of the guest's head. Both images are listed in the [capture record](images/manifest.json).

**Remaining host investigation.** The original host-window disappearance
in Wild Forest has not been reproduced on the protected Island fixture.
The host's [remote character](../../addons/characters/runtime/remote_avatar.gd)
now records nearby terrain edits and visibility changes in the normal
rotating log. If it recurs, compare `session.host_avatar_edit` and
`session.host_avatar_visibility` against the terrain revision, camera
framing, body movement and obstruction, then replay that condition. A
matching host reproduction and verification on the affected terrain
are needed for closure. Separate-computer review remains open. The
clock fix cannot shorten a blocked collision update. Investigate any
repeat of the input wait using the fixture's `EDIT_WAIT` records.

Run `tools/run_coop_session.py --profile-session --shot-feedback` with
the current verified [save guard](../../reports/coop_gameplay/s00_protection_reconciliation/20261213T214747Z/run.json).
The [host](../../tests/coop_fixture_world.gd) and [guest](../../tests/coop_join_client.gd)
use their ordinary controls. The [motion source](../../addons/player_runtime/native/player_replica.cpp)
and [session bridge](../../addons/addon_game_session/player_bridge.gd)
share the same identity and movement stream.

The [presentation checks](../../reports/checks/20261213T222431671930Z/run.json)
covered jitter, wrapping ticks, character actions and camera collision.
The first API extraction was invalidated by source edits during the
build. The rerun and both native player library signature checks passed.

## Nearby player and zombie feedback

### Survivor regression, 31 December 2026

**Initial failure.** The default replicated Survivor had no burning torch
effect when the observer equipped item 6 at two metres. The observer reads
[torch_effects](../../addons/world_runtime/sound_observer.gd) for its loop.
The [Survivor display](../../addons/addon_character_calibration/anatomy/survivor_display.gd)
declared the field but left it empty. The [earlier local session](../../reports/coop_gameplay/s05_hud_scene/20261213T210733Z/run.json)
heard a remote torch.

The [audit run](../../reports/checks/20261231T082719058785Z/run.json)
and [repeat](../../reports/checks/20261231T083156725994Z/run.json)
produced the same six diagnostics. Both used the temporary read-only
M05 island fixture on a private desktop. No images were captured.
The [explicit Original comparison](../../reports/checks/20261231T084214395210Z/run.json)
passed all 257 checks, including the same torch, reload and camera tests,
with no roster diagnostics. Both providers use the same release gate.
The [registered default](../../reports/checks/20261231T084528205089Z/run.json)
and [registered Original](../../reports/checks/20261231T084713568997Z/run.json)
repeated this split. A player-view edit during the latter run invalidated
reuse against the newer working files.

**Working-tree correction.** [Survivor](../../reports/checks/20261231T092151387952Z/run.json)
and [explicit Original](../../reports/checks/20261231T092503533399Z/run.json)
completed all 257 checks on the same read-only island. The ordered
assertions matched after excluding audio peak values and the runtime
object ID. Both private desktop receipts have zero diagnostics and
confirm the fixture was unchanged. The session
[driver](../../tests/game_session_controls.gd) has the original Git blob
`18f30796c3f6e2b061a9a41ca1773e9543abe43b`.

A concurrent release-library rebuild invalidated the first pair for the
live gate. The fresh [Survivor](../../reports/checks/20261231T092546871245Z/run.json)
and [Original](../../reports/checks/20261231T093054045930Z/run.json)
receipts match each other on source inputs, library set, read-only
fixture and ordered outcomes. Both passed 257 again. The local
`multiplayer.presentation` gate accepted this pair. These receipts
include concurrent changes to the native libraries and Survivor. For
commit verification, use the staged scripts and libraries together and
require both full sessions again.

- The remote display attaches the existing flame, light and motes to the
  held torch. It reuses that effect and waits for a preceding weapon to
  finish holstering. The spatial loop follows visibility. The walk check
  now reaches avatar cleanup. Both roster diagnostics disappeared without
  changing signal registration.
- The display exposes the equipped handgun and its actual clip clock.
  The observer hears the release, interruption suppresses the later seat
  cue and the guest shot plays the fire clip. Ammo stays authoritative.
- The network predictor had detached Survivor's solo camera and forced a
  first-person body. Its camera callback did nothing. Prediction now takes
  Survivor's selected perspective, shares the shoulder sweep and aim point
  with Original, yields to the vehicle and restores the on-foot view.
  The host also recovers the previous crosshair.

Run `py -3 -B tools/check_experience.py --run --id multiplayer.presentation`
from TerraForest. Each provider needs at least 257 passes and the named
outcomes above. Repeat with two real peers and obtain listening and visual
review before closing the wider issue. The authority smoke run excludes
these paths.

#### Survivor equipment and cost checks

The [80 presentation checks](../../reports/checks/20261231T092847205008Z/run.json)
also exercise first to third to first, head visibility, the mounted
handgun timer, delayed torch ignition, extinction and emitter reuse.
To repeat from TerraForest, run

```powershell
py -3 -B tools/run_godot_check.py player_presentation --headless --timeout 120 --require "PASS last character releases prepared geometry and animation tracks"
py -3 -B tools/run_godot_check.py player_presentation --isolated-render --timeout 150 --require TORCH_PAIR -- --replica-cost --compare-render --lab-exclusive-runtime
```

The pre-fix display had no flame. The cost comparison attached the same
effect manually for equal work with `--replica-cost --reference-torch`
on the old display. That diagnostic refuses an existing flame. The live
run equips normally. All five 600-step pose hashes matched. Each
120-frame render submitted 10,968 draws and 58,321,104 primitives.
Warm medians exclude the first block. The creation proxy counts new
Godot object IDs. All warm blocks had zero new IDs and zero net static
bytes. Static peaks include the engine and concurrent checkout edits.

| Moving display | CPU ms per 600 steps | Million cycles | Render CPU / GPU ms per 120 frames | Peak bytes |
|---|---:|---:|---:|---:|
| [Reference 1](../../reports/checks/20261231T091556625546Z/console.log) | 39.06 | 100.58 | 29.75 / 77.84 | 386,672,055 |
| [Reference 2](../../reports/checks/20261231T091833155663Z/console.log) | 46.88 | 105.09 | 35.00 / 82.52 | 386,734,629 |
| [Live 1](../../reports/checks/20261231T093336869756Z/console.log) | 46.88 | 98.17 | 29.15 / 122.53 | 386,974,168 |
| [Live 2](../../reports/checks/20261231T093544059959Z/console.log) | 46.88 | 93.23 | 33.06 / 326.98 | 386,974,168 |

The capped GPU totals were inconclusive. A [stationary comparison](../../reports/checks/20261231T093738596539Z/console.log)
also varied widely. The paired diagnostic therefore alternates which
attachment runs first, keeps the same viewport and moves the same pose
along the same path to force shadow updates. Only this diagnostic removes
the frame cap and vertical sync.

Across [12 pairs](../../reports/checks/20261231T093849983801Z/console.log)
and [12 repeat pairs](../../reports/checks/20261231T093919890527Z/console.log),
all 120-frame samples produced 10,819 draws and 55,933,224 primitives.
Median GPU ms per frame were 0.430 reference and 0.428 live, then
0.430 and 0.427. Render CPU medians were 0.242 and 0.244, then 0.164
and 0.164. The first live block on the repeat was an outlier at 1.140
GPU ms per frame and is included. This supports comparable steady
render cost for the same lit torch. It does not measure first use,
an unlit scene, whole-session headroom or the cost of the restored
third-person view.

**2026-12-13 · Local verification.** Join a listen server and stand near
the other player. Take turns walking, holding a torch and starting and
interrupting a reload. Hit a block near a resident, then make contact with
a zombie. Compare its voice, reaction and walking pose. With third-person
view enabled, drive and exit. On foot, select a fern and switch items.

The shared driver replaces several solo update paths. The old audio
adapter sampled only the local player. Remote characters now use the
same step cadence and fire loop budget. Corrections, hidden riders and
airborne travel should stay quiet. Each visible remote handgun reload
follows its own character and stops on interruption. The guest now
waits for the server's receipt before starting another reload, even
when the empty magazine would normally trigger an automatic one.

The authority sends nearby players the start and interruption of a
zombie voice. Confirmed tool hits now alert residents with the same
range as solo play. A guest hit supplies the attacker's position to
the server's awareness system. Nearby observers receive the contact
effect while the player who swung receives private damage feedback.
The client loads both dragging and alert walks, using spare bytes in
the existing motion record for speed and phase. A stopped zombie can
hold its pose. The vehicle camera takes over from third person until
exit. Shared ground-cover tools now update and clear their previews.

### Test history

- The [first rendered check](../../reports/checks/20261213T204911481125Z/run.json)
  sampled the guest camera before the seat mounted and ran without the
  normal ground-cover option. Both checks passed after correcting the
  setup. The [next run](../../reports/checks/20261213T205225149244Z/run.json)
  still logged errors when a test peer was recreated without its list
  of replication families. The fixture now supplies the list each time.
- The [first Island session](../../reports/coop_gameplay/s05_hud_scene/20261213T205731Z/run.json)
  caught a stale second reload request after the first one succeeded.
  Footsteps and shots played. The torch test failed at 21.4 m, outside
  the recording's 16 m range. It now runs beside the shared chest before
  gathering begins, with the original sound range intact.
- A [reload check](../../reports/checks/20261213T210134418779Z/run.json)
  set up the pending receipt after automatic reload had already started.
  The test now simulates the pending reply before equipping the item.
- [Gathering](../../reports/checks/20261213T210031931916Z/run.json)
  checks one alert per accepted contact on the authority, one remote
  burst and sound, and private feedback boundaries.
  [ENet](../../reports/checks/20261213T210105403872Z/run.json) checks
  ordered voice, interruption and hit delivery without host echo.
- The [rendered control](../../reports/checks/20261213T211022359224Z/run.json)
  covers 140 assertions including a simulated observer, both seat
  cameras, the fern preview and interrupted reload audio. Both walking
  clips held at 0.35 seconds when paused and advanced to 0.50 seconds
  after 0.10 seconds at 1.5×. The voice bus received a nonzero mix.

### Two processes on Island 1703

The [repeat](../../reports/coop_gameplay/s05_hud_scene/20261213T210733Z/run.json)
passed 50 host and 217 guest checks. From connecting to joined took
37.635 seconds. The host detected a remote step voice and torch loop.
Before gunfire, the reload peaked at −50.8 dB on the host weapons bus.
The guest received one reload payment and zero errors. The host shot
mix peaked at −25.4 dB for the guest's shots. The guest measured a
0.585 peak on the scripted return shot. The two guest close-ups
again showed a chipped mark on the brick and a softer one in grass.
All 4,596 protected entries matched after shutdown.

![Host observing the guest's swing](../../reports/coop_gameplay/s05_hud_scene/20261213T210733Z/host.remote.jpg)

Listen host, the guest is visible with the pickaxe raised near the shared
chest. This frame documents the held tool and pose. The
[image record](images/manifest.json) identifies the source and hashes.

On two separate computers, compare speaker levels and distance falloff
while alternating roles, switching tools and driving past each other.
Repeat the interrupted reload and the two walks under network delay.
This remains open. Mixer levels and animation state alone cannot establish
how playback sounds or looks to each player.

## Silent shots and missing surface marks

**2026-12-13 · Local verification.** The player reported silence and missing
holes during shared play. Stand close together, take turns firing at a
placed block and nearby ground, and compare the two views. A shot should
sound once on each machine. Both players should see the mark at the same
spot as the impact burst. Step away and let the marks fade over 24 seconds.

Multiplayer disabled processing on the entire combat node. A spatial
voice could return `playing` without ever sending samples to the mixer.
The [original control](../../reports/checks/20261213T202237843119Z/run.json)
passed that check and measured a peak of zero for both the local trigger
and the observer. The [player driver](../../addons/player_runtime/player_driver.gd)
now suspends only the offline physics callback. The existing session
clock advances combat once. Sound players and mark lifetimes continue
to run, and leaving restores the previous callback state.

The old contact message collapsed all scenery to a generic surface
and could be replaced in the movement queue. The guest could no longer
tell which objects could hold a mark. [Combat](../../addons/player_runtime/combat_world.gd)
now resolves the surface, material and mark eligibility on the host.
[Session delivery](../../addons/addon_game_session/world_activity.gd) sends
the contact through the ordered action channel to nearby guests including
the shooter. A guest only presents the result. A hit never charges another
round or damages the block on the receiver. Soil, snow and sand get a
wider, softer impression. Characters, vehicles, trees and doors stay
unmarked. The existing [96-mark pool](../../addons/player_runtime/bullet_holes.gd)
bounds the number of visible marks.

- [Rendered controls](../../reports/checks/20261213T202627814588Z/run.json)
  passed 119 checks including mixer samples, the single simulation tick,
  guest mark orientation and timer progression. The process reached a
  memory warning at 4.15 GiB. The [repeat with the shared mixer probe](../../reports/checks/20261213T203848694029Z/run.json)
  also passed 119 checks. Peaks were 0.845 at the observer and 0.885
  for the host input. The repeat issued a 4.24 GiB warning within the limit.
- [Network transport](../../reports/checks/20261213T202747867522Z/run.json)
  passed 178 checks, including the firing guest's own contact and the
  host's reply without duplicate local delivery.
- [Material checks](../../reports/coop_gameplay/s06_surface_feedback/20261213T202949Z/run.json)
  passed 37 checks on the read-only island. The
  [first launcher](../../reports/checks/20261213T202757833665Z/run.json)
  could not reserve its generic 256 MiB report allowance. The scoped run
  used the existing rendered test adapter with a 1 MiB report reservation
  and 32 MiB scratch reservation. The captures and logs are archived.
- [Mark lifetime](../../reports/coop_gameplay/s06_mark_pool/20261213T204033Z/run.json)
  passed seven checks. The old test expected the opposite of the quad's
  outward +Z normal. It now checks the normalized direction, verifies
  the soft-to-hard reset when the pool wraps, and retains the 96-mark cap
  and expiry checks.

### Two running game processes

The [local session](../../reports/coop_gameplay/s05_hud_scene/20261213T203546Z/run.json)
passed 47 host checks and 214 guest checks. From connecting to joined
took 31.953 seconds on this PC. The guest used normal inputs to fire at
the earned brick and nearby ground. Each input spent one round. The guest
weapons bus peaked at 0.885 for each shot and the listen host measured
a peak of −25.4 dB. A scripted host reply from the exposed block face
used a temporary test magazine and the production shared projectile path.
The guest received the third contact on the brick and a mix peak of 0.594.
The host's own trigger is covered separately in the controls test.
All 4,596 entries in the [protection receipt](../../reports/coop_gameplay/s00_protection_reconciliation/20261213T202923Z/run.json)
matched after both processes exited.

![Brick mark in the guest window](../../reports/coop_gameplay/s05_hud_scene/20261213T203546Z/client.block.jpg)

Island 1703, guest view of the placed brick. A chipped ring surrounds
the dark center under the crosshair.

![Ground mark in the guest window](../../reports/coop_gameplay/s05_hud_scene/20261213T203546Z/client.terrain.jpg)

Same session, grassy terrain. A wider, softer contact is visible under
the crosshair. Both 256 px crops use a close inspection camera 38 cm
from the actual mark. These views show placement and appearance up close.
The [image record](images/manifest.json) preserves the hashes.

To repeat, use the protected fixture with the matching additive guard
and `python -B tools/run_coop_session.py --profile-session --shot-feedback`.
This optional test grants the isolated guest admin access for the torch
at the chest, revokes it after nearby playback, then grants it again
after paid construction and revokes it before the host reply.

Human listening, normal-distance visual acceptance and two-machine
comparison remain open. On the next two-computer session, compare
distance attenuation, speaker levels and the placement of the marks
with both people taking turns. The mixer observations precede device output.

## Searching defeated zombies in shared play

**2026-12-13 · Verified locally on a listen server.** When a zombie died,
the live actor disappeared from the guest snapshot. The host kept the body
and its contents. The co-op interaction path skipped both the prompt and the
loot window. Chests also had a separate problem. Only remote users renewed
the ten-second viewing lease, so the host could lose a window while reading.

To reproduce, defeat a zombie near a parked car. Each player can look at
the torso from within three metres and press **E**. Open the same inventory
on both screens, leave it open ten seconds and try taking the same stack.
Check that **E** opens the loot window, only one transfer succeeds and
leaving reach closes the view.

In `b85d5850` the host shares nearby corpse poses without transferring
contents. Guests render the existing zombie model without simulating
ragdoll physics. The host checks the player's position, aim and line of
sight before accepting each transfer through the native inventory system.
Only authorized viewers receive the contents.
The guest's temporary storage is separate from the local save. Aiming at
a chest, corpse, door or trader takes priority over a nearby car.
Both local and remote open views renew while reachable. Pressing **E**
again while the first request is in flight keeps the first target.
The host sends up to three new or changed poses per update to each player.
The existing limit of twelve bodies applies. The range is 48 m.
A body leaving that range is removed and can reappear on return.

- [Rendered controls](../../reports/checks/20261213T122059151472Z/run.json)
  passed 108 checks, including a real zombie death, the guest head position,
  replica removal, host search, lease renewal and a one-item withdrawal.
  A separate check records messages from the real publisher for two
  simulated late arrivals, a refused send, leaving range and returning.
  The first attempt (`20261213T115716826938Z`) failed on quaternion indexing.
  The final test used explicit components and reported a 4.10 GiB memory warning
  within the existing limit.
- [Eleven focused suites](../../reports/coop_gameplay/s06_shared_loot/20261213T121501Z/run.json)
  passed 2,148 assertions. The storage test uses two viewers, rejects a
  stale competing withdrawal, refreshes both views and restores the
  remaining inventory from a native corpse snapshot. Two targeting checks
  cover ground in front of and behind a zombie.
- [Host and guest](../../reports/coop_gameplay/s05_hud_scene/20261213T121719Z/run.json)
  passed 43 host and 198 guest checks. The host restored a saved
  body in the test world. The guest saw the body, pressed **E** to reveal
  its contents, took one unit of wood through the grid and closed the window.
  The host recorded the same decrease. The join took 29.511 seconds with an empty cache.
  The protection checks covered all 4,579 original and 17 additional files.
- In the first attempt (`20261213T120400Z`), a live spawn beside the
  player failed the placement check. The session test now uses the native
  saved-body path. The rendered controls test covers live death.
  The next attempt (`20261213T120954Z`) failed the engine diagnostic
  check because the terrain behind a zombie had no zombie metadata.
  The targeting code now checks whether the collider has that field.
- [Drop input](../../reports/checks/20261213T121217206134Z/run.json)
  passed all 33 checks. [Corpse restoration](../../reports/checks/20261213T120619450439Z/run.json)
  also passed.

The [host view](../../reports/coop_gameplay/s05_hud_scene/20261213T121719Z/host.remote.jpg)
shows the fallen zombie beside the guest and the test chest. In the
[guest view](../../reports/coop_gameplay/s05_hud_scene/20261213T121719Z/client.jpg),
the same body is visible at lower left beside the host. Both frames were
captured by the session runner on the isolated island fixture. The
window was closed in these frames. The input and transfer checks are
recorded in the run log.

The session checks ran on one PC. The two late arrivals use simulated
connections. Review body poses and search prompts on two computers after
a save, restart and reconnect. Verify that only the remaining contents
appear and that leaving reach closes the window for each player.

## Nearby player effects and placement previews

**2026-12-13 · Local verification.** The previous checks could pass after
the host changed a block or an ammo count even when nobody else saw an
animation. In `e2eca40d` the host sends nearby observers the position, normal and
material of a landed tool hit. The player who swung still receives the
private result, including damage feedback. The host reuses
the sound played by the original hit. Shots and reload starts or cancellations
use ordered session messages. A shot by a guest plays locally on confirmation.
When an animation arrives before the matching item, the remote avatar
can wait up to 1.2 seconds for that item. Leaving the session also handles
an already released animation rig.

To reproduce, stand near the other player. Take turns mining and striking
a block. Compare the sound and debris, then start and interrupt a reload
and fire several times. Hold a building block still over a valid surface.
The outline and shape should stay visible until the aim or tool changes.
The motion driver used to hide both every frame while the placement
query could reuse its result for 50 ms.

- [Rendered controls](../../reports/checks/20261213T113718710505Z/run.json)
  passed 91 checks. They observed queued audio voices, impact particles,
  character clips, cancellation and a stable preview over 22 driver updates.
  The first two runs hit script errors in the new code and test
  (`20261213T112901528068Z`, `20261213T113042144733Z`). The next two
  (`20261213T113105667517Z`, `20261213T113422106288Z`) exposed missing
  test audio and placement before a valid target. The test now attaches
  normal world audio and requires a real surface before sampling.
- [Eight focused suites](../../reports/coop_gameplay/s06_observer_fx/20261213T113922Z/run.json)
  passed 2,010 assertions. Six hits preceded guest admission. The following
  terrain and block hits reached the observer once each. ENet delivered
  six consecutive shots in order. The earlier expanded gathering fixture
  lacked its host camera (`20261213T113822Z`).
- [Two game processes](../../reports/coop_gameplay/s05_hud_scene/20261213T114257Z/run.json)
  passed 41 host and 190 guest checks on the same PC. The host emitted
  particles and a stone sound during guest mining. The guest saw a shape
  and outline for eight consecutive frames before paid construction.
  The empty-cache join took 31.835 seconds, including 15.911 seconds to
  cache readiness. The [host view](../../reports/coop_gameplay/s05_hud_scene/20261213T114257Z/host.remote.jpg)
  shows the named guest by the test chest. The [guest view](../../reports/coop_gameplay/s05_hud_scene/20261213T114257Z/client.jpg)
  shows the construction area. These are automatically captured test
  frames. They show the test setting. The logs record transient effects.
- [G input](../../reports/checks/20261213T114525210041Z/run.json) passed
  all 33 checks. The rendered controls issued a 4.21 GiB RAM warning
  within the existing limit.

Review sound balance, motion and interrupted actions on two computers
when available. Audio dispatch and voice playback were checked in the
engine. Human listening and visual acceptance remain open. See the
[driving checks](../developer-spawn-catalog/README.md#2026-12-13--driving-camera-and-wheels).

## Missing tool impacts while hosting

**Fixed in the focused check, pending player review.** On December 12
the host saw durability fall without the usual effects when hitting
building blocks or digging. The log also showed the message “Waiting for
previous tool contacts” after several swings.

To reproduce, host a world with impact effects enabled. Before another
player enters, alternate between mining terrain and striking a building
block. Try at least five swings while the other player is connecting.
Repeat after the client enters and after leaving multiplayer.

The gameplay service ran the damage transaction immediately but set
its server role only when opening a guest's gameplay channel. The host
could wait 15 seconds for fallback delivery. Four outstanding contacts
then blocked the next swing. In `4ba16536` the [gameplay service](../../addons/addon_coop_gameplay/gameplay_domain.gd)
sets that role on successful host profile binding and releases it on
teardown. This also lets existing construction jobs advance without a
guest. Private damage messages still go to the player who swung the tool.

The [initial test](../../reports/coop_gameplay/s06_host_contacts/20261212T215210Z/run.json)
lacked the host's native inventory binding. After correcting that setup,
the [old code](../../reports/coop_gameplay/s06_host_feedback/20261212T215256Z/run.json)
missed the first four bursts and refused the next swing. The
[fixed tests](../../reports/coop_gameplay/s06_host_contacts/20261212T215330Z/run.json)
passed 424 checks. Six alternating hits with fixed aim and contact
times exercised the actual command, damage and particle code. Each
emitted one soil or brick burst at the expected point, one sound and
one damage notice. No waiting tickets or fallback queries remained.

There is no image comparison for this report. Confirm the particles are
visible during real mouse input on the original world. This check covers
the striking player. It does not establish what a separate observer sees.

## Shared gameplay follow-up

**Partial, December 12, 2026.** The shared driver previously discarded
primary fire and map input, and the host rejected zombie melee contacts.
Health was connection-local. The shared E handler stopped at storage, doors
and pickups even when the trader was in reach.

- `c5e78377` adds a native authority return to a collision-checked spawn.
  `7fad38c8` connects private health, on-foot PvE, map and bucket inputs.
  `44d16924` carries a settled water change without a terrain edit.
- `c6eca7e5` validates trades using the real acting body and finite stock.
  Each guest has a separate introductory quest and claims rewards once.
  Multiplayer travel to the mine is manual. Solo ride behavior is unchanged.
- `reports/coop_gameplay/s06_parity_actions/20261212T204059Z` passed 12
  controls, including player prediction and resync, 176 transport assertions,
  87 world replay assertions, inventory and the three required drop suites.
  The earlier `20261212T203532Z` exposed a missing effects handler in the
  transport fixture. Evidence is cold-retained with its receipts.
- `reports/checks/20261212T205501186620Z` passed 79 rendered checks with
  a 4.08 GiB RAM warning. This includes the owner's E interaction and a
  second physical actor with a real private inventory, a test trader
  collider and a synthetic single-resident mine. The guest uses host
  commands directly in this check. Earlier runs `20261212T204759901469Z`
  and `20261212T205042311178Z` exposed stale input after a placement and
  an unpublished physics shape in the fixture. The test waits for live
  physics and checks the new view restores action authority.
- All 1,931 managed scripts compiled in `reports/project_script_compilation/e1baf1378469fe9b6b4159641f70309e700f630df7b14d452508a211e39230ea`.
  The API reference check passed. No new assets or visual approval.
- `4655eb62` validates reinforced door attempts and journals lock
  removal before the model pose change. In `s06_parity_doors/20261212T211353Z`,
  all 80 construction checks and 10 other controls passed. The combined
  run failed because two water checks still used 4,096 regions as the
  full capacity. The current native limit is 8,192. An intermediate
  water fixture at `s06_parity_water/20261212T211611Z` used legacy records
  without the density samples required for replay. The current fixture
  in `c6d29dc8` passes 92 replay checks and all 96 water patch checks
  in `s06_parity_water/20261212T211704Z`. These stage names are under
  `reports/coop_gameplay/`. Runtime capacity was unchanged.
- The [normal browser and host test](../../reports/coop_gameplay/s06_warm_rejoin/20261212T211846Z/run.json)
  passed 376 checks across two processes and a restart. It confirmed
  independent client merchant and quest projections on both joins,
  inventory transfers, gathering, construction, checkpoint and rejoin.
  The [timing record](../../docs/WORLD_LOADING.md#gameplay-follow-up-on-december-12)
  covers the earlier slow run and remaining delays.

On two computers, trade the same last item at once, travel apart, approach
the mine and verify targets, coins, experience and reconnect progress.
Compare melee, firing, barrel effects and death on foot, including return
while the spawn area is occupied. Fill and pour at a shoreline, compare
bucket volume and water on both screens and repeat after a save and
restart. The native water test exercises fill, replay and pour between separate
water owners. Live shoreline clicks on two computers remain unverified.

## 2026-12-12 · Shared item actions

Implemented in `e5abd8a6` and exercised by the integrated test in `af63b7e3`.

The original report described an unresponsive R key and right-click with
a barrel selected after a local join. The shared driver suppressed the solo
actions, the object allowlist omitted item 222, and an offline editor could
keep the gameplay belt disabled. The driver now switches to gameplay while
connected. The host checks the original player, slot, revision and reserve
at animation completion. A private receipt carries only that player's loaded
counts. The host resolves barrel placement using the player's authoritative
eye and the existing model collection, construction cost and world replay.

Reproduce on a listen server with two ordinary players and separate supplies.
Switch slots during one reload and let the other finish. Compare each HUD
with its own inventory before and after reconnect. Place barrels on separate
clear surfaces, then try the occupied spot. Compare model counts and costs
in both views. A rejected request must leave both inventories intact.

The [rendered host fixture](../../tests/game_session_controls.gd) in
`reports/checks/20261212T192712114402Z` passed 51 checks with the normal R
and right-click paths, a second physical actor and independent profile,
a stale request and a reconnect. The earlier attempts
`20261212T191624283101Z` and `20261212T191845608896Z` exposed editor mode
and a test that submitted a backpack slot. The corrected test selects
an actual belt slot. These are engineering checks. The user has not
reviewed both screens and there are no new comparison images.

## Shared map markers

**2026-12-14 · Names and icons.** [Right-click the map](../../docs/MULTIPLAYER_HOST_JOIN.md#parties-and-shared-quests)
and place a named marker. Change its name and icon while a teammate
follows it. The [editor](../../addons/world_runtime/world_map.gd) offers
seven symbols. The [store](../../addons/player_runtime/map_markers.gd)
reads older records and uses the original format for default markers.
The [party](../../addons/addon_game_session/server_chat.gd) updates the
existing marker by owner and ID. Renaming a private marker keeps it private.

- [Storage](../../reports/checks/20261214T183124817868Z/run.json) passed
  29 checks, including old records, Unicode, invalid icons and truncation.
  [ENet](../../reports/checks/20261214T183100258156Z/run.json) passed 213,
  including late joins, guest edits and 64 names at the byte limit.
- [Rendered island](../../reports/checks/20261214T183705808265Z/run.json)
  passed 184 checks. [Preview](../../reports/checks/20261214T183705808265Z/server_hud.jpg)
  shows Pine Camp and Spring on both displays, with Star selected for
  Lookout in the editor. The guest positions and names are test inputs.
  The [first preview](../../reports/checks/20261214T183351673136Z/server_hud.jpg)
  exposed excess menu height and incorrect crop scaling. The rerun checks
  menu bounds. RAM warnings were 4.36 GiB initially and 4.24 GiB on rerun.
- [Text focus](../../reports/checks/20261214T183731081556Z/run.json),
  [G input](../../reports/checks/20261214T183941759233Z/run.json),
  [physical drops](../../reports/checks/20261214T183718751736Z/run.json) and
  [universal drops](../../reports/checks/20261214T183433272020Z/run.json) passed.

Reproduce the rendered preview with `game_session_controls --isolated-render -- --hud-preview --party-preview --marker-preview`.
Review long names, crowded bearings and live edits on two computers.

**2026-12-14 · Verified locally.** [Create a party](../../docs/MULTIPLAYER_HOST_JOIN.md#parties-and-shared-quests)
and right-click the map to place a marker on each computer. Compare the
colored flags on the [map](../../addons/world_runtime/world_map_view.gd)
and [compass](../../addons/player_runtime/compass.gd). Select a flag,
remove it on its owner's computer, then leave the party. The
[session](../../addons/addon_game_session/server_chat.gd) sends a bounded
set per author on the reliable control channel. The [personal store](../../addons/player_runtime/map_markers.gd)
keeps its existing save format. A teammate's pins never enter it.

- [Transport](../../reports/checks/20261214T182318546932Z/run.json) passed
  210 checks including ENet loopback, matching marker numbers, removal,
  late joins and all 64 markers. Simulated routes covered a busy sender,
  a party without the host, kicking and leadership transfer.
- [Personal marker storage](../../reports/checks/20261214T182345782244Z/run.json)
  passed 22 checks. The [generic forecast](../../reports/checks/20261214T182203971194Z/run.json)
  exceeded the report budget before launch. The admitted rerun used the
  512 KiB log allowance and a temporary marker archive removed on success.
  [Co-op controls](../../reports/checks/20261214T182420353307Z/run.json)
  and [guidance](../../reports/checks/20261214T182510914400Z/run.json) passed.
- [Rendered placement](../../reports/checks/20261214T182259013550Z/run.json)
  passed 177 checks after correcting a [type error](../../reports/checks/20261214T182131062372Z/run.json)
  in the map menu. [Preview](../../reports/checks/20261214T182259013550Z/server_hud.jpg)
  shows Fern and Birch each sharing marker #1 in their badge color.
  The island fixture uses controlled guest positions. RAM reached 4.23 GiB.
  The [edge flag rerun](../../reports/checks/20261214T182552134444Z/run.json)
  added a pan beyond the flag and a click to center the map on the
  original point. It passed 178 checks with a 4.25 GiB RAM warning.

Repeat with two computers during travel and reconnect. Review dense
compass groups and label readability with a full party.

## Party tracking

**2026-12-15 · Automatic return.** Drop the connection after admission.
The [browser](../../addons/world_runtime/world_session.gd) waits for
teardown before retrying. Cancel the countdown, then compare that with
an explicit Leave and a short outage. Test both a listed server and a
private invitation on two machines. Check membership and rewards after
the previous body expires. The [first island launch](../../reports/checks/20261214T225024623201Z/run.json),
[physical drop check](../../reports/checks/20261214T225028618817Z/run.json)
and [catch-up test](../../reports/checks/20261214T225028652800Z/run.json)
hit a type inference error in the browser. The listing flag now has an
explicit type. The [browser and ENet check](../../reports/checks/20261214T225255348178Z/run.json)
passed automatic retry, cancellation and a one-use return to the same player.

**2026-12-15 · Party reconnection.** Disconnect a member with a pending
quest, transfer leadership and reconnect using the same profile. Previously
this required a new invitation. The [gameplay domain](../../addons/addon_coop_gameplay/gameplay_domain.gd)
now tells the [host roster](../../addons/addon_game_session/server_chat.gd)
when the profile is confirmed. Return rights stay in server memory.
An explicit leave, kick or disband ends them. Only movement-only sessions
depend on the [retained body](../../addons/addon_game_session/session_service.gd).

[Local controls](../../reports/checks/20261214T215942565823Z/run.json)
cover a changed principal, a reused name and slot, full-party absence,
markers, reservations, kicks and expiry. [ENet loopback](../../reports/checks/20261214T220034209911Z/run.json)
covered roster delivery. The [first quest run](../../reports/checks/20261214T215945896292Z/run.json)
exceeded the report forecast before launch. The in-memory fixture passed
with the [player log allowance](../../reports/checks/20261214T220132065199Z/run.json).
Verify two computers reconnecting to a running host after the body lease
expires. Check the party HUD, markers and one claim per eligible member.

**2026-12-14 · Verified locally.** [Form a party](../../docs/MULTIPLAYER_HOST_JOIN.md#parties-and-shared-quests)
and walk apart. Match each numbered [HUD](../../addons/player_runtime/destination_guide.gd)
row to its [compass](../../addons/player_runtime/compass.gd) badge and
[map](../../addons/world_runtime/world_map_view.gd) label. Check a teammate
behind you, zoom past another and leave. The [host](../../addons/addon_game_session/world_activity.gd)
sends position and whole HP to members of the same party every 12 ticks.
The [roster](../../addons/addon_game_session/server_chat.gd) supplies names,
rejects mismatched identities and expires readings after three seconds.

- [ENet loopback](../../reports/checks/20261214T180906991202Z/run.json)
  covered long distance, damage, defeat, old frames, invalid samples,
  expiry and departure. [Co-op controls](../../reports/checks/20261214T181032973487Z/run.json),
  [guidance](../../reports/checks/20261214T181051941992Z/run.json) and
  [destinations](../../reports/checks/20261214T181141828202Z/run.json) passed.
- [Rendered island](../../reports/checks/20261214T181249317160Z/run.json)
  passed 170 checks, including a live guest's position and 97 HP after
  damage. [Preview](../../reports/checks/20261214T181249317160Z/server_hud.jpg)
  pairs the compass and central map with the Party panel. The three
  named members use controlled positions and HP. The [first preview](../../reports/checks/20261214T181000282119Z/server_hud.jpg)
  caught the overlay before the survey loaded. Both runs flagged RAM
  usage (4.23 and 4.24 GiB respectively). Reproduce with
  `game_session_controls --isolated-render -- --hud-preview --party-preview`.

Check crowded labels and movement on two computers during travel and
reconnect. User visual review remains open.

## Shared location quests

**2026-12-15 · Optional whole-site replacement.** Follow the
[paired checklist](../../docs/COOP_TWO_COMPUTER_VALIDATION.md#party-and-vehicle-follow-up)
with a disposable site only. Ordinary repeats still preserve player changes.
[The trader](../../addons/player_runtime/trader_panel.gd) starts with full
replacement unchecked. The host checks the original, role and membership
again at the rally. It stages the party logs, runs the
[checkpoint and recovery path](../../addons/world_runtime/location_reset_live.gd)
and sends one journal commit after the save. The
[public projection](../../addons/world_runtime/location_reset_plan.gd)
excludes inventories, private locks, corpse and profile records. The
host rejects an oversized projection before mutation. The guest checks
model, water, terrain and collision readiness before acknowledging.

- [89 quest checks](../../reports/checks/20261215T003332677520Z/run.json)
  cover party and personal starts, changed authorization, a simulated
  interruption and retry. The [first personal run](../../reports/checks/20261215T001757303089Z/run.json)
  still had another active participant. The corrected test requires that
  refusal, then clears the conflict.
- [153 plan checks](../../reports/checks/20261215T003341418432Z/run.json)
  cover the native journal and guest application with real owner patches,
  private lock filtering, boundary protection and malformed sizes.
  [246 batch checks](../../reports/checks/20261215T002104515747Z/run.json)
  exercise rollback. The [first runtime launch](../../reports/checks/20261215T002110066088Z/run.json)
  stopped at report admission. With its in-memory forecast,
  [22 runtime checks](../../reports/checks/20261215T002201495036Z/run.json) passed.
- [174 control checks](../../reports/checks/20261215T003323055804Z/run.json)
  include holding prediction during the checkpoint, cancellation with an
  unchanged view, release after installation and refusal of a stale hold.
  [Loopback transport](../../reports/checks/20261215T003347720116Z/run.json)
  and [47 capture checks](../../reports/checks/20261215T003003887640Z/run.json)
  also passed.
- [Rendered guest](../../reports/checks/20261215T002542677201Z/run.json)
  on the pinned read-only island applied four digs and a site replacement.
  The original field matched byte for byte and collision was ready. Peak
  private commit was 3.94 GiB. An [exclusive repeat](../../reports/checks/20261215T003547089267Z/run.json)
  passed all 25 checks at 3.94 GiB and verified the fixture was unchanged.
  Reproduce from TerraForest with
  `python -B tools/run_godot_check.py game_session_controls --isolated-render --timeout 240 --require "PASS guest confirms the restored site with live collision" -- --lab-exclusive-runtime --guest-replay --site-replay`.
  Live writable saves, interruption during recovery and paired physical
  play are still open.

**2026-12-15 · Memory and verification limits.** The
[rendered host check](../../reports/checks/20261215T002739321902Z/run.json)
passed 228 assertions. It crossed the 4 GiB private commit warning and
stayed under the 6 GiB provisional limit. Reproduce in the project directory
with `python -B tools/run_godot_check.py game_session_controls --isolated-render --timeout 240 --require "PASS host sees two distinct seated poses" -- --lab-exclusive-runtime --hud-preview --seat-preview --ram-stages`.
The stage lines give current and peak private commit, engine static memory,
video memory, textures and terrain cache in MiB, in that order. These
counters overlap. The following values are from the
[host log](../../reports/checks/20261215T002739321902Z/console.log).

| Stage | Private commit | Engine static | Video memory |
| --- | ---: | ---: | ---: |
| Island ready | 3896 | 921 | 1320 |
| Hosting | 3915 | 927 | 1321 |
| Driving completed | 4076 | 1034 | 1365 |
| Before loot | 4104 | 1049 | 1376 |
| After loot | 4361 | 1053 | 1378 |
| After admin travel | 4375 | 1059 | 1378 |

The [exclusive host repeat](../../reports/checks/20261215T003647535938Z/run.json)
passed 239 checks, including console checks in the shared checkout.
The pinned island stayed unchanged. The warning was 4.29 GiB.
Here private commit rose from 4110 to 4377 MiB **before** loot and stayed
at 4377 MiB through loot. The step moves between runs, so the first
observation cannot identify the cause. In a [headless diagnostic](../../reports/checks/20261215T002902699259Z/run.json)
the same step stayed at 2183 MiB. That run failed an observer audio assertion
and cannot qualify the rendered game. The [Direct3D trial](../../reports/checks/20261215T001032298711Z/console.log)
missed the startup deadline. Its provisional 5.65 GiB warning preceded a
fixture scan error, so the comparison is incomplete. An [overlapping island launch](../../reports/checks/20261215T003407914293Z/run.json)
could not read the water checkpoint. The fixture check found no change.
Use the exclusive runtime slot for repeats. Attribute the extra private
commit across those stages on matched, fully rendered runs before changing any
renderer, quality or resource budget.

**2026-12-15 · Repeat runs.** Finish and claim a regular location job with
two players. Reserve it again. Keep a third player inside while attempting
activation, then have them step outside and retry. Compare new residents,
previous remains and both rewards. Player builds, storage and terrain should
be unchanged. A missing original should block the reset. The
[encounter owner](../../addons/player_runtime/quest_world.gd) reads the
original on a worker and applies the two scoped native patches together.
The [first party test](../../reports/checks/20261214T225619658740Z/run.json)
placed the operator on the inclusive edge. The [corrected case](../../reports/checks/20261214T231402730508Z/run.json)
starts outside and checks the third player, two participants, a failed
restore and one claim in each cycle. Two-computer review and interruption
testing are still open.

**2026-12-15 · Readiness and progress.** [The quest fixture](../../reports/checks/20261214T223835940852Z/run.json)
names the player with the full pack and preserves the reservation. Free space
and retry at the rally. Check the remaining count while tracking another pin.
The [rendered island run](../../reports/checks/20261214T223855431434Z/run.json)
covered the objective and Y/N with chat open and closed. Repeat on two PCs.

**2026-12-14 · Party activation.** Follow the
[party instructions](../../docs/MULTIPLAYER_HOST_JOIN.md#parties-and-shared-quests)
with two players. Have one player reserve a job and the other press **E** at
the gold **?**. The [roster](../../addons/addon_game_session/server_chat.gd)
sends the same reservation to the party. The [host](../../addons/addon_coop_gameplay/gameplay_domain.gd)
checks membership, aim, reach and obstruction, then stages the participating
logs and expedition supplies before committing any changes. After activation,
the native logs follow the same residents, and each eligible player claims once.
Pending reservations belong to the live party. Activated progress belongs to
each saved profile.

- [Rendered island](../../reports/checks/20261214T175425868950Z/run.json)
  passed 161 checks, including the Players tab, a test trader, the rally
  prompt and physical **E**. The runner flagged memory use of 4.23 GiB.
- [Quest checks](../../reports/checks/20261214T175305783456Z/run.json)
  covered both booking directions, duplicate and stale requests, blocked aim,
  full inventory, individual claims and an outsider. [ENet loopback](../../reports/checks/20261214T175009559006Z/run.json)
  verified invitation, membership, 64-bit location identity and transfer.
- [Roster tests](../../reports/checks/20261214T175151846881Z/run.json)
  now distinguish one invitation from an earlier rejection in the
  [first attempt](../../reports/checks/20261214T174925912066Z/run.json).
  The [construction rerun](../../reports/checks/20261214T175537612282Z/run.json)
  passed after correcting the [expected result label](../../reports/checks/20261214T175453974945Z/run.json).

Still verify simultaneous markers, separate claims and reconnect on two
computers. The local rendered check uses a nearby test site in a temporary,
read-only island session.

**2026-12-14 · Verified locally.** On a shared world, choose **Quests**
at the trader after the introduction. Previously the [panel](../../addons/player_runtime/trader_panel.gd)
hid all later jobs. Select a location, abandon it, accept again and reconnect.
Follow the marker and return after the group clears the remaining residents.
The [host](../../addons/addon_coop_gameplay/gameplay_domain.gd) checks reach,
the selected key and live residents. Each player claims once. The existing
encounter cycle advances without running the solo world reset.

[46 offer checks](../../reports/checks/20261214T172718042880Z/run.json)
and [81 native checks](../../reports/checks/20261214T172600851770Z/run.json)
cover selection, reconnect, claims and bounded delivery. The
[first large fixture](../../reports/checks/20261214T172543379256Z/run.json)
put locations beyond the world boundary. A [saved island check](../../reports/checks/20261214T172751140977Z/run.json)
passed trade, claim and reconnect after the [headless loot check](../../reports/checks/20261214T172419600350Z/run.json)
was routed through the same shared interaction callback as the trader.
Rendered runs still press **E**.

On very large worlds guest catalogs use the prefix fitting 10 KiB, reserving
6 KiB for the rest of the private profile. Check the job list, compass,
completion and reconnection with two computers. Cleared sites are checked
on selection. Repeatable world resets and automatic rides remain separate work.

## Host chat reports

**2026-12-14 · Verified locally.** After a guest reported getting
[stuck while digging](#guest-stuck-after-digging), none of the five
retained host logs contained the conversation. The old game kept only
64 lines of scrollback during the connection. The original screenshot
documents one incident. Additional reports from that session remain unknown.

The [host](../../addons/addon_game_session/server_chat.gd) now records each
accepted public message once as `session.chat`. The [chat entry and console help](../../addons/player_runtime/server_hud.gd)
tell players that the host logs public messages. [Control checks](../../reports/checks/20261214T181102175826Z/run.json)
cover the sender, time, world revision, invitation redaction and excluded
messages. The [ENet guest](../../reports/checks/20261214T181113478307Z/run.json)
and [rendered host](../../reports/checks/20261214T181249317160Z/run.json)
each produced one public line in their respective host logs. The
[reader tests](../../tools/test_read_server_chat.py) cover rotation,
name filtering, Unicode and incomplete records. The original host was still
running at verification. [Test log archiving](../../docs/DEVELOPMENT_RETENTION.md#server-chat-and-controls)
requires an idle game and build slot. At the next idle maintenance, verify
the archives and the two ready sets per test family.

On the next two-computer session, send one line through **T** and one
through **F1** `say`. After disconnect, [filter the host logs](../../docs/MULTIPLAYER_HOST_JOIN.md#names-chat-and-server-admins)
by display name. Check that both lines appear once with times matching
the session. Log rotation limits how far back reports can be recovered.

## Server HUD and admin access

**2026-12-15 · Server services.** Try **Tab > Players** for latency, then
send an invitation and answer with **Y** or **N**. Test **F1** and
`announce Welcome`, edit the world and wait for an autosave. Reconnect after
a host restart to check a saved grant, then revoke and repeat. The
[initial check](../../reports/checks/20261214T223839378330Z/run.json) still
expected no private invitation response. The [updated check](../../reports/checks/20261214T224331537201Z/run.json)
covers notification delivery, permissions and save notices. The
[loopback run](../../reports/checks/20261214T224320463084Z/run.json) shows
ping on the guest. Verify on two computers including a busy autosave.

**2026-12-14 · Admin travel and diagnostics.** The shared menu previously
disabled both pages for everyone. Use **F1** and `admin add me` on the host
or grant the guest by ID. Open **F2**, choose a destination, then test
**Ctrl + click** on the map. Remove the role during another trip.
The [menu](../../addons/player_runtime/session_menu.gd) follows the roster.
The [host](../../addons/addon_game_session/world_activity.gd) resolves height
and uses native placement with collision, slope, water and occupancy checks.
The developer panel retains gameplay costs and excludes the solo editor.

[Rendered island checks](../../reports/checks/20261214T173352537628Z/run.json)
covered a guest moving more than 120 metres to a public location, a host
map trip, revocation and local diagnostics. The runner flagged 4.36 GiB
RAM usage for review. [Loopback](../../reports/checks/20261214T173215398008Z/run.json)
checked request identity and receipt of the landing point. Verify actual
client camera settling, terrain loading and input recovery on two computers.
The [first tab test](../../reports/checks/20261214T173357204118Z/run.json)
lacked a search field. The [first reward check](../../reports/checks/20261214T173422808187Z/run.json)
found an orphaned roster label on headless HUD shutdown. The updated
[tabs](../../reports/checks/20261214T173552989311Z/run.json) and
[reward checks](../../reports/checks/20261214T173602239069Z/run.json) passed.
The [item](../../reports/checks/20261214T173237037487Z/run.json),
[physical drop](../../reports/checks/20261214T173245812692Z/run.json)
and [G input](../../reports/checks/20261214T173304611117Z/run.json) checks passed.

**2026-12-14 · Party chat.** Join a party in **Tab → Players**. Press
**T** and use **Tab** or the channel buttons to switch. Type a different
draft in each, then send a party reply. Check that the selected channel
stays put when a server message arrives. Remove a member during typing
and check their private draft and history disappear.

The [host](../../addons/addon_game_session/server_chat.gd) routes party
text to current members only. The [chat panel](../../addons/player_runtime/server_hud.gd)
keeps the channels separate. [Routing checks](../../reports/checks/20261214T212257532804Z/run.json)
covered a guest-only party, an outside host and admin, invites, removal,
history bounds and exclusion from public logs. [ENet loopback](../../reports/checks/20261214T212301663560Z/run.json)
verified replies in both directions and cleanup on leave. The
[rendered island check](../../reports/checks/20261214T212416337929Z/run.json)
passed with a 4.25 GiB RAM warning. Its [preview](../../reports/checks/20261214T212416337929Z/server_hud.jpg)
shows Party selected, a simulated message from Fern and a focused draft.
[Text focus](../../reports/checks/20261214T212843200869Z/run.json),
[item](../../reports/checks/20261214T212551894864Z/run.json),
[physical drop](../../reports/checks/20261214T212832158101Z/run.json)
and [G input](../../reports/checks/20261214T212847279885Z/run.json) passed.
Repeat with two computers and a player outside the party. Verify that
switching windows or receiving delayed messages never redirects a reply.

**2026-12-14 · Chat history and typing.** Hold **W**, open **T**, then
scroll up and send a reply. Previously, sending cleared the panel and
rebuilt it from recent lines. Losing focus could also let typing move
the player. The [chat panel](../../addons/player_runtime/server_hud.gd)
now keeps the transcript in place for five seconds after sending. It
follows replies only at the bottom. The oldest message drops out at
the 64-message limit. [Movement](../../demo/world.gd) stays blocked
until the [entry](../../addons/player_runtime/session_menu.gd) closes.

The [rendered check](../../reports/checks/20261214T184514203432Z/run.json)
passed with a 4.36 GiB RAM warning. It covered held movement, lost focus,
recaptured mouse input, scrolling, sending and the history limit. The
[island preview](../../reports/checks/20261214T184514203432Z/server_hud.jpg)
shows the earlier message, the reply and two simulated server events.
[Control checks](../../reports/checks/20261214T184520246166Z/run.json)
covered a delayed echo and expiry. The [text focus](../../reports/checks/20261214T185604976864Z/run.json),
[item](../../reports/checks/20261214T185037077044Z/run.json),
[physical drop](../../reports/checks/20261214T185553277562Z/run.json) and
[G key](../../reports/checks/20261214T185553336344Z/run.json) checks passed.
Repeat with two computers to check real guest latency and switching windows.

**2026-12-14 · Chat and presence.** Join a host, send two lines with **T**,
open inventory during a third and then leave. Check for one named join and
leave, a five-second popup that waits for gameplay, and full history on **T**.
The [overlay](../../addons/player_runtime/server_hud.gd) used to show older
lines while awaiting the guest echo. [Control checks](../../reports/checks/20261214T172046505642Z/run.json)
cover opacity, expiry and focus. [ENet loopback](../../reports/checks/20261214T172100712014Z/run.json)
covers event ordering from the [host](../../addons/addon_game_session/server_chat.gd).
In the [rendered retest](../../reports/checks/20261214T173637015326Z/run.json),
the [passive chat preview](../../reports/checks/20261214T173637015326Z/server_hud.jpg)
shows a synthetic arrival and message below the world panel with no input
field. The test confirmed the mouse stayed captured. Visual review with
two computers is still open.

2026-12-12 · Implemented in `31e8b33c`, with the host input fixture in
`3180b43b`. Desktop player review and two-computer testing are pending.
See the [command guide](../../docs/MULTIPLAYER_HOST_JOIN.md#names-chat-and-server-admins).

The shared driver previously consumed T and F1, and developer panels were
unavailable during shared play. The session menu now gives the active text
field priority. The server associates each message with its admitted sender.
It sends role and display-name changes separately from gameplay updates.
Only the listen owner can grant access. The host checks the actor again for
each inventory or spawn operation. Disconnect clears that player's rights.

![Chat below the world panel](../../reports/checks/20261212T185716716882Z/server_hud.jpg)

The upper left of the 1920 × 1080 read-only Island 1703 host view shows two
synthetic messages. The test typed G and T into chat and checked that the
inventory revision stayed unchanged.

![Username in the server browser](../../reports/checks/20261212T185406863955Z/servers.jpg)

The 1920 × 1080 shipped Servers tab shows three synthetic rows and the username
field beside Refresh. Both previews were inspected. The original annotation
was a placement reference from a different world and viewpoint.
[Capture sources and hashes](images/manifest.json) identify the local originals.

Run `python tools/run_godot_check.py game_session_controls --isolated-render --require "PASS normal Leave" -- --hud-preview`
on the checkout with the pinned fixture. The test opens a private loopback
host. The ENet transport test covers name, message, grant, spawn pose and
revocation across sockets. Separate tests exercise the rendered host and
avatar name binding. These do not prove an entire remote play session.

On two computers, connect with duplicate names, grant the guest by ID,
switch tools, type messages and place a carried object at a distance.
Confirm the visible label matches the roster after rejoining, that the old
role is gone and that no lines follow a player to another server. Capture
both views before closing. The earlier multiplayer protection manifest
must be reconciled with current local data before the full campaign can run.

## Original interaction report

2026-12-12 · Shared gameplay expanded in `d57e1a8f` after the prompt fix in
`aa80fc49`. Live host and client review remains open.

The host reported that right-click placement and R did nothing for some
items despite the displayed prompts. The earlier
[wheel fix](../coop-toolbelt-wheel/README.md) addressed a separate event.

## Cause and change

[The world](../../demo/world.gd) sends gameplay events to the
[session driver](../../addons/player_runtime/player_driver.gd) during co-op.
That driver routes right click and R for shared construction. It previously
returned silently for other selections while the HUD still listed solo controls.
The primary button has an independent route, so its response alone cannot
confirm support for another action.

The [HUD](../../addons/player_runtime/player_hud.gd) and equip message use
session-specific hints. Unassigned right click and R now display feedback
in active play. Leaving restores the solo hints. The initial prompt fix
left the available actions unchanged.

The [shared input driver](../../addons/player_runtime/player_driver.gd)
now routes held gathering, hammer repair, food and reading through the
existing gameplay handlers. A click during the equip animation waits for
the exact item and slot. Changing equipment or leaving cancels the gesture.
The headlamp remains local. The vehicle menu and solo drop paths cannot
take over E or G while shared controls are unavailable.

The [host](../../addons/addon_coop_gameplay/construction_actions.gd)
checks the current player's aim, inventory, collision and support. Carried
models, planted cover and terrain use their existing world owners. An
unchanged terrain stamp refunds the initiating player. Unlocked doors
[animate on both sides](#door-motion-in-shared-play). An old request cannot toggle a door
back after someone else has moved it.

## Reproduce and verify

On each side of a join, scroll to a table, rotate with R, toggle the grid
with H and right-click supported ground. Confirm both players see a single
table and only the owner spends one. Try planting grass and placing soil.
Try E at an unlocked door, then repeat with another player blocking the swing.
Check hammer repair, held gathering and using a field manual immediately
after equipping it. Repeat with the menu open. Leave and check that solo
prompts return.

The [construction checks](../../reports/checks/20261212T181836925777Z/run.json)
passed 74 assertions, including serialized requests and receipts, independent
native inventories, duplicate requests, refund handling and client model and
ground projections. The [rendered input check](../../reports/checks/20261212T181845238122Z/run.json)
passed 38 assertions in an isolated temporary world, including the actual
terrain worker and the reading animation. The test uses an in-process session
binding. No screenshots were taken and visual approval is pending.

The [control](../../reports/checks/20261212T181909619286Z/run.json),
[gathering](../../reports/checks/20261212T181917011667Z/run.json) and
[inventory](../../reports/checks/20261212T181924338217Z/run.json) checks passed
93, 86 and 60 assertions. [G input](../../reports/checks/20261212T181937343953Z/run.json),
[physical drops](../../reports/checks/20261212T181958881033Z/run.json),
[universal drops](../../reports/checks/20261212T182007331359Z/run.json) and
[carried objects](../../reports/checks/20261212T182014290154Z/run.json)
passed 33, 196, 1,273 and 247 checks.

An [early input run](../../reports/checks/20261212T180015512801Z/run.json)
lost the click while raising the manual. The [catalog run](../../reports/checks/20261212T175904614999Z/run.json)
filled its 32 slots before reaching every object. The revised test checks
successive inventories and their exact saved contents. The first
[terrain run](../../reports/checks/20261212T180740702262Z/run.json) exposed
an untyped command array. The [door projection fixture](../../reports/checks/20261212T181348979262Z/run.json)
needed the same collision definition on both owners. These checks passed
after correction. Older logs can be cold-retained beside each run receipt.

The first [script pass](../../reports/project_script_compilation/b637b9782dc9e8a21cdb86af4d277efb3b09e4e4628a20d3e2c02b7bb1a0ce2f/run.json)
had changing inputs. The [stable rerun](../../reports/project_script_compilation/825627ac61ffe5485103749d9974b9e126e318b5f366d9d10b7743b432874bed/run.json)
compiled all 1,927 scripts.

## Earlier prompt-only evidence

The [isolated viewport test](../../tests/toolbelt_cycle.gd)
passed [19 checks](../../reports/checks/20261212T173908004178Z/run.json)
with the actual game scene and session input bindings. It records label
text and inventory state. No screenshots were taken.

[Co-op controls](../../reports/checks/20261212T174230618896Z/run.json)
passed 93 checks and [notices](../../reports/checks/20261212T174224995340Z/run.json)
passed 15. [G input](../../reports/checks/20261212T174116055339Z/run.json),
[physical drops](../../reports/checks/20261212T174141668672Z/run.json) and
[universal drops](../../reports/checks/20261212T174150699491Z/run.json)
passed 33, 196 and 1,273 checks.

## Remaining work

The admitted additive guard preserves all 4,579 expected digests and 17
additional files. Repeat on two physical computers and compare poses, private costs
and refunds through a save, restart and reconnect. Verify crowded doorway
behavior because nearby players share a conservative protection box.
Reinforcement removal and opening are ordered. Compare a simultaneous
attempt with blocked-door behavior during the [shared swing](#door-motion-in-shared-play).

The [shared gameplay follow-up](#shared-gameplay-follow-up) covers the newer
authority paths. Check concurrent use, disconnect, late join and persistence
on two machines before claiming parity.
