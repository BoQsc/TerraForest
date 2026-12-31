# Native block capacity review

The 31 December checkpoint preserves the isolated experiment. Read the
[source compatibility note](../../../tools/block_capacity/README.md#compatibility-with-the-installed-runtime)
before attempting a rebuild. The results here predate the separate
Places integration in `6900d705`.

**Isolated engineering trial · 2026-12-28 · Fieldstone cottage rejected.** Local
uncommitted debug build `da0ca3575b2da3889ade`. The current 36 shapes and
15 finishes nearly exhaust the 16-bit layout. The [experiment and commands](../../../tools/block_capacity/README.md)
keep that layout for existing cells and add room for 255 selectable finishes
and 512 shape IDs. Only the original 36 and three trial shapes are defined.
The [seven approved surfaces](../town_and_yard/INTEGRATION.md) retain their
normal IDs. No additional artwork, menu or game integration is included.

## Godot images

On 2026-12-28 the user rejected the cottage appearance in both columns.
Keep this treatment out of the game and future design references. Both
images are diagnostic evidence only. “Installed” identified the binaries.
The driver changed 118 cells in memory for both views. The authored cottage
keeps finish 0 on those cells. Lichen fieldstone remains an optional Town
& Yard finish at ID 8. ID 199 exists only in the isolated trial.

The same E2 cottage shell with Lichen fieldstone on 118 cells, first at
ID 8 using the installed extensions, then at ID 199 in the trial. The trial
uses the same art deliberately to reveal any rendering change. Camera, light,
Vulkan Forward+, SSAO, 4× MSAA and debug engine match. No world, terrain,
door or window models were instantiated. Both frames have identical raw and
JPEG hashes, including on the repeat. The roof peak is cropped in both.

| Rejected test application with installed binaries, ID 8 | Rejected test application with trial binaries, ID 199 |
|---|---|
| ![Existing fieldstone](../../../reports/checks/20261228T152123987744Z/reference.jpg) | ![Same surface through the extended ID](../../../reports/checks/20261228T152151427267Z/remapped.jpg) |

The trial masonry opening below demonstrates the sloped sill (37), narrow
chamfered pilasters (38) and bevelled lintel (512). It is an independent
test assembly using existing limestone, Lichen fieldstone, Tarred pine and
Granite setts. Its camera differs from the cottage. The plank infill is a
block surface. On 2026-12-28 the user liked this reference and requested
the [cemetery application](../hollow_yew/README.md). Its third design
is visually approved. The [terrain survey](../hollow_yew/TERRAIN.md)
keeps normal world assignment blocked.

![Trial profiles after in-memory restore](../../../reports/checks/20261228T152151427267Z/profiles.jpg)

[Image paths, hashes and source receipts](images/manifest.json) cover both pairs.
Keep the earlier rejected checks below separate from these comparisons.

## Compatibility and work

The [Godot driver](../../../tests/block_capacity.gd) compared all 65,536
old values, including the 45,056 nonempty decodes, and round-tripped 131,072
shape, rotation, material and finish combinations at the boundaries. Undefined
shapes and noncanonical words were rejected. The nine E2 resources cover
17,807 blocks in 61 chunks across a cottage, church, house, school, two shops,
town hall, trader and warehouse. Snapshot hashes, meshes including material
codes, cell bytes, triangle and collision chunk counts matched installed
output. No player saves or furnished worlds were opened.

The extended checks exercised rotated prefab costs and placement, mixed edits,
region unload/restore, undo, redo, support probes, blast records, erase,
ray selection, triangle probes on both sides of the hull in 72 orientations,
malformed version rejection, a dense alternating chunk and freeing the last
extended cell. Snapshots containing extended values require the trial reader.
A complete saved-world migration has not been evaluated.

The fixed cottage workload places 555 cells across four chunks, flushes
bakes, captures a snapshot and restores it. Each case runs 17 cycles including
one warm-up, with 136 submitted, consumed and published jobs. The comparison
accounts for the intervening 122 catalogue bakes. The two fieldstone cases
match at 1,292 triangles, 2,269 referenced vertices, 798 lowest-detail
triangles, 20,784 LOD index bytes, 15 draws and 4,938 rendered primitives.
The separate 20 × 10 diagnostic grid uses 200 distinct mipmapped 512 px RGB
tags in reversed ID order, two chunks, 920 triangles and six draws. Both
trials checked 200 material codes and read back and hashed all 200 layers.
This verifies available capacity, without evaluating 200 final art assets.

## Measured costs

The two runs in each column are independent processes. Godot 4.7.2 Steam
used the RTX 4050 Laptop GPU on a private desktop. Ordinary cottage cases A
and B repeat unchanged in each process. Warm timings exclude cycle one.
Bake elapsed time includes the synchronous wait. The viewport samples cover
64 frames after 36 warm-up frames. Each receipt links the binary, fixture
and engine hashes. Its sibling `results.json` retains all intervals.

| Case | Place µs | Bake ms | Capture µs | Restore µs | Viewport CPU ms | GPU ms |
|---|---:|---:|---:|---:|---:|---:|
| Installed A | 42 / 38 | 19.24 / 17.36 | 55 / 48.5 | 59 / 51.5 | .295 / .197 | 3.180 / 3.296 |
| Installed B | 43.5 / 40 | 20.17 / 16.77 | 55 / 48 | 57.5 / 52 | .216 / .192 | 2.409 / 3.021 |
| Trial A | 41 / 41 | 17.16 / 17.78 | 53.5 / 53 | 56.5 / 57.5 | .212 / .194 | 2.412 / 3.271 |
| Trial B | 42 / 39.5 | 18.97 / 16.07 | 56 / 52 | 58.5 / 54.5 | .200 / .196 | 3.017 / 2.431 |
| Installed fieldstone | 42.5 / 39 | 19.18 / 15.84 | 54 / 48 | 55 / 51.5 | .233 / .198 | 3.231 / 2.457 |
| Trial fieldstone, old ID | 42 / 40 | 18.47 / 17.04 | 56 / 51.5 | 60.5 / 55 | .233 / .203 | 3.111 / 2.483 |
| Trial fieldstone, ID 199 | 52 / 54 | 23.39 / 16.62 | 55 / 48 | 76.5 / 65.5 | .211 / .193 | 2.411 / 3.103 |

Rendered receipts in order are [installed one](../../../reports/checks/20261228T152123987744Z/run.json), [trial one](../../../reports/checks/20261228T152151427267Z/run.json),
[installed two](../../../reports/checks/20261228T152222374675Z/run.json) and [trial two](../../../reports/checks/20261228T152242805891Z/run.json). The four timed stages over
16 warm fieldstone cycles totalled 315.30 / 269.15 ms installed, 306.23 /
281.21 ms in the trial with the original ID, and 372.43 / 276.72 ms at ID 199.
At a 60 Hz cap the installed fieldstone p95 intervals were 17.05 / 16.88 ms
and maxima 18.23 / 17.26 ms. ID 199 measured 16.88 / 17.04 ms and
17.40 / 17.16 ms. GPU differences swapped direction. Baseline variation
of 3.34 ms bake and 0.77 ms GPU could hide a material regression.

The [headless baseline](../../../reports/checks/20261228T152355672325Z/run.json), [trial](../../../reports/checks/20261228T152411530958Z/run.json), [second baseline](../../../reports/checks/20261228T152430034909Z/run.json)
and [second trial](../../../reports/checks/20261228T152447683790Z/run.json) matched the same legacy outputs.
Fieldstone warm totals were 517.07 / 506.46 ms installed, 516.18 / 514.41 ms
for trial ID 8 and 567.30 / 508.14 ms for ID 199. Median restores were
62 / 62 µs, 66 / 66 µs and 74.5 / 69 µs respectively. Restore cost rose
consistently. No performance clearance.

- Cell payload stays 8 KiB per original chunk. Extended chunks add one
  8 KiB allocation each. Four mixed chunks used 64 KiB instead of 32 KiB.
  The cottage snapshot grew from 2,476 to 2,796 bytes. Trial chunks also
  carry a pointer and a counter. Worker halos grow from 11,664 to 23,328
  bytes and history records from 16 to 20 bytes. A high finish ID of 110
  or more in the halo selects a 16-bit temporary meshing lattice.
- Seven bound layers added 9,805,824 GPU texture bytes in both runs. The
  separate 200-layer world added 280,166,400 bytes (267.19 MiB), taking
  253 / 332 ms to bind after image preparation. Keep the active list small.
  The 200-layer view used .182 / .204 ms viewport CPU and 4.149 / 3.856 ms
  GPU. It has different content and cannot measure a cottage regression.
- Net object change was zero in each measured frame window. Static memory
  rose by 8,368 bytes per measured window including instrumentation.
  Renderer process peaks were 484.32 / 484.91 MiB installed and 943.77 /
  943.33 MiB for the longer trial including synthetic image generation.
  Godot static peaks at fieldstone were 85.86 and 85.87 MiB. Headless
  processes peaked near 106 MiB. Transient allocator calls and separate
  native worker CPU and queue waits remain uninstrumented.

## Rejected checks and remaining work

Early [headless](../../../reports/checks/20261228T150955796088Z/run.json) and [rendered](../../../reports/checks/20261228T151057488286Z/run.json)
controls preceded the final driver. The first [native](../../../reports/checks/20261228T151130393252Z/run.json)
and [rendered](../../../reports/checks/20261228T151130895025Z/run.json) trials failed. A [diagnostic run](../../../reports/checks/20261228T151337104936Z/run.json)
isolated 812 distant triangles instead of 798 despite identical full-detail
pixels. The simplifier weighted the numeric material ID. Temporary compact
material codes restored the matched workload. A [stripped link](../../../reports/checks/20261228T151640895760Z/run.json)
then failed engine binding checks and was excluded. The [normal debug link](../../../reports/checks/20261228T152058549800Z/run.json)
passed 81 headless checks and both final renders passed 93 checks each.

Keep separate pending actual visual application. On resumption, test on
representative buildings with authored assets. Validate stable pack identity
and reject missing bindings before editing or restoring. Cover map colours,
UV policies, the authoring palette, attached objects, network compatibility
and full world round trips using disposable fixtures. Profile the wider
temporary buffers, restore path and texture loading in release with a
populated traversal, collision, destruction and streamed horizon publication.
Require comparable work, stable cost and visual acceptance before enabling.
