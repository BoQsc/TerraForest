# World loading, concurrency and derived content

## Operation clock

Generate, verification, publication, resource loading, scene initialization and
the existing playable-world readiness gate form one operation. Last World also
starts its operation before looking up the slot. Same-process presentation
handoffs share one `loading_timer.gd` object, including its monotonic origin,
elapsed carry and bounded recent rate samples. Changing panel or stage must not
reset the clock or restart ETA estimation. A later reload/destination after
readiness starts a new operation; repeated initialization while already loading
continues that operation. ETA may change with throughput, and a real stall still
withdraws an unsupported estimate. It is not a guaranteed countdown.

The legacy external CLI path carries elapsed through `--loading-started-ms`;
monotonic samples are process-local and are not comparable across processes.
The player path uses the persistent host in one process. Completion remains the
existing loading-readiness gate, not the end of the optional entry presentation;
performance measurements must separately retain Generate-to-control, as required
by [COLD_GENERATION_REUSE.md](COLD_GENERATION_REUSE.md).

UI authors inherit `loading_panel.gd` or its themed adapter. A replacement must
provide `timer` and `continue_timing(previous, baseline)` along with the existing
panel API. Registry validation rejects missing handoff support before activation.
No author supplies per-stage stopwatch or ETA code.

## Scheduling boundaries

| Work | Current overlap / dependency |
| --- | --- |
| Authored presentation asset I/O and building-input I/O | Tested early overlap, rejected as the default after a slower matched trial. `--early-resource-overlap` on the generation task is diagnostic only. The experiment reserves two slots for each branch within the existing combined four-request limit; cancellation/failure drains submitted handles. |
| Native planning and presentation asset I/O | Already overlap. After authoring preparation, the presentation branch may use the four slots while the worker plans. It excludes scripts and planner-owned prefab resources. |
| Native planning and object render preparation | Already overlap through cooperative owner-thread preparation of retained read-only sources. Worker code must not mutate render caches or RIDs. |
| Terrain, objects and landscape readiness | Existing runtime jobs overlap where their data is available. Readiness counters describe concurrent work; do not sum overlapping durations into an alternative total. |
| Final terrain edits, support validation and object placement | Ordered by captured terrain revision and contact dependencies. Running against unfinished terrain would change results or force retries. Parallel native computation requires immutable snapshots and deterministic publication order. |
| Durable save, verification and publication | Keep the dependency chain. Publish only verified saved data. Sharing a mutable owner lock between workers does not improve throughput. |

The early I/O overlap removes a scheduling wait but competes for authoring slots.
It remains off by default. Compare complete Generate-to-control and ordinary
saved-world loads on identical content/native inputs, with cold/warm caches and
memory recorded. Do not reduce coverage, collision, content or entry behavior to
improve the number. Coordinate measured runs with other chats using the checkout.

## Existing reuse and next candidates

| Data | Present behavior | Next requirement |
| --- | --- | --- |
| Placement plan | Versioned checksummed binary cache; recipe/seed/generator, native-library identities and authored prefab fingerprints participate in the ordinary custom-plan key. | Retain exact equivalence and corruption recovery. Audit script/compiler identity coverage before extending reuse; a manual version bump alone must not become the author's invalidation workflow. |
| Authored art and rigs | Export already runs block, first-person, vehicle, debris and zombie bakes plus automatic item-icon freshness. Startup dependency index has an export freshness gate. | Unify added bakes under automatic import/save and pre-export freshness, including package install/enable/disable and transitive dependencies. Preserve editable sources and provenance. |
| Object render meshes / LODs | Prepared from retained sources and reused in process through the generation resource handoff. | Candidate for versioned CPU-buffer bakes keyed by source content, material/layout and LOD parameters, compiler/native format identity. Recreate engine RIDs at runtime. Measure disk size, decode/upload and authoring rebuild cost before adopting it. |
| Terrain meshes and landscape probes | Bounded checkpoint/signature-validated generation mesh handoff exists. Prior integrated evidence still rebuilt substantial first-play landscape work. | First identify misses by region, LOD, focus and final terrain identity. Reuse matching native results; never widen signatures to make a stale result appear valid. Include water, exclusion/harvest changes where they affect the result. |
| Vegetation render definitions | Built during startup; a worker already prepares forest assets. | Candidate for immutable shared/baked definitions with source/compiler/native keys. Keep seed-specific placement, terrain revisions and mutable harvest state separate. |

These are candidates, not newly delivered persistent caches. The repeated
landscape work and complete sub-30-second cold Generate-to-control requirement
remain open under [COLD_GENERATION_REUSE.md](COLD_GENERATION_REUSE.md).

## Automatic authoring and delivery contract

New derived content must have all of the following before admission:

1. Authored source remains authoritative and editable. Hash the transitive source
   content, package versions, settings and compiler/native schema; timestamp-only
   changes must not invalidate identical content. Source, recipe, geometry,
   material, dependency removal and tool changes must invalidate affected output.
2. The normal authoring save/import path schedules bounded native preparation
   automatically. Keep the prior complete artifact while rebuilding; cancel or
   reject a result for a superseded source revision. No manual bake step or
   per-asset code change is required from content authors.
3. Use explicit versioned binary records, checksums and atomic replacement.
   Missing/corrupt/incompatible derived data rebuilds from source in development.
   Runtime must use an allowed bounded fallback or report the unavailable asset;
   it must not silently display stale content. Never migrate player saves merely
   because a cache changed.
4. Pre-export/package preparation ensures freshness and includes every required
   artifact and dependency. A verification gate rejects stale or missing output.
   Fresh-process installed-package tests cover edits, removal/reinstall, and
   source-free runtime use. Optional sources need not be shipped to decode a bake.
5. Account for memory, disk, request count, rebuild latency and cancellation.
   Keep developer artifacts under storage admission and receipt-owned retention.
   Compare cold build, warm reuse, changed-input rebuild, corruption recovery and
   exact runtime results against the source path, then measure end-to-end benefit.

## Verification record

2026-12-02: deterministic clocks and real panel handoffs pass strictly in
`reports/checks/20261202T095752795796Z/run.json`. The original restricted-process
run passed assertions but failed the engine certificate-store diagnostic;
`20261202T095619173745Z` retains that failure. The first attempt's generic output
forecast was refused by storage admission (`20261202T095428785153Z`); the narrow
in-memory forecast now declares 512 KiB reports and zero worlds without increasing
any limit. The resource-overlap/cancellation check passes all seven assertions at
`20261202T095836855206Z/run.json`: 84 presentation resources completed during
authoring, combined peak four requests. This proves overlap, not total speedup.

Matched fresh-process input trials load the same 114 authoring inputs and 84
presentation resources, with identical retained source-path digest
`b55d9f6a2da8e36bf60beadc356d300f68b291d3550d11b1f953eeea57339578`:

| Schedule | Authoring ready | All inputs ready | Evidence |
| --- | ---: | ---: | --- |
| Original: authoring first, presentation alongside planning | 2,023 ms | 2,673 ms | `20261202T100839458588Z/run.json` |
| Experimental early overlap, same four slots | 2,995 ms | 2,995 ms | `20261202T101023956020Z/run.json` |

Both trials pass strictly. This single pair is a scheduling microbenchmark,
not a statistical end-to-end benchmark or a post-reboot cold-cache result.
It provides no case for enabling the experiment: total input preparation is
322 ms slower, and the authoring dependency delaying planning is 972 ms slower.
The ordinary route retains its original schedule; the experiment remains
available for a better future scheduler and full-workflow measurements.

Final-source overlap/cancellation and production generation-bridge compilation
pass all eight checks at `20261202T101658313356Z/run.json`. Log archival may defer
while the shared archive writer is busy; the runner records the pending lifecycle
in its receipt and retries through normal capture maintenance.

Final-source timer checks, including validation of all five bundled loading
adapters, pass strictly at `20261202T100617379643Z/run.json`. Actual Last World
cover -> world startup -> readiness -> subsequent destination assertions pass
strictly at `20261202T100333627531Z/run.json`; its native-library hashes remain
current. The preceding actual-world run `20261202T100111364998Z` passed functional
assertions but reproduced the intermittent ObjectDB shutdown leak and remains a
strict failure. A clean rerun does not establish a universal leak fix.

End-to-end performance qualification and rendered handoff review remain open.
Visual layout and player world-quality acceptance are not implied by these
engineering checks.

Installed/export qualification was not performed. The startup dependency index
freshness check is stale in the combined working checkout; this change adds no
runtime dependency edges. Refresh and verify that generated index with the
owning source changes before an export. Preserve the existing export gate.
