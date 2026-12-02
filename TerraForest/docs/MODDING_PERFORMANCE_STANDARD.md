# Modding performance standard

Status: implementation acceptance contract, established 2026-12-02. Existing
domains are not certified by publication of this contract. Apply it when adding
or changing content providers, their runtime consumers, or asset preparation.

Built-in and optional content must reach the same efficient runtime owners.
Modularity is a definition, ownership and lifecycle boundary; it must not add an
alternative per-instance simulation, generation or rendering loop.

## Shared execution path

- Discover and validate package definitions at preparation or lifecycle boundaries.
  Compile authoring data once into bounded, versioned native records and immutable
  shared resources. Resolve namespaced IDs to dense runtime handles before work.
- Keep string lookup, reflection, JSON parsing, dependency resolution, filesystem
  discovery and package enumeration out of per-cell, per-object and frame paths.
  Existing scene/UI bridges may submit bounded jobs and publish engine resources.
- Use shared native generation, spatial queries, support checks, batching, LOD,
  collision activation, persistence and retirement. No script/node/material per
  placed plant or block; no polling each installed package every frame.
- Cache by content, compiler/schema version and relevant rendering target. Include
  transitive resource fingerprints. Warm reuse must validate freshness; incompatible
  or corrupt payloads fail safely. Cold preparation remains a measured path.
- Admit resources before allocation. Limits apply in aggregate across packages,
  worlds and pending/retiring work, not only to each provider independently. Keep
  existing limits until an explicit, measured change is separately accepted.
- Transfer immutable ownership to workers; publish atomically against captured
  world/package revisions. Cancellation, replacement and teardown must reject stale
  replies and drain owned work. Threading alone is not a throughput improvement.

Compatible prepared content may activate live only when its lifecycle passes the
frame and memory gates. Native ABI changes require restart. GPU upload, shader
compilation and resource destruction are measured work even when initiated by an
asynchronous loader. Where safe live publication cannot pass, prepare before
gameplay and defer activation to a loading boundary with an explicit status.

World presentation uses one environment/sun owner. Sky, radiance/reflections,
fog, lighting and surface bindings resolve together at selection boundaries;
inactive packs add no environment nodes, lights or full-screen passes. Measure
sky filtering, shader preparation, uploads, switch-time resource overlap and
retirement as well as steady GPU time. Unchanged profiles require no per-frame
package callback or repeated radiance refresh. Preserve player quality settings.

## Performance comparisons

Keep three comparisons separate:

| Comparison | Fixed inputs | Required result |
| --- | --- | --- |
| Modularization | Exact assets, instances, transforms, lighting, quality, seed/save, hardware and route | No measured regression from packaging or dispatch; exact authoritative output equivalence |
| Visual replacement | Same scene and geometry, declared texture dimensions/formats and shader work | Grim Vision stays inside the established CPU/GPU/memory/loading envelope |
| Added content | Matched desert fixture, declared density/coverage, interactions and quality | Full desert recipe meets absolute frame/resource gates; record its incremental cost separately |

Additional content is not literally free. Optimize or rework the shared path to
fund it within the accepted envelope. A speedup elsewhere must not conceal a
regression in the equivalent-content modularization comparison. Do not recover
headroom by reducing existing accepted detail, draw distance, simulation, shadows,
collision readiness or interactions. Proposed content optimizations must retain
the intended visible quality and behavior and receive their own visual review.

Before changing runtime code, pin a benchmark protocol: baseline source/binaries,
assets and saved input hashes, machine/driver/renderer, power state, resolution,
quality, route, cold/warm conditions, sample count and comparison method. Use at
least five valid paired runs per short scenario, alternating control/candidate
order; extend sampling if variability prevents a conclusion. Set measurement
resolution and repeatability bounds from controls before candidate measurement.
Do not treat an inconclusive comparison as a pass or choose a tolerance afterward.
Report paired deltas and uncertainty; any repeatable regression requires rework.

Record main/worker CPU, GPU time, frame p50/p95/p99/worst, critical-frame count,
allocations, draw calls, triangles, upload bytes, RAM/VRAM peak and settled usage,
resident/deferred pages, queue depth/oldest age, physics bodies, retirement backlog,
Generate-to-control, saved load and lifecycle transition costs. State unavailable
metrics explicitly. Average FPS, capped FPS or one screenshot is insufficient.

The current walking requirement remains 61 FPS in every required gameplay frame
(approximately 16.393 ms), including streaming and interactions, on the pinned
qualification target. No percentile substitutes for this all-frame gate. Measure
uncapped/frozen component costs as well, so capped output cannot hide lost headroom.
Known failing baseline routes remain failed even if a candidate is equivalent;
they do not authorize a new claim of overall performance acceptance.

## Required scenarios

Qualify ordinary travel, stationary/turning views, fast owner-boundary crossings,
first admission, dense mixed content, terrain edits, build/remove, harvest where
supported, save/reload and long travel with bounded retirement. Include zero,
disabled, installed-but-unselected and active packs; several packs with equivalent
selected content; cold and warm caches; enable/disable/reinstall; invalid/conflicting
definitions; cancellation, shutdown and allocation pressure. Inactive packs may
retain catalog metadata but must not load their full assets or add gameplay work.

Measure preparation and publication separately from steady play. Keep first-use
stalls in the result. Take screenshots and serialize diagnostics outside timed
windows without removing affected gameplay frames from qualification. Check actual
render residency and collision readiness, not only generated instance counts.

## Completion evidence

Each implementation milestone records source/build/asset identities, exact-output
comparisons, bounded-resource results, paired performance results, strict runtime
diagnostics, lifecycle/save restoration and inspected visual evidence. Engineering,
performance and human world-quality acceptance have separate statuses. Failed,
blocked and unreviewed requirements remain visible in
[foundation status](WORLD_FOUNDATION_STATUS.md) and their dedicated issue records.

Use the main checkout and existing incremental builds. Coordinate conflicting
native work and performance captures with other chats. Follow
[development retention](DEVELOPMENT_RETENTION.md): declare planned output, pass
storage admission before allocation, reuse hash-identical fixtures and retain
receipt-owned evidence. Never raise budgets or evict saves to complete a gate.

This supplements [native generation](NATIVE_GENERATION.md),
[world acceptance](WORLD_BUILDING_STANDARD.md), the
[building material contract](BUILDING_MATERIAL_STANDARD.md) and the
[walking lab](../issues/runtime-performance/WALKING_LAB.md).
