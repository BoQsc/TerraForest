# Storage, toolbelt and held torch

## Storage controls and torch flame, 2 January 2027

Source change on top of `8930bcf5`. Packaged and two-computer review
remain open. The player reported losing the belt when inspecting props
and seeing an unlit wooden torch in Survivor.

Open a chest, storage prop or defeated zombie with E. The backpack still
contains slots 10–31. Its 22 buttons and the separate ten-key belt point
to the same native inventory. The other grid follows the container's own
capacity, including old high slots until the player empties them.

| Action | Result |
| --- | --- |
| R or Take All | Fill compatible backpack stacks and empty backpack slots. Leave overflow in the container and the belt untouched. |
| Shift-click a container stack | Move all of it to a matching backpack stack or a free backpack slot. A full pack leaves the stack in place. |
| Shift-click a carried stack | Store it in the open container. |
| Right-click, then click a destination | Move half. For example, 39 coins leave 20 at the source. Escape cancels. |
| Drag or Shift-drag | Move the stack or half of it to a chosen slot. |
| E, Escape or Tab | Close storage and return control to the player. |

The old screen borrowed the inventory input lock. That hid the gameplay
belt on the addon HUD. The shared storage view now draws its own interactive
belt and equipped item. The container is on the left, the backpack is
on the right and Take All replaces the amount controls. The native
container transaction still owns every move. A right-click split holds a
preview until the destination accepts it. The player can also split in
the ordinary Tab inventory.

Survivor attached the wooden mesh but left the animated flame and its light
on the inactive Original rig. The [view host](../../addons/player_runtime/player_view.gd)
now moves that effect to the held mesh at its crown, extinguishes it on a
slot switch and returns it before releasing the rig. The existing sound
observer follows that same source.

The first trial restored the effect but left the flame above the frame.
The [right-hand carry](../../addons/addon_character_calibration/anatomy/hatchet.gd)
now holds the torch farther forward and lower. The test projects all four
corners of the animated flame into the viewport after the hand settles.

### Reproduction and rejected trial

The images below use the isolated gameplay renderer at 1920 × 1080 in a
temporary seed-1703 world. The fixture selects the wooden torch on the
ordinary belt, then opens a native store with a test picker and 39 coins.
This tests the shared screen independently of aiming at a particular prop.

| Before | First flame trial |
| --- | --- |
| ![Survivor carrying unlit wood](images/torch-before.jpg) | ![Only the base of the fire fits at the top](images/torch-clipped.jpg) |

![Previous storage view without an interactive belt](images/storage-before.jpg)

The old view could leave a passive bar below the dialog on Classic.
The reported addon HUD hid it entirely. The main regression was the
absence of usable belt slots in the dialog in either case.

The initial `backpack_storage` check failed on the missing belt, Shift-click
and right-click. The initial `drop_key_standard` check failed on the missing
flame and the missing combined layout. Local receipts in `reports/checks/`
are `20270102T110602305378Z` and `20270102T110633532609Z` respectively.
The clipped trial (`20270102T112143347152Z`) passed the initial node
visibility checks and failed visual inspection.

### Take All

![Storage on the left, backpack on the right and Take All above the belt](images/storage-take-all.jpg)

The button uses one host request in shared play. The same rule in solo
and on the host tries compatible stacks before empty cells and keeps
looking after a blocked item. Exact quantities remain available to scripted
callers. The player panel omits the amount controls and health.

The storage probe passed 70 checks (`20270102T131309491906Z`), including
filling the last space in a stack and retaining the rest. The shared
container probe passed 42 checks (`20270102T131346468018Z`), including
replay and reach rejection. Recheck with two computers after reconnect.
The [capture](images/manifest.json) passed 52 gameplay checks. With the
torch lit, two 24-frame samples averaged 5.72 and 6.09 ms GPU time and
1.56 and 1.79 ms CPU submission, with about 1,166 draw calls in each.

### Original source captures and measurements before Take All

![Storage with backpack, numbered toolbelt, status and transfer controls](images/storage-after.jpg)

![The flame and embers are visible above the held torch](images/torch-after.jpg)

[Image origins and hashes](images/manifest.json) identify each run.
The isolated `drop_key_standard` capture (`20270102T113804332415Z`)
passed 52 checks. It also checked that switching away shuts off the lamp
and that dropping and recovering a rifle still equips it without scrolling.

Run from TerraForest with the protected runner.

```powershell
py -3 -B tools/run_godot_check.py backpack_storage --headless -- --measure-storage
py -3 -B tools/run_godot_check.py drop_key_standard --isolated-render --timeout 180 -- --gameplay-construction
py -3 -B tools/run_godot_check.py coop_containers --headless
```

The storage fixture (`20270102T114032682331Z`) passed 65 checks. It
refreshes the same 22 backpack cells and eight container cells, now with
ten additional belt cells. After four warmups, two batches of 100 refreshes
took 18.80 and 20.85 ms, down from 33.76 and 25.32 ms. Neither version
retained additional objects or bytes during those batches. The process
static memory peak rose from 84.46 to 86.40 MB with the new controls.

The capture alternates the same held mesh with its existing effects off
and on. Each sample averages 24 frames after eight warmups. These are
whole-viewport timings on a laptop RTX 4050. Terrain continued streaming,
so the differences include scene noise.

| Screen | Fire | GPU ms | CPU submission ms | Draw calls |
| --- | --- | --- | --- | --- |
| Gameplay | Off | 6.00 / 5.33 | 1.33 / 1.48 | 1010 / 1036 |
| Gameplay | On | 6.15 / 6.22 | 1.82 / 1.59 | 1081 / 1085 |
| Storage | Off | 5.25 / 4.86 | 1.52 / 1.60 | 1131 / 1126 |
| Storage | On | 5.77 / 6.16 | 1.93 / 1.41 | 1175 / 1175 |

The extra work is visible while holding a lit torch. The reused effect
contains one shadowed light, one flame, 16 embers and eight smoke wisps.
The final capture peaked at 3.60 GB private commit and 1.49 GB dedicated
GPU memory. The initial unlit capture peaked at 3.58 GB and 1.49 GB.

The host-side `coop_containers` test includes a guest quick take, duplicate
delivery, a denied split after losing reach and a successful split after
reopening. Packaged play on two computers still needs the prop targeting,
reconnect, audio and view-switch checks listed in the
[foundation status](../../docs/WORLD_FOUNDATION_STATUS.md#inspecting-storage-with-a-held-torch-2-january-2027).

## Original backpack separation, 26 October 2026

- Updated: 2026-10-26. Status: implemented; scoped checks, player review pending.
- User requirement: inventory panels must not show items occupying toolbelt slots.
- Cause: normal Tab inventory already used slots 10–31, but the shared chest/corpse
  player grid rendered all 32 native player slots.

## Correction

- Container player panels show 22 backpack slots, labeled YOUR BACKPACK; the belt
  remains its own bar. Refresh cannot reveal the ten excluded cells again.
- Selection/drag preserve actual native indices 10–31, not display indices 0–21.
  Hidden belt cells are not valid backpack selection/drop targets.
- No deletion, item-type filtering, capacity reduction or save-format change.
  Separate stacks of the same item can legitimately occupy backpack and belt.
- Container contents still start at slot zero and respect their own capacity;
  legacy high-slot contents stay visible/retrievable before compacting again.

## Evidence / checks

[Before: corpse inventory repeats the belt](../world-interaction-hints/images/corpse-open.png).
That historical capture is retained in its original issue; later captures are
different temporary runs, not a saved-world replay.

![Corpse storage showing only the player's backpack](images/corpse-backpack-only.png)

Packaged temporary-world fixture, seed 1703, 1920x1080. Belt items remain in their
own bar; none are duplicated in the 22-cell player panel. Corpse targeting uses
the existing test identity picker, not a new skinned-corpse test.
[Image provenance](images/manifest.json); [qualification](qualification.json).

- `backpack_storage`: first/last slots, same-type stacks, hidden-cell guards,
  unchanged inventory on open, exact deposits/drags, belt preservation and legacy
  overflow rendering/retrieval.
- `container_capacity`, `container_drag`, `player_inventory`: native capacity,
  transfer and persistence contracts stay unchanged.
- `container_e_toggle`: actual temporary-world chest/corpse UI, 22-slot visibility
  and returning to gameplay. No new corpse targeting/death qualification implied.
- Focused source and packaged checks pass. The broader source
  `inventory_presentation` reports 32/33 passes; its old eleven-recipe assertion
  conflicts with the concurrent torch recipe addition. That unrelated fixture
  and torch files are not edited by this change. Failure/logs are retained.

Return if another inventory panel duplicates belt slots or a transfer targets the
wrong native cell. Compare inventory snapshots before/after, including belt cells
0–9. Player saves must stay intact; latest visual review remains open.
After torch recipe integration, update that older fixture's recipe-count contract
and rerun its complete UI suite; it is not counted as a passing qualification.

## Torch integration follow-up, 2026-10-26

The previously failing recipe-count fixture now compares with the declared
recipe catalog. The complete gameplay inventory UI passes 33/33; its earlier
32/33 run remains historical evidence. An initial rerun without gameplay mode
is also retained as a wrong-mode diagnostic, not a gameplay regression.
[Final UI log](../../docs/evidence/wooden_torch/inventory_ui.log) and
[qualification](../../docs/evidence/wooden_torch/qualification.json).
This closes the fixture follow-up above; player visual review remains open.
