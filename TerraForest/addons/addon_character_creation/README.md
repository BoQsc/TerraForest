# Character creation study

Open [creator.tscn](creator.tscn) in the TerraForest Godot editor and
press F6. This standalone addon follows the calibration yard's scene
workflow. It has no module registration, startup hook or gameplay consumer.
The Windows export excludes it.

The preview uses the calibration mannequin with the local
`.build/survivor-study.res` library. If missing, follow the
[study bake](../../authoring/lab_survivor/README.md#survivor-shape-and-workwear).
It does not substitute the installed survivor. There is no second GLB.

Drag the model to rotate. Use the wheel or framing buttons to zoom.
Select a swatch to frame the relevant area. Reset look retains the name.
Save survivor (or Enter in the name field) replaces the one local profile
at `user://creator_study.cfg`. Opening the scene restores it. Only the
hub's name cleaning rule is shared. No hub setting or world save is written.

Cap visibility relies on Head surface 2. Preview-only copies of the eye,
sleeve and trouser shaders add colour after sampling the study textures.
Recheck those insertion points and the paired eye and sleeve materials
when the study bake changes. These colours are cosmetic.

## Checks

From TerraForest run the protected runner with the ordinary storage limits.

```powershell
py -3 -B tools/run_godot_check.py character_creation --headless --require "CREATOR OK" -- --baseline
py -3 -B tools/run_godot_check.py character_creation --headless --require "CREATOR OK"
py -3 -B tools/run_godot_check.py character_creation --isolated-render --require "CREATOR OK"
```

The check uses its receipt directory for the disposable profile and two
bounded JPEGs. The baseline measures the same study eye ticks without
the UI. The rendered check also tests drag and wheel events inside Godot.

Original scene and scripts by TerraForest contributors with OpenAI Codex,
created for the standalone survivor editor. Creator scene layout CC0-1.0,
scripts 0BSD. Existing study model, textures and shaders retain their
[original provenance](../../authoring/lab_survivor/README.md).

## Initial verification, 2026-12-27

Protected private desktop checks passed. The two initial headless controls
took 1835 and 1933 microseconds per 3000 fixed eye updates. Final headless
creator, control, creator took 1826, 1715 and 1700 microseconds respectively.
All had zero net object and static byte growth over the loop. These are
elapsed times and net counters, not a count of transient allocations.
Headless peak static bytes were 96821857 for the last control and 98530051
for the creator. No existing gameplay code runs the creator.

The isolated full-body preview sampled 16 draws, 0.200 ms render CPU
and 0.744 ms GPU on the RTX 4050 laptop. Peak process private commit was
1235087360 bytes and peak dedicated GPU memory was 393510912 bytes.
The new screen has no prior UI baseline. These figures describe the lab
only. Check receipts under reports/checks include 20261227T125942182282Z
(render), 20261227T130027012851Z and 20261227T130036899720Z (headless).
Existing generated storage exceeded normal limits. This session used a
temporary approved 16 MiB report allowance and no new scratch reservation.
