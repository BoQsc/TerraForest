# Join dialog survives admission

- Status: Fixed for reproduced case; uncommitted.
- Updated: 2026-12-11. User review: not yet repeated on the correction.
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
