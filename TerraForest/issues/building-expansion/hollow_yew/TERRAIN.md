# Hollow Yew · isolated terrain fit

**28 December 2026 · Placement blocked on all three seeds.** The
[approved design](README.md) kept its shape and dimensions. In the revised
test, the stairs and galleries had clear air, the gate approach had support
and the buried chamber retained soil cover. The normal surface validator
still conflicts with the buried roof. Some marker and lamp bases lack
contact. The trial made no changes to world generation or player saves.

[Paired results and identities](terrain.json) ·
[Terrain contract](../../../docs/TERRAIN_BUILDING_CONTRACT.md) ·
[Location guide](../../../docs/NEXT_GENERATION_POIS.md)

## Sites

Godot 4.7.2 Steam ran headless on a private desktop. The fixture combined the
reviewed structures and player extensions with the project's TerrainCore
and NativeGenerationEarthworks. A native block instance and all 103 objects
were checked at the local origin. Terrain probes used the same geometry
translated to each candidate origin, with zero rotation. This is a contact
test. It does not publish the site, draw the terrain or spawn an actor.

| Generator 19 seed | Doorway X, Y, Z | Candidates surveyed | Max cut | Max fill, first / revised |
|---|---|---:|---:|---:|
| 1703 | 736, 58, 1140 | 7 | 2.696 m | 1.230 / 1.355 m |
| 42 | 736, 58, 875 | 4 | 1.929 m | 0.727 / 0.852 m |
| 0 | 984, 37, 680 | 10 | 2.173 m | 1.552 / 1.677 m |

Each plan starts with fresh terrain. Native survey command 37 samples
1,395 points at 1 m spacing across X −15…15 and Z −25…19, plus 247 points
at 0.5 m spacing across X −3…3 and Z 18…27. Overlap is intentional.
Choose an integer floor and check both the unpaved grade and the 0.125 m
paving reveal within the 2 m fill and 3 m cut limits. The survey is a
bounded sample of candidate land above 32 m. Water, road, ecology and other
POI reservations still need the ordinary world planner.

## Two excavation plans

Both plans used two rectangular beds, two subtractive cuts for the nave
and galleries and six stepped cuts. The central cut spans local Z −23.125
to −7.875 at half-width 3.125 m. The crosscut spans −21.125 to −10.875 at
half-width 9.125 m. Both start at Y −6.125 with 4.35 m clearance. For
each stair metre i from 1 to 6, cut Z −i−1.125 to −i+0.125 at half-width
1.125 m from Y −i+0.125 with clearance i+1. Apply the native exposed-top
clearance last. All edits stay in RAM.

- **First plan.** Both beds use the paving reveal with 2 m shoulders.
  Apply all 64 native surface clearance runs. The stock geometry selector
  also treats portions of the crypt roof as paving and cuts the earth over it.
- **Revised diagnostic.** Keep unpaved ground flush with the grave field.
  Use a 6 m wide bed from Z 17 to 27 and level bed edges without shoulders.
  Keep the paving reveal, omit the 25 clearance runs on the buried Y −1
  roof behind Z −7, and add one level approach cut. All 40 final runs
  are subtraction only. Run the **unaltered** native surface probes as
  well as the separate exposed and buried tests. The height filter applies
  only to this known section. It cannot safely decide ownership on another
  building. The sharp edge still needs a surveyed blend into the landscape.

## Misses per site

The following counts repeated on all three seeds in two independent runs.
A zero means every sample in that row met its stated condition. The
diagnostic rows overlap and must not be added together.

| Condition | Probes | First misses | Revised misses |
|---|---:|---:|---:|
| Foundation support / continuity through eight layers | 556 each | 0 / 0 | 0 / 0 |
| Native interior air | 550 | 0 | 0 |
| All native surface probes, 2 cm below tops | 7,894 | 1,370 | **2,376** |
| Same surface set excluding buried roof | 5,518 | 0 | 0 |
| Soil over crypt at Y −0.5 | 198 | 110 | 0 |
| Gallery volume after excavation | 990 | 0 | 0 |
| Gate, 24 treads and nave | 3,000 | 0 | 0 |
| Six side passages | 1,440 | 0 | 0 |
| Approach air / support | 144 each | 0 / 9 | 0 / 0 |
| Grave bases, local 2 cm check / above | 297 each | 297 / 0 | 1 / 0 |
| Grave footprint, 2 cm below / 5 cm below | 5,049 each | 5,049 / 5,049 | 10 / 0 |
| Four lamp bases, 2 cm below / 15 cm below | 32 each | 32 / 32 | 30 / 0 |

All 990 gallery points were solid after grading and before excavation.
The revised plan's 2,376 native surface failures are precisely the buried
subset. For example, on seed 1703 the roof at (726.001, 56.98, 1118.001)
is in soil as intended. A global exemption would conceal actual floor
intrusions. The grave and lamp depth tests indicate possible footing
depths. They do not add supports to the approved objects.

## Evidence and limits

Both execution checks completed 2,125 assertions. A fresh TerrainCore
restored an in-memory terrain packet for each plan. Each replay matched
30,280 interpolated densities byte for byte. The two independent runs also
matched all site records, probe failures, revisions of inputs and density
hashes. The [evidence](terrain.json) keeps the timings and static memory
peak separately. Headless checks provide no GPU result. Different edits,
missing allocation counts and absent gameplay routes preclude a performance
decision.

Local check IDs under `reports/checks` retain the investigation history.

- `20261228T164528131020Z` ran a probe past the turn into a solid rear
  wall. Its 45 apparent route failures measured the wall. The corrected
  probe ends by the central tomb and tests the gallery turns separately.
- `20261228T164714841732Z` preserved cover but lost approach support
  at 144 points. `20261228T164811057232Z` tested level bed edges.
  `20261228T164854091501Z` added dense marker and lamp checks.
- `20261228T164957223406Z` and `20261228T165009361311Z` are the matched
  final runs. The retained local command is
  `py -3 -B tools/block_capacity/terrain_fit.py` from TerraForest. It requires
  the unpublished engineering lab, its pinned trial and storage admission.

## Return to world integration

1. Have the native planner classify the roof from the designed underground
   air volume and the exposed geometry. Preserve every walking-surface
   check, including vertical overlap. Test covered earth and exposed stairs
   independently. Keep the current negative case.
2. Model below-grade bases and test all contacts. Preserve the visible design.
   Inspect grade transitions from both sides of the gate with actual terrain,
   neighbouring features and a real actor. Validate rotated placements.
3. Qualify the three profile shapes, stable prop registry, lighting,
   interactions and old-save readers. Then measure publication, destruction,
   navigation, populated travel and fresh-process restoration before enabling
   a normal world assignment.
