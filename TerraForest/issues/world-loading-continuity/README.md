# World loading clock continuity

- Status: Improved-partial / focused engineering checks passed.
- Updated: 2026-12-02. Fix: this issue's implementation commit.
- User review: Not reviewed; no visual acceptance claimed.
- Symptom: World-loading presentation restarts elapsed time or ETA estimation
  when moving between initialization stages and panels.

## Images

Post-timing furnished-room captures for the matching original and baked cold loads
remain beside their receipts linked from the loading contract. They were inspected
for visible geometry/material agreement; streaming counts differ. Rendered
multi-stage timing UI review remains pending. No prior comparison is replaced.

## Changes and verification

2026-12-03 checkpoint: ownership transfer from WorldSession to the world is
separately verified by 19 passing engine checks, including active-job transfer,
single consumption and cancellation/join. Post-run report retention failed.
This checkpoint does not activate earlier scheduling or GPU reconstruction;
full cold/warm measurements still require admitted storage and runtime access.

An opt-in GPU density-vertex prototype produced 192 byte-identical complete mesh
packets and passed its 82 root checks; a 2,032-cell comparison had exact positions,
normals and masks. Those receipts predate buffer reuse/combined dispatches and
revised failure accounting, whose final-source correctness remains unqualified.
Additional private forest/scene overlap and heavy-resource decoding are also
opt-in. Both settings remain off by default. The 2026-12-03 source checkpoint
passes 70 Python tests (one skipped), current terrain DLL fingerprints and exact
input reuse of the 1,813-script compilation proof. No new cold/warm timing exists.
Admission is now available without quota increases; previous refusals remain
recorded. Final GPU/fallback/ownership checks and the matched four-mode full-load
comparison remain required. See the [GPU scope, evidence and return steps](../../docs/WORLD_LOADING.md#gpu-reconstruction-and-additional-startup-overlap--2026-12-02).

A bounded native landscape pipeline now overlaps four private geometry lanes
with ordered authority lighting/encoding and is enabled for normal startup. All
70 exact-output, boundary, authoring-preservation, cancellation and configuration
assertions pass strictly. One unchanged-input comparison reduces cold coverage
13.95 → 10.55 s and full cold load 42.96 → 39.00 s; warm is 36.72 → 36.02 s.
All four functional/source/isolation gates pass; strict full loads still fail the
inherited exit leak. The initial rejected-boundary trial and source-drift retries
are retained. A reverse-order default comparison also passes all functional/source/
isolation gates: full cold 41.13 to 37.04 s and warm 36.31 to 35.61 s. The bounded
cache still reconstructs evicted roots; wider cadence/export/quality acceptance
remains open. See the [pipeline record](../../docs/WORLD_LOADING.md#landscape-reconstruction-pipeline-experiment--2026-12-02).

An opt-in private CPU preparation job overlaps forest decoding with scene setup
and publishes GPU resources at the original consumer. All 15 focused checks pass
strictly, including exact buffers and real preparation-owner cancellation. Six
matched full loads are functional: early cold/warm 41.375 / 36.534 s, late
47.140 / 42.317 s, early repeat 43.827 / 40.212 s. The forest stage is shorter
(125–221 vs 650–882 ms), but preloading varies; attributable total speedup and
default enablement remain unqualified. Owner publication cadence, the inherited
full-load shutdown leak and broader partial-world teardown ownership remain open.
See the [experiment record](../../docs/WORLD_LOADING.md#earlier-forest-preparation-experiment--2026-12-02).

Prepared object rendering now has a content-addressed bake with automatic editor
rebuilds, launch/export preparation and export freshness checks. Exact original
compiler equivalence passes 14 assertions / 110 meshes; minimal source-free catalog
loading and real editor metadata/texture changes plus source restoration pass.
The matched furnished saved-world cold load reaches control in 43.36 s baked vs
52.40 s live (17.3% lower in one sample); baked warm takes 36.51 s. All three retain
identical source/fixture hashes and no competing renderer is observed. Strict
loading results still fail the inherited ObjectDB cleanup leak. The original warm
baseline is unqualified after input changes; the next retry is storage-refused.
See [the loading contract](../../docs/WORLD_LOADING.md#prepared-object-catalog--2026-12-02)
for receipts, exact scope and rejected attempts. No new-generation, installed-world
export, whole-landscape, stable-FPS or world-quality acceptance follows.

The browser's generation panel, Last World cover and gameplay panel transfer one
operation timer instead of reconstructing it. Repeated active initialization
keeps that timer; a later destination/reload starts a new operation. The shared
clock retains both elapsed time and bounded measured ETA history. Stalls still
withdraw unsupported estimates.

Final-source deterministic timer/panel checks and all five bundled adapter
contracts pass strictly at
[`20261202T100617379643Z`](../../reports/checks/20261202T100617379643Z/run.json).
Experimental presentation I/O overlaps authoring I/O within the original
four-request window. Its seven overlap/cancellation assertions pass strictly at
[`20261202T095836855206Z`](../../reports/checks/20261202T095836855206Z/run.json).
The matched original/experimental input trials take 2,673 / 2,995 ms with
identical source-path digests. The experiment delays authoring by 972 ms and
remains **off by default**; normal presentation loading already overlaps planning.
Details and both passing receipts are in the [loading contract](../../docs/WORLD_LOADING.md#verification-record).
Final-source cancellation, request bounds and production bridge compilation pass
all eight checks at
[`20261202T101658313356Z`](../../reports/checks/20261202T101658313356Z/run.json).

Actual world handoff assertions pass strictly at
[`20261202T100333627531Z`](../../reports/checks/20261202T100333627531Z/run.json).
The preceding run
[`20261202T100111364998Z`](../../reports/checks/20261202T100111364998Z/run.json),
passed assertions but its ObjectDB shutdown leak rejects that run. The test-source
loop was subsequently compacted and rechecked; a clean repeat does not fix the
intermittent shutdown issue universally. The earlier
storage-forecast rejection and restricted-process certificate error remain in
the [loading contract's evidence record](../../docs/WORLD_LOADING.md#verification-record).

## Remaining / resume here

- Preserve the failed cleanup trial; investigate the intermittent shutdown issue
  separately if it recurs. The scoped final-source world handoff passes strictly.
- Inspect the normal Generate-to-play and saved-world UI through every handoff;
  include cancellation, failure, a real stall and a subsequent new operation.
- Resume a matched original-path warm baseline when unchanged inputs and admitted
  report headroom are available. The baked cold/warm pair and matching original
  cold observation are complete; broader repeated and new-generation trials remain.
- Qualify the full installed-world export and remaining
  [reuse candidates](../../docs/WORLD_LOADING.md) under the unchanged authoring,
  freshness, equivalence and resource requirements.

## Reproduce / history

Run the existing admitted check launcher with the repository's Python/Godot:

```text
tools/run_godot_check.py loading_timer --headless --timeout 45 --require "LOADING_TIMER failures=0"
tools/run_godot_check.py loading_timer --headless --timeout 120 --require "LOADING_TIMER failures=0" -- --world-handoff
tools/run_godot_check.py startup_resources --headless --timeout 90 --require "STARTUP_RESOURCES checks=8 failures=0" -- --generation-inputs-only
```

The world-handoff mode uses the real host and scene with a temporary in-memory
world, no disk cache, no saved-world allocation and no images. Log retention is
receipt-owned through the existing two-ready capture lifecycle; active gameplay
defers archival. Existing saves remain untouched.
