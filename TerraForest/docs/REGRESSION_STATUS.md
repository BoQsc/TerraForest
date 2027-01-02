# Experience audit, 31 December 2026

**Release remains blocked.** The initial multiplayer presentation check
failed three times before the correction below. The [registry](experience_registry.json) at
`84a7d257` covers 32
workflows across four roles, with 15 automated workflows and 17 requiring
broader evidence. They use 17 protected probe variants and links to
specialist checks. This is a starting inventory. Unmapped systems and
untested contexts still need review.

Run `py -3 -B tools/check_experience.py --status` from TerraForest for
current results. See the [contract](EXPERIENCE_CONTRACT.md) for staging,
replacement and review rules. Receipt IDs below refer to
`reports/checks/<UTC>/run.json`. These local results used a shared checkout
with other work in progress. Repeat against the candidate before relying on
them. No screenshots, saved player worlds or builds were requested for this audit.

## Findings by role

| Role | Verified scope | Failure or missing evidence |
|---|---|---|
| Player | Survivor flight, walking again, live view switch, G drop, text focus, belt input, survival snapshots and provider selection | Actual save, shutdown, restart and playable Last World with the same body, belt, drops and controls. Combat, world browser and map need current integrated checks. |
| Developer | Short tap changes belt, tilde F preserves motion, World tools reflects flight and developer searches accept input | Two older tests use obsolete input expectations. Escape, exact grants, spawning and full workspace recovery need replay. |
| Admin | Local owner grant and revocation, refusal of direct grants and spawns, guarded travel, no solo flight even with admin privileges | Independent guest and restart policy, reset permissions and persistence across a real reconnect need qualification. |
| Multiplayer | Synthetic discovery, chat privacy, local host lifecycle, inventory, gathering, replication, resync and the local Survivor session replay | Severe admission, impaired return and two computers remain open. Remote visuals and listening still need review with real peers. |

### Reproduced defects and obsolete checks

- **Flight, fixed for the reproduced case.** The Original-only guard
  introduced in `8cc709fd` rejected flight after the new Survivor became
  the default. The [failed test](../reports/checks/20261231T074853587750Z/run.json)
  preceded `59c2e1d2`. The [35-check replay](../reports/checks/20261231T083548963231Z/run.json)
  covers actual climb, gravity, release, cancellation, live switches and a
  developer pose in memory. See the [flight issue](../issues/player-action-hover/README.md).
  Saved pose in memory does not qualify a full process restart.
- **Toolbelt fixture, corrected.** [Three of 109 assertions failed](../reports/checks/20261231T082540027520Z/run.json).
  A fresh calibration player now starts as Survivor. The old fixture
  expected inactive H01 equipment and switched to an already selected
  model. [112 assertions passed](../reports/checks/20261231T082831189410Z/run.json)
  after testing one real Survivor swing, switching through the Player menu
  and retaining H01 attack denial and both grip checks. No gameplay change
  was needed for this correction.
- **Remote Survivor, reproduced and corrected locally.** [First full run](../reports/checks/20261231T082719058785Z/run.json)
  and [repeat](../reports/checks/20261231T083156725994Z/run.json) produced
  the same six diagnostics. [Explicit Original](../reports/checks/20261231T084214395210Z/run.json)
  passed 257 checks on the same pinned fixture, including the torch,
  visible reload and both camera exits. The two variants now count toward
  one promise. The registered comparison repeated the
  [default failure](../reports/checks/20261231T084528205089Z/run.json) and
  [257 Original passes](../reports/checks/20261231T084713568997Z/run.json).
  Both fixtures remained unchanged. A concurrent player-view edit made
  the latter evidence stale for the working tree. After restoring the
  held torch, exposing the mounted firearm clock and handing off the
  camera during prediction, [Survivor](../reports/checks/20261231T092151387952Z/run.json)
  and [explicit Original](../reports/checks/20261231T092503533399Z/run.json)
  each passed all 257 checks in the same order. A second pair on the
  updated library set also passed [257 Survivor](../reports/checks/20261231T092546871245Z/run.json)
  and [257 Original](../reports/checks/20261231T093054045930Z/run.json)
  checks. The duplicate roster connection and missing
  disconnection went away once the remote walk test reached cleanup.
  See [reproduction and return criteria](../issues/coop-item-input/README.md#survivor-regression-31-december-2026).
- **Missing multiplayer flight coverage, added.** G and F9 alone could
  never exercise the current gesture. The [focused run](../reports/checks/20261231T083034112352Z/run.json)
  passed 119 checks including both roles, wheel arming, tap, tilde F,
  direct menu denial, grants, revocation and host travel. The independent
  full session still fails. A native rebuild subsequently made that
  focused receipt stale for the gate.
- **Older UI tests, open.** [player_ui](../tests/player_ui.gd) reads the
  retired `session_menu.fly_button`. It and [unified_tools](../tests/unified_tools.gd)
  expect a hold to enter development. The current [wheel](../tests/player_action_hover.gd)
  preserves gameplay on Fly. The button belongs to `tool_workspace`.
  [Legacy controller help](../demo/controller.gd) still advertises G for
  flight. The active session hides that help. Replay the full tool and
  storage sequences with bounded capture ownership before updating those
  fixtures. Preserve G as the gameplay drop key.

## Scope of the evidence

The initial scan read 9,711 retained runner receipts, found 1,290 records
across 64 of 93 candidate driver names and identified six historical
failures as the latest completed attempts. The narrower registered
`--history` scan after replay covered 62 driver variants, with 47 last
completed passes, 7 failures including the reproduced session problem
and 8 without completed receipts. These are counts of retained local
attempts across revisions, modes and flags. They are unsuitable as
candidate pass rates. A missing receipt is an evidence gap.

The eight without completed runner receipts were `coop_containers`,
`coop_save_recovery`, `developer_shapes`, `game_session_addons`,
`game_session_identity`, `game_session_restart`, `player_progression_world`
and `regional_vehicle_travel`. Some use specialist multiprocess harnesses.
Check those records before inferring that a feature was never exercised.

| Protected checks | Dated evidence |
|---|---|
| Provider resolution and Last World marker | [Selection](../reports/checks/20261231T081922340314Z/run.json) |
| Typing and survival | [41 focus checks](../reports/checks/20261231T082252398654Z/run.json), [31 survival checks](../reports/checks/20261231T082430970108Z/run.json) |
| Drop chain | [33 G checks](../reports/checks/20261231T083431400242Z/run.json), [198 physical checks](../reports/checks/20261231T083525452817Z/run.json), [1,287 catalog checks](../reports/checks/20261231T075511026320Z/run.json) |
| Roles, chat, shared inventory and harvesting | [179 controls](../reports/checks/20261231T083230584177Z/run.json), [60 inventory](../reports/checks/20261231T083412650725Z/run.json), [123 harvesting](../reports/checks/20261231T083343021929Z/run.json) |
| Movement, acknowledgements and server listing | [Replication](../reports/checks/20261231T082048681762Z/run.json), [resync](../reports/checks/20261231T082117444162Z/run.json), [loopback directory](../reports/checks/20261231T082130432751Z/run.json) |

## Historical failures awaiting controlled replay

These cases include legacy fixtures or larger integrated runs. The audit
used temporary or read-only probes with logs only. Reconcile prerequisites
and output ownership before replay. Preserve the old result and record a
current pass, a confirmed product defect or a corrected obsolete assertion.

| Driver | Last completed failure | First thing to verify |
|---|---|---|
| developer_tools | [4 Nov](../reports/checks/20261104T172428736070Z/run.json) | Escape input ownership, exact grant quantity and zombie spawn identity |
| player_hud_smoke | [26 Oct](../reports/checks/20261026T073016143720Z/run.json) | Tool switching after edits, palette visibility and number keys in menus |
| world_attack | [27 Oct](../reports/checks/20261027T103155093038Z/run.json) | Whether the natural ground-cover fixture is available |
| world_browser | [9 Nov](../reports/checks/20261109T215310595350Z/run.json) | Preview profile and generator identity for coast and no-ocean worlds |
| world_map | [25 Oct](../reports/checks/20261025T075052190484Z/run.json) | Authored widths, street records and the empty-array access |
| player_survival_world | [3 Nov](../reports/checks/20261103T173837293760Z/run.json) | No useful diagnostic in the receipt. Reconstruct the run before attributing a cause. |

The [M07 checkpoint](COOP_GAMEPLAY_MILESTONE.md) separately records severe
admission and the impaired 384 m return, shared gameplay and Save sequence
as unresolved. Repeat the original scenarios with unchanged deadlines,
then complete [PC01–PC12 on two computers](COOP_TWO_COMPUTER_VALIDATION.md).
Local host checks cannot close these requirements.

## Multiplayer coverage follow-up, 2 January 2027

The earlier audit is historical. Check the [current registry](experience_registry.json)
with `py -3 -B tools/check_experience.py --status`. The
[commit checks](EXPERIENCE_CONTRACT.md#multiplayer-coverage) now report
runtime paths missing required multiplayer tests even when another role
already covers them. Before this change, the Bracken woodland and Forest
Air revisions selected no multiplayer contract. To repeat the mapping audit
from before the audio change, run
`py -3 -B tools/check_experience.py --base d89e5d34^ --plan --json`.
The plan measures selection only.

- Bracken House admission uses the installed start marker and a controlled
  support surface. Tree replay uses separate native owners, the journal,
  collision and save state. Verify the furnished start and harvesting during
  a live join in the [Places review](../issues/places-library/BRACKEN_HOUSE_DEVELOPMENT.md).
- Bulk layouts remain [solo developer actions](PLAYER_CREATIVITY.md).
  Check all placement modes and joining mid-operation. Shared Zombie A
  knockdowns use the [synchronized directional fall](ZOMBIE_A_WORLD.md).
  The host and guest do not replicate the solo joint simulation.
- The [trader review](../issues/trader-counter/README.md) retains the failed
  independent host mining feedback check. Simulated trades and fare checks
  cannot close that run. Verify buying, riding, cancellation, rejoining and
  returning to solo with independent peers.
- The [Survivor peer run](../reports/coop_gameplay/s05_hud_scene/20270102T102638Z/run.json)
  reached the shared chest and the guest's first swing. The host refused
  the Survivor pickaxe cue as an unavailable authored action. The client
  also checked the inactive Original tool view. The protected inventory
  and game inputs held, but other checkout files changed. Keep this failure
  distinct from the earlier Original mining sound failure. The [local
  display check](../reports/checks/20270102T100542627961Z/run.json) covers
  walking, crouching, tools, placement and swing replay for both characters.
- Local transport, admission and world publication checks supplement the
  [M07 requirements](COOP_GAMEPLAY_MILESTONE.md). The impaired route, full
  save recovery, visual and listening reviews and physical devices still
  need their own evidence.
