# Water data rejected during a save

Fixed for the reproduced case on 2026-12-15. Player confirmation is pending.
This is a persistence failure. The evidence comes from archive checks and
worker logs, so there is no image comparison.

## What happened

Hidden Haven's last verified checkpoint had 6,337 water regions and
66,650,896 bytes of contact data. The save worker returned an empty
component when the contact data alone crossed 64 MiB. Validation then
rejected the entire save, including on exit. The old checkpoint survived.
The failed sessions logged `ADDON_CAPTURE_REJECTED section=volumetric_water
bytes=0 reason=validation_failed`. The logs did not preserve the rejected
payload or its exact size.

The [native water codec](../../addons/volumetric_water/native/regional_water.cpp)
now bounds the entire expanded snapshot by the existing 160 MiB limit on
write and read. The reader checks the declared length against the actual
remaining bytes before parsing. The [regional store](../../addons/volumetric_water/native/water_region_store.hpp)
still checks each frame, the full framed size and hashes. The archive
still holds a small reference. No file migration or cache deletion is needed.

## Reproduce and verify

Run the [storage regression](../../tests/water_storage_snapshot.gd) from the
repository root with the matching native water library.

```powershell
py -3 -B TerraForest/tools/run_godot_check.py water_storage_snapshot --headless --require "WATER_STORAGE_SNAPSHOT failures=0" -- --large-contacts
```

The synthetic case builds 1,725 edited regions and checks deferred capture,
exact quantity, packed restore and rejection of an invalid contact length.
It requires no player save. All 28 assertions passed on the
[local build](../../reports/checks/20261215T170647859240Z/run.json) and
the clean [debug](../../reports/water_save_repair/fixed-e6b57b50610f8085/template_debug_check.json)
and [release](../../reports/water_save_repair/fixed-e6b57b50610f8085/template_release_check.json)
libraries. These receipts are local development evidence.

For the local investigation an immutable view loaded the original water.
Adding 16 synthetic regions in memory yielded 67,273,680 contact bytes
and 125,264,876 framed bytes. The old library returned zero bytes.
With the fix, an isolated store reloaded all 124,934,520 canonical bytes
exactly. A second capture matched. The remaining 141 compound sections
were unchanged. No writes went to the player slot.

## Remaining work

Use the fixed library on every machine opening saves above the previous
threshold. Older readers can reject them. The real expanded-size, region
and memory limits remain. If rejection recurs, retain the last checkpoint,
collect the capture stage and capacity values and reproduce against an
immutable view before making further changes. No later checkpoint was
found for edits that were only in memory at exit.
