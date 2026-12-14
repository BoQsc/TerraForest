# Join dialog survives admission

- The dismissal fix shipped in `3ceb87ff`. Repeat join timing is partially verified.
- Updated 2026-12-12. Player review is pending.
- Symptom: the join window stays over the joined world; Cancel/X disconnects it.

## Changes and verification

The confirmation callback reopened the dialog after submitting. Successful
admission had no dismiss handler, while Cancel/X always entered connection
cleanup. The dialog now closes on the actual joined state. UI cancellation
only cancels a pending join; the existing failure/Leave path still closes an
active connection. Transfer/stage progress updates only while joining and stop
on admission or cancellation. No transport deadlines or native code changed.

[Original reproduction](../../reports/coop_gameplay/s06_join_ui/20261211T144811Z/run.json)
fails the real Godot dialog dismissal and active-cancellation controls. Its third
assertion also had an accumulated test counter; that arrangement was corrected.
[Final controls](../../reports/coop_gameplay/s06_join_ui/20261211T145251Z/run.json)
pass 14 controls and 9 affected-script compilations in isolated userdata. They
include an actual child process opening the browser with a separate profile and
native lease, environment restoration, duplicate-click refusal and normal exit.
The intermediate 145215 probe wrongly treated the open browser as a playable
world; its failed receipt remains retained. No playable world was opened.

## Original dismissal check

No images captured for the original dismissal check. Headless UI/lifecycle checks do not constitute rendered or
human visual approval. No claim is made about FPS, internet or whole M07 closure.

## Reproduce / remaining

Restart the host through the normal Steam shortcut, host a world, and use
**Multiplayer > Open local test client**. Join at `127.0.0.1:29871` with a fresh
invitation. Check the progress, automatic dismissal and ordinary Leave session.
Cancel/X before admission must still cancel. User review and the existing M07
gameplay/performance/internet/physical-device gates remain open. Original saves
and unrelated changes are preserved; tests use no player world.

See [usage](../../docs/MULTIPLAYER_HOST_JOIN.md),
[tracker](../../docs/WORLD_FOUNDATION_STATUS.md) and
[test](../../tests/coop_join_ui.gd).

## Listed internet join returns to the buttons

**Improved, partial · December 14, 2026.** The player selected a host in
Servers on a distant computer. After about ten seconds Join and Cancel
became available again without a useful explanation. Player review is pending.

The host's rotating game log recorded three automatic grants with no manual
invitation clicks. The corresponding slot releases came 22.039, 10.788 and
10.772 seconds later. Each grant required a listed request on the game
connection. No host refusal was logged. The old state counter sampled before
the peer entered the table and after it left. Its zero values obscured
these attempts. The host's loaded structures library differed from the
checked-in binary at `0f324330`. The remote library set and the reason for
these disconnects are unknown.

### Same pushed commit, different libraries

The next three internet joins on December 14 reached the offer. Each guest
reported `native_mismatch` before transfer, at 2.933, 3.150 and 3.383 seconds.
The host reported a UDP mapping and a published listing. At diagnosis both
the host checkout and its remote tracking branch pointed to `8603706c`.
Seven of the eight libraries from the host launch log matched Git. The
structures debug DLL started with SHA-256 `c2bea9fab6e6` locally and
`b82928494027` in Git. These observations establish a mismatch on the
retries. They cannot establish the guest's complete file set or explain
every earlier disconnect.

The [optional Windows launch path](../../docs/MULTIPLAYER_HOST_JOIN.md#playing-from-a-windows-checkout-with-local-edits)
uses the local tracking ref and leaves experiments in place. Run
`python -B tools/play_pushed.py --check` from the project. On `336ff373`
the launcher verified 580 files. The [build check](../../reports/checks/20261214T172226779485Z/run.json)
loaded all eight expected libraries and the [browser check](../../reports/checks/20261214T172245807795Z/run.json)
passed 68 assertions. The temporary view was released and the local
trial DLL was preserved.

### Windows launcher stopped before startup

The player reported `WinError 2` at the first Git command. Using the
machine and user PATH without the development shell reproduced the error.
GitHub Desktop was installed but its Git was outside PATH. The launcher
now finds the bundled executable directly. The first corrected run then
caught a concurrent edit to `session_service.gd` and stopped safely.
With a single preparation retry added, `Multiplayer.cmd --check` found
Desktop 3.7.0, handled another edit and verified 580 files at `64ceee99`.
All eight [loaded hashes](../../reports/checks/20261214T173141296665Z/console.log)
matched Git and the [local browser](../../reports/checks/20261214T173155506083Z/run.json)
passed 68 assertions. A later host launch at `75e571a8` recorded the
guest reaching active play in 18.526 seconds and the player reported
[a separate problem after digging](../coop-item-input/README.md#guest-stuck-after-digging).
The guest cache log and an independent two-computer repeat remain open.

### Failure display and reporting

The [dialog](../../addons/world_runtime/world_session.gd) used to refresh
elapsed time after a failure while resources drained. The timer and late
state changes can no longer replace the error. The [service](../../addons/addon_game_session/session_service.gd)
records each bootstrap stage, snapshots every five seconds while pending
and the last counters before disposal. The optional offer field carries
an aggregate of [existing launch hashes](../../addons/world_runtime/build_identity.gd).
A mismatch stops the download early. The full identity checks still apply.
The guest can send one bounded failure code and allows up to 500 ms for
delivery during cleanup. Failure reporting cannot extend admission deadlines.

![Join dialog retaining the library mismatch above the retry controls](images/join-build-mismatch.jpg)

Inspected improvement at 1920 × 1080, shipped UI, local changes on
`0f324330`. This [synthetic listing](images/manifest.json) used no saved
world or seed. The original report had no screenshot.

### Reproduction and evidence

Run the [directory test](../../tests/server_directory.gd) from the project.

```text
python tools/run_godot_check.py server_directory --require "SERVER_DIRECTORY failures=0"
python tools/run_godot_check.py server_directory --require "SERVER_DIRECTORY failures=0" --isolated-render -- --server-preview --join-failure-preview
```

Receipts under `reports/checks/` retain these attempts.

- `20261214T165404739908Z` reproduced both progress and message failures.
  `20261214T165745139329Z` showed that immediate socket closure discarded
  the guest's report. `20261214T165903830504Z` verified delivery after the
  bounded drain.
- `20261214T170108213863Z` caught a test member name collision.
  `20261214T170133936121Z` passed the expanded receiver test but exposed
  an extra disconnected event after cancellation. That event is now suppressed.
- `20261214T170346090046Z` passed 68 headless checks and
  `20261214T170449671882Z` passed 70 rendered checks including the preview.
  Real loopback ENet reached the native receiver acknowledgement. No world
  payload was transferred. Transport `20261214T165940931488Z` and build stamp
  `20261214T165955496935Z` passed. The generic catch-up reservation was
  declined in `20261214T170219550349Z`. The in-memory check passed all 55
  assertions under the log-only allowance in `20261214T170337397202Z`.

Repeat Servers → Join on the affected independent networks with identical
current builds. Follow the [host and guest events](../../docs/MULTIPLAYER_HOST_JOIN.md#tracing-a-failed-join)
through cache verification, synchronized play and Leave. Preserve the first
failure code and last transfer counters if it fails. Internet entry and the
[two-computer gate](../../docs/WORLD_FOUNDATION_STATUS.md#2026-12-12--public-server-browser)
remain open.

## Timeout during world preparation

**Partial, December 12, 2026.** The client failed 138.230 s after Join.
The host recorded the matching admission deadline. The initial transfer
and verification took 18.219 s from Join. The old logs lack the specific
scene readiness condition that blocked entry.

Rejoin a running local host without clearing the client cache. Observe the
world preparation text and repeat while the host digs or hits a block.
The [receiver](../../addons/world_runtime/native/session_transfer.cpp)
in `eff92597` sends missing-file requests between verified batches.
The [stage logs and results](../../docs/WORLD_LOADING.md#reported-138-second-timeout)
include the interrupted first attempt and the completed restart pair.
The 120-second preparation deadline remains in place. The affected save,
repeated sub-30-second entry and the progress display still need review.
Evidence is from logs and tests. No screenshot establishes the stalled stage.

## Repeat joins with thousands of cached products

Updated 2026-12-12. **Improved, pending a repeat on the reported world.**
The earlier dialog fix shipped in `3ceb87ff`. The timing complaint is
separate. Two local logs show 64.223 s and 64.067 s from request to play.
Both spent about 48–49 s under the old download label. Timings are from
the client's existing action log. No personal world was used for testing.

[Cache inventory](../../addons/world_runtime/native/session_world.cpp)
changed in `45bc3bd8`. [Join feedback](../../addons/world_runtime/world_session.gd)
in `f31ee1bb` distinguishes index delivery and local file checks.
The [public scene](../../demo/world.gd) in `5b1cd7e2` assigns population
startup to the host. A failed rendered run had reproduced a client-side
zombie collision timeout. The [region reader](../../addons/structures/native/region_archive_reads.cpp)
in `ded0aff9` requests priority for missing nearby building data.

[Timings, failed checks and retained evidence](../../docs/WORLD_LOADING.md#repeat-joins-with-a-populated-windows-cache)
include a full same-PC host restart and rejoin. No image comparison or
visual approval is claimed for the progress text. To reproduce, follow the
local-client steps above and rejoin the same running host without clearing
the cache. Check the first joined state against `session.join_requested`
and inspect `session.join_cache` and `session.join_ready`. Repeat after a
long idle interval. Keep the 30 s goal open until repeated runs on the
affected world meet it and the player confirms the new progress text.
