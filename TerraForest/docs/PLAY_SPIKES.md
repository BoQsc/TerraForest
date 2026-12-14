# Recording a Last World play session

From the TerraForest source checkout on Windows, run

```powershell
py -3 -B tools/play_spikes.py launch
```

The launcher reserves the profiling slot, verifies storage headroom and
starts TerraForest.exe through the normal Last World browser selection.
The existing world has its usual save behavior. There is no clone, timeout,
forced exit, graphics override, FPS override or persistent recording switch.
Use **Ctrl+Shift+F12** to mark a moment if useful. Exit normally to drain
the writer. Ordinary starts never load the observer.

From a second terminal or after exit, run

```powershell
py -3 -B tools/play_spikes.py report --top 3
py -3 -B tools/play_spikes.py frames --since 2200 --over-ms 25 --play-only
```

Both commands default to the newest capture. Pass a run directory after
`report` or `frames` to inspect another run. Without filters, `frames` emits
one JSON line per interval including menus, transitions and background time.
The report ranks only focused gameplay. Every interval remains available
regardless of rank or duration. The first draw establishes the time anchor.

## What the times mean

* The clock measures consecutive Godot post-draw callbacks in microseconds.
  It cannot measure physical display presentation or a stall after the last
  callback. The draw counter can repeat during forced loading redraws.
  Each repeat keeps its timestamp. Forward jumps, backwards jumps, partial
  records, a missing completion or a recorder stop preclude complete status.
* Both endpoints must be in active play with the same cap and VSync mode.
  A scene or focus transition breaks the rolling 60-frame calculation.
  Interval counts include every pair, with a separate maximum per state.
  A cap change also splits the window. Check play_modes before comparing runs.
* The 61 FPS budget uses `elapsed_us * 61 > 1000000`. The reserve check uses
  800000 in the same comparison. A 60 Hz capped run routinely exceeds the
  61 FPS budget. Use the 20, 25, two-refresh, 50 and 100 ms counts, p95,
  p99 and slowest 60 to assess pacing. Verify capacity on the separate
  [uncapped routes](FRAME_HEADROOM.md#delivery-order-and-return-criteria).
* The four elapsed intervals run from the previous post-draw to process
  start, through process callbacks, from there to pre-draw, and through
  drawing. The first includes input, pacing waits and physics. Physics
  callback time is a subset. Setup, the longest individual reported stage
  and late post-draw observer time also overlap the intervals. A value of
  -1 marks an unavailable phase. Main-thread kilocycles are a work indicator.
  GPU readings can lag several draws. A long draw interval alone cannot
  establish GPU saturation. The observer timing excludes the cost of GPU
  timestamp collection, signal dispatch, stage probes and the writer.
* Flags use bits 1, 2, 4, 8, 16, 32 and 64 for outside world, loading,
  entry, menu, inventory, background and shutdown. Bits 128, 256, 512 and
  1024 indicate driving, manual mark, pending edit and previous page handoff.
  Match the capture PID and elapsed game time to the ordinary local action
  log if still available. No keyboard stream, screenshots or chat are copied.

## Coverage and verification

The versioned binary format stores 24 little-endian 32-bit words per draw,
including a two-word monotonic time. The writer transfers 128-row batches
off the main thread. A live read can trail by one batch plus any queue.
On an interrupted exit the last incomplete batch or queued pages can be
lost. The recorder stops at 524,288 rows (about 146 minutes at 60 FPS),
on a failed writer or if eight batches are pending. The game continues.
Check `done.json`, observed vs saved counts and the report's complete flag.
See the [retention policy](DEVELOPMENT_RETENTION.md#last-world-frame-recording-2026-12-14).

```powershell
py -3 -B tools/run_godot_check.py play_spikes --require PLAY_SPIKES_VERIFIED --isolated-render --timeout 150
Push-Location tools
py -3 -B -m unittest test_play_spikes test_run_godot_check test_walking_performance
Pop-Location
```

Only the temporary check injects delays. The [first run](../reports/checks/20261214T114936616067Z/run.json)
recorded both delays but timed out after a locked recorder prevented teardown.
The writer now runs on a separate owner. The [repeat](../reports/checks/20261214T115211568946Z/run.json)
saved 709 of 709 draws, including the two adjacent marked delays and the
partial final batch. It verified a live page before exit. These checks cover
recording, without establishing gameplay improvement or full observer cost.

The [isolated recheck](../reports/checks/20261214T141638511708Z/run.json)
saved all 742 draws and preserved the two injected delays at draws 651
and 652. A separate regression test covers equal-duration redraws that
share a draw ID. The report ranks tied intervals by sample position so
both records remain readable. Reanalysis of the original Wild Forest
recording reproduced its 15,167 focused intervals and 41.85 FPS slowest
60-frame window.
