# Hollow Yew

**Next-generation POI · Cemetery and crypt · `place.next.hollow_yew`**

The third visual design is approved. The [gameplay review](../../../../issues/building-expansion/hollow_yew/NATIVE.md#the-complete-entrance-including-the-road) is separate. The [ordinary browser checks](../../../../issues/building-expansion/hollow_yew/PLAY.md) have also created and reopened a default island with the site in a private profile. [Development admission](admission.json) enables placement on suitable ground in new worlds. The installed Inhabited Island on seed 1703 places the gate at (975, 48, 978). See [scope and remaining timing concerns](../../../../issues/building-expansion/hollow_yew/DEVELOPMENT.md).

[Approved art and blockwork](../../../../issues/building-expansion/hollow_yew/gallery.html) · [In-game entrance comparison](../../../../issues/building-expansion/hollow_yew/entrance.html) · [Create another Place](../../AUTHORING.md)

The [encounter sheet](encounters.json) covers the cemetery walks, two seated
residents in the chapel, and both sleeping and awake residents below ground.
See the [encounter review](../../../../issues/places-library/ENCOUNTERS.md) for seed variation,
clearance and the boundary between new and existing saves.

## Which file to change

| Question | Source |
| --- | --- |
| What did the player approve? | [Design record](place.json), [original blocks](../../../../reviews/cemetery/hollow_yew.tres) and [approval](../../../../reviews/cemetery/approval.json). Keep these as historical inputs. |
| Where do the lot and raised ground end? | [World recipe](world.json) defines the pad, approach, cuts, roof ownership and local marker. |
| What are the objects and lights? | [World recipe](world.json) names the 16 prop types, appearance layers, light offsets, collision owners and durability. [Mesh pack](props.res) supplies the geometry. |
| Where does vegetation grow? | [Local planting script](planting.gd) designs the beds. [Planting resource](planting.res) stores candidates. Terrain, roads, water and occupied space decide which survive. |
| Where do the paths appear? | [Ground finish](ground.gdshaderinc) shades the topsoil. Native grading owns the actual surface used by collision. |
| How can we reproduce a particular view or walk? | [Review recipe](review.json) holds seven cameras and the route in local coordinates. The shared [checks](../../tools/site_review.gd) rotate the route with the building and sample the ground. |

The authoring command compiles `site.tres`, `site.gd`, `fixtures.gd`,
`landscape.gd` and the [shared index](../../runtime/world_index.gd).
Do not edit these generated files. Use the existing commands from the
TerraForest directory.

```powershell
$places = "addons/addon_places/tools/author.py"
py -3 -B $places show place.next.hollow_yew
py -3 -B $places check
py -3 -B $places scope place.next.hollow_yew
py -3 -B $places status place.next.hollow_yew --recipe island --seed 1703
py -3 -B $places survey place.next.hollow_yew --recipe island --preview
py -3 -B $places play place.next.hollow_yew --config installed --preview
```

These commands read existing inputs and outline the checks. See
[the installed results](../../../../issues/building-expansion/hollow_yew/PLAY.md#installed-development-world)
for the ordinary island walk. The earlier [stock fixtures](../../AUTHORING.md#review-with-the-game-systems)
and [expedition](../../../../issues/building-expansion/hollow_yew/NATIVE.md#reproduce-the-bank-review)
describe the optional historical adapter.

For frame pacing, [read the two-way road checks](../../AUTHORING.md#check-gameplay-timings-from-the-same-command).
The [field record](../../../../issues/building-expansion/hollow_yew/NATIVE.md#gameplay-cost-on-the-road)
keeps the timing results separate from the visual approval and collision checks.

## Lessons for another site

Place the entrance on local +Z, then survey from the interior to the actual
road. The first gate test passed while a steep face still blocked the road.
Check the centre and the edges. Keep the street and the building's collision
bounds separate. Grade the bank before drawing the track or planting it.

An ordinary new Place starts with a workshop `building.tres`. A basement can
use [stock roof coordinates](../../AUTHORING.md#add-a-room-below-an-ordinary-building).
Hollow Yew's immutable design and one-time compact conversion belong to
this site. They are unnecessary for a new building made with stock shapes.
