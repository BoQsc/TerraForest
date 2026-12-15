<!-- SPDX-License-Identifier: CC0-1.0 -->
# Preparing block mesh arrays in native code

15 December 2026 · [Runtime plan](RUNTIME_FRAME_PLAN.md#how-a-frame-would-run) · [Block cost during travel](RUNTIME_PROCESS_OWNERS.md#check-the-smaller-block-spikes-separately)

**Keep the bulk writer as a local experiment.** It reduced elapsed time
48.3% and thread cycles 47.6% on fixed meshes. Every output byte matched.
That is a useful component result. Across the two earlier moving captures
the whole upload phase averaged only 22.01 and 3.18 µs per frame. Even
a large percentage improvement in this part cannot supply the missing
multi-millisecond budget on its own.

## Compare the same work

The current [block publication code](../addons/structures/native/block_world.cpp)
fills four packed arrays by calling a setter per value. The candidate
takes a writable pointer once for each resized, private output array,
as in the [block horizon](../addons/structures/native/block_horizon.cpp).
It writes positions, normals, texture coordinates and material coordinates
in vertex order. Both paths copy the same 32-bit index buffer. There is
no retained pointer across a resize, share or handoff. No new dependency.

The debug-only fixture calls the native block baker once per 16³ layout
with the same one-cell halo. Only preparation from that fixed bake is
timed. A floor with a low perimeter, spaced columns of mixed shapes and
a checkerboard exercise three sizes. Both implementations allocate five
fresh arrays, fill them, compare all five to the same reference using
their lengths and bytes, and release them inside the timed loop. The
first two windows repeat the current code. Then run three rounds of
reference, candidate, candidate, reference. Repeat the check in a new
process. Each run passed 44 checks on a private headless desktop with
exclusive runtime monitoring. Test `628e0d490b63`, engine `12310c74bdda`,
debug structures `b8b63c123881`. Both runs match on all native hashes.

| Baked output | Vertices / indices | Logical bytes per mesh | Meshes per window | Output SHA-256 prefix |
|---|---:|---:|---:|---|
| Perimeter | 2,528 / 3,792 | 116,288 | 1,244 | `a616f1e83bf3` |
| Mixed | 10,892 / 26,544 | 541,856 | 288 | `60fa78d19c93` |
| Checkerboard | 49,152 / 73,728 | 2,260,992 | 64 | `a75c03ab2df4` |

Use the integer part of 3,145,728 divided by the vertex count for
repetitions per window. Logical bytes are 40 per vertex plus four per
index at single precision. The matched comparison includes 19,152
meshes per method, each with five output buffers. Including the two
controls per layout and run, all **44,688** preparations matched.

| Elapsed time | [First run](../reports/checks/20261215T182028842108Z/run.json) | [Second run](../reports/checks/20261215T182115765102Z/run.json) |
|---|---:|---:|
| Perimeter, control windows ms | 104.450 / 95.073 | 112.800 / 105.551 |
| Mixed, control windows ms | 103.484 / 114.938 | 111.162 / 112.234 |
| Checkerboard, control windows ms | 115.305 / 124.568 | 109.742 / 110.610 |
| Perimeter, median µs per mesh, setters → bulk | 89.53 → 44.49 | 87.02 → 44.45 |
| Mixed, median µs per mesh | 404.44 → 198.90 | 442.95 → 231.29 |
| Checkerboard, median µs per mesh | 1,895.56 → 921.67 | 1,825.40 → 956.12 |

Across 36 matched pairs, elapsed time fell from 4,186.140 to
2,166.045 ms and cycles from 9.630 to 5.051 billion. All pairs improved
on both. The smallest savings per window were 35.583 ms and 80.16
million cycles. The largest initial control differences were 11.454 ms
and 40.67 million cycles. Thread CPU time totals fell from 3,968.75 to
1,937.50 ms, with 35 wins and one tie. CPU samples move in 15.625 ms
increments here. Totals exclude controls. Use the paired windows for
timing, not individual vertices as independent observations.

Engine static memory returned to the starting level after every window.
The reported lifetime high stayed at 107,060,296 bytes in both processes.
The launcher recorded peak private commit of 145,346,560 and 144,617,472
bytes and peak working set of 163,831,808 and 163,753,984 bytes.
These are shared peaks across both methods. Logical buffer counts and
net bytes do not resolve allocator calls, transient allocation traffic or
per-method peak differences. No renderer or GPU work was submitted.

## Decision and next test

Keep the helper outside normal mesh publication. This measures neither
baking nor the engine's mesh construction, LODs, bounds, materials,
collision, delayed retirement or first visible draw. The checkerboard
is a stress input. Do not extrapolate its saving to typical meshes.

First measure the live distribution of vertices and indices, including
cache hits, and separate CPU array filling from other upload work.
Exercise both writers on identical real bakes before any handoff. Only
if the affected frames justify it, test a switch at the existing native
publication boundary. Compare every array, revision, surface and
collision answer. A faster writer may allow more chunks through the
elapsed-time limit. Record admitted counts, bytes, queue ages, peak
and transient allocation, engine submission, the first consuming GPU
pass and delayed frees. Keep current chunk caps, exact detail, title
preparation and normal occlusion settings. Do not widen this to every
producer before the [gameplay checks](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
and moving visual review pass.

## Reproduce

From `TerraForest/` with the local Windows debug experiment present.
Rebuild only if the matching local binary is unavailable. Use the
existing protected launcher twice with the same build.

```powershell
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from development_storage import admit; admit(report_bytes=2097152,scratch_bytes=67108864,world_bytes=0)"; if ($LASTEXITCODE -eq 0) { py -3 -B tools/build_native.py --addon structures --target template_debug }
py -3 -B tools/run_godot_check.py static_placements --headless --timeout 180 --require MODEL_READY_CACHE_RESULT -- --lab-exclusive-runtime --lab-runtime-watch --readiness-cache-proof-only --lab-block-arrays
py -3 -B tools/run_godot_check.py static_placements --headless --timeout 180 --require MODEL_READY_CACHE_RESULT -- --lab-exclusive-runtime --lab-runtime-watch --readiness-cache-proof-only --lab-block-arrays
py -3 -B tools/analyze_block_streams.py reports/checks/20261215T182028842108Z --repeat reports/checks/20261215T182115765102Z --summary
py -3 -B tools/test_analyze_block_streams.py
```

The [reader](../tools/analyze_block_streams.py) checks separate receipt
IDs, matching test, engine and native libraries, mesh counts and hashes,
control and pair order, equality, resource evidence and successful
engine exit. Omit `--summary` for all windows and per-mesh medians.
The command above compares the retained runs. Substitute
both new receipt paths for a fresh comparison. See [retention](DEVELOPMENT_RETENTION.md#block-array-comparison-2026-12-15).

Original AI-assisted study and measurements, CC0-1.0. New analysis and
test code, 0BSD. Existing toolchain and inherited notices unchanged.
