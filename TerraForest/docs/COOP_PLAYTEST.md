# Solo and shared playtest checks

Start with the same revision on both computers. Use [the launch and
diagnostic guide](MULTIPLAYER_HOST_JOIN.md#checking-a-playtest) if the
server browser warns about a mismatch. A matching core check is a useful
first check. Admission still verifies the actual gameplay contracts.

## Matched build on December 15

The final local runs used commit `f8dba78f` for both game processes and the
test scripts. The launcher verified 581 files. Its [build check](../reports/checks/20261215T031907047410Z/run.json)
and [server browser check](../reports/checks/20261215T032035873756Z/run.json)
passed. The temporary view excluded the uncommitted performance experiments.
All five runs passed the process, input file, working file and save checks.

| Network run | Host / guest assertions | Guest dig, longest prediction interval | Longest physics frame gap during dig |
| --- | ---: | ---: | ---: |
| [40 ms](../reports/coop_gameplay/s06_listen_shore_good/20261215T032241Z/run.json) | 48 / 93 | 84 ms | 43 ms |
| [100 ms](../reports/coop_gameplay/s06_listen_shore_distant/20261215T031151Z/run.json) | 48 / 93 | 63 ms | 46 ms |
| [200 ms with 2% loss](../reports/coop_gameplay/s06_listen_shore_poor/20261215T031609Z/run.json) | 48 / 93 | 205 ms | 46 ms |
| [Unstable](../reports/coop_gameplay/s06_listen_shore_unstable/20261215T032653Z/run.json) | 48 / 98 | 155 ms | 40 ms |

No sample recorded a frame with movement input disabled. Each guest used
the server map to navigate to the trader, sent a private report, dug at
the shoreline and observed the host break a boulder. The unstable run
recovered after the 2.7 second upload interruption with the same player
and private inventory, equipment and progression.

The [save and restart run](../reports/coop_gameplay/s06_warm_rejoin/20261215T033112Z/run.json)
passed 41 host checks on each launch and 198 then 108 guest checks. A fresh
guest process recovered the same profile and exact inventory without a
starter refill. The second join received 1,630,112 bytes compared with
14,964,650 on the first join. The intermittent prediction pauses observed
on earlier snapshots remain open for repeat testing on two computers.

## What to compare

For each action, try it in solo play, as the person hosting an ordinary
saved game, then as the person who joined through Servers. After a
successful action compare both screens. Check the saved state after
rejoining. Use a disposable test slot for destructive checks.

| Action | Expected result and limits | Local evidence to run |
| --- | --- | --- |
| Dig twice beside water, hold to gather, then walk | Both players see the same surface and collision. Further swings resume on the confirmed view. Walking and looking stay responsive during publication. | Guest shoreline and host boulder replay |
| Drop with G and collect with E, then change slots | One item moves with its wear. Menus and typing suppress G. The other player keeps their items. | Live replay, drop checks and shared controls |
| Use an installed survey tool | One observation uses the local world query. Changing slot or session cancels the gesture. Inventory changes still require the host. | Shared controls with a read-only test provider |
| Place blocks, use storage, craft and equip | The host applies costs once and replicates world changes. Equipment and inventory are private to the acting profile. Editing shared building designs still needs permission. | Profile restart and shared controls |
| Tap E by a vehicle, hold E and cancel, then pick up and place a Ranger | Tapping still enters. Empty, stopped Rangers keep wear. An old request or an occupied car must not grant another item. A late guest must not see the removed car. | Shared controls with a guest actor, guest replica and stale requests |
| Open M and choose the trader, then follow a party marker | The map can open while movement continues. A reachable merchant uses shared stock and personal payment. | Guest map and merchant controls. Review marker readability together. |
| Board a trader ride and start a quest | Only the booking player boards the trader car. Regular vehicles have separate seats. Party job activation and rewards follow eligibility. | Shared controls. Repeat the trip together on the actual island. |
| Leave and rejoin, then save, quit and restart the host | Rejoin the same profile. Check items, progress, published edits and collisions. Re-form the party after host restart. Activate jobs before quitting because pending reservations are temporary. | Warm rejoin with two host and guest processes in succession |

The one-customer taxi and temporary party reservations are existing rules.
Changing either would require a decision about fares, unclaimed jobs,
disconnects and who may resume a reservation. Vehicle updates
use the existing bounded spawn replay. If it fills up, a new placement
is refused before consuming the item.

## Repeating the guest checks

From the project directory select the verified protection receipt for the
current saves with `TF_COOP_PROTECTION_PATH`. For this checkout the receipt
used for the matched build is `reports/coop_gameplay/s00_protection_reconciliation/20261215T031010Z/protection.archive.json`.
It includes the original 4,603 files and two additional settings files
from the original-size drop test. If the inventory has changed, verify it
before proceeding. Never restore an older save just to make a check pass.
Keep other edits and builds out of the run. The runner compares protected
files, source inputs and local changes before and after each epoch.
Use a verified Git object for both processes, including when a different
local experiment has changed a native library.

```powershell
$env:TF_COOP_PROTECTION_PATH = (Resolve-Path 'reports/coop_gameplay/s00_protection_reconciliation/20261215T031010Z/protection.archive.json').Path
$tree = git rev-parse HEAD
foreach ($link in 'good','distant','poor','unstable') {
    python -B tools/run_coop_session.py --runtime-tree $tree --live-replay --fault-phase gameplay --fault-profile $link
    if ($LASTEXITCODE) { throw "Guest replay failed on $link" }
}
python -B tools/run_coop_session.py --runtime-tree $tree --profile-restart --warm-rejoin
```

| Link | Added round-trip delay | Other impairment |
| --- | ---: | --- |
| good | 40 ms | None |
| distant | 100 ms | None |
| poor | 200 ms | 2% independent loss |
| unstable | 100 ms | Up to 20 ms jitter each way, 1% loss, bursts, 2% duplicates and a 2.7 second guest upload interruption |

The UDP link starts after the guest joins. The unstable run checks that
the guest can move again on a fresh world view with the same identity
and unchanged private items. A complete reconnect is tested separately
by the restart scenario. A pass requires successful processes, exercised
packet counters and file preservation. [Two-computer validation](COOP_TWO_COMPUTER_VALIDATION.md) is still needed
for discovery over the Internet, the initial download, real disconnects,
human input timing and visual review.

## Next session with Clyoan

1. Check the server entry before joining. Once inside, compare `version`
   in F1 and form a party.
2. Have the guest dig at the lake while the host walks nearby. Swap roles.
   Check the hole from both sides, then walk through it. Try a door,
   chest, the trader button on M, a vehicle and a second dig.
3. If anything gets stuck, use `report <what happened>` in F1 as soon
   as the game responds. The host can read it with
   `python -B tools/read_server_chat.py --reports`. If the link drops,
   preserve the guest log too.
4. Rejoin once before shutdown and once after a normal host save and quit.
   Compare each inventory, tool wear, a changed block and quest progress.
   Check for a duplicate or missing vehicle.

## Earlier checks and diagnosis

Changes `b5458ecd` and `039d90ab` cover build comparison, private reports,
gap logging, vehicle actions and survey input. The first vehicle test failed
because it required the optional fleet. The default single-car case then
passed. A later test used a brick after placement-only materials stopped
appearing in hands. The probe now uses a held book. The rendered
[shared controls](../reports/checks/20261215T013136009896Z/run.json)
passed 246 checks including replica removal, stale requests, inventory
ownership and wear. [The later run](../reports/checks/20261215T020408986583Z/run.json)
passed after integration. The RAM monitor gave a warning. These are
functional tests, with no frame rate or memory improvement claimed.

The [co-op controls](../reports/checks/20261215T015637776545Z/run.json)
passed 179 assertions. The [directory test](../reports/checks/20261215T014603268599Z/run.json)
and all three drop checks passed, covering [all items](../reports/checks/20261215T015107082310Z/run.json),
[physical pickups](../reports/checks/20261215T015119058396Z/run.json) and
[G input](../reports/checks/20261215T015128304616Z/run.json).
Run `python -B -m unittest test_read_server_chat test_check_coop_gameplay`
from `tools` for the private reader and impairment assertions.

The [unstable replay](../reports/coop_gameplay/s06_listen_shore_unstable/20261215T015253Z/run.json)
on `6a83431f` passed 48 host and 98 guest assertions. The link shaped
8,778 packets. It dropped 317, duplicated 168 and blocked 242 during the
upload interruption. Guest input remained available in the drop, dig and
boulder samples. The dig's longest prediction interval was 58 ms. The
private report reached the host once and stayed out of chat.

Earlier runs remain excluded. The initial shoreline run tried to read a
building oracle outside its scenario. That test setup was corrected.
Other attempts timed out waiting for the runtime, detected concurrent
edits or exceeded the 32 MiB view limit when an edited hand-mount file
would have required linking its whole asset directory. No budget or
protection check was relaxed. Diagnostic tree `0a5473c9` uses the game
from `6a83431f` plus the local hand-position number for item 229 only.

The [100 ms attempt](../reports/coop_gameplay/s06_listen_shore_distant/20261215T015709Z/run.json)
and [200 ms attempt](../reports/coop_gameplay/s06_listen_shore_poor/20261215T021530Z/run.json)
passed the host and guest assertions but failed file-preservation checks
during other edits. Protected saves stayed unchanged. With 2% loss the
longest guest prediction interval during digging was 695 ms. The physics
frame gap was 43 ms and no frame disabled movement input. The prediction
pause can still be noticeable. Check it again with timestamped view and
input traces under loss. Do not treat the one-second test limit as a
smoothness target.

### Completed reruns

The three remaining links passed on diagnostic tree `0a5473c9`. Each
passed 48 host and 93 guest assertions including the private report,
mapping the trader and checking the published shore surface and collision.
All protection checks passed. The values below come from the guest's
`GUEST_INPUT` shoreline sample. Each recorded zero frames with movement
input disabled. An enabled input control can still wait for prediction.

| Replay | Packets shaped | Longest interval between prediction steps | Longest physics frame gap |
| --- | ---: | ---: | ---: |
| [40 ms](../reports/coop_gameplay/s06_listen_shore_good/20261215T030426Z/run.json) | 9,309 | 82 ms | 42 ms |
| [100 ms](../reports/coop_gameplay/s06_listen_shore_distant/20261215T025927Z/run.json) | 9,199 | 523 ms | 41 ms |
| [200 ms, 2% loss](../reports/coop_gameplay/s06_listen_shore_poor/20261215T024523Z/run.json) | 6,996 | 81 ms | 47 ms |
| [Unstable](../reports/coop_gameplay/s06_listen_shore_unstable/20261215T015253Z/run.json) | 8,778 | 58 ms | 46 ms |

The [restart test](../reports/coop_gameplay/s06_warm_rejoin/20261215T023413Z/run.json)
on the diagnostic tree passed 41 host checks in each process, 184 checks
on the first guest and 108 on the returning guest. The second connection
used the same world and a new authority epoch. It received 1,630,028 bytes
compared with 15,116,985 on the cold join. The saved profile and exact
inventory returned without a starter refill. The [rendered control rerun](../reports/checks/20261215T024823242226Z/run.json)
after the road integration passed all 246 checks with a RAM warning.

### Remaining checks

Record per-view input, baseline and installation times during repeat digs.
The 523 ms pause with no injected loss makes loss alone an insufficient
explanation. Recheck the intended playtest revision on both machines.
Check a fresh public join, a real disconnect and reconnect, the booking
player's refund, parked vehicles after a late join and the first
post-restart dig on two computers. UI legibility and the experience over
Clyoan's Internet connection require player review.
