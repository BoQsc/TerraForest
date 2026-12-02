# World loading clock continuity

- Status: Improved-partial / focused engineering checks passed.
- Updated: 2026-12-02. Fix: this issue's implementation commit.
- User review: Not reviewed; no visual acceptance claimed.
- Symptom: World-loading presentation restarts elapsed time or ETA estimation
  when moving between initialization stages and panels.

## Images

No new captures: this change concerns timing ownership and scheduling, not layout.
Rendered multi-stage review is pending. No prior comparison is replaced.

## Changes and verification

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
- Measure end-to-end cold/warm loading on unchanged inputs before claiming a
  speedup. The focused result proves concurrent work, not total latency reduction.
- Evaluate the [cache/bake candidates and automatic authoring contract](../../docs/WORLD_LOADING.md)
  with exact invalidation, package freshness, memory/disk budgets and equivalence.
  No new persistent bake/cache is delivered by this correction.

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
