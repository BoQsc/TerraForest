# Pale toolbelt icons

**Improved, pending visual review** · 2026-12-14

The player reported that the survival belt looked as if a sheet of
glass covered the tools. The earlier treatment in `1f1a11fc` lifted
every color and mixed cream into partially transparent edges. This
obscured dark wood and metal, especially on the pickaxe.

## Images

Both unedited captures use the same starting view in a temporary seed
1703 forest, Godot 4.7.2 Forward+ at 1920 × 1080 with default HUD scale.
The local minimap trial and the staged 9 / 36 counter are present in
both. Minor scene animation differences are unrelated to the toolbelt.

![Earlier toolbelt with pale handles and metal](images/before.jpg)

[Reported appearance](../../reports/checks/20261214T111405851161Z/run.json)
with the old icon shader, immediately before the toolbelt commit.

![Toolbelt with original wood and steel colors and a small cast shadow](images/after.jpg)

[Revised source](../../reports/checks/20261214T112943903870Z/run.json)
based on `1f1a11fc`. A warmer lining gives dark items contrast and each
icon casts a small shadow down and right. Only the backing receives wear.
See the [image provenance](images/manifest.json).

## Changes and verification

The [belt](../../addons/addon_player_hud/toolbelt.gd) draws the inventory
texture over its shadow with no color adjustment or cream outline.
The [rendered test](../../tests/toolbelt_cycle.gd) compares it with plain
copies over black and white. Opaque samples must match the source, and
antialiased edges must fall within the two possible extremes per channel.
The key labels, counts and wear bars are outside the sample.

All [70 checks](../../reports/checks/20261214T112914903856Z/run.json)
passed. The five starter items contributed 2,100 sampled pixels including
872 opaque pixels. The maximum channel error outside the expected range
was zero. The [first test](../../reports/checks/20261214T112715874229Z/run.json)
exposed an invalid size reference during extraction of the icon bounds.
After that correction, the [opaque-only check](../../reports/checks/20261214T112811645065Z/run.json)
sampled just eight fully opaque pixels on the narrow pickaxe and missed
its antialiased edge. The current test also checks those edge colors.

## Reproduce and remaining review

Enable `addon.player_hud` in Esc → Addons. Select the pickaxe, switch to
the hammer and open the backpack to compare the original items. Repeat
the source check with
`py -3 -B tools/run_godot_check.py toolbelt_cycle --isolated-render --require "failures=0"`.

The previous white overlay was rejected. Confirm the revised balance
with the player. Before broader acceptance, inspect other display scales
and translucent addon icons for edge artifacts and legibility.
