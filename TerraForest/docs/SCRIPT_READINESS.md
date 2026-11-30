# Project script readiness

M01 verified the addon foundation and representative consumers; it did not
execute every gameplay test or certify a production release. A reported editor
parse failure exposed a missing whole-project compilation gate. Normal editor
import alone did not catch all unused test scripts.

The same stale signatures were already present in7479144b. Eleven test scripts
failed directly or through shared dependencies. The correction updates test
adapters to current terrain build/startup, geometry-owner and zombie geometry
contracts. Assertions and production gameplay implementations remain unchanged.
The original failures and rejected compiler-audit teardown attempts are retained.

Run `python tools/check_project_scripts.py` before treating source preparation
as ready. It discovers managed GDScripts automatically, respects `.gdignore`,
hidden folders, links and nested-project boundaries, and uses Godot's compiler
on their actual definitions. It makes no duplicate API inventory. Every invocation
uses a fresh compiler process; ordinary source files are reused in this checkout.
The inspector releases its own compiled resources after checking them, using
state-preserving reload for instantiated resources only in the compiler process.
No on-disk script or game-process definition is changed by that teardown.

This is a compile/load gate. Continue the relevant functional, save/reload,
rendering, cost and teardown checks for the code being changed. Passing it does
not execute every test body or qualify100-player networking, full editor delivery,
the unchanged cold-loading target or the recorded cold shutdown failure.

Evidence is under `reports/script_readiness_20261130/` and
`reports/project_script_compilation/`. The compiler before-check found11 invalid
scripts; the corrected1762-script check passes without parser or shutdown errors.
The actual three terrain overrides pass12 argument-forwarding checks, including
both startup values and the default. Seven API-reference tests pass. Normal
editor import has no parse or duplicate-UID diagnostics. Its remaining nested
ZombieLab-project warning is the engine explaining an already-ignored standalone
project, not a script failure. Generated `dist/` copies now have a tracked Godot
ignore marker; their source/artifact bytes are preserved.

Existing user edits remain intact. The two water-test compatibility replacements
are reversible against the protected original input; all other bytes and saved
world data remain unchanged. Evidence includes this comparison rather than
staging unrelated user changes. No published commit history is rewritten.
