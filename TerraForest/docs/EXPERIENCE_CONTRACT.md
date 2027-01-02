# Experience contract

Every change gets an impact review. Keep the promises people rely on when a
menu, input owner, player body, addon or network path moves. See the
[registry](experience_registry.json) and [initial audit](REGRESSION_STATUS.md).
The checker, dashboard and replacement comparison share one CLI.

## Workflow for every chat

Run from TerraForest. The scripts use the Python standard library. Run
`git config --local core.hooksPath .githooks` at the Git root on a new
checkout without existing hooks. Integrate the repository checks into any
existing hook instead of replacing it.

| When | Command | What it establishes |
|---|---|---|
| Before work and after edits | `py -3 -B tools/check_experience.py --plan` | Affected IDs, unique probes, specialist reviews and unmapped changes |
| Review one promise | `py -3 -B tools/check_experience.py --plan --id player.flight` | Relevant test selection even on a clean tree |
| Before changing behavior | `py -3 -B tools/check_experience.py --run --id player.flight` | Baseline using the ordinary implementation. Repeat with each affected ID. |
| During iteration | `py -3 -B tools/check_experience.py --run` | Run affected protected checks against the working files |
| Before commit | `py -3 -B tools/check_experience.py --plan --staged` | Inspect only the staged paths. Review any omissions. |
| Verify the candidate | `py -3 -B tools/check_experience.py --run --staged` | Run tests for the index when the relevant working files agree. Existing matching results can be checked directly with the next command. |
| Required gate | `py -3 -B tools/check_experience.py --staged` | The pre-commit hook repeats this without launching a game. Unrelated docs still get structural and replacement checks. |
| Compare a replacement | `py -3 -B tools/check_experience.py --base HEAD~1 --plan` | Compare IDs and promises with the chosen pre-change revision, including deleted paths. Omit `--plan` to enforce affected evidence. |
| Broad integration or nightly run | `py -3 -B tools/check_experience.py --run --all` | Run every registered automated variant and report all remaining reviews. No automatic schedule is installed. |
| Measure current coverage | `py -3 -B tools/check_experience.py --status --json` | Per-role and per-priority totals, statuses, receipts, run counts, last passes and regression flags |
| Audit retained history | `py -3 -B tools/check_experience.py --history --json` | Count old passes, failures and blocked attempts per driver. Inspect the latest receipt for each state before comparing variants. |
| Release or milestone | `py -3 -B tools/check_experience.py --release` | Require every workflow, including specialist and physical reviews. This gate is currently red. |
| Maintain the checker | `py -3 -B tools/test_check_experience.py` and `py -3 -B tools/check_experience.py --check` | Offline tests and registry integrity. The latter does not run gameplay. |

The initial plan cannot infer the intent of a clean checkout. Trace the
feature through producers, permissions and consumers. Select IDs explicitly
before editing. Confirm the plan after stage. Never assume that no match
means no impact. New and changed code in the player, HUD, game session
and co-op packages must map to a contract. The tool also reports other
unmapped runtime changes for judgment. Add the right paths to the registry
before relying on the result. Area patterns are project-relative and
`*` includes subdirectories. Keep relevant tests, native sources, resources
and provider configuration in scope.

## Multiplayer coverage

Plan multiplayer behavior with the feature. Trace a request from input to
the host, the resulting state back to the guest and any saved or replayed
state. Identify what stays local, such as a camera or volume setting.
Prefer the existing authoritative owner and transport. A second simulation
on the observing client can duplicate rewards, sounds or damage.

The [checker](../tools/check_experience.py) requires a P0 or P1
`multiplayer.*` contract with an automated probe for **each** changed runtime
path. It checks project.godot and scripts, native code and libraries, scenes,
resources, configuration and shaders under addons, demo, vehicle_demo and
mods. The exact extensions are in `RUNTIME_SUFFIXES`. Include other relevant
inputs in the contract even when they are outside this list. Changes to
registered inputs and tests also select their contracts.

1. Run `py -3 -B tools/check_experience.py --plan --json`. Resolve each
   `multiplayer_gaps` entry in the [registry](experience_registry.json).
   A player mapping, a review alone or a probe for a different file cannot
   clear a gap. Use the smallest area that captures the actual dependencies.
   The checker can select tests by path. Inspect the assertions to establish
   that they exercise the new behavior.
2. Verify local and remote outcomes. Check permission and reach at the
   authority, stale or repeated messages, delivery to the intended peers,
   late join, disconnect, rejoin, save and reload, and return to solo as
   applicable. Check that denied actions leave state unchanged. Exercise
   intentionally solo features in a shared session and during a transition
   into one. Keep the documented limitation visible.
3. Use `--plan --staged`, `--run --staged` and `--staged` for the candidate.
   The hook checks coverage and matching receipts without starting Godot.
   A rename checks both paths. A deleted file can retain its wildcard owner.
   When removing an exact mapping, document the migration on its stable ID
   and retest that ID. A previous mapping cannot cover a new file.

Examples of what the automated checks establish and what remains separate

| Area | Automated evidence | Additional verification |
|---|---|---|
| Places | Rotated start with controlled support, independent bodies, reconnect and journal replay of a planted trunk | Real furnished start, host and guest harvesting and independent reload |
| Workshop | Reject all three solo layout modes and cancel preparation on network entry | Shared bulk construction remains unsupported |
| Trading | Guest range and stock, stale quotes, fare ownership, cancellation and disconnect | Two-process trade and reconnect on a generated island |
| Presentation and sound | Both player selections, visible remote tools, gait and crouch, distinct swing and placement cues, local and spatial audio ownership | Listening and visual review on separate computers |
| Join, recovery and building | Local ENet return, activation order, world replay and collision readiness | [Impaired travel and Save](COOP_GAMEPLAY_MILESTONE.md) and [two computers](COOP_TWO_COMPUTER_VALIDATION.md) |

Use the shared [co-op observations](../tests/coop_capture.gd) in the host,
client and [rendered character check](../tests/human_presentations.gd).
Survivor animates a held mesh through the hand controller. Original uses
equipment meshes and animation clips. Check the visible mesh and action
against the replicated item and cue, including a hidden actor and a repeated
swing. A received item ID alone cannot establish what an observer saw.

Use `--status` for the current receipts. A passing local probe covers its
specific assertions. Keep outstanding reviews on their existing contracts.
Only the complete `--release` check can qualify the milestone.

## What to preserve

- **P0** protects playability, saves, authority, ownership and critical
  shortcuts. **P1** covers routine interactions and recovery. Both require
  current passing automated evidence on affected commits. A high-priority
  path with only specialist coverage requires a reviewed record.
- **P2** covers secondary flows and **P3** covers polish. Keep findings
  visible. All priorities count for release.
- A shared file may trigger both automated checks and a broader review.
  The hook enforces the automated subset there. Each wider review stays
  visible and blocks qualification. Complete applicable specialist reviews
  before shipping a change. The hook cannot decide whether a player
  experience has been visually accepted.
- Check **player** input, movement, inventory, saves and recovery.
  Check **developer** entry, free tools, search, overlays and return.
  Check **admin** grants, explicit denials at UI and authority, scope,
  expiry and revocation during pending work. Check **multiplayer** host,
  guest, connection loss, rejoin, state convergence and return to solo.
- Measure real outcomes. A shortcut test should inject events inside Godot,
  observe motion or inventory changes, check cancellation and ensure the
  action fires once. A menu button or a permission flag alone is insufficient.
  Pair an allowed action with forbidden contexts and alternatives.
- Record new failures and prior evidence in the [issue tracker](../issues/README.md)
  and link unresolved work from [foundation status](WORLD_FOUNDATION_STATUS.md).
  Reproduce, correct, repeat the same workflow and compare downstream effects.
  Keep [cost](FRAME_HEADROOM.md), activation, export, storage, licensing and
  visual reviews independent.

## Replacing an implementation

For an example, run `py -3 -B tools/check_experience.py --run --id multiplayer.presentation`.
This selects the full default session and explicit Original. Each must
print at least 257 passing assertions and the same required outcomes for
torch playback and cleanup, reload audio and cancellation, firing and
both vehicle exits. A truncated run fails even if the final marker prints.
The focused authority probe has a separate identity
and cannot qualify either full session.

1. Preserve the stable ID. Record the old behavior, current evidence and
   any known failures before the first edit. Use the same input sequence,
   state, permissions and assertions on old and new implementations.
2. Cover the fresh default, explicit fallback, saved selection, Last World,
   live switch in both directions and packaged launch wherever applicable.
   Include failed operations, cancellation and ownership restoration. Restore
   the same gameplay state and persisted data. Keep existing user choices.
3. Add the new owner to the same contract. Keep both paths while both are
   supported. Run the affected commands against the new version and compare
   with the pre-replacement revision. Use the [deprecation register](DEPRECATIONS.md)
   for retirements. A candidate implementation does not authorize removal.
4. The comparison rejects deleted IDs. A lower priority, lost assertion,
   changed promise, removed path, driver or variant requires a new
   `decision` on each affected ID. Cite actual maintainer direction, the
   replacement and evidence. A decision cannot excuse a failing check.
   Inspect the test body as well. A string comparison cannot prove that
   the underlying assertion remains meaningful.

## Evidence and measurement

The denominator includes every selected contract once. A contract passes
only when all its probes and applicable reviews pass. One probe can protect
several IDs. The JSON also separates individual probe runs from assertion
counts. `assertions` counts printed PASS lines and is null when a driver
only prints a summary. A newer failure after a previous successful run of
the same probe is flagged as a possible regression. Confirm causation by
comparing the receipts, fixtures and implementations. A newer blocked run
also prevents reuse of an older success.

The runner adds a scoped source digest to the command in the normal
`reports/checks/<UTC>/run.json`. It includes the registered contracts,
probe variant, driver and Git blob identities of mapped inputs. Working
changes are hashed with Git's clean filters. The checker verifies the
variant, required output, individual outcome lines, successful exit,
diagnostics, Windows private desktop, native DLL hashes and unchanged
session fixture. The engine identity, revision and dirty files remain in
the original receipt for investigation. This is scoped evidence. It
does not prove an unlisted dependency, fresh compilation of native code,
an export, an unseen save or another machine.

The local gate reads the newest 300 runner receipts and accepts matching
results up to seven days old. These are initial operational defaults.
Missing, stale, failed, archived and blocked proofs never count as current
passes. Old untagged results remain historical. Cold evidence remains valid
history under [retention](DEVELOPMENT_RETENTION.md). Rerun the bounded
probe for a current gate. The checker creates no separate report tree
and never launches a visible window. The protected runner owns storage
reservation, test isolation, logs and retention. Use its normal admission
and keep the read-only fixture pinned. Never create a world to clear a gate.

For specialist or physical checks, use `--plan --json --id multiplayer.devices`
to obtain the current review source digest. Run the linked procedure,
record scope, actual outcomes, build, reviewer and receipt links in a
versioned note, then add a `verified` object inside that ID's `review`.
Set `source` to the digest, `reviewer` to the actual reviewer and
`evidence` to the project-relative Markdown note under docs or issues.
A changed input invalidates the review. Only record a completed pass.
These records are human attestations. Never infer them from local smoke
runs. If a specialist workflow becomes automated, retain its ID and
requirements and explicitly document the change in coverage.
