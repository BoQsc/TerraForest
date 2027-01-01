# Bracken House

**Next generation · Original starting house brief**

The [four-storey house](README.md) is the current implementation.
The original brief below describes the earlier two-storey idea and the
intended first day. See [first entry](README.md#first-entry) for the implemented choices.

## The morning to keep

You wake upstairs in a big bedroom. A stripe of sun falls across worn
floorboards and the pale rectangle where a rug used to be. Beyond the
window are pine branches, a chopping block and an almost empty woodshed.
It looks like a lovely day. It takes a moment to notice that someone
dragged furniture across the cellar entrance.

The house should feel old, dry and a little dusty. Somebody cared for it.
Keep the kitchen table scrubbed, the porch rail worn smooth and one pair
of muddy boots by the back door. Let the player imagine spending the night
here. The unease comes from wondering why the last person left.

The first day is open. Scavenge a little food, investigate the basement,
chop wood, make a fire in the cold hearth or follow the path to the main
road. The road is close enough to walk to easily but hard to see until you
pass the trees. The house should still feel like a home when you come back.

## A house you learn by walking through it

Try a **12 × 10 m** two-storey timber house with a partial cellar, a steep
gable, a short covered front porch and a lower roof over the rear wood store.
Use weathered pine over a fieldstone base. Keep honey-coloured boards under
the eaves and a dark brick chimney just off centre. The chimney is the same
landmark upstairs, beside the fire and above the trees on the way home.

| Space | What you notice | Where it leads |
| --- | --- | --- |
| Upstairs, back right | The biggest bedroom, about 6 × 5 m, with two windows, a bed, a rug mark and a dresser. Wake beside the bed looking into the sunny work yard. | The side door opens onto a landing. The chimney hides the top of the stairs. |
| Upper landing | A bathroom, spare bedroom and small writing nook give the house depth. A worn runner bends around the chimney. Light catches the stair rail. | Turn towards the front, then left on the plan. Descend along the left wall towards a bright rear window. No key, jump or mandatory room search. |
| Ground floor | The stairs finish by the back hall. See the table through the kitchen door and the fireplace across the sitting room. | Go around the chimney to the front porch, or through the kitchen and mudroom to the woodpile. The rooms reconnect, so searching never requires retracing the entire house. |
| Cellar | A low shelf pushed across half the stair mouth, a loose board and two parallel drag marks. A narrow window lights a bench below. | Leave a full standing gap on the other side. Descend to one workroom and a shallow storage recess. The tool is visible from the bottom step. Return by the same stairs. |

Keep the hearth and cellar near each other so the scratches invite a closer
look while the player considers the cold fireplace. Leave the actual way
out unlocked. Plan an explicitly peaceful encounter sheet for the house.
Outside threats can still arrive through ordinary world systems.

## Two sides of the clearing

* **Back yard.** Frame the chopping block in the bedroom window and keep it
  visible from the mudroom. Leave a small patch of sun there. Put a few
  harvestable trees off to one side so the first cut needn't expose the road.
* **Front porch.** Show the first stretch of worn earth disappearing behind
  a bank of ferns and young trees. Start with the road about 35–45 m from
  the porch. Offset overlapping groves and low thickets on both sides.
  Leave the path and its shoulders clear. Use a gentle bend and a second
  screen of trunks to break the sightline. The last few trees should reveal
  the road in both directions. Check the view from upstairs too.
* **On the way back.** A stone gatepost and a break in the bracken mark the
  path. The chimney appears first, then the porch. Keep a continuous
  [required trail](../../AUTHORING.md#connect-the-entrance-to-a-road)
  to the real road edge. If the current trail cannot make the bend, adjust
  the trees and house approach and check the sightline again.

## What the first day gives you

Aim for **one hatchet, one small meal and a reason to go outside**.

* **Kitchen.** One portion of dried berries in the fridge and one loaf of
  trail bread in the bread bin. Leave the other shelves mostly bare. Until
  the [fridge](../../../structures/packs/homestead_05/README.md) can store
  food, test the same two portions in one real kitchen container. Never
  count decorative food as loot or stock both versions.
* **Cellar.** One hatchet on the bench, useful for cutting wood and defence.
  No firearm or ammunition. The [standard kit](../../../player_runtime/item_catalog.gd)
  already grants a hatchet and gameplay can grant construction stock. A
  sparse survival start would move that hatchet downstairs and omit the
  bulk supplies for that start only. Leave existing loadouts and saves alone.
  Check access empty-handed and avoid a shared-tool bottleneck in co-op.
* **Hearth.** An empty wood basket and the chopping block outside suggest
  the first task. The [current fireplace](../../../structures/packs/homestead_07/README.md)
  has decorative logs. A fire you can build, fuel and relight is a gameplay
  goal. A static hearth can establish the room layout only.

Aim for a bright morning with deep shade under the trees. Faded finishes,
clean patches where things once stood and a darker stairwell should carry
the mood even without airborne dust. Save drifting motes, a floorboard
creak, soft wind in the canopy and the sound of the fire for a later pass.
Do not force the time or weather on a returning player.

## First walkthrough in Places

1. Use the [block kit](../../kits/README.md) for a single native prefab.
   Put the front door on local +Z, centre the threshold at X = 0 and keep
   the ground walk at Y = 0. Fit the main flight, chimney and cellar stair
   together first. Check the [covered room](../../AUTHORING.md#add-a-room-below-an-ordinary-building)
   for headroom, roof support and terrain entering the stairwell.
2. Check the bed view, landing turn, both exits, the cellar round trip,
   the first glimpse of the road and the return from the verge. Walk it
   without markers or a tool in every rotation. Inspect the canopy from
   above and from eye height. The porch should be easy to find on a second
   trip even if the player took the kitchen route first.
3. Keep the existing introduction available. The [current selector](../../../world_runtime/introduction_spawn.gd)
   checks exact C1 geometry and a trader within 200 m. A future starting
   Place needs its own verified wake position, facing and exit route. Prove
   safe arrival, access to the trader and a fallback if the lot cannot fit.
   Check a single wake, ordinary reload, shared loot and return with the
   house still changed. Do not select this house as a start on visual approval alone.

Original concept from the TerraForest maintainer's forest house brief,
developed with Codex. CC0-1.0 for the original design notes.
