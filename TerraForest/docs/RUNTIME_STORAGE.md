<!-- SPDX-License-Identifier: CC0-1.0 -->
# Where development storage goes

For current draft backups, recovery commands and scheduled maintenance,
see [Restoring and retiring test evidence](EVIDENCE_RELEASES.md).

15 December 2026 · [Runtime plan](RUNTIME_FRAME_PLAN.md) · [Budgets](RESOURCE_BUDGETS.md) · [Retention](DEVELOPMENT_RETENTION.md)

## Live development storage registry

Use the [standing storage policy](DEVELOPMENT_RETENTION.md). Check the shared
pool including reservations, the independent hard caps and the affected
volume. Run the [registry](../tools/storage_registry.py)
from `TerraForest`. Each pass reads the current files and pins. It keeps no
database, writes no report, and never starts Godot or deletes files.

```powershell
py -3 -B tools/storage_registry.py
py -3 -B tools/storage_registry.py --watch 60
py -3 -B tools/storage_registry.py --under reports/checks --top 10
py -3 -B tools/storage_registry.py --verify --json
```

`--watch` waits between completed scans. Stop with Ctrl+C. `--under` shows
the next level while keeping project totals visible. JSON includes exact
candidate paths, the selecting tool, logical bytes and expiry or receipt
where applicable. A group can have several statuses, each covering different
files. Candidate bytes are already included in the groups. Physical space
recovered can differ because of compression and filesystem allocation.

| What the registry shows | How to use it |
| --- | --- |
| Offline candidates | Rebuildable Zig objects and lookups past the seven-day hold. The slower pass also checks redundant report image imports. Recheck with the owning tool while idle. |
| Waiting | The first expiry is conditional on unchanged files. New writes reset the age. |
| Archive first | The slower pass consults the capture, player log and performance trace selectors. Only successful runs qualify here. Verify archival and restoration before retiring loose bytes. |
| Temporary, recent or review | Investigate the owner. Even an old pending write, scratch fixture or unpinned capture can be in use or required evidence. |
| Protected or pinned | Preserve world files, receipts, locks, archive contents and pinned subtrees. Release pins only through the review owner. JSON lists review dates, overdue pins and legacy pins. |

Use `py -3 -B tools/storage_upkeep.py` for a dry run and append `--apply`
for verified local upkeep. Ordinary reservations and this local maintenance
have standing authorization. Do not copy older study allowances into launchers.

`--verify` can take several minutes. It checks paths, sizes, modification
times and inherited pins again after selection. A scan is an observation
over the displayed interval. Use a fresh pass before maintenance. Incomplete
scans withhold suggestions. A clean scan covers the listed selectors only.
Keep existing admission, backup, ownership and idle checks in force.
Registered test worlds contribute only a total. Player saves stay outside
the registry. See [maintenance and recovery](EVIDENCE_RELEASES.md).

## Earlier free-space incident

The remaining measurements and category rules below describe the earlier
incident. The current report and scratch figures are targets within a shared pool.

**Keep the reserve, show pressure earlier and use the smallest test
that answers the question.** A [blocked renderer check](../reports/checks/20261215T122047584332Z/run.json)
had 1.63 GiB free before launch. The drive later fell to about 1.05 GiB,
then recovered above 12 GiB. No cleanup was applied to obtain that
recovery. The cause of the free-space change is unknown. The project
has real storage growth, but this snapshot cannot attribute the sudden
drive-wide change to a game process.

## Where the warnings were missing

The [configured limits](../addons/tf_runtime/resource_budgets.json)
already warn at less than 10 GiB free. The usage panel, explicit resource
check and export had warning paths. The shared developer admission
checked the 2 GiB floor plus planned work without reporting the warning
or recording available space on success. A series of small captures
could look healthy right up to a refusal.

[Admission](../tools/development_storage.py) now prints a warning to
standard error if the projected remainder falls below 10 GiB.
The [free-space check](../tools/resource_limits.py) returns available,
planned and projected bytes plus both thresholds and status. Callers
that keep the admission record include these values in their receipt,
as in the [archived script check](../reports/project_script_compilation/d809ab9baf543963fed4fa39df03924ba5c2e52263c88604d8e971359ebb15a4/summary.archive.json).
At 10 GiB remaining the forecast is clear. At 2 GiB it warns and can
proceed. One byte lower it refuses the work. Category limits continue
to apply independently. The [boundary tests](../tools/test_development_storage.py)
exercise all three output estimates together. No new threshold, automatic
cleanup or restriction on saving a game.

Run the [read-only inventory](../tools/storage_footprint.py) from
`TerraForest` when investigating a warning. Add `--json` for raw bytes.
It prints to the console and writes no inventory file.

```powershell
py -3 -B tools/storage_footprint.py
py -3 -B tools/development_storage.py
```

The first command scans the checkout, Git directory and known game and
tool folders on demand. The second uses the admission categories, including
the subset of test worlds identified by receipts. Do not add a full user
data or Git scan to startup, frame updates, or every launch. The admission
forecast checks the output root's volume. If the game data lives on a
different drive, review its space separately. Driver caches, other programs
and concurrent writes can still change physical availability.

## Snapshot

At the inventory, the project drive reported 12.04 GiB free. The measured
roots held approximately 34.13 GiB of logical data and 30.96 GiB of file
streams. The checkout including Git accounted for about 25.10 GiB of those
streams, local game data 4.40 GiB and local tools and source intake 1.46 GiB.
The existing [distribution check](../tools/resource_limits.py) counted
786,285,459 bytes of installed game content under its rules.

| Area | Logical MiB | Stream MiB | Remaining under its own developer limit, MiB |
|---|---:|---:|---:|
| Verified archive | 8,839.80 | 8,839.75 | 1,848.20 |
| Other reports | 3,928.92 | 2,910.58 | **167.08** |
| Compiler caches | 1,553.51 | 718.49 | 2,542.49 |
| Build scratch | 1,345.77 | 909.08 | 702.23 |
| Godot imports | 151.11 | 125.03 | 1,896.89 |
| Git | 6,041.01 | 6,041.01 | — |
| Docs and issue evidence | 3,457.94 | 3,409.70 | — |
| Generation reports in game data | 1,342.19 | 1,327.84 | — |
| Registered test caches in game data | 1,024.00 | 1,024.00 | Separate failed-cache quota |
| Terrain cache directory | 504.46 | 504.46 | Separate derived-cache policy |
| All worlds and sidecars | 357.39 | 357.39 | Warning only for player saves |

Selected rows only. Stream sizes use the [Windows compressed file size](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-getcompressedfilesizew)
for compressed or sparse files and file length otherwise. They exclude
directory overhead, ordinary file allocation rounding and alternate streams.
Hard-linked paths may count twice. Four links were skipped and the scan
reported zero read errors. Modification time alone cannot establish growth.
Two large Git packs were recently written. Counting their full size as
new project data would ignore the earlier objects they may replace.
Windows reported a 23,188 MiB paging file and later 24,251 MiB.
Over the [first](../reports/checks/20261215T124907878360Z/run.json)
and [second](../reports/checks/20261215T125058996176Z/run.json) pooled
fixture preflights, free space fell by about 1,599 MiB. The two
observations overlap in time but have different sampling boundaries.
No process-level cause can be assigned. Keep paging settings and other
applications outside project retention.

The [failed driver startup](../reports/checks/20261215T130219848736Z/run.json)
had 10.46 GiB free at admission. A later build preflight warned at
5.19 GiB. Free space recovered to 9.91 GiB by the [lighter
diagnostic](../reports/checks/20261215T131003642973Z/run.json).
Windows reported 29,440 then 25,136 MiB of allocated paging space
during the investigation. That is a 4,304 MiB change in a system
file. The sampling boundaries differ. Treat it as evidence of
volume-wide variation, without assigning responsibility to one process
or explaining the entire change. The largest new binary trace was
3,756,416 bytes. No budget or paging settings changed.

The [settlement surface check](../reports/checks/20261215T143730554322Z/run.json)
started with 146.16 MiB remaining under the reports limit and admitted
60 MiB plus 4,096 bytes. The Vulkan stream used 18,215,896 bytes.
Drive free space was 9.14 GiB at admission, 5.55 GiB during the run
and 8.72 GiB after retention. Windows reported 28,682 MiB of allocated
paging space during the run and 25,943 MiB afterwards. A volume
warning and a project allocation are different measurements. Keep
both visible. Leave the reserve and the saved evidence intact.

Of the worlds, 55.27 MiB were charged to the separate 3 GiB registered
world allowance at the last preflight. Do not add the two totals.
Most generation report data was 633 PNGs totaling 1,312.83 MiB.
None of those PNGs had a modification date in the prior 13 days.
Preserve them. [Generation and recovery](../addons/world_runtime/generation_coordinator.gd)
use their own reports, including loading images that can supply previews.
These directories and older test folders are a gap in routine visibility.
A file extension or a test-like folder name confers no retirement rights.

## After the page binding checks

The repeat scan on 15 December reported 8.69 GiB free on the shared
volume, below the 10 GiB warning. It skipped four links and reported
zero read errors. The archive held 8,893.0 MiB of logical data, Git
6,077.0 MiB and other reports 3,958.2 MiB. The closest limit was
**137.8 MiB left for reports**. The archive had 1,795.0 MiB left.
Treat these as separate limits, even when a test archives its output.

The [last walking admission](../reports/checks/20261215T195036863526Z/run.json)
also had just 215.57 MiB of scratch remaining. A read-only split of
`.build` with the same [inventory rules](../tools/storage_footprint.py)
counted 1,832.43 MiB of scratch. The largest areas were terrain
contact migration (442.96 MiB), first-person history (431.93 MiB)
and workshop variants (204.91 MiB). Compiler caches were a separate
1,661.45 MiB. The world directory and sidecars in game data totaled
610.7 MiB. Size alone gives no authority to retire or merge evidence,
including offline recovery copies.

The twelve [page binding and ordinary walking captures](RUNTIME_PAGE_BINDINGS.md)
reserved 3 MiB apiece for ten planner runs and 2 MiB apiece for two
ordinary runs. Each admission requested zero scratch and zero world
bytes. These are per-run reservations, never a shared 34 MiB grant.
At inspection their folders contained 3,191,453 bytes excluding archive
manifests. The ten cold manifests listed another 9,037,369 bytes and
accounted for 13,950 bytes of metadata. The other two captures were
ready. Count original file lengths once per receipt, reading each cold
entry's verified chunks in memory. Those lengths total 11.66 MiB
before compression and deduplication. The largest individual capture
was 1,157,815 bytes. This counts the walking evidence only, excluding
builds, compilation checks and independent work in the same checkout.

Keep the compact series for routine comparisons. Reserve larger driver
traces for a specific unanswered question, and check both report and
scratch admission before each one. The observed headroom does not
justify raising a limit or attributing the volume-wide change to these
captures.

## Why a small test can fill an archive

Compare the preflight counters on [14 December at 11:01 UTC](../reports/checks/20261214T110114397737Z/run.json)
and [15 December at 12:32 UTC](../reports/checks/20261215T123211156133Z/run.json).
The archive rose from 7,746.90 to 8,839.80 MiB. Other reports rose by
30.74 MiB, compiler caches by 121.09 MiB and scratch by 22.29 MiB.
Registered world bytes stayed level. These are net changes across the
checkout, including other sessions.

To identify contributors, distinguish newly written chunks from net growth.
Inspect [the store](../tools/retained_artifacts.py) in memory. Between
14 December 12:00 UTC and 15 December 12:36 UTC, 7,309 compressed chunks
had modification times in that range and occupied **917.92 MiB**. Match
the SHA-256 filenames to the `files[].chunks` lists in report manifests
from one hour before that window through its end. Include the manifests
under `retained_artifacts/manifests`. Some older reports have already
archived their renderer manifests in turn. Reconstruct the 25 nested
manifests under 4 MiB through `Store.get` and verify their sizes and
full hashes before counting. Count each stored key once. This leaves
5.67 MiB unattributed in the window. Later rotation can change which
manifests are ready.

| Recently written compressed chunks by source file type | MiB |
|---|---:|
| Co-op shader and Vulkan cache files | **640.81** |
| Resource files | 95.20 |
| PNG and JPEG review images | 79.26 |
| Water packs | 26.21 |
| Compressed frame data with the zlib suffix | 18.64 |

The [co-op launcher](../tools/run_coop_session.py) isolates roles and
epochs. It retains the actual client Vulkan cache after exit. The
[scratch lifecycle](../tools/check_coop_gameplay.py) covers other session
files including the shader cache. In the inspected manifests, 5,229
references to cache chunks resolved to 4,825 distinct keys. **519.10 MiB**
had just one reference there. Another exact duplicate scan offers
little on those bytes. The two-ready rule limits loose copies. By design
it leaves a growing collection of distinct verified evidence.

### Would stronger compression solve it?

Select the cache keys whose first SHA-256 byte is less than eight.
Read each with `Store.get`, encode in memory using Python zlib level 9
or XZ preset 4, decompress and require exact equality. All 156 sampled
chunks round-tripped. Each comparison encodes one chunk at a time,
preserving the unit of retrieval.

| Sample | Stored bytes | zlib 9 | XZ 4 |
|---|---:|---:|---:|
| 125 shader chunks | 7,171,089 | 7,166,796 | 7,169,532 |
| 31 driver chunks | 29,830,657 | 29,665,174 | 28,592,924 |

The aggregate reductions were 0.46% and 3.35% on this sample. Keep the
existing format. No archive bytes were replaced. The sample is useful
for prioritization and does not predict the entire store.

## Keep the fix small

1. **Use an existing check for each question.** Replay saved counters
   for analysis. Use the existing headless owner and packet controls
   for changes confined to those owners. Group compatible audited cases
   in one admitted run. Reserve full rendered sessions for requirements
   that need rendering, real delivery, isolation or integration. Retain
   all qualification repeats and failed evidence.
2. **Measure the next real co-op suite.** Compare per-role cache bytes,
   startup time, first-use hitches and archive growth on identical
   inputs. For warm tests only, evaluate seeding from a verified,
   compatible cache in each private test root. Keep the original cold
   tests. Never share a writable cache across processes, use the
   player's cache as scratch or suppress the renderer to obtain a pass.
   Drop the idea if saved preparation is smaller than copying,
   verification and retention, or any result changes.
3. **Keep one clear lifecycle per writer.** Budget the loose peak,
   including overlaps at retirement. Show the archive and report
   remainders before a large suite. Keep new generated evidence with
   its run receipt and reuse unchanged fixtures by hash. Treat a full
   category as a review point. Neither this audit nor a quota authorizes
   deleting saves, tests, caches, histories, images or generation reports.

Original AI-assisted analysis of local measurements and project code.
New diagnostic and test code uses 0BSD. No external package, runtime,
source or data was imported. See [retention](DEVELOPMENT_RETENTION.md)
and the [prior recovery record](DEVELOPMENT_STORAGE_RECOVERY.md).
