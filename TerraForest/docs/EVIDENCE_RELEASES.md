<!-- SPDX-License-Identifier: CC0-1.0 -->
# Restoring and retiring test evidence

The shared store holds compressed chunks for completed development checks.
Several manifests can refer to one chunk. Keep the manifests and the local
receipts. They identify the original relative paths, the draft release and
the evidence that was checked. A missing chunk without a verified mapping
is an error. Historical records of deliberately discarded data remain
unavailable unless another copy can be found.

## Restore one capture

Use the numeric draft ID from the receipt. Open the draft with a GitHub
account that has write access to BoQsc/TerraForest. Keep it unpublished.
The source checkout uses the existing Git credential helper in noninteractive
mode. Run these commands from TerraForest. The example uses the first release.

```powershell
py -3 -B tools/evidence_release.py list --release 501332345 --manifest desert_coverage
py -3 -B tools/evidence_release.py restore --release 501332345 --manifest reports/checks/20261024T140230592231Z/desert_coverage_logs.archive.json --destination C:\Temp\TerraForest-inspection
```

Choose a new folder under an existing directory. The tool checks the index,
downloads only the required volumes into memory and checks the contents of
the restored files. It writes the selected manifest and a `files` directory.
The destination must have room for the files plus the shared free-space reserve.
Never restore directly into a save, an active check or the shared store.

Without a checkout, download `restore_evidence.py` and `evidence-index.json.gz`
from the draft and follow the instructions in the draft description. The
standalone reader uses Python 3.11 or newer. It checks the index against the
published digest in the draft, identifies the ZIPs you need and verifies
individual files after reconstruction. Leave all downloaded ZIPs compressed.
Package rights and original asset notices continue to apply.

On the original machine, an explicit read of a missing shared chunk by
`retained_artifacts.Store` can fetch its verified draft copy. This needs GitHub
access. It keeps at most two downloaded volumes in memory per open store.
No engine code, normal player startup or frame processing invokes this reader.

## Maintenance

From TerraForest on Windows, run the survey or the two maintenance commands.
The survey reads the local inventory without contacting GitHub. Serialize
maintenance with any other changes to the archive and run cleanup when the
engine and native build tools are idle.

```powershell
py -3 -B tools/evidence_release.py survey
py -3 -B tools/evidence_release.py archive --apply
py -3 -B tools/evidence_release.py caches --apply
```

Archive maintenance checks for 4 GiB in the shared store and at least 256 MiB
eligible for retirement. Ordinary snapshots include complete project manifests
at least seven days old. The first manual snapshot used a five-day cutoff.
Only the selected compressed payloads can be retired. Local manifests remain
available. Recent, pinned, incomplete, unowned and external source records
protect their shared chunks. Profile keys and private fixture files are filtered.
The remote catalog records when a manifest is a filtered copy. The original
manifest and private objects stay on the original machine.

The archive command uses the existing backup branch and creates a dedicated
draft. It streams volumes from memory, checks GitHub's SHA-256 digests, downloads
each volume, checks each member and reassembles a complete sample from the
downloaded data before retirement. The tool rechecks the draft, local ownership,
pins and each object identity before removing eligible files. An interrupted
run leaves an upload or retirement journal. Reissue the same command to resume.
Do not delete a draft, publish it, or replace its assets. A published or
changed release blocks maintenance. A separate independent backup remains
advisable for irreplaceable evidence.

Receipts live in `%LOCALAPPDATA%\TerraForest\development\evidence`. The ongoing
`snapshot.json.gz` pins the upload plan until retirement. The numbered
`ready-*.json.gz` maps original chunks to drafts. Preserve it together with
the corresponding restore, upload, graph, reader and retirement receipts.
The last two unchanged inspection samples remain available. Manually edited,
unknown and pinned samples stay in place.

The cache pass only acts on expired local Zig object and lookup files, empty
terrain geometry folders and verified derived mesh packets under the regular
terrain cache or a matching failed-test cache registry entry. It uses a
seven-day age floor, the existing build and cache locks and the mesh packet
validator. It skips unrelated files, game saves, active imports and build
outputs. Stale metadata, missing credentials or an active engine can defer a
pass. Check individual report and scratch budgets separately. These tools
never raise the storage limits or discard unverified reports to satisfy them.

After successful scheduled archive and cache maintenance, run
`py -3 -B tools/storage_upkeep.py --apply` while idle. This separate local
pass takes the same backup lock and refuses an unfinished snapshot. Review
`reports/artifact_retention/operations/maintenance.json`. See the
[current storage policy](DEVELOPMENT_RETENTION.md) for reservation recovery,
review pins and limits. Defer when another job owns the slot.

## First verified draft, 28 December 2026

[Draft 501332345](https://github.com/BoQsc/TerraForest/releases/tag/untagged-de25725a4ffbebebc857)
has 85 ZIP volumes, the index and the standalone reader. All 87 asset IDs,
names, sizes and SHA-256 values matched the local receipts. The index hash
is `c9a00b7073921391efc7d1de93673d379395f77190e18e132182331c93e77e8e`.
The 12,188 included manifests describe 4,515,795 file entries. Content and
length checks covered 120,047 distinct chunks and full file hashes for
1,718 distinct multi-chunk files. The filtered copies omitted 325 private files.

The desert coverage log example above restored two files totaling 62,609 bytes
to a fresh directory using only GitHub assets. After 118,741 verified local
chunks totaling 8,435,575,717 bytes left the store, the original manifest
verified again through the shared reader with neither chunk present locally.
The store still holds pinned and unmatched data. Earlier incomplete or
deliberately discarded archives were outside this recovery claim.

The cache pass removed 1,502 expired Zig files (1,460,148,179 logical bytes),
7,427 verified derived terrain packets (609,786,404 bytes) and 796,200
empty geometry directories. The remaining 5,700 geometry directories were all
under seven days old. Running archive maintenance again correctly skipped a
duplicate backup. The shared store held 2,643.2 MiB after retirement.

The separate loose-report and scratch categories still exceeded their default
logical budgets by 322.4 MiB and 981.5 MiB respectively at inspection. These
include current and pinned reviews, fixtures, and material outside the shared
archive. Revisit individual families when reviews close or their owners can
verify exact coverage and release the pins. Keep their source receipts and
prove restoration before retiring old copies. The C drive capacity changed
during maintenance, so total free-space deltas cannot measure this cleanup.
