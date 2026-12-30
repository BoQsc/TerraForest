# Hollow Yew development admission

On 30 December 2026 the maintainer authorized **Hollow Yew revision 4**
with the specific tested Places implementation `e85fc67d2ea778938cb6`
for normal development worlds. The authorization covers installation
and version control with unresolved timing concerns documented. It applies
only to this implementation and site. No future performance exception,
release approval or blanket approval of other designs follows.

## What was checked

* The [approved art](README.md) and [entrance review](NATIVE.md) cover the
  block-built cemetery, buried galleries, landscaping and street access.
* The [three paired island generations](PLAY.md#seed-1703-generation-with-the-expanded-reader)
  kept the ordinary sites and added one marker, 1,960 blocks and 103 props.
* [Interaction and reload](PLAY.md#reopening-an-edited-island) cover four
  movable leaves, a repair and a removed lantern. [Legacy restoration](PLAY.md#reopening-an-older-expedition)
  recovered the original 136 collections without inserting a cemetery.
* The [timing record](PLAY.md#wider-sites-and-shared-lighting) includes
  a slower pad pair. The building stage improved in every island comparison.
  Total CPU time and grading were mixed. [Road clock coverage](PLAY.md#gameplay-clock-qualification)
  exceeded the permitted spread on the control. There is no matched GPU result.
  Keep these open for a future change to the affected systems. No timing
  measurements were discarded or reclassified as passing.

## Use in a world

Normal generation can place the site on eligible ground in a newly
generated region. Island seed 1703, terrain generator 38, is the reference
case. The entrance is at (975, 48, 978). The planner may decline another
region if occupied lots, slopes or the grading limits prevent a fit.
Existing worlds keep their saved layout. A world written with the three
new detail shapes requires a reader that supports those shapes.

The authoring browser controls access to the editor. Its selection does
not add or remove a site from an existing save. The original design
approval remains a historical record. The separate admission in the
Place folder binds the normal-generation decision to the candidate hash.

## Installed checks

[All five checks](PLAY.md#installed-development-world) passed. The ordinary
island preview agreed with the playable world, Last World preserved the site
with the editor on and off, and a fresh process restored all four opened
leaves after the walk. The protected runner used one private island.
Player visual review and packaged distribution are separate follow-ups.
Use [the scope command](../../../addons/addon_places/AUTHORING.md#choose-checks-for-a-building)
to separate new content from changes to the common reader.
