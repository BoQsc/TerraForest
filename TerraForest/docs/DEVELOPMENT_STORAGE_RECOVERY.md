# TerraForest storage recovery — 2026-12-03

Status: safe recovery pass complete. The physical storage prerequisite is cleared;
M04 still needs its fresh S04 baseline and remaining implementation gates.
The user requested a TerraForest-wide recovery after C: approached exhaustion;
clearing only enough room for the next check does not close this work.

## Measured footprint

The bounded audit measures ordinary files and skips links/reparse points. It
reports stream allocation for compressed/sparse files; ordinary small-file and
directory allocation overhead is not included. These are current footprints,
not proven growth since the user's approximately 70 GB free-space baseline.

| Area | Approximate allocated size before broad recovery | Treatment |
| --- | ---: | --- |
| Checkout | 27.56 GiB | Includes the rows below; do not sum them twice. |
| Reports within checkout | 13.55 GiB | Includes 10.43 GiB of retained archive; preserve evidence. |
| Git within checkout | 5.48 GiB | Preserve history; no history rewrite or blanket pruning. |
| Documentation within checkout | 2.35 GiB | Mostly existing evidence. |
| Generated build area within checkout | 2.01 GiB | After the first disposable PCK retirement. |
| Godot TerraForest user data | 19.32 GiB | Includes 13.64 GiB of worlds and their sidecars. |
| External TerraForest tool/source-download cache | 1.94 GiB | Includes original asset intake material and installed tools. |

The audited TerraForest roots total approximately **48.82 GiB** at that point.
Windows separately reports a **31,773 MiB paging file**. Its original allocation
is unknown, so its growth cannot be attributed to TerraForest from this audit.
No paging settings, unrelated user files or chat history are cleanup targets.

## Accumulation causes established so far

- The saved-world area contains 452 `.trw` files (about 7.35 GiB) plus terrain,
  water and other sidecars. Only about 2.92 GiB of test-world storage appears in
  the newer owned-world quota registry. Registry membership is accounting, not
  deletion permission; older worlds must not be deleted based on their names.
- The current quotas cover reports, scratch, compiler/import caches and registered
  test worlds. They do not measure all legacy user-data folders, external tool
  downloads, documentation evidence or Git. Per-category admission therefore
  does not explain the complete development footprint.
- The terrain-cache maintenance validator recognized mesh records but missed the
  command-17 surface-support records also written by the current runtime. The
  updated validator follows the existing bounded runtime envelope and retains
  complete digest verification before removal. Baseline: 11 focused tests, one
  skipped; after correction: 14 focused tests, one skipped.
- Existing ready evidence plus the compressed archive is substantial retained
  data. Moving it into an already full archive does not create physical space.

## Recovery record

The execution receipts live in the current chat's `m03-execution` directory under
the Codex visualization workspace. They include the bounded root audit, exact
intents and per-file outcomes. No new world, full source copy, export or capture
is created by recovery.

- `performance-pack-retirement.json`: removed the owning receipt's disposable
  generated PCK, 682,744,356 logical bytes / 559,976,448 allocated bytes. The engine,
  native DLLs, hashes and logs stayed unchanged. Current inputs can regenerate a
  package; exact historical package bytes are not promised after source changes.
- `derived-test-cache-recovery.json` and `derived-surface-recovery.json`: removed
  68,309 verified regenerable packets, totalling 1,437,998,816 logical bytes.
  The original mesh-only attempt retained surface records; the tested corrected
  validator then rechecked their original intent identities and full hashes.
  Normal `terrain_cache`, worlds, generation reports, images, logs, pins and
  unknown files were excluded. One pre-existing invalid 1,041-byte packet was
  retained: both its envelope and body digest fail validation; no repair attempted.
- `cold-world-compression.json` and its file journal: completed. Reversible Windows
  NTFS compression preserves file contents, names and write times and does not
  enable compression of future saves. Recent worlds and identified performance
  protections were excluded. All 9,808 changed files retained their SHA-256 and
  write times. Stream allocation fell by **5,036,412,616 bytes (4.69 GiB)**.
  Cold-file I/O costs can differ; this is storage maintenance, not an FPS result.
- `stale-development-temporaries.json`: removed two verified duplicate toolchain
  download ZIPs and 15 Git-reported `tmp_obj_*` garbage files older than 30 days,
  totalling 292,976,333 bytes. Installed tool binaries, HEAD, refs and index
  remained identical. The initial Git-temp removal stopped on the read-only
  attribute; the recorded retry cleared that attribute only on the exact verified
  stale temporary paths. Original asset intake material remained intact.
- `storage-recovery-verification.json`: all **452 saved-world root hashes match**
  the pre-cleanup state; every compressed sidecar was individually verified.
  The final observed C: free space was **6,570,217,472 bytes (6.12 GiB)**.
  Global free space fluctuates with other system writes; deleted-packet logical
  sizes, compressed stream savings and drive-free deltas are distinct measures.

Combined per-target accounting is approximately **6.82 GiB reclaimed** (using
the measured PCK allocation and world compression savings, plus logical sizes
of other deleted generated files). It excludes directory/MFT overhead and is
not an exact physical-volume delta. Approximately **42.5 GiB** remains across
the audited roots by subtraction from the earlier inventory, including retained
evidence, source/assets, history, installed tools and saved data. No initial
70 GB growth ledger exists, so recovering that entire amount is not established.

The focused maintenance suite passes 14 tests (one platform capability skip),
and the resource/retention suite passes 11 tests. Git reports zero garbage after
the exact stale-temporary cleanup. Normal admission passes with **unchanged
limits** for M04's 192 KiB report / 8 MiB scratch / zero-world forecast. This is
an admission result, not a new M04 engine-test pass. Shared report headroom is
still about 1 MiB and the archive has 37,641 bytes of logical headroom; physical
space recovery does not change those quotas.

## Closure and prevention

This bounded safe recovery pass is complete; normal admission limits were never
raised. The fresh M04 baseline is the return trigger. Do not trade save
compatibility or retained regression evidence for that check. The canonical
summary is `reports/storage_recovery/20261203/run.json`; its exact receipt
identities refer to the original journals, not duplicate payload copies.

Remaining storage governance work: include legacy/external development roots in
read-only footprint reporting; distinguish regenerable downloads/builds/caches
from evidence and user saves; give newly created test worlds exact ownership and
receipt-owned retention. An overall footprint report must not grant new deletion
rights or silently change quotas. Any evidence disposal, off-machine relocation
or Git-history rewrite needs a separately reviewed maintainer decision.
