# Inventory search focus and default page

- Status: Fixed for the reproduced keyboard workflow; scoped source checks pass.
- Updated: 2026-12-02. Fix: `fix: focus developer inventory search and reopen Backpack`.
- User review: Pending desktop playtest; no visual acceptance claimed.
- Symptom: Selecting Dev Bag or Dev Shapes requires a second click before typing, and reopening inventory restores the previous page.

## Changes and verification

Selecting either developer tab now focuses its search and selects the existing
query so typing replaces it. Ordinary menu refreshes preserve the user's text
selection. Tab closes inventory while search owns focus; opening inventory starts
on Backpack. Explicit developer-page and map navigation still select their own
destination after opening the shared inventory shell.

The actual-world [input regression](../../tests/text_input_focus.gd) sends Tab,
viewport mouse clicks and typed M/G input. All **22 assertions pass**, including
both developer tabs, replacing a prior query, unchanged carried items, closing
with focused search, and Backpack reopening after developer and Journal pages.
Evidence: `reports/checks/20261202T100241829353Z/run.json` and `console.log`.

The initial generic-runner attempt was blocked by storage admission
(`20261202T095916194418Z`). The next run exposed incorrect test mouse-event
routing and the sandbox's inaccessible Windows certificate store
(`20261202T100052374476Z`); it is retained as a failed check. The passing run uses
viewport mouse coordinates and normal Windows runtime access. Audited checks
declare 2 MiB headless logs/receipts and zero saved-world allocation. Storage
limits were unchanged; no save, export, world copy or screenshot was created.

Required regressions also pass: universal-item **1,273** assertions
(`20261202T100404075354Z`), physical-item **196**
(`20261202T100429237215Z`), and actual G-input **33**
(`20261202T101243136958Z`). Together with the 22 input assertions, this is
**1,524 passing assertions**. Each run's `run.json`, `console.log` and engine log
remain under `reports/checks/<timestamp>/`.

G-input attempts `20261202T100456096753Z`, `20261202T100652393034Z` and
`20261202T100907369242Z` fail before the inventory scenarios because Godot's
headless display always reports a visible mouse, even after explicitly requesting
capture. The passing check uses the existing isolated Windows rendering desktop,
sets the gameplay capture precondition after menus, and disables screenshots with
`--no-captures`. Runtime mouse ownership is unchanged. This rendered input mode
also declares 2 MiB of logs/receipts and zero saved worlds.

Reproduce the passing G-input check with:

```text
python tools/run_godot_check.py drop_key_standard --isolated-render --timeout 120 --require "DROP_KEY_STANDARD checks=" -- --no-captures
```

## Reproduce / remaining

1. Press Tab, then select Dev Bag (objects/items) or Dev Shapes (blocks).
2. Type immediately; return to the tab and type to replace its selected query.
3. Press Tab while search is focused, then Tab again: Backpack opens.
4. Repeat after visiting Journal or another inventory page.

Desktop user review remains pending. Resume this issue if typing reaches gameplay
or a fresh Tab restores a different page. Evidence is keyboard/state based; no
new images were captured for this input-only correction. Earlier inventory UI
captures remain in [player navigation and menus](../player-navigation-menus/README.md).
