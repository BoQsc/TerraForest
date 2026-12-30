# Making a next-generation TerraForest location

Start with the [Places library](../addons/addon_places/README.md) for generation
folders, source checks and Scene workshop access. Its first next-generation
entry links the [Hollow Yew record](../addons/addon_places/next/hollow_yew/place.json)
and [contact trial](../issues/building-expansion/hollow_yew/PLACES.md).

For implementation, start with the [Places authoring pipeline](../addons/addon_places/AUTHORING.md).
Use the same commands to derive a pad for a stock prefab, add a buried
room or compile a reviewed design. The [world recipe](../addons/addon_places/next/hollow_yew/world.json)
and [camera and walking plan](../addons/addon_places/next/hollow_yew/review.json)
live beside the place. Keep art guidance and gameplay acceptance separate.

[Hollow Yew](../issues/building-expansion/hollow_yew/README.md) is the
first worked example in this guide. Its [decision record](../reviews/cemetery/approval.json)
marks the **design** as a next-generation point of interest. The [development decision](../issues/building-expansion/hollow_yew/DEVELOPMENT.md)
enables normal generation for this version. For another building, use
[the review scope command](../addons/addon_places/AUTHORING.md#choose-checks-for-a-building)
to identify the checks specific to its content and any shared systems that changed.

| The masonry bay that started it | The same idea in the approved entrance |
|---|---|
| ![Reference wall with a recessed timber bay](../issues/building-expansion/hollow_yew/images/reference.jpg) | ![Mausoleum with paired bays and open centre](../issues/building-expansion/hollow_yew/images/approved/portal.jpg) |

## 1. Find the part worth keeping

Begin with an existing building at walking distance and at arm's length.
Ask which surfaces feel native to this world, where the repeats become
obvious, what appears weightless, and where the viewer expects to enter.
Record each answer against a particular surface **and its use**.

The research centre taught us that a noisy beige wall still reads as flat
when it has no joints, depth or change in scale. Targeting a serious
late-2000s game look led to physical door reveals, glazing, hardware,
shelves, individual files and readable material changes. A clean modern
pharmaceutical facility can keep dark recesses and worn touch points.
Putting old brick on it changed the architecture. Retain the brief.

The independent Town & Yard review accepted seven finishes. Bottle-green
tile and the lower shopfront treatment were rejected. A later cottage
test produced identical pixels through two different material IDs. The
player disliked both. Keep the cottage unchanged. The fieldstone worked
when dressed edges, a pine recess and a paved threshold gave it a purpose.
That small assembly became the cemetery reference.

## 2. Make one convincing bay in the native system

Use one metre per cell. Draw the outside silhouette, opening, thickness,
overhang and return around the corner before adding objects. Place it in
a dedicated NativeBlockWorld. Use the same block records for mesh,
collision, selection, damage and restoration. Check the joint with a
neighbour removed. A mesh hiding a gap will fail this test.

| Design job | Hollow Yew choice | Check at eye height |
|---|---|---|
| Main mass | Lichen fieldstone, irregular 15–35 cm stones | Recessed mortar reads at distance. No dominant stain repeats down the wall. |
| Load and edges | Coursed limestone surrounds, dark soot stone below beams | Projecting supports cast a narrow line of shadow. The edge turns a corner. |
| Opening | Recessed tarred pine, grille, separate iron-strapped leaves | Timber sits behind stone. A player can see which opening leads inside. |
| Ground | Granite setts, dressed borders | A continuous path passes through the gate and reaches the doorway. |
| Local identity | Lanterns, relief, ironwork, grave markers and niche banks | Small details explain the place even with the lights off. |

Three trial profiles did most of the fine stonework. A sloping sill
(37, 20 cells) sheds water, a chamfered pilaster (38, 16 cells) catches
side light, and a bevelled lintel (512, 32 cells) forms the underside of
openings and the drip course. Give each a convex definition, consistent
mounts across the 24 orientations and a reliable collision hull. Review
the silhouette under raking light. Keep the rest on familiar shapes.
These profile numbers belong to the isolated experiment. They are unsafe
to assign to a stock world. The cemetery never uses appearance 199.

To reconstruct the profiles for review, begin with a unit cube in local
coordinates from 0 to 1. Y is up. Keep the portion satisfying every
condition in the row, then apply the cell rotation. These dimensions also
let an artist make a section drawing without the experimental binaries.

| Profile | Intersect the cube with these half-spaces |
|---|---|
| Sloping sill | Y ≤ 0.25 and Y + 0.125 Z ≤ 0.3125 |
| Pilaster | X ≤ 0.375, Z ≤ 0.5 and X + Z ≤ 0.8125 |
| Lintel | Y ≥ 0.625, Z ≤ 0.5 and Y − Z ≥ 0.25 |

## 3. Extend the material family independently

Start from an observation, such as split granite with tiny infill stones
in gritty lime mortar. Specify the metre scale, size of the largest pieces,
joint width, palette, wear mechanism and intended distance. Generate one
original, face-on, evenly lit albedo at a time. Ask for distinct large
forms, mid-sized material variation and fine grain. Avoid a unique scar,
a light gradient, specular glare or a painted cast shadow. Generate from
text without splicing, tinting or painting over an existing game tile.

The [source archive](../reviews/block_materials/town_and_yard/README.md)
contains the exact [prompts, repeat rectangles and hashes](../reviews/block_materials/town_and_yard/pack.json).
Open its [viewer](../reviews/block_materials/town_and_yard/index.html)
locally. Compare one tile, a 4 × 4 field and the guides. Inspect all four
edges, corners, the spacing between repeated features and the brightness
of neighbouring rows. Apply the recorded crop before resizing. The study
normalizes the crop to 1024², builds mipmaps and projects one repeat per
metre. It uses albedo and native material response. Inspect relief in
light and shade before deciding where extra geometry earns its cost.

Compare the original and candidate on the same real building, first wide
then close, with the same camera, sun, exposure and surrounding objects.
Record the finish name, building, affected faces, hashes and decision.
Keep the [approval list](../reviews/block_materials/town_and_yard/approval.json)
separate from the historical source list. Bind approved finishes by stable
identity. A four-slot study can remap an entire test world, so keep it
isolated from the player catalogue.

## 4. Turn the bay into a route

![The walled graveyard seen from above](../issues/building-expansion/hollow_yew/images/approved/grounds.jpg)

Start with the walk from the gate to the destination and back. In
[churchyard.py](../tools/block_capacity/churchyard.py), `grounds()`,
`chapel()` and `crypt()` share one cell map. Duplicate coordinates fail
immediately. The doorway centre is the local origin. Approach from +Z
and walk toward −Z. The drawing is in metres.

| Part | Local extent or landmark | Design purpose |
|---|---|---|
| Enclosure | X −14 to +14, Z −14 to +17 | A 28 × 31 m wall frames 33 graves. The gate breaks a four-metre path through the front. |
| Entry | Z +18 to 0 | A short apron and a wider forecourt expose the entrance. Four pilasters divide two blind bays and one open doorway. |
| Mausoleum | X −5 to +5, Z −8 to +1 | Two upper tombs flank a flight with solid rails. The raised parapet above the two-metre opening carries the crest. |
| Stairs | Z −1 to −7 | Two metres wide. Six pairs of stair cells give 24 quarter-metre drops to Y −6. Check tread edges, headroom and the turn back up. |
| Crypt | X −10 to +10, Z −24 to −7 | Three archways on each side open to galleries. Leave room around the central tomb to reach the rear memorial. |

The crypt runs ten metres past the rear wall. Reserve the **28 × 42 m**
combined envelope before choosing terrain. Include the approach, excavation
and shoulder beyond that box. Label the upper paving, stair, lower floor
and buried roof separately in section. A roof carrying soil is supposed to
touch it. A stair tread needs air above it. The [terrain experiment](../issues/building-expansion/hollow_yew/TERRAIN.md)
shows exactly what happens when the same rule is applied to both.

### Blend the approach into the existing hill

Start the review at eye level outside the gate, then look straight down.
A good material can hide a cut face from above. Test the actual collision
triangles across and along the approach. At Hollow Yew the original walk
was almost 38° at its steepest point.

In the [private bank study](../issues/building-expansion/hollow_yew/NATIVE.md#entrance-banks)
the broad pad and narrower drive have their own rounded shoulders. Keep
the hard cut for the stone apron under the paving. Beyond that point, blend
the target grade into the actual signed terrain field. Ease into and out of
the transition so that the walk meets the meadow without a ridge. Hollow
Yew needs six metres on this hill. Survey the available room for each site,
including any nearby routes and the cover needed above a cellar.

Use the same local coordinates for grading, weathering and plant placement.
Leave the middle of the approach clear. Gather low plants against the
boundary and scatter the outer groups across the slope. Store local roots,
scale, species and heading in the place package. Resolve surface contact
against the live terrain and exclude blocks, roads and water again after
an edit. Compare both views, traverse the threshold and test a round trip
through the underground rooms with the normal movement motor.

Extend the check out to the road. At Hollow Yew the 1,271 collision rays
around the gate missed a steep drop 27 m farther along the route. The
player got stuck trying to climb from the street. Another 315
rays across the last four metres of path width exposed a 53° face.
The revised survey follows the road normal, matches a supporting earth
bed to its paved segment, and stops grading before the paving. Check
the actual street columns above and below the road, including junctions.
Keep the site bounds independent of the verge so that a path cannot
enlarge a building's collision or repair area. Test the direct walk and
both sides with the same capsule and without jumping.

Only clear wild understory in the worn part of the track. Use the same
site-local route as the terrain material. Leave the rock layer, player
plantings and map roads intact, and check the route from the street,
the gate and a view high enough to include both. See the [side-by-side
views](../issues/building-expansion/hollow_yew/entrance.html#district)
and the [shared comparison tool](../addons/addon_places/AUTHORING.md#compare-actual-game-captures).

## 5. Build objects that explain the place

Keep load-bearing masonry, arches and paving in the cell map. Give objects
with their own silhouette or behaviour a versioned identity. The
[model source](../tests/cemetery_review.gd) builds mesh surfaces once per
kind, locks each NativeStaticBatch identity, configures bounds and streaming,
and submits the 103 transforms with the prefab in one NativePrefabPlacement
transaction. The [decision record](../reviews/cemetery/approval.json)
lists all 16 kinds and counts. Keep placement deterministic. The grave
rows use seed 1862 for controlled variation in type, angle, scale and spacing.

Study a door up close. The leaf, straps, rivets and pull ring occupy
different depths. A lantern has a frame around the luminous part. A tomb
has a stepped base and a separate lid. Make the smallest features readable
when lit from the side. Reserve bounds for opening leaves and footings
before adding adjacent props. The reviewed leaves and gates are static.
Interaction and damage still require production objects.

## 6. Review, diagnose and preserve

| First pass | Approved pass |
|---|---|
| ![Early central aisle](../issues/building-expansion/hollow_yew/images/first/nave.jpg) | ![Approved central aisle](../issues/building-expansion/hollow_yew/images/approved/nave.jpg) |
| ![Early descent](../issues/building-expansion/hollow_yew/images/first/descent.jpg) | ![Approved descent](../issues/building-expansion/hollow_yew/images/approved/descent.jpg) |

Keep the approach, façade, overview, descent, central aisle and a side
room for every revision. Compare framing changes explicitly. Mist and glare
hid the early carving. The second pass corrected beam orientation, closed
the gap under the coping and lit the stairs. The third stopped the sconces
casting enlarged silhouettes onto their own piers. Preserve the
[three passes](../issues/building-expansion/hollow_yew/gallery.html)
alongside failed checks. The review woodland is a flat stage. It cannot
establish terrain fit.

Verify the source archive from the TerraForest directory with
`py -3 -B tools/block_capacity/verify_cemetery.py`. This read-only check
regenerates the layout in memory. In an isolated native check, confirm all
chunks and model batches publish, probe floor and body clearance and
round-trip the block and object records. Hollow Yew used 5,340 block samples
at 356 positions. Split queries at 4,096. Inspect failed coordinates. A
pier obstructed the original route around the tomb even though a centreline
check looked fine.

## 7. Decide what can ship

For the next location, record its name, visual reference, approved and
rejected applications, metre plan, stable asset identities, six comparison
views, source hashes and interaction assumptions. Name an owner for each
remaining contact, traversal or performance issue. Keep the approval tied
to an exact revision. Set world eligibility only after the following checks.

- **Terrain.** Survey full extents, slopes, entrances, buried volumes and
  surrounding transitions before edits. Apply the [contact contract](TERRAIN_BUILDING_CONTRACT.md).
  Reject out-of-budget sites. Verify the surface from above and inside.
- **Gameplay.** Exercise both directions with the real character, doors,
  navigation, destruction, repair, streaming and restoration. Check older
  buildings and saves with the actual shipping readers.
- **Cost.** Repeat an unchanged baseline twice. Compare deterministic
  operations, CPU, GPU, allocation counts, peak memory and downstream work
  on populated routes under the [frame policy](FRAME_HEADROOM.md). Keep
  unqualified runtime experiments local.
- **Reachability.** Trace the normal world browser through generation,
  publication and fresh-process reopening, including addon switches and
  Last World. Inspect the integrated place under the
  [world standard](WORLD_BUILDING_STANDARD.md). Keep the original
  player worlds intact.
