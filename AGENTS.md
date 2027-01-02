# TerraForest repository instructions

## Implement requested features

A clear implementation request authorizes the necessary edits, integration
and checks within scope. Make routine decisions and deliver the feature
through its normal entry point without asking again. Handle performance
as part of the work. Keep routine measurements brief in updates unless
they affect delivery. Respect explicit limits and required approvals.

Check recent commits, staged, unstaged and untracked work, live callers
and prior trials to find overlap and protect work in progress. Choose the
design from the current request and verified requirements. Reuse code only
where it fits. Implement afresh when requested or when extending old code
would carry forward stale assumptions, defects or unnecessary dependencies.

Keep valuable prior work recoverable without making the new implementation
depend on it. Preserve required behavior, stable IDs and saved choices.
Recheck overlapping edits before writing and committing. Coordinate conflicts
while continuing independent work. Never reset, stash, overwrite or commit
unrelated changes.

Ask once, only for a consequential decision you cannot safely resolve,
such as incompatible requirements or unavoidable loss of work. Explain the
specific conflict. Unrelated changes and open project-wide performance
targets alone are no reason to pause.

## Multiplayer is part of every feature

Implement shared gameplay for the host and guests in the same change.
No separate request or approval is needed. Use the existing session and
replication owners. The host validates identity, permission, reach and
revision before changing state. Test an accepted request, rejection without
side effects, duplicate delivery, disconnect and rejoin, save and reload,
and return to solo wherever applicable. Check what other players see and hear.

Keep local preferences local. For deliberately solo features, test refusal
in a shared session, including work already in progress. Never silently
restrict a requested shared feature to solo. Preserve documented fallbacks
and report any differences between solo and multiplayer.

Map each changed runtime path to a relevant automated P0 or P1
`multiplayer.*` contract in the [experience registry](TerraForest/docs/experience_registry.json).
Include the actual network boundary or denial in its assertions. Resolve
multiplayer gaps in the plan before delivery. Local checks, independent
processes and two physical computers provide different levels of evidence.

## Check deprecations before extending or replacing anything

Run `py -3 -B TerraForest/tools/deprecations.py` from the repository root.
Pass a name, stable key or path to see the affected files, evidence,
successor and remaining work. Follow the [register guide](TerraForest/docs/DEPRECATIONS.md).
Prefer the verified successor for new work. Maintain required compatibility
and saved choices. Never infer deprecation from a filename or generator.
Record decisions and migrations in `TerraForest/docs/deprecations.json`,
retain retired IDs and run the tool with `--check` and then `--staged`.

## Use the unified asset pipeline

For every new or replacement asset, follow the [asset pipeline guide](TerraForest/docs/ASSET_PIPELINE.md).
Register the stable asset key, provenance, source, applicable roles and
intentional fallbacks in `TerraForest/authoring/assets/catalog.json`. Use the
shared publisher or register a specialized bake there. Never hand-edit generated
art or assume a first-person replacement updates every view. From TerraForest run
`py -3 -B tools/run_godot_check.py bake_assets --isolated-render --require "ASSET PUBLICATION current" -- --publish`,
verify the current receipt headlessly and exercise each affected role.
Include the sources, role bindings, published outputs and receipt together.

## Keep desktop focus, keyboard and mouse free

Run unattended Godot work headless whenever possible. For Windows checks
that need graphics, use `TerraForest/tools/run_godot_check.py` with
`--isolated-render`. For custom tools use `TerraForest/tools/godot_process.py`
or `res://addons/world_runtime/check_process.gd` for nested checks. Never hide or
move a window offscreen as a substitute for isolation. If isolation fails,
stop that check. Even headless automation must use the protected runner.
Never activate desktop windows, monitor real keys or inject desktop input
during automation. Reserve interactive launches, real desktop input and
`--visible-render` for explicitly requested attended work.
See the [mouse capture checks](TerraForest/issues/mouse-capture/README.md#background-checks-on-windows).

## Authoring locations/places/pois/buildings

When asked to create a location, place, POI or building, use TerraForest’s
Places authoring pipeline. Start with the
[Places authoring guide](TerraForest/addons/addon_places/AUTHORING.md).

## Extend existing game systems

Trace the live system that owns the requested behavior before implementing it.
Use its normal authoring, runtime, saving and multiplayer paths. If it cannot
support the design, explain the gap and the improvement or rework needed,
then address it in the shared system. Do not silently build a parallel
implementation for a location, preview or addon. Keep the approved visual
quality and density when fixing the underlying behavior.

## Addon activation

The saved addon selection is the normal way to enable a feature. Ship its
current verified behavior and runtime assets with the addon. A normal
launch, Last World and a live switch must activate the same implementation
without developer flags, environment variables or local build output.
Respect explicit settings and keep the fallback switchable. See the
[activation checks](TerraForest/docs/ADDON_WORKFLOW.md#normal-addon-activation).

## Mandatory experience checks for every chat

Before changing the project, read the [experience contract](TerraForest/docs/EXPERIENCE_CONTRACT.md)
and [audit](TerraForest/docs/REGRESSION_STATUS.md). Run
`py -3 -B TerraForest/tools/check_experience.py --plan`. Identify affected
player, developer, admin and multiplayer workflows, including callers,
saved choices, denied actions and any unmapped paths. Add missing contracts
and reproduce affected behavior before editing. Repeat the plan after edits.

Keep stable IDs and proof for both old and new implementations. Before
committing, run the affected protected probes, check the staged change with
`py -3 -B TerraForest/tools/check_experience.py --staged` and resolve affected
failures. Never bypass the hook, weaken a check to match a replacement or
report missing, stale, blocked or partial evidence as a pass. Record open
issues and require the complete gate before declaring a milestone qualified.
These checks supplement the existing cost, design, storage and activation rules.

## Gameplay frame stability

**Measure affected systems using deterministic inputs.** For a new feature,
verify the requested behavior and account for its added work separately
from the cost of existing behavior. A feature need not produce a speedup.
Scope checks to the affected paths and their consumers. Documentation-only
changes need no gameplay benchmark.

Run the unchanged version twice to measure noise.
Compare the same work and outputs before and after the change. Record
operation counts, CPU and applicable GPU time, allocations and peak memory.
Check downstream work wherever outputs differ. FPS is secondary context.
Never use an FPS gain, loss or flat result to decide subsystem cost.
Follow the [comparison procedure](TerraForest/docs/FRAME_HEADROOM.md#comparing-system-cost).

**Keep measured improvements and build on them.** If a component improves
but gameplay results are mixed, preserve the trial and its reproduction
command while investigating the remaining cost. Keep unverified paths
disabled and uncommitted during that work. Resolve the specific blocker,
then integrate and publish the verified improvement. Do not discard it or
wait for the whole game to reach 61 FPS.

**Verify the change before enabling it in normal play, committing it or
submitting it.** Features must meet applicable budgets without regressing
existing work. Optimizations must reduce measured cost. Correctness fixes
must reproduce and resolve the defect without a cost regression. Missing,
mixed, inconclusive or failing evidence on affected paths blocks those steps,
including for opt-in code and native binaries. Preserve the work and keep
investigating.
Follow the [performance checks](TerraForest/docs/FRAME_HEADROOM.md#delivery-order-and-return-criteria).

**Keep streamed terrain and building occlusion off in normal play.** Forcing
it on caused scene-wide rebuilds during travel. Never enable it in project
defaults, graphics presets or world startup. Keep town lettering preparation
independent of the live label limit. Read the
[regression rules and measurements](TerraForest/docs/WORLD_RENDERING_CONTRACT.md#preventing-frame-time-regressions)
before changing rendering, streaming or model publication.

## Public-domain-first policy

TerraForest's goal is freely reusable project code and assets: **0BSD for new
original code and CC0-1.0 for new original assets**. Read [contribution and intake
rules](CONTRIBUTING.md) before adding or importing material. This policy applies
to human and AI-assisted contributions throughout the repository.
Admission defaults cover material copied into, linked into or distributed with
project work. Track external development tools separately; existing tools may
continue to be used under their terms.

Preserve existing licenses, authorship, notices and provenance. The defaults are
prospective; they do not relicense inherited work or third-party components.
Existing exceptions and unresolved evidence are recorded in
[the inventory](TerraForest/docs/LICENSE_INVENTORY.md) and its
[machine-readable records](TerraForest/license_inventory.json).

Do not add or silently widen a non-default or unknown-license exception. Record
its exact source/version, affected paths, terms, purpose and proposed disposition
for an explicit maintainer decision before admission. Existing listed use may
continue within its recorded scope; normal maintenance does not require renewed
permission for that existing use. Recheck provenance and terms on upgrades.

For changes inside `TerraForest/`, also follow `TerraForest/AGENTS.md`, including
its focused-commit, identity-file and verification rules.

## Branch workflow

- `master` is the current development integration, not a production-release claim.
- Develop directly on `master` by default, using focused commits and relevant tests.
- Do not create feature branches or worktrees unless the user requests them.
- Coordinate parallel chats before overlapping edits, native builds or exports;
  serialize conflicting work rather than silently creating another branch.
- Tag approved playtest/release milestones. Keep known limitations explicit.
- Audit unique commits and worktree ownership before retiring old branches; do not
  rewrite published history or force-push as part of routine integration.

## Finish and preserve work

Deliver features, fixes and improvements through the ordinary game or tool
entry point. For gameplay, verify what a player gets on a normal launch
with the shipped assets, defaults and saved choices. Exercise new and
existing worlds where relevant. Include host and guest behavior. A preview,
isolated test, developer flag or recovery copy alone is unfinished work.
Give the user the shortest in-game steps to try it, including when a fresh
world or a particular selection is required.

Commit each verified, self-contained change and **push it to origin/master
by default** as soon as it is ready, unless the user says otherwise.
This is standing authorization for ordinary fast-forward publication of
verified project work. Inspect the destination and outgoing commits. Push
the reviewed tip and confirm it is on the remote. Never force-push, publish
recovery refs or include unrelated unreviewed work. If the remote advances,
preserve concurrent edits, reconcile safely, recheck and retry.

Fix small blockers and retry in the same task. Isolate unrelated staged
work and split independently testable changes when possible. Never weaken
a gate, separate a required dependency or wait for an unrelated milestone.

At the start of related work, check `py -3 -B TerraForest/tools/work_recovery.py list`
and revisit any blocker that has cleared. Before lengthy checks, a handoff or
a blocked exit, [save the reviewed changes](.githooks/README.md#local-recovery)
under a named recovery key. Include new files and matching sidecars. Use
only owned hunks in shared files. Verify the saved scope with `show`. A
recovery copy is temporary protection while resolving a blocker. It carries
no approval to enable code and does not complete delivery.

Before finishing, compare the task's staged, unstaged and untracked paths
with the actual commits. Report the commit hash and remote status for each
finished change. If publication fails, retry and report any unpushed commit.
For anything left over, report the recovery key, specific blocker and next
check. If preservation failed, say so and keep working on recovery. A dirty
checkout belonging to other work is never a reason to commit it.

## Generated storage

- Agents have standing authorization for bounded development work and verified
  local cleanup under [the storage policy](TerraForest/docs/DEVELOPMENT_RETENTION.md).
  Proceed without requesting individual allowances. Do not add a per-study
  budget exception, reset a starting total or bypass the shared reservation.
- Use the existing main checkout for routine work. A test label is not a reason
  to create a worktree, source copy, full export or new saved world.
- Reserve planned peak growth before allocation. The protected runner does
  this for its child. For custom work use `tools/storage_operations.reserve`
  from TerraForest, release on all exit paths and reconcile leftovers before
  finishing. Report any pending cleanup with its owner and receipt.
- New launchers must declare planned output and an archival lifecycle. Reuse a
  fixture/build by hash when it is unchanged; keep at most two ordinary ready
  copies per test family unless a documented `.retain`/`RETAIN_READY` pin applies.
- On pressure, reuse verified inputs, run idle `py -3 -B tools/storage_upkeep.py
  --apply` from TerraForest, remeasure and choose a smaller equivalent check.
  Wait for active reservations when appropriate. Escalate only if a hard limit
  must change, protected evidence needs a decision or ownership remains unclear
  and blocks required work. Never evict saves, pins, unknown files or evidence.
  Restore cold evidence into a new inspection directory when needed.
- Keep tool responses compact: report summaries and artifact paths instead of
  dumping whole traces, inventories, embedded image data or long logs into chat.
  Preserve full evidence in the bounded artifact lifecycle.
