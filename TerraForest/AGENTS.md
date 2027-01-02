# World-building work

## Feature requests

Deliver a clear request through the appropriate game or tool entry point.
Handle routine edits, integration, testing and performance checks without
asking for confirmation. Respect explicit limits and required approvals.
Raise only a concrete decision you cannot safely resolve, such as a choice
between incompatible behaviors. Continue independent work in the meantime.

Trace live callers and inspect recent commits, local changes and prior trials
for overlap. Evaluate existing code against the request before reusing it.
Build a fresh implementation when requested or when the old design would
carry forward defects or obsolete assumptions. Keep prior work recoverable
and isolate any required legacy compatibility from the new logic.

For a replacement, verify the new path and switch callers so each action
has one active owner. Check for duplicate registrations and stale bindings.
Preserve stable IDs, saved choices and explicit fallbacks. Update the existing
issue or contract. If inputs change, reconcile edits and rerun affected
checks. Leave unrelated work intact.

## Multiplayer by default

Include multiplayer in design, implementation and verification without
waiting for a separate request. Follow the [multiplayer checks](docs/EXPERIENCE_CONTRACT.md#multiplayer-coverage).
Keep one authoritative writer for shared state. Exercise host and guest
actions, denied and repeated requests, remote presentation, late join,
reconnect, persistence and return to solo as applicable. Preserve local
settings. For intentionally solo actions, prove that joining a session
blocks the action and cancels pending publication.

Map every changed runtime file to an automated P0 or P1 `multiplayer.*`
contract. Add missing probes using the real owners and check outcomes on
both sides. A player check alone cannot establish multiplayer coverage.
Keep independent peer, impaired network and two-computer reviews open
until verified. Never mark a shared feature solo-only to clear a check.

## Deprecations

Before adding dependencies, reusing assets or updating a fallback, run
`py -3 -B tools/deprecations.py` here. Search by ID, key or path, for
example `py -3 -B tools/deprecations.py res://addons/tf_ranger/assets/Vehicle.glb`.
Review the scope and successor in the [register](docs/DEPRECATIONS.md).
Avoid new uses of deprecated files. Keep required compatibility, saves,
notices and explicit settings intact. A candidate is not a shipped replacement.
Add or update the stable ID in `docs/deprecations.json` in the same change,
including derivatives, evidence and what remains. Keep retired records.
Run `py -3 -B tools/deprecations.py --check` and review `--staged` before commit.

## Asset publication

Use the [unified asset pipeline](docs/ASSET_PIPELINE.md) whenever introducing or
replacing assets. Register each source and applicable roles in
`authoring/assets/catalog.json`, including specialized bake outputs. Follow the
root AGENTS.md publication command. Check receipt freshness and test the actual
runtime consumers, saved choices and fallbacks before staging.

## Background checks on Windows

Use `tools/run_godot_check.py` headless by default or `--isolated-render`
when a check requires graphics. Use the same protected launcher for
ad hoc scripts and new background tools. Never fall back to a visible,
minimized, hidden or offscreen window on the user's desktop. Only run
attended checks that take focus or use desktop input on explicit request.
Keep simulated keys inside Godot. Never read or inject desktop keys, switch
desktops or activate the user's windows in automated tests. Supply scripted
server input through the runner's private pipe. On Windows check
`result.private_desktop` in the runner receipt, including for headless tests.
Use `godot_process.run` or `godot_process.start` for custom Python tools and
`res://addons/world_runtime/check_process.gd` for nested checks. Run
`py -3 -B tools/test_godot_launch_policy.py` after changing launch paths.
See [mouse capture checks](issues/mouse-capture/README.md#background-checks-on-windows).

## Development storage

Follow [Development artifact retention](docs/DEVELOPMENT_RETENTION.md).
Routine storage reservations and receipt-verified local cleanup are authorized
without individual approval. The shared reports, scratch and archive pool is
16,832 MiB with at most 2,048 MiB of concurrent scratch reservations inside it.
Keep the archive, cache, test-world and free-space ceilings in force.

Use the protected runner or hold `storage_operations.reserve` through the
entire write, including failure and cancellation. Reuse fixtures by hash.
Stage disposable input with `op.stage`. Keep two ordinary ready results per
family and verify recovery before retiring older evidence. Give pins an owner,
purpose, review date and release condition. Check the receipt on exit.

Inspect `py -3 -B tools/storage_registry.py` and use
`py -3 -B tools/storage_upkeep.py --apply` while idle. Recheck storage and
try an equivalent smaller verification before escalating an actual hard
limit or a blocked ownership decision. Never add a one-off allowance.
Unfinished cleanup stays visible until reconciled.

## Gameplay frame stability

For [feature work](docs/FRAME_HEADROOM.md#feature-work), verify the requested
behavior, isolate the cost of the new work and check existing paths for
regressions. A speedup is required for an optimization. Keep unrelated
performance investigations separate from feature delivery.

**Compare system cost with deterministic inputs first.** Follow the
[comparison procedure](docs/FRAME_HEADROOM.md#comparing-system-cost).
Establish baseline variability, verify equivalent work and measure CPU
and applicable GPU time, operations, allocations and peak memory. Keep FPS
as secondary context. Use frame intervals to check stalls and deadlines.
For generation changes, run both planners on identical inputs and inspect
the resulting data. Loading the same baked save twice cannot exercise a
generation change. Test gameplay with each version's actual output.

**Do not re-enable dynamic terrain or building occluders for normal play.**
Keep `use_occlusion_culling` off in the project, presets and gameplay
viewports. Never force it on during world initialization. Each streamed
change can trigger a scene-wide rebuild even with just one upload per frame.
Only explicit diagnostics should exercise this path. Fewer draw calls or
faster stationary views do not establish smoother travel.

Prepare all distinct generated town titles during restore. The six-label
limit controls simultaneous display only. Generating a seventh title inside
a streaming callback stalled the main thread for 24.9 ms.
See the [regression rules and checks](docs/WORLD_RENDERING_CONTRACT.md#preventing-frame-time-regressions).

## Public-domain-first policy

Public-domain-first is a core project goal. Use **0BSD for new original code**
(including scripts, shaders, native code, tests and tools) and **CC0-1.0 for new
original assets** (including models, textures, audio, fonts, animations and
non-code authoring data). Follow [contribution and intake rules](CONTRIBUTING.md).
The policy covers human and AI-assisted work, copied snippets, vendored code,
embedded resources and material linked into distributed binaries.

Preserve inherited licenses and notices. Existing CC0 code and 0BSD assets retain
their terms; new defaults do not authorize rewriting their license declarations.
Keep copyright-bearing upstream portions identifiable when modifying them.

Before importing material, record its source/author, version or hash, exact terms,
affected paths and whether it is copied, linked, bundled or only used externally.
Prefer original work and verified default-compatible inputs. Missing license text,
"free", public availability or AI generation alone is not evidence of permission.
Do not copy an implementation and relabel it as original 0BSD/CC0 work.

Use [the license inventory](docs/LICENSE_INVENTORY.md) and
[`license_inventory.json`](license_inventory.json) for existing non-default terms
and provenance gaps. Listed existing use may continue within its recorded scope.
New or widened exceptions require a recorded proposal and an explicit maintainer
decision before admission; inventorying a proposal does not approve it. Routine
maintenance of listed use does not require renewed permission, but upgrades must
be checked for changed terms or new content.

Update provenance, inventory and applicable distribution notices together when
their scope changes. If a retained notice used by the credits viewer changes,
rebuild `assets/credits/notices.json` with `tools/build_credit_notices.py` and run
its `--check` mode. Do not claim a wholly 0BSD/CC0 distribution while exceptions,
unresolved provenance or binary-runtime coverage remain. Inventorying an exception
does not authorize dependency replacement; follow the current task's scope.

## Commit preference

User direction, 2026-12-14. Preserve incremental performance gains. Before
proposing another trial, check the existing implementation and measurements.
Keep the best working version locally runnable with an explicit switch and
the ordinary baseline available. Record what improved, what remains uncertain
and the next test that can resolve it. Disable a problematic path for normal
play without discarding useful work. See the [trial workflow](docs/FRAME_HEADROOM.md#preserving-incremental-progress).

User direction, 2026-12-13. Never commit or submit a regression. Optimizations
require a reproducible improvement without regressions before the
first commit, including opt-in paths and compiled binaries. Keep trials
uncommitted until the [relevant comparisons](docs/FRAME_HEADROOM.md#delivery-order-and-return-criteria)
pass. Missing, mixed or unmatched evidence on affected paths blocks normal
enablement, commits and submission. Preserve failed measurements alongside
the evidence for any gains.

Deliver verified changes in normal gameplay or the requested tool. Confirm
the ordinary launch path, saved choices and relevant multiplayer behavior.
Include simple steps to test the result. A standalone demo or a local
recovery copy leaves delivery open.

Commit and push verified work to `origin/master` by default unless the user
says otherwise. Keep commits focused, include matching Godot UIDs, inspect
the outgoing history and verify remote publication. Preserve unrelated edits.
Do not force-push. Document remaining work without claiming it is complete.

Follow [Finish and preserve work](../AGENTS.md#finish-and-preserve-work) at
each handoff. Fix incidental blockers and retry. Commit verified parts
independently when safe. For blocked changes use the
[local recovery procedure](../.githooks/README.md#local-recovery), verify
the saved paths and name the recovery key and return condition. Revisit
related keys at the next opportunity. Keep the original gates in force.

## Godot identity files

Commit Godot `.uid` sidecars with their corresponding source files. They are
versioned resource identities, not disposable import cache. Let Godot generate
them for new resources, then include them when staging the source; check for
sidecars created by a later import before completing a commit.

This repository provides `.githooks/pre-commit` at the Git root to stage matching
UIDs automatically. Enable it per checkout with
`git config --local core.hooksPath .githooks` when no existing hook configuration
would be replaced. Do not add unrelated source changes or cache/report output
while collecting UID sidecars.

## Unfinished-work tracking

Never silently abandon unfinished work or report partial verification as completion.
Before switching milestones, record any remaining requirement in
`docs/WORLD_FOUNDATION_STATUS.md` (or link its dedicated contract from there).
Record what is missing, why it is deferred, its prerequisite or return trigger,
and the evidence required to close it. Keep failed and unreviewed checks visible.
When a prerequisite is completed, revisit dependent work; update the existing entry
instead of letting a newer progress note imply the old requirement is resolved.
Deferral is not completion. Do not expand excluded features to clear a backlog.

## Visual issue tracker

Use `issues/README.md` for player-visible bugs and partial fixes. Maintain one stable
`issues/<descriptive-name>/` folder per issue, following `issues/TEMPLATE.md`. Keep
status, remaining work, reproduction, code/commits, captioned images and provenance.
Preserve earlier/rejected comparisons. Distinguish scoped engineering verification
from universal resolution and user visual approval. Update the issue/index and
linked foundation status together. Link existing logs rather than moving them.
Keep tracker images out of Godot imports and game exports.

## Mandatory experience checks for every chat

Read [the contract](docs/EXPERIENCE_CONTRACT.md) and [current audit](docs/REGRESSION_STATUS.md).
Run `py -3 -B tools/check_experience.py --plan` before work and again after
edits. Trace changes through the four roles and add missing workflows, paths,
positive assertions and forbidden actions in [the registry](docs/experience_registry.json).
Compare replacements against the previous revision, explicit fallback, fresh
default, Last World and live switching wherever applicable. Preserve evidence
of failures. Never delete IDs or silently reduce scope.

Stage only the intended change. Run `py -3 -B tools/check_experience.py --run --staged`
for affected probes, complete the indicated reviews and run
`py -3 -B tools/check_experience.py --staged` before committing. A blocked or
failed affected check needs resolution. Document issues, scope and return
criteria. Use `--status` for current coverage and `--release` before milestone
qualification. Retain the specialist, performance and visual gates below.

## Design and validation

Before editing the lab survivor GLB, first-person hands, grips or support
poses, follow the [paired hand standard](docs/PLAYER_VIEWS.md#paired-hand-standard).
Check both sides against the unbent source and inspect all five angles.
Report visual changes to the user promptly, including rejected views.

For inventory items or input changes, follow [the item-drop standard](docs/ITEM_DROP_STANDARD.md).
G is reserved for dropping one held item during active gameplay, never from
inventory selections, menus, text entry or developer tools. Every current and future
inventory item must support drop, recollection and save/reload without a per-item
permission flag or required custom drop art. Register items in the shared catalog;
retain the universal pickup fallback and metadata-preserving native transactions.
Run the universal-item, physical-item and G-input regressions when changing these paths.
New dedicated drop bakes should retain authored dimensions in `authored_scale`
and `authored_size` metadata for the default-on original-size preference. Keep
rendered size, physics bounds, placement readiness and pickup targeting aligned;
preserve the compact fallback and canonical save coordinates. Run the
original-size regression when changing that layout.

For world generation, settlement, road, POI or landscape changes, read
`docs/WORLD_BUILDING_STANDARD.md` and `docs/WORLD_GENERATION_STANDARD.md`
before choosing the implementation. Preserve the selected seed, full recipe
and quality limits. Recover from placement conflicts locally and verify
the fallback with a forced failure as well as an unchanged successful plan.

User direction, 2026-11-27: move generation processing into native jobs and
compact, versioned binary records. Follow `docs/NATIVE_GENERATION.md`. Keep
JSON for authoring/inspection and GDScript bridges for scene/UI coordination;
do not add per-cell or per-object GDScript generation loops. Preserve existing
save compatibility and verify equivalent output plus measured cost reductions.

For entity navigation, traversal, pursuit or world-interaction changes, read
`docs/NAVIGATION_STANDARD.md` before choosing the implementation. Reuse the native
route core, declare movement capabilities and interaction permissions, keep one
body-integration owner, and retain explicit blocked/unavailable states and budgets.
Local steering and repeated local horizons do not qualify whole-world navigation.

Keep engineering verification separate from world-quality acceptance. Passing
generation, persistence, movement or performance checks does not override visible
design defects. Inspect relevant generated images before reporting visual success.
Report rejected and unreviewed requirements plainly; do not silently lower the
standard to match the current implementation.

The current northern single-pad district is a development draft, rejected for
terrain fit and visual variety. Prioritize a terrain-fitting block/lot layout over
decorating that rejected layout. Existing user saves must remain intact.

These rules do not prohibit development builds for diagnosis or require additional
user permission. Use short targeted checks, followed by integrated evidence where
the change affects the actual world. Preserve 0BSD and native runtime hot paths.
