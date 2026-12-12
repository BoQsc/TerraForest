# Held books and generic item colors

Updated 2026-12-12 · Improved in `7cbc37ff` · Player review pending.

The player reported white books and cubes. To check the same path, equip a
building material, select a field manual, alternate the manual with food and
a journal, then equip furniture. Repeat with first-person shadows on and off.
No image of the white item itself was supplied. The annotated HUD reference
shows the intended chat placement.

## Changes and checks

The manual and journal already have vertex colors. The first-person depth
helper registered the original surface count and overrides once. Reusing the
attachment for a different mesh could leave the previous surface material
active. The helper now refreshes every surface at the swap, preserving vertex
colors, textures and the initial sort offset. Materials, resources and clothing
reuse existing models where available. Other generic items use a faceted
holder with the catalog icon where one exists. The selected hand animation,
physical drop sizes and saved item data are unchanged.

The carried-object check `reports/checks/20261212T185356466629Z` passed 257
assertions, including ten consecutive mesh and protected material swaps.
`20261212T184219371254Z` missed a manual-use transaction on the slow equip
path. A queued click now follows the actual equip clip and cancels on an
item, slot, revision or session change. `20261212T185254353610Z` passed all
38 toolbelt checks, including successful reading and cancellation.

## Remaining review

Compare the reported items in the same camera and light on both clients.
Record item IDs for any remaining white surfaces, including whether the item
was held, previewed, placed or dropped. These checks cover material selection
and book use. They do not establish the appearance of every add-on item or
provide original models for all furniture. The earlier
[hand animation review](../generic-item-hand-pose/README.md) remains separate.
