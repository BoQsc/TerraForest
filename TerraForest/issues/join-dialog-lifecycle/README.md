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

## Images

No images captured. Headless UI/lifecycle checks do not constitute rendered or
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
