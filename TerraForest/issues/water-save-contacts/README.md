# Water data rejected during a save

Fixed for the reproduced case on 2026-12-15. Player confirmation is pending.
This is a persistence failure. The evidence comes from archive checks and
worker logs, so there is no image comparison.

## Incremental regional saves and failed exits

The normal playable world now uses the existing TFWG v1 index and pack
format. [LakeWorld](../../addons/volumetric_water/lake_world.gd) freezes
the retained regions with copy-on-write arrays. On the save worker the
[regional store](../../addons/volumetric_water/native/water_region_store.hpp)
checks each packet against the previous committed index. It writes new or
changed packets and reuses verified ranges for unchanged regions. An
identical frozen capture can verify its index and packs without decoding
the packets again. New water references become current only with a
successful compound save. Older packs stay available to the prior save.

The loader verifies and decodes one packet at a time into a private
simulation owner. It validates the original ordered SHA-256 in chunks
before handing that owner to the scene. The simulation still holds the
restored regions in memory when play starts. Existing inline, TFWS and
TFWG saves require no manual conversion. The 160 MiB limit still protects
legacy calls that explicitly request a contiguous byte array. It no longer
caps the sum of packets in a normal regional save. The live simulation
still admits 8,192 regions and the storage codec bounds each packet at
8 MiB. Available memory and disk space still matter.

The [terrain worker](../../addons/volumetric_terrain/terrain_backend.gd)
acknowledges the current exit capture in queue order. It also checks
water dependencies before reusing a prior successful save on exit. On
failure the scene, journal, worker and leases stay open. The player can
press F5 to retry and then leave. This applies to normal window close,
menu, tray and world handoff requests. A forced process termination or
power loss can still discard changes since the last durable checkpoint.

### Checks on 2026-12-15

Run the following from the repository root with matching native libraries.

```powershell
py -3 -B TerraForest/tools/run_godot_check.py water_storage_snapshot --headless --timeout 140 --require "WATER_STORAGE_SNAPSHOT failures=0" -- --large-contacts
py -3 -B TerraForest/tools/run_godot_check.py water_storage_failure --headless --require "WATER_STORAGE_FAILURE failures=0"
py -3 -B TerraForest/tools/run_godot_check.py async_save_barriers --headless --require "ASYNC_SAVE_BARRIERS checks=60 failures=0"
```

- The [installed](../../reports/checks/20261215T175000248470Z/run.json),
  clean [debug](../../reports/water_save_repair/fixed-4723a83e9d826f16/template_debug_check.json)
  and [release](../../reports/water_save_repair/fixed-4723a83e9d826f16/template_release_check.json)
  builds each passed 49 checks. The 3,600-region fixture exceeded 160 MiB.
  One edit replaced a single index entry. Both revisions reopened exactly.
  Damaged packs and invalid digests were rejected.
- An additional headless probe used the same dense contact fixture at
  the live capacity of 8,192 regions (393,642,036 expanded bytes).
  Admission rejected region 8,193. Saving and reopening preserved all
  10,108,928 ml. Editing an existing region and reopening a second time
  preserved the exact 500 ml reduction.
- [Storage failure](../../tests/water_storage_failure.gd) passed 44 checks.
  [Save barriers](../../tests/async_save_barriers.gd) passed 60, including
  stale capture, failed write and retry with newer inventory changes.
  A headless window-close notification also exercised the controller's
  failure branch. The interactive dialog still needs player review.
- A read-only view of Hidden Haven restored 6,337 regions and
  108,007,639,626 ml twice with the exact original 1,092-byte reference.
  An isolated edit added 1,234 ml and preserved all 141 other archive
  sections. All 4,333 non-lock files matched the pre-existing backup.
- In two alternating runs per path on that input with the same library,
  the water-only load took 1.48–1.68 s versus 2.46–2.54 s with contiguous
  buffers. Unchanged repeat publication took 110–138 ms versus 2.01–2.31 s.
  Process CPU time for load and both saves was 3.30–3.73 s versus
  6.59–7.06 s. Peak process commit was about 326 MiB versus 785–786 MiB.
  These are local headless storage measurements. They exclude scene entry
  and gameplay rendering.

## Original contact rejection and first repair

Hidden Haven's last verified checkpoint had 6,337 water regions and
66,650,896 bytes of contact data. The save worker returned an empty
component when the contact data alone crossed 64 MiB. Validation then
rejected the entire save, including on exit. The old checkpoint survived.
The failed sessions logged `ADDON_CAPTURE_REJECTED section=volumetric_water
bytes=0 reason=validation_failed`. The logs did not preserve the rejected
payload or its exact size.

The [native water codec](../../addons/volumetric_water/native/regional_water.cpp)
first bounded contiguous snapshots by the existing 160 MiB limit on
write and read. The reader checks the declared length against the actual
remaining bytes before parsing. The [regional store](../../addons/volumetric_water/native/water_region_store.hpp)
still checks each frame, the full framed size and hashes. The archive
still holds a small reference. No file migration or cache deletion is needed.

### Earlier verification in 5ea51129

Run the [storage regression](../../tests/water_storage_snapshot.gd) from the
repository root with the matching native water library.

```powershell
py -3 -B TerraForest/tools/run_godot_check.py water_storage_snapshot --headless --require "WATER_STORAGE_SNAPSHOT failures=0" -- --large-contacts
```

The original case built 1,725 edited regions and checked deferred capture,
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
threshold. Older readers can reject them. Confirm the normal save, exit and
reopen sequence in play. If rejection recurs, retain the last checkpoint,
collect the capture stage and capacity values and reproduce against an
immutable view before making further changes. No later checkpoint was
found for edits that were only in memory at exit.
