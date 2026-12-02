<!-- SPDX-License-Identifier: CC0-1.0 -->
# Complex prefab paid recipe exceeds the inventory row limit

- Status: M03 scoped correction complete in the implementation commit containing this record.
- Updated: 2026-12-02. Original M02 reproduction remains below; current paid proof is identified separately.
- User review: Not reviewed. Engineering reproduction only.
- Symptom: Paid placement of the original furnished cottage reports an inventory change even with enough materials.

## M03 paid correction — 2026-12-02

Native cost compilation now sums repeated block/model recipe rows within the
existing 32 distinct material and count limits. Invalid and insufficient recipes
have accurate feedback; rejected placement still uses the existing atomic refund.
The ordinary workshop saved unchanged copies of the original plain cottage,
474-block / 23-model furnished cottage and mine entrance, then placed all three
in four rotations through ordinary **paid** construction. All 55 checks passed,
including exact complete geometry/models, bounded recipes and exact material
debits. See `reports/building_addon/s02_paid_world/20261202T114235Z/run.json`.
The prior failed proof attempts remain retained; their test selection omitted the
normal active prefab and was corrected through Save variant / Place saved variant.

![Original controls after ordinary paid placement](../../.build/building_addon/s02_paid_world/20261202T114235Z/building_addon_world_paid-controls/outputs/original_paid_controls.webp)

Engineering context: one existing owned mutable fixture; elevated clear test
positions exercise paid transactions without grading terrain fit or building
quality. All personal saves remain unchanged. The M02 historical free-build
workaround is replaced by the paid expectation; historical M02 evidence stays
intact. Full M03 qualification and user visual/usability approval are separate.

## Original M02 evidence

![Existing furnished-cottage source in the normal authoring menu](../../.build/workshop_variant/s07_final/20261201T060633Z/workshop_variant_input/outputs/workshop_input/furnished.webp)

Context only: read-only Island_1703_b743c970, seed 1703, Godot 4.7.2 Windows,
M02 candidate, ordinary session Authoring page. This view identifies the original
474-block / 23-model source; it does not display or prove the paid-placement
failure. Source/hash and capture ownership are in [the image manifest](images/manifest.json).
Existing project assets retain their licenses; no image or asset was imported.

## Changes and verification

The original combined recipe expands beyond 64 values / 32 item-count rows.
`NativePlayerInventory.can_afford` refuses it as `invalid_costs`; the existing
coordinator presents that as an inventory change. M02 does not change the source,
recipe builder, inventory limit or this feedback. The original-source assertion
and ordinary placement proof are retained under
`reports/workshop_variant/s05_s06_integration/20261130T221112Z/` (adjacent archive
manifests retain exact details). M02 checks all four furnished rotations through
the ordinary free-build toggle; plain cottage and mine use the paid path.

## Remaining / resume here

The M03 bounded recipe/feedback repair is complete: original and extended recipes, exact paid debit, limits and rejected-transaction preservation pass. Human visual/usability acceptance and unrelated placement/world-quality issues remain separate. The original reproduction below describes the pre-repair behavior.

## Reproduce / history

Choose the original furnished cottage in the normal construction catalog with
free-build disabled, an owned assembly tool, sufficient materials and a clear,
resident destination. Attempt placement. The native cost parser rejects the
oversized unaggregated recipe. Use an owned test fixture; never reset a player
save for reproduction. See [the M02 contract](../../docs/BUILDING_WORKSHOP_MILESTONE.md)
and `tests/workshop_variant_world.gd` for the retained engineering oracle.
