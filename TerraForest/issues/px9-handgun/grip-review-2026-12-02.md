# Eclipse static grip review — 2026-12-02

## Commit authorization — 2026-12-03

The user explicitly requested committing all work from this chat. This saves
the current optional idle-grip preview, its authoring/inspection tools, reference
provenance and review history. It does not propagate the pose through animation
clips or close the documented right-hand defects and remaining visual review.
Earlier no-commit statements below describe the preceding review stages.

## Circled support-hand gap follow-up

The user supplied an in-game screenshot with the new toggle enabled, marking
the separated thumb/finger area. The follow-up uses the unchanged source/game
skin, with no studio welding or corrective smoothing. `support_contact08`
coordinates support-palm placement, thumb opposition and the index/ring wrap.
It is now installed in the existing preview toggle after native-render review.
User visual acceptance remains pending; no animation clips or mesh assets changed.

The matching unsmoothed baseline has 50 inter-hand crossing triangle pairs;
the new candidate has zero, with no new left-hand weapon penetration or distal
self-intersections. Minimum thumb-surface separation falls from 15.77 to
3.65 mm (nearest-eight sample mean 22.61 → 9.79 mm). Maximum left-hand edge
stretch ratio falls from 2.39 to 2.07; edges exceeding 1.6 fall from 17 to 7.
These are finite sampled diagnostics, not a claim of perfect anatomical fit.
Right-hand defects are unchanged: 13 distal crossing pairs and approximately
2.7 mm maximum index/thumb weapon penetration in this unsmoothed audit.

Earlier contact03/04 attempts increased crossings; contact05 cleared the hands
but stretched the thumb web excessively; contact06 introduced thumb/index
self-intersections. They are retained, not installed. Contact07 supplied the
improved thumb/palm section; an actual-surface fit of the complete index and
ring chains removed its remaining 27 inter-hand crossings for contact08.
Reproducible recipes: `close_support_grip.py --variant=7`, followed by
`fit_support_fingers.py`; independent strain/clearance check:
`check_support_skin.py`. Evidence is in
`reports/px9_grip_review/support_contact03/`, within one admitted 512 KiB
review allocation. `contact_gap_recompression.json` records 184,365 bytes of
hash-verified lossless recovery enabling admission, with no budget change.

Native before/after comparison: [previous grip](../../reports/px9_grip_review/support_contact03/current_game_mesh.jpg)
and [revised grip](../../reports/px9_grip_review/support_contact03/08_game_mesh.jpg).
These use the live game mesh/camera on a neutral inspection background.
The [actual world capture](../../reports/px9_grip_review/support_contact03/candidate.jpg)
uses the installed runtime toggle, Forward+, the ordinary 75-degree camera and
a temporary world; only the hotbar is hidden to expose the hands. Its
[close-up](../../reports/px9_grip_review/support_contact03/candidate_closeup.jpg)
is an unaltered-area crop (700,440,340,280) from that capture.

The current-pose regression passes **107 checks, zero failures**. Render,
regression and world capture all exit 0; `run.json` and `result.json` retain
the evidence. The first render reservation timed out behind other profiling;
the retry kept one reservation through inspection, checks and world capture.
The world log retains an unrelated existing `general_world.png` export-loading
warning. No saved world or exported build was created. `runtime_before.json`
preserves the prior toggle data. The installed data SHA-256 is
`9fd5d1b5bb6859f784f3945b04aa5dae1750e9a7c200533dff2d57bc989e4433`.

## In-game comparison toggle

At the user's request, **Esc → Player → New Eclipse grip (preview)** switches
between the original grip and the current support_contact08 bone pose on the actual game mesh.
It defaults off and remembers the selection in ordinary sessions. It changes
the relaxed first-person hold only; movement, aim, firing, reload, inspect,
equip and holster retain their authored poses pending animation approval.
Turning it off restores the original bones and mount immediately. No source
animation or mesh is rebaked. The studio-only seam/surface corrections are excluded.

The normal-world comparison completed in
`reports/px9_grip_review/gameplay_formation02_normal/`: `baseline.jpg` and
`candidate.jpg` show the actual temporary gameplay scene, ordinary HUD and
75-degree camera in Forward+. Its receipt reports both images present, exit 0
and unchanged source inputs. Baseline bone transfer error was below 0.001 mm.
Earlier Compatibility/developer-toolbar captures are diagnostic only.

The toggle makes the current candidate available for review; it does not close
the contact defects below or constitute acceptance/permission to commit.
Verification: the expanded `tests/px9_handgun.gd` passed **107 checks, zero
failures**, Godot 4.7.2, exit 0. Checks cover immediate switching, all-bone
restoration, stable weapon placement across deferred updates/repeated frames,
unchanged action clocks, action/aim/third-person exclusion, holster/re-equip,
and the existing paired clips, reload, shot and inventory contracts. The menu
script also loads. This is engineering verification, not new visual approval.

Two report-backed launches were refused by the pre-existing archive excess
(`reports/checks/20261202T160643513465Z/run.json` and
`reports/checks/20261202T160952421134Z/run.json`). Five hash-verified lossless
recompression receipts `reports/px9_grip_review/toggle_archive_recompression*.json`
record 1,093,389 bytes recovered; no manifest or decoded evidence changed.
The remaining archive excess still prevented report admission. The successful
check therefore ran under the cooperative runtime reservation with **zero new
reports, worlds, imports, captures or builds**, retaining console evidence in
the chat. `--log-file NUL` prevented log creation; Godot emitted the expected
reserved-pipe/log-open diagnostic, followed by all 107 passing assertions and
exit 0. This logger diagnostic is separate from the passing fixture checks.

Godot's UID service generated the new script identity through the targeted
`prepare_grip_toggle_uid.gd` utility; its `.uid` sidecar is included alongside
the source. No editor-wide import was needed. No commit was made.

## Latest complete-section result: still rejected

`sections_formation02` is the latest useful diagnostic assembly, **not an
approval candidate**. It renders complete isolated right/left sections and
combined side/rear views. Right middle/ring/pinky skin clears the weapon to
within 0.64 mm and the independent audit reports no same-hand distal crossings,
but it still reports 48 inter-hand crossing triangle pairs, up to 3.06 mm index
and 2.89 mm thumb weapon penetration, and a visible support-palm gap. Its receipt
reports render completion and unchanged source inputs. Remaining work is the
support palm/thenar orientation and coordinated thumb opposition while retaining
the primary wrap and ordinary finger volume. Closure requires a solid two-view
helper match, independent contact checks, and then user validation.

`sections_formation01` seats the support palm closer but fails with 119
inter-hand crossings and deep primary-finger penetration. Its four renders
completed; its launcher failed the final 16 KiB receipt-reserve assertion.
`recovery_receipt.json` records that failure and exact owned files within the
original 256 KiB allocation (251,754 bytes including recovery metadata).
The subsequent launcher declares 320 KiB for four section/combined captures.

`sections_contact01` assembles primary formation02 with support formation01 and
tests bounded static contact deformation on a private posed mesh. It is also
**rejected**: 140 vertices changed, primary thumb/palm weapon penetration cleared,
but 169 inter-hand crossing pairs, new same-hand crossings and visible surface
distortion remain. This is not a viable runtime corrective. Do not propagate
these surface offsets or treat smoother seams as correct hand anatomy.

The earlier travel-limit explanation was incomplete: expanding the allowed
travel did not close the support hand (`fit07` chose 41 mm inward travel).
Weapon-space inspection exposed the more important issue: support knuckles were
roughly 50 mm ahead of the primary knuckles. The anatomical pass repositions the
whole support palm and opens its proximal finger hinges; fitting collisions by
translation alone then separates the palm again. Next work must change the palm
orientation and thumb opposition together, rather than increase travel bounds
or project already intersecting skin onto surfaces.

Capture admission was eventually recovered without another budget increase.
`section_partial_recovery.archive.json` cold-retained 48 exact members totaling
1,179,901 bytes. `section_archive_recompression.json` records verified lossless
re-encoding of 575 existing chunks, saving 556,129 archive bytes while preserving
decoded hashes. `section_remaining_rejected.archive.json` then cold-retained
nine further exact members totaling 384,132 bytes. The earlier failed archive
attempts retired no unique evidence. Shared budget defaults are unchanged;
only the user's approved 2 MiB process-local review allowance applies.

The shipped blend and motion-source SHA-256 values remain
`459443df052272de56da1fbed37b32e9f8ea1578e5de6c87f6685c5bafdc7034` and
`09fe305c54b9cb3518566ab0b4dcbf6df315469e621c210335d2c0597d6e4e9b`.
No runtime assets, animations, staging or commits were changed. Four new
section/contact authoring modules compile and the native renders ran, but these
engineering checks do not qualify the pose. The requested helper-matching
preview remains unfinished; there is no acceptance request for these failures.

Current review is organized into complete anatomical sections: primary palm,
thumb web and all fingers; support palm and coordinated finger stack; then
combined solid side/rear inspection. No micro-adjustment is an acceptance
milestone. `projected_fit04` through `projected_fit06` remain rejected internal
studies. 06 raises the grasp relative to the actual game's shorter trigger
guard, but leaves an open support loop and distorted thumb base. Its left wrist
uses 42 mm of the 45 mm inward travel allowance while the little finger splays
43 degrees. `fit07` expands support-palm travel and fits the four fingers as a
coherent stack with bounded splay, curl ranges and neighboring-finger coupling.
That change is prepared, not yet visually qualified.

Mesh inspection found one connected weighted component per digit, not detached
finger-weight islands. Private `projected_surface01` repairs five near-duplicate
boundary vertices and applies weighted corrective smoothing; its visible seam
repair does not fix the rejected pose. This remains a private preview mesh,
not an exported or animation-qualified replacement. `surface02` section capture
was refused before output allocation by the shared report cap.

The user explicitly approved an additional 2 MiB of **process-local** report
allowance for this consolidated pose review on 2026-12-02. Launchers record the
effective limit and declare 256 KiB per capture; shared defaults are unchanged.
Admission still refused the first fit07 launch after concurrent report growth
(planned 4,298,418,306 bytes versus effective 4,297,064,448). Receipt-owned archival
of older PX9 studies has been attempted but cannot acquire the shared archive
writer lock; no files were retired by those attempts. An in-memory fit inspection
allocates no capture files while this prerequisite remains unresolved.

Earlier partial-archive recovery is separately recorded in
`reports/px9_grip_review/surface_recovery.archive.json`: 36 exact, already archived
members totaling 717,392 bytes were retired only after reconstruction validation.
Some historical paths below are consequently cold-retained rather than ready.
Runtime assets, animations and source blend remain unchanged. User validation
of the consolidated solid preview is still required before acceptance or commit.

Surface-fitting follow-up: `skin_pose_cost.py` evaluates the actual source
linear skin weights for the private hand mesh. Against Blender's evaluated
baseline, maximum position disagreement was 0.000455 mm across 614 right-hand
vertices and 0.000461 mm across 595 left-hand vertices. This validates the
surface evaluator, not the pose. `projected_fit03` uses skin vertices and face
centres, frame parity/envelope contact, thumb-web edge strain and opposing-digit
constraints. It eliminates measured palm penetration and inter-hand crossings,
but still has same-hand finger crossings and a visibly clawed support curl;
it is not accepted. The follow-up fits visible wrist placement and routes
support fingertips behind the knuckles with larger digit-clearance constraints.
Only a solid side/rear result matching the helper, followed by user validation,
can close this task. Runtime assets and animations remain unchanged.

Latest solid whole-hand fitting pass: `projected_fit01` and `projected_fit02`
completed but both **failed internal visual/contact review**. The new
`projected_grip_preview.py` optimizes wrist translation/orientation and every
digit chain jointly against explicitly estimated visible reference landmarks,
with rear-view wrist/thumb constraints. 02 adds frame-surface bone-radius and
distal finger-spacing penalties. These approximations do not constrain the
actual weighted skin sufficiently: 02 has 185 inter-hand triangle crossings,
up to 8.20 mm complete-weapon thumb penetration, and visible support-web folds.
The solid side/rear renders, pose parameters, exact recipes and source hashes
are retained under `reports/px9_grip_review/projected_fit01` and `projected_fit02`.
Both receipts confirm source inputs unchanged; runtime remains baseline and
there is no approved replacement or commit. These two failed studies are pinned
for diagnosing the mismatch between bone constraints and evaluated skin.
The required solid helper-matching milestone is still incomplete. Before another
approval preview, fitting must account for evaluated skin deformation/contact,
including thumb-base weights and the complete opposing hand, rather than treating
bone clearance or projected joint agreement as visual success.

Actual rig diagnostics now exist in `reports/px9_grip_review/rig_landmarks_01`
(source baseline) and `rig_landmarks_02` (first projected-landmark adjustment).
`rig_landmark_preview.py` renders the real bone heads/tails and wrist-to-digit
rays through translucent geometry: orange right, cyan left. JSON contains exact
weapon-space and camera-projected coordinates; this is not generated anatomy
or a recovered skeleton from the helper. Both runs completed with source inputs
unchanged. 02 also provides opaque side/rear renders. It moves the support hand
28 mm forward and 20 mm down and searches two primary thumb hinge angles against
explicit approximate visible targets. It is rejected: target residual remains
large and the audit reports 155 inter-hand triangle crossings. The actual-bone
diagnostic is useful, but this adjustment is not an approval candidate.
Next work must fit palm orientation and the digit chains jointly, including
contact constraints; translating a closed support hand into the grasp is
insufficient. The upper horizontal support digit in the helper is interpreted
as the left thumb, correcting the earlier index-stack target assignment.
The two diagnostic sets are pinned for this requested skeleton review; no
animations, runtime meshes or commits were changed.

Latest result after the requested baseline restart: **unfinished; no replacement
qualifies for user approval**. `reset_04` and `reset_05` both rendered with source
input hashes and skeleton rest transforms unchanged. 04 had no measured distal
or inter-hand crossings, but retained an unnatural thumb/web silhouette. 05
preserved the source thumb joint orientations and rotated the primary wrist
around the grip contact point; its right thumb projects sideways in the rear
view, while left-thumb embedding and inter-hand crossings remain. Both are
failed studies, not approved fixes. Their side/rear JPEGs, exact recipe, pose
and receipts remain under `reports/px9_grip_review/reset_04` and `reset_05`.
The production pose remains the original baseline. No runtime asset, animation,
source blend, staging state or commit was changed by this restart.

Remaining work: resolve thumb opposition and support-web deformation together
with the lower support-palm placement. Repeated isolated direction changes have
not produced a helper-matching grasp. Before another approval request, inspect
the complete side/rear formation and verify thumb, finger and palm clearance;
passing a subset of collision checks is insufficient. Animation propagation
remains dependent on explicit user validation of a genuinely improved static
preview. Failed drafts remain pinned pending the shared writer lease for cold
retention; none may be silently overwritten or described as accepted.

Status: `reference_06` was rejected by the user for failing to match the supplied
helper. Its numerical contact results do not qualify the visual formation.
The subsequent silhouette attempts are also rejected. The user explicitly
requested a restart from the original baseline. `reset_grip_preview.py` calls
the shipped `author.pose_idle` directly, loading no previous candidate JSON,
and starts with source bone lengths/scales and source skin weights. It retains
the existing runtime hand-weight patch. No replacement is accepted.

Baseline restart evidence: `reset_baseline` failed due to a script import path;
`reset_baseline_retry` rendered the unchanged source idle successfully, with
rest transforms and all source identities unchanged. `reset_01` initially
failed storage admission before allocating captures. Following the user's
explicit rejection/restart, previous studies, including exact poses, recipes,
receipts and pictures, were losslessly archived and reconstruction-verified in
`reports/retained_artifacts/px9-reset-rejected-20261202.json` before retiring
1,433,442 ready bytes. The baseline side remains ready. Prior archive manifests
remain in their study folders; cold evidence is recoverable into a new admitted
inspection directory. No source/reference image, save or runtime asset retired.
The new two-view launcher forecasts 224 KiB based on the 154 KiB baseline result,
with a cumulative output bound; no budget was raised.

`reset_01` subsequently rendered successfully with source hashes unchanged.
Internal review rejected it: rear-view support-palm gap, thumb embedding and
eight left middle/ring distal crossing pairs. A further archival attempt was
refused by the shared writer lease, so this study remains ready and intact.
The next fresh-baseline attempt moves the support hand inward, raises the thumb
arc and refits the lower primary fingers. It still requires rendered inspection;
preparing these parameters is not visual acceptance.

`reset_02` and `reset_03` also failed internal review. 02 removed distal finger
crossings but introduced a left-thumb web fold and 22 inter-hand crossings.
03 removed those crossings but visibly buried the thumb tip: measured right
thumb joints in weapon coordinates ended at x=-0.0158 m, inside the side skin
clearance needed around the grip panel at x=-0.0193 m. These finite numerical
results are diagnostic, not approvals. The next revision routes the thumb's
outer joints farther outside the side surface and preserves original lengths.
All restart drafts remain pinned until the shared archive writer lease permits
their verified cold retention; the attempted 01–03 archival was refused without
changing any source files. This is a temporary explicit pin, not a budget increase.
Candidate 02 was rejected by the user for obvious thumb/finger deformation;
the user then supplied a BG5 two-view helper and explicitly requested matching it.
User validation is required before animation propagation,
acceptance or any commit. This supersedes earlier broad first-person acceptance
only for the newly requested grip refinement.

The requested silhouette is a right palm seated around the grip, with curled
lower fingers, a less elevated thumb and a lower left support hand. The existing
live-renderer correction is retained; this review concerns the authored pose.

`grip_pose_preview.py` evaluates the existing CC0 editable source and arm solver
in Blender, without saving the source, exporting GLBs or changing runtime assets.
It captures a static idle hold, not an animation or a live-game qualification.
Weapon placement, camera and lighting are matched between comparison views.

Evidence is under `reports/px9_grip_review/`:

- `candidate_01`: original three-view control plus rejected first adjustment.
  The first adjustment flattens/stretches the thumb web too much; preserve it.
- `candidate_02`: rejected by the user: distorted thumb/web and finger formation.
  The earlier wrist/alignment checks did not qualify its anatomy or visual quality.
  Preserve this failure rather than treating it as accepted evidence. View 0 is the
  first-person source camera, view 1 a rear close-up, view 2 the finger-wrap side.
- Each run includes `pose.json`, the Blender log and `run.json` with source
  hashes, storage admission, exact owned-file hashes and retention disposition.
  Bone rest transforms are checked unchanged, alongside wrist/weapon solve error.
  These checks do not establish mesh clearance or user visual acceptance.
- `candidate_03`–`candidate_07`: internally rejected anatomy/contact studies.
  Connected joint-local articulation alone did not establish clearance. A
  skeleton-endpoint fit hit its joint bounds and stretched the thumb web;
  vertex-only clearance also missed triangle interiors. These are failed
  diagnostic comparisons, not review-ready candidates.
- `candidate_08`: no detected distal finger crossings in the two-hand audit;
  right middle/ring/pinky skin still intersects the grip. Not review-ready.
- `candidate_09`: surface-constrained right-finger curl study. The evaluated
  two-hand audit detects zero distal finger crossings and zero whole-interhand
  triangle crossings. Frame vertex/centroid/midpoint sampling reports zero
  penetration for all fingers except the retained original right thumb contact
  (0.62 mm); outer-grip envelope depth is zero throughout. These finite checks
  do not prove complete contact clearance or visual acceptance. The upright
  thumb silhouette still needs refinement before presenting a replacement.
- `candidate_10`: connected-thumb refinement in progress from the fitted 09
  lower-finger basis. Both thumb phalanges retain connected hinge articulation;
  fitting scores deformed skin, grip contact and thenar-web edge strain.
- `candidate_10` was internally rejected for right/left thumb intersections.
  `candidate_11` clears the sampled weapon and inter-hand triangles, but its
  support thumb still intersects its own index finger. It is not accepted.
- `reference_01`: new static study directed by the user-supplied helper, rather
  than the earlier free-form thumb experiments. Its source reference is the
  attachment `codex-clipboard-129a7a21-02c3-41ef-9bbd-07f70e573340.png`
  (1,819,002 bytes), with visible footer identifying BG5 / Terraforest, game
  animation reference, CC0 1.0. It is retained inside the review receipt with
  its exact SHA-256, not imported into runtime meshes/textures. The static index
  curls into the guard as pictured, the lower right fingers retain the fitted
  wrap, and the support thumb is checked against its index and the right thumb.
  Side, rear, opposite-side and source first-person cameras expose the grasp.
  Engineering checks do not substitute for matching the helper or user review.
- `reference_01` cleared sampled weapon/finger contact, but its inspection
  cameras cropped the muzzle and included torso surfaces; the index tip also
  needed to reach farther into the guard to match the supplied side view.
- `reference_02` fits the fingertip into the guard, but its evaluated skin
  crosses the middle finger in two triangle pairs. Its owned render process was
  stopped after that failure, and the nonzero exit is retained in `run.json`.
- `reference_03` removes those crossings but raises the index into the frame
  (two samples exceed 2 mm). The explicit skin gate rejected it before capture.
- `reference_04` checks connected-joint positions between those two diagnostic
  poses, retaining the cleared thumb/support formation. Its finite skin audit
  detects zero distal finger crossings and zero inter-hand triangle crossings;
  the sampled index/trigger contact reaches 0.52 mm. The right palm remains
  about 3 mm off the weapon, prompting the final seating adjustment.
- `reference_05` tested a higher thumb-base pose. It passes the intersection
  checks but projects the thumb sideways in the rear view; rejected on visual
  inspection. Passing the numerical check did not establish a good silhouette.
- `reference_06` retains 04's compact connected thumb and finger wrap, then
  seats both hands 3 mm inward in item X with fresh arm solves. The weapon stays
  fixed; its measured hand-local mount is retained in `pose.json`. All four
  actual-mesh views (side, rear, opposite side, source first person) were inspected.
  This is the preview submitted for user validation, not accepted artwork.

The user rejected 06 against the same helper (repeated attachment
`codex-clipboard-d0a16f77-da64-4de7-8d6b-b3ccac0e2c04.png` has the same SHA-256).
The remaining mismatch includes wrist/palm orientation, finger-stack direction
and the thumb's bend plane. Earlier commentary overstated reference fidelity.
Do not treat the clearance measurements below as visual matching evidence.

`match_grip_silhouette.py` starts a fresh static authoring pass against explicit
digit landmarks and coherent thumb pad/bend axes. `silhouette_01` is an internal
rejected comparison with visible intersections and an incorrect support-palm
arc. `silhouette_02` levels the primary wrist, places the support palm farther
back with a flatter metacarpal direction, and fits the visible support-finger
stack forward. Visual correspondence must be inspected before qualifying its
contact or asking the user to accept it. No animation export or commit occurs.

The canonical user-provided source reference is now
`issues/px9-handgun/reference/grip-helper.png`, with adjacent `PROVENANCE.json`.
The original 1,819,002-byte PNG was moved from the generated-report folder,
not copied, recompressed or altered. Its BG5 / Terraforest CC0 footer and exact
SHA-256 are preserved. This authoring input is excluded from Godot by the
issue-folder `.gdignore`; it is not a generated capture or runtime texture.

Final scoped engineering evidence for 06 (`run.json` / `pose.json`): zero strict
distal finger crossing pairs across both hands, zero whole-interhand triangle
crossings, zero sampled palm embedding, and right-palm minimum sampled gap
0.43 mm. Sampled finger/weapon contact reaches 1.91 mm at the index/trigger and
0.56 mm at the thumb; no sampled contact exceeds the existing 2 mm static gate.
The audit includes vertices, triangle centroids and edge midpoints against all
visible weapon parts, plus separately labeled outer-grip envelope measurements.
Finite sampling does not prove universal clearance. Skeleton rests and source
input hashes remain unchanged. The existing hand mesh remains visibly coarse;
no photorealistic hand-detail match to the supplied helper is claimed.

A read-only 8 mm inward seating diagnostic was rejected for roughly 6 mm thumb
and palm embedding. The smaller 3 mm solve above is the retained candidate.
No animation clip, game asset, runtime material, source .blend or installed build
was replaced. No staging, acceptance or commit occurred. Propagation and runtime
verification remain blocked on the user's requested visual validation.
  `audit_grip_pose.py` audits both hands, inter-hand crossings and skin
  vertices/triangle-centroid/midpoint contact, with explicit sampling limits.
  No completion or acceptance is claimed until these results and the renders
  have been reviewed.

The original pose also fails the new two-hand audit: distal intersections
include right middle/left index, right ring/left middle and left index/thumb.
The original support-hand samples reach deeply into the grip envelope. Earlier
right-hand-only tests therefore missed material defects. Zero detected distal
crossings is necessary but does not prove a good grasp, zero whole-hand overlap
or correct palm contact. Inspection must include both sides and thumb webs.

Provenance: derivative renders/pose data from
`addons/characters/runtime/px9/source/Human.px9_eclipse.blend`, its retained
`px9_motion.py` and hand solver/weight patch. The admitted package is identified
in `addons/characters/runtime/px9/PROVENANCE.json` as user-supplied BG5 / ChatGPT
Pro Astra, CC0-1.0, rack-release-thumb revision 8. Existing source notices remain
unchanged. New review code is original AI-assisted TerraForest work, 0BSD; new
pose authoring data and renders follow CC0-1.0. Blender is an existing external
authoring tool; no tool binaries or new third-party materials are imported.

Storage: each run admits 1.5 MiB reports and zero scratch/world bytes before
allocating output. No world, source copy, saved blend or export is created.
Normal admission refused the initial 4 MiB reference-capture forecast. No limit
was increased. Nine completed internally rejected/superseded studies (01 and
03–10) were archived, reconstructed/hash-verified and retired by exact receipt
ownership, recovering 1,632,141 bytes. Their agent-created diagnostic pins were
fulfilled by that preserved evidence; 02 and 11 remain ready. Each cold study
retains `run.json` and `grip_study.archive.json`; restore into a new inspection
directory when needed. The shared writer lease serialized chunk-store writes.
See `reports/px9_grip_review/retention_2026-12-02.json`. The reference run admits
3 MiB for the 1.8 MB supplied PNG plus bounded JPEGs/JSON/logs and zero worlds or
scratch, with `.retain` pending user review. No save or other chat's evidence
was retired. Follow-up reference studies reuse that exact PNG by hash and admit
1 MiB each for the early JPEGs/JSON/logs; the PNG is not duplicated. A later
1 MiB forecast was refused by normal admission. Measured capture sizes supported
a bounded 512 KiB forecast for revisions 04–06: four 960x800 JPEGs plus small
JSON/logs/recipe, checked against that forecast at process exit. No limit changed.
Each preserves
the exact authoring recipe and input hashes. The preview-only torso mask changes
in-memory material assignment after the skin audit, preserving hands, forearms,
pose and skin, and is never exported as a runtime asset. Completed superseded
follow-up captures are cold-retained with per-folder
`review_followup.archive.json`; exact pose JSON and receipts stay ready because
06's recipe depends on them. `retention_final_2026-12-02.json` records that
lifecycle. The ready full capture sets are the user's rejected 02 comparison
and current 06 candidate; the supplied PNG remains a pinned hash-reused input.
After review, retain
at most two ordinary ready studies; archive and verify only receipt-owned files
with the existing retained-artifact tooling before retiring an older study.
No budget increase or save/evidence eviction is authorized.

Further capture admission was refused by report/archive high water. The failed
input archival attempt preserved its source; investigation found no partial
first-input chunk to remove, so none was removed. Source-reference relocation
above restored report headroom. The archive category remained 133,180 bytes
over its unchanged limit. Existing verified compiler-cache chunks were then
losslessly re-encoded from zlib level 6 to 9, under the exclusive writer lease:
247 chunks shrank by 321,459 bytes. All 406 manifest files were reconstructed
and SHA-256 verified afterward, and both manifest files stayed byte-identical.
No source data or regression evidence was evicted and no budget changed.
`reports/px9_grip_review/archive_recompression_2026-12-02.json` records exact
chunk keys and old/new encoded sizes. The operation used at most 256 KiB of
transient report space and a bounded journal, with atomic smaller replacements.

Resume after user validation: apply only the approved static grasp parameters
to the source authoring system, preserve action-specific release/contact poses,
then inspect aim, fire, reload, rack, equip and holster transitions in the actual
host renderer. Update provenance and run relevant paired-pose/runtime checks.
Commit only after the user's validation; no commit is authorized in this preview
stage. If the candidate is rejected, retain it and revise the static study first.
