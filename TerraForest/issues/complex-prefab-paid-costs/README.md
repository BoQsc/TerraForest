<!-- SPDX-License-Identifier: CC0-1.0 -->
# Complex prefab paid recipe exceeds the inventory row limit

- Status: Known pre-existing failure, M02-B02; no correction implemented.
- Updated: 2026-12-01. Verified against unchanged original source at M02 parent `78d51088`.
- User review: Not reviewed. Engineering reproduction only.
- Symptom: Paid placement of the original furnished cottage reports an inventory change even with enough materials.

## Images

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

Fix only under a separately scoped bounded recipe-aggregation/feedback change,
especially before adding more complex paid content packs. Close with original
and extended prefab recipes around the row boundary, correct displayed refusal,
exact debit, and atomic block/model/inventory rollback in normal play. The M02
workaround is not a paid-mode fix or universal placement acceptance.

## Reproduce / history

Choose the original furnished cottage in the normal construction catalog with
free-build disabled, an owned assembly tool, sufficient materials and a clear,
resident destination. Attempt placement. The native cost parser rejects the
oversized unaggregated recipe. Use an owned test fixture; never reset a player
save for reproduction. See [the M02 contract](../../docs/BUILDING_WORKSHOP_MILESTONE.md)
and `tests/workshop_variant_world.gd` for the retained engineering oracle.
