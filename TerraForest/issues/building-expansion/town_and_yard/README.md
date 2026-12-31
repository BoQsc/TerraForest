# Town & Yard

[Furnished building comparisons](BUILDINGS.md) show the eight candidates
as reviewed. [Visual decision](../../../reviews/block_materials/town_and_yard/approval.json)
records seven approvals and the rejection of the bottle-green tile and its
application to the general store. Retain the stock brick and the comparison
history. No replacement has been chosen.

- [Seven-finish game integration](INTEGRATION.md) is verified locally on
  2026-12-28. The evidence below describes the earlier source comparison.
- The user requested an independent game-wide expansion after earlier work
  diverged from the gritty TerraForest surfaces or reused them. Visual
  approval covers 01–04 and 06–08. Building assignments stay unchanged.
- [Source pack](../../../reviews/block_materials/town_and_yard/README.md) and
  [prompts, hashes, CC0 terms and repeat regions](../../../reviews/block_materials/town_and_yard/pack.json)
  are independent of E2, base textures and building studies. The groups are
  explicit, transient choices for a dedicated native block world.

## Images

Forty in-memory native blocks, no seed or saved world. Same viewpoint and light
across each row. Godot 4.7.2 Forward+, 1920 × 1080, 4x MSAA and SSAO. The angled
view uses steeper light to show horizontal and vertical faces. The other views
are orthographic. [Source paths and hashes](images/manifest.json) refer to the
pinned receipts. Retain the failed assertion and successful repeat together.

| Camera | Stock TerraForest control | Yard candidate | Town candidate |
|---|---|---|
| Corner and return | ![stock angle](../../../reports/checks/20261228T135943388532Z/stock_angle.jpg) | ![yard angle](../../../reports/checks/20261228T135943388532Z/yard_angle.jpg) | ![town angle](../../../reports/checks/20261228T135943388532Z/town_angle.jpg) |
| Front | ![stock overview](../../../reports/checks/20261228T135722179084Z/stock_overview.jpg) | ![yard overview](../../../reports/checks/20261228T135722179084Z/yard_overview.jpg) | ![town overview](../../../reports/checks/20261228T135722179084Z/town_overview.jpg) |
| Wall close-up | ![stock wall](../../../reports/checks/20261228T135722179084Z/stock_wall.jpg) | ![yard wall](../../../reports/checks/20261228T135722179084Z/yard_wall.jpg) | ![town wall](../../../reports/checks/20261228T135722179084Z/town_wall.jpg) |
| Ground close-up | ![stock ground](../../../reports/checks/20261228T135722179084Z/stock_ground.jpg) | ![yard ground](../../../reports/checks/20261228T135722179084Z/yard_ground.jpg) | ![town ground](../../../reports/checks/20261228T135722179084Z/town_ground.jpg) |

## Reproduction and evidence

Run from TerraForest under the [approved storage limits](../../../docs/DEVELOPMENT_RETENTION.md#town--yard-block-expansion)
only when there is headroom. The fixture uses no real world. Both existing
receipts confirmed private desktop isolation.

```powershell
py -3 -B tools/run_godot_check.py town_and_yard --isolated-render --timeout 120 --require "TOWN_YARD checks=" -- --pack-review
py -3 -B tools/run_godot_check.py town_and_yard --isolated-render --timeout 120 --require "TOWN_YARD checks=" -- --pack-verify
```

[First capture](../../../reports/checks/20261228T135722179084Z/review.json) failed four comparisons of the
entire collision statistics dictionary, even with no texture changes. The engine
increments collision ticks while the camera samples frames.
[Verification](../../../reports/checks/20261228T135943388532Z/review.json) passed 107 checks. The corrected test
compares all stats immediately across each switch, and collision geometry,
builds and retirements across the frame samples independently of tick timing.
All nine repeated uncompressed frame hashes match the first run. Six collision
pieces, six published bakes and the cell snapshot remained identical. Texture
array readbacks matched every input and mip. Stock restored byte for byte.

## Cost and remaining work

The [fixture](../../../tests/town_and_yard.gd) collects 32 measured samples after
36 warm-up frames for each camera. Each view matched its control for draws and
primitives. Medians over 128 frames per group, in milliseconds, were

| Set | Viewport CPU | GPU | One synchronous activation | Texture bytes |
|---|---:|---:|---:|---:|
| Unchanged A | 0.222 | 2.087 | already loaded | 281361920 |
| Unchanged B | 0.266 | 3.471 | already loaded | 281361920 |
| Yard | 0.242 | 3.747 | 535.6 | 303742464 |
| Town | 0.219 | 1.662 | 414.9 | 303742464 |

The native cache keeps the original resident. The additional active array
cost 22,380,544 texture bytes. Buffer usage was 27,850,564 bytes throughout.
Process static peak increased from 151,980,667 to 171,781,821 bytes, including
readback and JPEG work. One extra live object remained with a custom set.
No net object growth within sample windows. Transient allocations are unmeasured.
GPU timing is noisy. Keep this isolated pending cost qualification.

Watch fieldstone and linoleum repeats across long surfaces. The subsequent
integration uses the reviewed 512 px building layers. Revisit 1024 px only
with a matched resolution comparison. See [remaining validation](INTEGRATION.md)
for the cost and traversal checks. No building adoption or automatic activation
is part of this source pack.
