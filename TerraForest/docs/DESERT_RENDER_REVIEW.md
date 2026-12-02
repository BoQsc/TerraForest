# Desert rendered review and measurement protocol

## R3 texture diagnostic

R3 keeps the R2b shrub byte-identical and adds two offline-prepared 512-square
S3TC albedo maps with mipmaps to the deadwood and rock. One surface/material per
asset, existing solid-core proxies and disabled scatter remain invariant.
The ordinary full matrix still compares identical R3 content on both paths.
`--texture-cost` runs a separate matrix with the same R3 geometry but removes
the albedo maps from duplicated direct-control materials only. This deliberately
changes appearance to estimate texture sampling plus package-path overhead;
it is not a same-quality optimization, nor an R2-versus-R3 geometry comparison.
Original pack materials and saved resources are not mutated by the control.
Control warmup, pair ordering, resolution and all-frame gates remain the same.

The maintainer explicitly approved process-local R3 verification allowances of
4 MiB reports and 2 MiB archive on 2026-12-02 after both ordinary report admission
and verified archival refused. Shared default limits remain unchanged. Admission
receipts record the effective limits; retain two ordinary ready outputs through
the existing receipt-owned lifecycle. Original R2 evidence remains preserved.

Established before candidate measurement, 2026-12-02. Assets and runtime remain
unchanged. This is a synthetic review of the existing three prepared models on
the existing native path. Automatic discovery, scatter and production enablement
remain disabled. No saved world, engine build or export is allocated.

## Fixed setup

Forward+, 1920 by 1080, 65 degree perspective, existing procedural sky colors,
128 radiance size, filmic tone mapping, existing fog, 0.95 sun energy with four
shadow cascades and 256 m shadow range. A plain matte ground plane exposes ground
contact and prototype material quality. No new texture or appearance is introduced.
Uncapped rendering with vsync disabled exposes component costs. The launcher uses
an owned non-input Windows desktop and refuses other active Godot/game jobs.
Record actual engine, GPU, processor, source/native/asset hashes, and sampled
process RAM/VRAM. Driver version, thermal/power behavior and hardware clocks are
not controlled by this short fixture; they remain limitations on acceptance.

## Paired comparison

Compare direct NativeStaticBatch setup against canonical package activation of
the same three definitions. Match asset IDs, mesh references, transforms, native
collision/render configuration and complete snapshots. No different renderer,
lower quality or reduced visibility is allowed in the candidate.

After shader warmup, measure five control repetitions to characterize variability
before five alternating direct/pack pairs at each of 0, 32 and 128 instances per
species (0, 96 and 384 total). Wait for native publication/collision queues, then
24 extra drawn frames. Each timing window retains all 120 frames, including its
worst frame. Preparation/publication and settling are timed separately. These
are warm paired windows in one process, not five independent cold launches.

Record cadence, measured GPU/render CPU, draw calls, native process/upload time,
actual resident batches/instances/bytes, upload bytes, pending/deferred render
pages, bodies/shapes, collision deferrals and retired bytes. Then measure a
120-frame moving-focus stress across a wider manually placed layout. Its abrupt
movement is a stress case rather than a normal player-speed performance claim.
Record unavailable telemetry instead of inventing allocation/worker/queue-age
metrics. Actual cold OS/disk launch cost and full world load remain unqualified.

After the first diagnostic matrix, the fixture reasserts uncapped/vsync-disabled
settings before each window and records effective cap, synchronization, scale and
MSAA. Startup/focus hooks can restore presentation policy after initial setup;
initial settings alone do not prove an uncapped measurement. The moving route
now spans -480 to +472 m and asserts actual render evictions, then records final
queue settling. The original shorter route crossed collision selection boundaries
but stayed within render radius; its data is retained as a diagnostic, not as
render-streaming qualification. These are fixture corrections, not game changes.

Use microsecond clock resolution. Report p50/p95/p99/worst and counts above the
61 FPS contract's 16.393 ms threshold. For equivalent-content comparisons report
the five paired median deltas and their uncertainty alongside the preceding
control dispersion. An interval spanning zero is inconclusive, not proof of no
regression. Repeatable regressions require investigation; no tolerance is selected
after results. Any violating frame fails the all-frame gate for that window.

## Visual evidence and retention

Capture a contact sheet and three close views only after timing windows. All use
original scale, baseline lighting and actual native rendered batches. Read back
and encode no image during measurement. Review geometry, silhouettes, matte
materials, ground contact and the known conservative box-collision limitation.
Human art acceptance is separate from engineering checks and model counts.

`python tools/review_desert_content.py --preview-only` captures review views;
omit that flag for the full measurement matrix plus the same views. Each run
admits 768 KiB preview or 1280 KiB full reports and zero scratch/worlds before
allocation. Four JPEGs are bounded to 128 KiB each and timing JSON to 384 KiB;
logs/receipts use the remaining allowance. Reuse
the pinned source assets and existing binaries. Keep two ready receipt-owned
runs, cold-archive older verified evidence and retain failed attempts. Source
changes or another concurrent render job invalidate the comparison. No budget
increase or quality reduction is permitted to admit or pass the run.

The original 4 MiB forecast was refused on the corrected rerun before allocation.
The completed initial matrix occupied 691,356 bytes including its receipt; the
revised forecast reserves 2 MiB with tighter explicit bounds, unchanged JPEG
quality and unchanged measurements. This lowers planned output, not the storage
limits. The original visual preview is explicitly `.retain`-pinned while linked
from the issue's rejected visual comparisons; two ordinary ready timing runs are
retained separately. Do not silently evict that pinned comparison.

R2 tightens only output forecasts again after a 2 MiB admission refusal: the
completed R1 full report occupied 642,670 bytes. JPEG quality, dimensions, all
36 windows and frame samples remain unchanged. The launcher retains a 192 KiB
receipt reserve and checks cumulative output in addition to per-file limits.
Older receipt-owned failed/diagnostic desert outputs were verified and cold-
archived (964,566 ready bytes retired); their receipts/manifests remain, the R1
visual pin and final R1 timing report stay ready, and no global budget is raised.
