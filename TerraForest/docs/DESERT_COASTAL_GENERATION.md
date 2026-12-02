# Native coastal prop generation

The desert pack is promoted to `addons/addon_desert_content/` as version 0.4.0.
It retains all three stable model/state identities and original texture choices.
The offline authoring source and source PNG provenance stay in
`authoring/desert_content/`. No mesh is generated during gameplay. Resources move
once; they are not duplicated into a second package.

## Generation and loading

The normal new-world `NativeOutdoorGeneration` publication seam invokes active
`world.beach` providers. The bundled desert provider submits one native job,
then yields while it advances. GDScript does not evaluate candidates or insert
individual objects. This hook runs at world creation, not ordinary load, and
model instances remain in the existing native package save sections. Existing
saves keep their current population, including absent-pack retained records.
Disabling/reinstalling the pack uses the existing package lifecycle.

Candidate and footprint decisions are compiled native code. A 32 m grid with
seeded jitter covers at most 4096 candidates over the 2 km island. Native jobs
survey 64 fixed tiles, 320 center/coast samples per tile, submitted in requests of at most 64, and publish
at most 16 props per tile and 512 overall. Active collision/render budgets are
unchanged. Candidates keep original scale and share three meshes/materials.

Only surrounding-ocean island recipes (19,21,23,25,27,29,31,33,35–38) participate.
Only terrain 0.3–3.5 m above sea level 40 and normal.y >= 0.96 is eligible.
Shrubs start 1.6 m above sea level. At least one authoritative terrain sample
16 m away must lie below 39.8 m. This coastal mask does not depend on whether
implicit ocean water cells are currently resident. Wood and rocks align to the
surface normal, with 0.025/0.06 m burial; shrubs remain upright. Nine transformed
footprint points each test solid terrain below and clear air above. Existing road,
protected-location/spawn, tree, block/model and vehicle exclusions apply.
Failed/unavailable support is refused, not guessed. There is no per-frame
scatter processing; ordinary native model streaming owns placed content.

## Verification

The standalone lifecycle check passes 49 assertions after relocation, including
native pose parity, core/cavity collision, exact restore and absent/reinstall.
`tools/review_desert_beach.py --scatter` exercises the bundled provider in the
actual read-only Amber Pines host. It checks ordinary loading adds no new props,
generation caps, repeated-seed exact native snapshots, images and paired scene
costs. The source save is hashed before/after. Tests do not write a new world.

The first automatic run `1796222175312792100` completed but placed zero props;
that is failed evidence. The first coastal filter queried resident water, which
cannot identify implicit surrounding ocean reliably. Authoritative terrain
samples replace that filter. Rejection counters are retained in the native report
(surface/slope/wet, height band, shrub band, coast, exclusions, admitted support).

Full new-world generation/publication and fresh-process restoration remain
separate evidence requirements. Human visual acceptance, long travel, density
stress and a demonstrated no-performance-loss bound are not inferred from a
small stationary scene. No result is represented as universal zero overhead.

The second automatic attempt `1796222467828984300` correctly refused an
oversized terrain surface request and timed out without publishing. Native
requests now split at the existing 64-sample API limit; that limit is unchanged.

The subsequent validation failure `1796222873170263000` and diagnostic run
`1796223049692573200` exposed probes outside command 17's [2,1998) x/z bounds.
Centers now remain at least 18 m from the world edge, retaining their 16 m coast
probes. The request size and native terrain bounds remain unchanged.

## Native and legacy regression

Both debug and release builds pass. Receipt
`reports/desert_coastal/1796223393740196000/receipt.json` passes three coastal
assertions and all 94 existing outdoor-generation assertions. The analytic
coastal fixture enforces <=64 samples per surface request, valid world bounds,
terrain-density support, positive population and the 512-instance cap. Existing
legacy RNG proposals, exact native placement bytes and rejection behavior pass.
The relocated pack also passed its 49 lifecycle assertions in receipt
`reports/desert_content/1796222108892050300/receipt.json`.

The first deterministic 44-instance run `1796223512891288800` passed its engine
assertions, but visual inspection rejected its loading-room captures and timing:
authoritative population changes invalidated world coverage. That run does not
qualify beach appearance or performance, and skipped walking is not a pass.
The fixture now waits for playable readiness at the actual generated destination,
requires walk-route terrain, and measures grouped settled populations. Those
windows are not interleaved/randomized; temporal bias remains explicit.

The frozen new-world path now splits the same authoritative surface queries at
64 samples too, without raising the core API limit. Final qualification compares
its exact saved instance bytes with the live-worker path, using the same seed
and empty native snapshots. This protects the actual world-creation path rather
than only the rendered inspection path.

## Final automatic placement and rendered review

[Final receipt](../reports/desert_beach/1796223871272916200/receipt.json) is Ready,
with stable measured inputs, zero competing engines observed, no engine/test
errors and exact original-save hashes. The ordinary bundled host activated the
pack. The normal outdoor-generation bridge produced 44 props: 13 shrubs,
16 deadwood pieces and 15 rocks. Exact native instance snapshots match between
the live worker and frozen world-creation paths after resetting empty snapshots.
The frozen pass took 116.777 ms; the live bridge took 27.891 s under active scene
streaming/worker scheduling. These are one fixture's timings, not guaranteed
whole-generation startup costs. The production hook already uses frozen terrain
when offline generation owns it; no scatter work runs per gameplay frame.

![Automatically placed coastal deadwood](../reports/desert_beach/1796223871272916200/beach_deadwood.jpg)

[Empty same view](../reports/desert_beach/1796223871272916200/beach_before.jpg),
[populated same view](../reports/desert_beach/1796223871272916200/beach_after.jpg),
[inland/reverse](../reports/desert_beach/1796223871272916200/beach_inland.jpg).
All four were inspected. The view is the wooded upper coastal margin, rather
than an arranged nine-object showcase. The wood follows local sand support;
existing plants/trees remain, and the accepted source meshes are unchanged.
The low inland view is partly occluded by existing vegetation. This is one
representative generated destination, not inspection of every island placement
or human visual acceptance of the full distribution.

## Final traversal and save check

The production player crossed approximately 11 m, from
(77.008,42.838,1267.198) to (77.006,42.489,1256.199), remaining grounded. Missing
walk-route terrain is now an explicit failure, never a skipped pass. At the
measured destination, native streaming admitted four render instances and one
nearby physics body, within unchanged budgets. Distant records remain saved
native data; the fixture does not instantiate 44 scene scripts or active bodies.
Core/cavity and absent/reinstall checks remain covered by the lifecycle suite.
This does not qualify every slope, vehicle contact or long shoreline traversal.

## Final performance measurements

1,200 timed frames at 1920x1080, Forward+, uncapped and vsync off. Five empty
windows precede five populated windows; world coverage must settle before each
population is measured. Readback and the player walk are outside timing.

| State | Median ms | p95 ms | p99 ms | Worst ms | GPU median ms | Draw median |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Empty population | 9.937 | 14.725 | 17.055 | 20.085 | 7.571 | 3461 |
| Automatic population | 9.686 | 12.155 | 14.135 | 15.854 | 7.718 | 3507 |

Pooled GPU median increases by 0.147 ms. Temporal bias, live scene activity,
driver clocks and OS load prevent attributing the cadence decrease to the pack.
No no-loss/significance claim is made from grouped windows. The baseline worst
exceeds 60 FPS; populated worst is below 16.667 ms in this short run. Broader
world/travel performance remains open. Geometry and texture rendering still use
the existing native path; added visible content has measurable render work.

Whole-process peaks were 4301.64 MiB private commit, 2540.72 MiB working set and
1687.03 MiB dedicated GPU. The provisional 4096 MiB private-memory warning remains;
these include startup and the whole world, not incremental prop memory. The
1,654,758-byte report fits 2 MiB. Existing +4 MiB report/+2 MiB archive task
allowances were reused locally. Native builds reused their existing incremental
cache (16 MiB planned scratch, 128 KiB report forecast), with debug/release
outputs retained through the ordinary build lifecycle. No new saved world,
worktree, export or source copy was allocated.

## Remaining production evidence

The new-world hook is wired and exercised through its actual bridge on an
existing read-only world. A complete new Generate-to-play publication and
fresh-process restored generated island, distribution-wide visual approval,
long travel and cold/warm memory attribution remain open. Return to these gates
on the next approved world-generation qualification window. Existing retained
save tests prove the model-state seam, not that entire end-to-end milestone.
Installable archive relocation/absent/reinstall at a real downloaded destination
also remains a separate packaging gate. Bundled resource paths are currently the
canonical project paths; do not advertise a downloadable standalone ZIP yet.

Final lifecycle repeat `reports/desert_content/1796224162203031000/receipt.json`
passes all 49 checks with the final native binaries. After qualification, text
cleanup restored inherited line endings and equivalent manifest formatting;
logical scripts, geometry, textures and native binary bytes were unchanged.
