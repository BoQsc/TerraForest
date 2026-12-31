# 05 · Proposed construction palette for the modern research centre

**Decision for review.** Concept B is selected. Start with three block profiles, a replaceable sunshade, new commercial glazing and a furnished reception bay. Quality at player height determines what carries over. The first drawings propose a new appearance for the entire entrance, including the small details people see through the glass.

This is an art and construction proposal. The [first Godot study](README.md#godot-entrance-and-reception) tests the entrance proportions and furniture at player height. No new shape, texture, asset, gameplay system or default is approved here.

## Standard for the wider building overhaul

User direction, 28 December 2026. A building prototype must run through
TerraForest construction. Author its structure with native block records
and catalog shapes. Register furnishings, glazing, trim, rails and doors
as TerraForest objects with appropriate collision. Bind material trials
through the block texture selector and object material pipeline. Preserve
the other selectable sets and keep the saved structural material costs
independent of the artwork. Use native placement, local edits and exact
restoration to check the design before presenting it. Show the previous
version and the new native views alongside the original concept.

The earlier standalone Godot scenes B1–B3 are historical art references.
They do not qualify as construction prototypes or as evidence that a
design works in the game. Keep them for comparison only.

The user wants the research centre to improve the wider game palette. Treat every existing visual as a comparison candidate. Replace poor models, textures and material responses, even where an object with the correct name exists. Keep proven functionality such as working hinges, construction costs and local damage where it fits. Check new geometry against collision and interaction bounds separately.

Design the improved parts for their next use too. Try the glazed lobby in a shopfront, the office furniture in a police station, the canopy at a clinic and the screen on a school. Keep distinct old asset identities and saved edits available. Roll replacements into future designs after review.

## What already exists

The [current research centre](../../addons/structures/prefabs/city_research_r1.tres) uses five of the [36 shapes](../../addons/structures/shape_catalog.gd). Its 2,757 cells comprise 1,524 cubes, 1,079 top plates, 132 thin panels, 16 stairs and six posts. Its 86 attachments are 50 wooden windows, nine wooden doors, 15 tables, six shelves, three chairs and three chests. The concrete finish covers 2,090 cells, including hidden and interior cells.

The base catalog includes [wood-framed glass windows](../../addons/structures/window_catalog.gd), [hinged doors](../../addons/structures/object_catalog.gd), [guardrails and stair rails](../../addons/structures/guardrail_catalog.gd), [wooden ladders](../../addons/structures/ladder_catalog.gd) and [11 object packs](../../addons/structures/packs) containing 110 entries. The gaps below refer to built-in assets. Optional player mods were outside this review.

## Building form comes first

Place a two-storey office wing beside a taller laboratory wing. Set the glazed entrance back between them. Continue the upper floor across a service lane to a separate receiving bay. Keep the entrance, bridge and receiving bay distinguishable at street distance with every wall shown in the same neutral finish. Avoid repeating the original single rectangular volume with a different skin.

| Role | Current reference | Proposed treatment |
|---|---|---|
| Walls, stepped flat roofs and bridge deck | Cubes, slabs, top plates, thin panels, stairs | Build from separate cells. Preserve a clear route underneath and a walkable route over the lane. |
| Entrance supports | Compare the existing 500 mm square post and 1 m diameter round column | **Slim round column** · 250 mm diameter × 1 m, centred and stackable. Finish the base and head only at the ends of the run. Useful for covered walks, shops, stations and balcony supports. |
| Roof and canopy edges | [Thin panel and frame corner](../../addons/structures/native/modular_shapes.hpp) are 125 mm thick. The frame corner's upright extends a full metre. | **Straight fascia** · a 125 mm bottom-seated deck with a raised outside strip 125 mm deep, reaching 250 mm total height. Maintain the same underside as a thin panel. Use a fine folded edge and a shadow line at the rim. |
| Outside turns | Existing coping sits on a parapet. The canopy needs a deck beneath the turn. | **Fascia corner** · the same section turns through 90° inside one cell. The two short lips meet in a single corner. Also test straight and corner pieces at a balcony and a shop awning. |
| Office shade fins | One projecting fin per grid cell cannot match five closely spaced blades. | A separate 1 m wide × 1 m high **wall screen** with five vertical blades, rear brackets and a small stand-off. Place sections on a solid pier. Check [wall support](../../addons/structures/wall_object_placement.gd), anchors, local removal and repeated joins. |
| Window walls and bridge corners | The current 2 × 2 m wooden window establishes a precedent for glass attachments. | Author new narrow graphite frames, recessed panes and return edges. Avoid doubling mullion thickness at joints. Test a 90° turn and paired hinged doors. |

A shape is one independently removable grid cell. A narrow part still owns its full grid address. Keep the bridge, entrance, multi-storey window wall and roof screen as assemblies. The initial standalone 125 × 500 mm fin is deferred until a separate use warrants it. The wall screen can be damaged or removed one section at a time.

### Entrance scale study

The illustration is a target for proportions. Use this dimensioned layout for the first physical trial. It resolves the inconsistent stair and furniture positions in the two concept images by placing reception to the left on entry and maintaining a clear path to the stair on the right.

* **6 m wide × 3 m deep canopy.** The top of the supports and underside of the deck meet at 6 m. Use a 6 × 3 grid with the front two corners, four straight front pieces, two straight pieces on each side and eight plain inner panels. These 18 cells sit above 12 separate column cells. A [top plate](../../addons/structures/native/block_shapes.hpp) occupies the upper 250 mm of a cell. Directly above these supports it would leave a 750 mm gap.
* **Supports.** Centre the posts 500 mm from the front and sides. At 5 m centre spacing the 1 m round, 500 mm square and 250 mm round sections leave 4 m, 4.5 m and 4.75 m between faces respectively. The central two-leaf doorway remains 2 m wide and 2 m high with an independent lintel. Keep the paving level with the threshold.
* **Sunshade.** Start with 50 mm wide blades projecting 250 mm, centred at 100, 300, 500, 700 and 900 mm across a metre. This gives 150 mm gaps and 75 mm side margins. A blade in each structural cell would require five cells. Keep mounting rails behind the blades and align vertically stacked sections.
* **Scope of checks.** An arithmetic layout check found 30 distinct cell addresses with no overlaps and verified the blade spacing and post clearances. The extra shapes would fit the available bit space, but the [native allowlist](../../addons/structures/native/block_word.hpp) ends at 36. No new IDs have been assigned. Lighting and viewport cost have been examined in isolation. Physical contact, actual mounting, collision and gameplay cost remain untested.

## Surface shortlist

The selected reception is a modern pharmaceutical facility. The user
clarified after [B5](README.md#native-finishes-b5) that TerraForest's
existing finishes establish the standard for detail and character.
The brick walls were an assistant suggestion, outside the selected
design. Use the concept's surface types and judge their texture under
the same lighting at gameplay distance. The [B6 trial](README.md#pharmaceutical-reception-b6)
uses grey panels, mineral resin, blue-grey cladding and a laminate door.

| Proposed block finish | Appearance and scale | Other uses |
|---|---|---|
| Blue-grey folded metal | Low-contrast vertical seams at half-metre spacing. Fine painted grain, slight wear at folds. Carry seam phase across floors. | Factory, warehouses, police garage |
| Warm ivory fibre cement | Calm mineral surface, fine one-metre panel joints, no heavy speckles or repeated stain. Keep plinth weathering local. | Clinic, school, apartments |
| Graphite powder coat | Quiet, near-solid, fine-grained paint. Let actual edges and recesses form the dark lines. Match the metal window frames. | Rails, canopies, shopfronts, balcony edges |
| Light grey seamless resin | Low sheen with fine aggregate. No printed tile grid. Check the existing top-plate joint effect before judging the floor. | Clinic, service rooms, commercial interiors |

**Object materials.** Use clear glass with a restrained cool reflection, a frosted privacy variant, satin stainless steel, warm white laminate and a small safety-yellow accent. Share these across products. Keep roller-door ribs, grille slots, carton artwork and labels on their objects. Avoid baking lighting, dirt bands or unit numbers into repeating wall textures.

**Additional finish trials.** Use a matte membrane on visible flat roofs and a washable warm-white surface inside. The lobby floor should have a soft reflection and a few local scuffs. The cladding should show fine joints and slight wear at sill edges, with moisture marks confined to ground contact. Test the metal, roughness and reflection response as well as colour. Existing cells have one appearance, so choosing a different finish for the reverse face needs a separate solution.

**Compatibility.** The [palette](../../addons/structures/construction_palette.gd) separates brick, wood, concrete and metal costs from surface appearance. Preserve both older sets and all eight existing appearances. The [cell word](../../addons/structures/native/block_word.hpp) already uses all eight styled finish values. The [renderer](../../addons/structures/native/block_world.cpp) loads exactly eight layers. Additional selectable block finishes need a backward-compatible design, including saved worlds, construction selection, rotation and replication. Never silently remap an old value. Glass belongs on the window model, outside that opaque array.

## Objects grouped by where they earn their place

**Review before keeping.** Compare rails, clocks, paper props, bins, crates, seating and storage against the new work under the same lighting. Replace anything that reads as oversized, flat, domestic or toy-like in context. Preserve distinct styles for other buildings. A new office chair can coexist with the original household chair.

**Reception comes first.** Build a counter from straight and lowered end sections, with a worktop return, recessed kick plate and replaceable front panels. Add a task chair, monitor and keyboard, desk phone, document tray, linked waiting seats, square planter, slatted blinds and a privacy band on internal glass. Detail the stair and landing with slim railings and clean end joints. Test recessed downlights and suspended strips separately. The current [pack registry](../../addons/structures/pack_registry.gd) supports floor and wall mounting, so ceiling mounts need their own placement check.

| Family | Proposed additions | Where else they work |
|---|---|---|
| Commercial openings | Graphite-framed 1 × 2 m fixed glass bay and 1 × 1 m upper pane. One 1 × 2 m glazed hinged leaf, mirrored in pairs. A steel personnel leaf can reuse the hinge behaviour. | Shops, clinic, school, police station, apartments |
| Commercial rooms | One-metre cabinet and counter sections, monitor with keyboard, adjustable blinds, a linear light fitting, a small wall sign with replaceable face. Distinguish a visible fitting from an active light. | Reception desks, classrooms, offices, retail |
| Roof and services | Repeatable louvre panel, roof plant cabinet, round duct straight and elbow, stack end, metal access ladder. Use existing rails where the span fits. | Factory, warehouse, medical centre, apartments |
| Receiving | Protective bollard, pallet and sectional shutter with guides. Prototype an open bay first. The current door contract supports hinges. A moving shutter requires its own collision and persistence checks. | Garages, loading docks, workshops |
| Clinical and technical rooms | Smooth worktop on shared cabinet bases, inset stainless sink, mobile metal trolley, glass-front equipment fridge, compact benchtop microscope. | Clinic, science classroom, veterinary or inspection room |
| Pharmaceutical identity | **Three distinctive objects** — a tray of amber medicine bottles and cartons, a small enclosed tablet inspection unit with a viewing window, and a wall-mounted display of labelled sample packs. Use fictional graphics. | Primarily the research centre. A tray or display can also dress a pharmacy or clinic. |

Use the same service parts to make different roof arrangements. Do not scatter vents or ducts that visibly terminate in empty air. Keep the public lobby uncluttered. Place blinds at different heights and put equipment behind selected windows so that neighbouring bays have different silhouettes. Let the bridge read as a passage. Keep boxes and bollards clear of the service route.

## Smallest useful review

1. **One corner, one entrance.** Compare existing posts and panels with the proposed slim column, edge and return. Include a sunshade section, the two glass bay sizes, a pair of 2 m personnel leaves and the reception counter. Inspect the corner, mullion widths, underside, thresholds and daylight from inside.
2. **One furnished window.** Put a cabinet, worktop, monitor, glass-front fridge and medicine tray behind a clear bay. Compare with an office bay using the same frame and a blind. Decide whether the rooms read differently before commissioning additional equipment.
3. **One service view.** Build a short bridge over a clear lane, a louvred roof screen, a duct turn and a receiving entrance. Check the vehicle envelope and the pedestrian approach. Reuse those components in a warehouse facade to test their value elsewhere.
4. **Only then expand the inventory.** Review textures individually and in 3 × 3 repeats, at arm’s length, across a street and across chunk boundaries. Test rain streaks and wear for repetition. Compare with the [existing views](current.html). Keep new raster work and lineage under the [material standard](../../docs/BUILDING_MATERIAL_STANDARD.md).

Before adoption, check local removal, picking, damage, door movement, support, walking, save restoration and the populated lot. Measure actual block baking, transparent glass overdraw, draw calls, CPU and GPU time, allocations and peak memory against repeated unchanged controls. No moving machinery, access-control or laboratory simulation is implied by these visual proposals.
