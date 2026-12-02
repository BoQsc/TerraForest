# ESC Player settings

- Status: Implemented / scoped checks.
- Updated: 2026-10-26. Source and packaged build updated; user review pending.
- Request: Separate player preferences from session actions.

## Headlamp cleanup — 2026-12-02

Removed the Session page's Headlamp on / off button and the Headlamp on/off
status from the shared Esc-menu header. The normal gameplay F shortcut and
headlamp lighting code are unchanged. Other menu entries remain in place.
The Save and quit action is still repeated in the sidebar and Session page;
Session keyboard instructions still overlap the HUD hints. These were listed
for review, not removed.

Godot's `--headless --check-only` parse/compile check passes for the changed
production menu, with exit code 0 and no parser errors. Evidence:
`reports/checks/headlamp_menu_20261202T122243132058Z/run.json`. The focused
source diff changes only the two UI references; this is source verification,
not a new packaged-build or gameplay-lighting qualification. Existing Godot UID
and license notices are preserved. User desktop review remains pending.

The images and packaged verification below are historical and show the older
menu, including its headlamp entry/status.

## Images

![Player settings](images/player.png)
Packaged 1080p, temporary seed 1703: Player contains Third-person camera and
Prefer embedding, including the existing Building-grid fit explanation.

![Session actions](images/session.png)
Same test session: Session retains save/load, headlamp, world browser and quit.
Original captures inspected; [provenance](images/manifest.json).

## Verification / resume

- Existing callbacks, defaults and preference storage remain unchanged.
- Source/package checks pass 18/18: page ownership, both live settings, restoration,
  navigation, session actions, ESC close/capture and default Session reopening.
- The generation regression's UI lookup now uses Player; the full world-generation
  campaign was not rerun for this UI-only change. Its generation logic is unchanged.
- Tests use temporary worlds and disable camera preference-file writes. No player
  saves or existing preferences are changed by verification.
- Human/DPI review remains open; reopen for misplaced controls or lost settings.

[Pack result](evidence/pack.json), [command/build](evidence/pack-run.json),
[test](../../tests/session_player_page.gd).

Reproduce: ESC → Player. A fresh ESC opening still defaults to Session.
