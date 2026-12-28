# Scene workshop proof addon

The optional [Places library](../addon_places/README.md) adds a generation
browser to this workshop. Choose **Places…** to open a structural copy or
inspect a reference and its remaining requirements.

Open ESC > Authoring, choose a prefab/POI and press Open, or open a resident world
selection. Plain cottage, furnished cottage and the structural mine entrance use
their existing complete catalog definitions. Orbit with middle drag, zoom with
the wheel, and select/edit blocks and attached models. Move, quarter-turn, copy,
erase and undo/redo share one native compound history. Originals stay intact.

Name and Save variant, then Place saved variant through the ordinary building
catalog and placement rules. Switching/closing a dirty document offers Save,
Keep draft, Discard and Cancel. Saving the world retains the draft; disabling
and re-enabling the addon restores its document and creates a fresh owned view.

The existing furnished-cottage paid recipe exceeds the inventory's unchanged
cost-row limit (M02-B02); use the normal free-build mode for that source. Plain
cottage and mine placement support the ordinary paid path. Live actors,
inventories inside objects, cave/road terrain authoring and a full world editor
remain outside this milestone. See `docs/BUILDING_WORKSHOP_MILESTONE.md` for the
bounded proof and known failures. All new original code is 0BSD; this addon
bundles no new third-party content or generated world.
