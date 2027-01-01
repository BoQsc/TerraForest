# Stillwood

A survival sound library for TerraForest. The player's hands sound close.
A falling trunk, a gunshot across the clearing or an infected actor has a
position in the world. The listener should be able to stop moving and
identify what else is still moving.

## Listen in the game

Stillwood plays by default. Enter a world and look for **Stillwood sound
effects and ambience** on the Audio page. Volume and mute preferences
carry over. No save conversion is needed. A running world keeps its audio
host until the next session.

The session attaches one mixer for world and combat sounds. Blasts follow
the barrel simulation distance. The [observer](../world_runtime/sound_observer.gd)
samples surfaces and nearby sources and supplies the volume controls.
The mine's procedural shift bell shares Stillwood's spatial voices and Effects
volume. It is generated on site and adds no recording to the library.
The game no longer reads external audio pack selections or audition files.
The mute control stops active sounds. Starting with `--no-audio` or the
project audio switch off skips both world audio and combat audio.

Try walking from soil to boards, striking a trunk until it falls, stepping
under a roof, then listening for a nearby infected actor. Listen for the
edge of the axe at contact, the separate delay before the tree gives way
and the direction of its landing. The tree only falls after a confirmed
topple. Quiet between actions is intentional.

## What is available

The base bank has 196 distinct edits across 87 actions. Files in [audio](audio)
are ordinary WAV one-shots and looping Ogg Vorbis beds. Each action's gain,
range, priority, bus, source and variants are in [cues.module.json](cues.module.json).
Counts include alternative performances. All 87 actions have playback
routes. **85 actions with 194 clips** use gameplay or environmental inputs.
The two additional loops are manual outdoor previews. In the Audio menu,
turn on **Night** or **Rain** under **Ambience preview** and resume play.
Both controls start off. They change sound for this session only. No
weather, time, world state or save data changes.

| Family | Actions | Clips | Triggers |
| --- | ---: | ---: | --- |
| sole | 17 | 41 | Separate local and remote walk and run sounds on eight surfaces. A local landing after a descent of at least 4.5 m/s plays one impact or a water splash. |
| carry | 3 | 10 | Equipment and brush contact. Every third local step can move the straps when six or more backpack slots beyond the belt are occupied. |
| work | 16 | 37 | Axe, felling, missed swings, shovel, stone, metal, repairs, demolition, crafting a tool or masonry and collecting twigs. |
| infected | 8 | 29 | Actor idle, breath, cough, rush, injury, death, transition to crawling and attack contact against an obstacle. |
| gun | 9 | 13 | Three firearm reports, distant fire, magazine, slide, brass and dry trigger. |
| strike | 3 | 5 | Metal, wood and hard surface bullet impacts. |
| fight | 2 | 5 | Body impacts and explosions. |
| air | 5 | 5 | Conifers, shelter and nearby water. Night and rain are opt-in previews. |
| camp | 2 | 3 | Nearby fire loops and striking a flame on equipping a lit torch. |
| vehicle | 2 | 5 | Driving changes trigger door motion. The engine bed lasts while driving. |
| cache | 3 | 7 | Inventory open and close, committed material and ground pickups. |
| care | 4 | 8 | Confirmed food consumption, water transfer and fabric crafting. |
| kit | 4 | 10 | Reading, map folding and inventory tab changes. |
| body | 4 | 11 | Local nonfatal damage, pulse at 25 health or below, recovery after a sustained run and an infected body landing. |
| shelter | 5 | 7 | Door swings and latches, the mine shift gate and its chain, and chest opening and closing. |

The local KORVEN uses [Redwood and Quarry](../../authoring/ranged_weapons/NOTICE.md#redwood-and-quarry)
through `audio.korven.local`. Nearby players retain [Timber Heavy](../../authoring/ranged_weapons/NOTICE.md#timber-heavy)
through `audio.korven`. Each bank holds three variations and remembers its
own last selection. One confirmed shot starts one voice. Your shot matches
the blend at 37% Weapons and 80% Effects.
Above this combined level its gain rises by 0.05 dB per additional dB
on the sliders to leave headroom for bursts. Lower levels and mutes
work normally. Nearby spatial shots keep their original -2 dB trim.
The bus routes, range and priority stay the same.
The Clyoan preference changes the report on the next shot. The original
automatic cue remains available and distant shots still use the valley cue.

### Listening checks

- Start on grass, walk onto boards and sprint back. Listen for a softer
  rolling contact at about two steps per second and a shorter, firmer
  strike at about three. Stop and start again to check the first step.
  The local player and nearby actors use the same recordings.
- Put six items in separate backpack slots. Run for fourteen or more
  footfalls, then stop. The strap shifts should stop with the feet, followed
  by one recovery breath. The load threshold uses occupied slots.
- Craft a hatchet for the sharpening stroke or woven footwraps for the
  fabric pull. The dressing recording supplies fabric detail. The flask
  recording accompanies bucket transfer. The game has no new medical or
  drinking mechanics. Accepted food use schedules a swallow 790 ms later.
- Face a zombie attacking a door. The blow needs a confirmed obstacle
  contact. Entering a crawl produces a scuff. Body impact follows death by
  560 ms and requires the same rig to remain dead and in the scene.
- Walk beside water and then indoors. The outdoor probe samples one point
  three metres away every quarter second, rotating through four directions.
  Shallow water near foot height brings the shore up. A roof fades out
  outdoor sound. The mixer can hold three beds during transitions.

Guest replay for local interaction hooks is unverified. A driving transition
is sampled at the environment update rate, so door feedback can lag by one
update. Restoring a driver's seat starts the engine bed silently.

## Use the mixer independently

```gdscript
var stage = preload("res://addons/stillwood/mixer.gd").new()
add_child(stage)
if not stage.prepare():
    push_error("Stillwood failed to load")
    return

stage.listener = camera.global_position
stage.near("work/chop")
stage.at("infected/rest", actor.global_position)
var fire = stage.at("camp/fire", hearth.global_position)
# When the listener or source moves, refresh the position and the loop.
stage.listener = camera.global_position
stage.update_loop(fire, hearth.global_position, -3.0)
# When the fire goes out
stage.stop(fire)
```

Update `listener` in world coordinates before distance checks. Keep a
Godot 3D listener active for spatial playback. Zero means no voice was
started. A stopped or displaced handle cannot stop its successor. The
mixer reserves ten close voices, 22 positional voices and three ambient
beds, with up to eight positional loops. It avoids immediate repeats
where multiple performances exist. Higher priorities can displace weaker
one-shots. Muting clears live sounds. Local footsteps and loops reserve
their slot immediately and start on the scene queue. A reset or mute in
that tick cancels them. Confirmed axe contacts start immediately.

[world.gd](world.gd) uses the game's surface, cadence, roof, fire and settings
observations. The mixer owns its cue names and playback. Player contacts
bypass distance filtering. Remote contacts use positions. The three
provisional chop edits keep 240 ms of lead for editing. Game playback
skips 228 ms of that lead on a confirmed contact. The approved fall starts
half a second after the topple signal. A reset cancels any pending fall.

## Rebuild and verify

The [asset catalog](../../authoring/assets/catalog.json) registers the
Survivor pick as `audio.survivor_pick`. The `lab` and `swing` roles identify
the granite and rush generators. The `gameplay` and `cues` roles point to
the bank and cue sheet Stillwood loads. The [publication check](../../docs/ASSET_PIPELINE.md)
pins those four files and the authoring manifest to their reviewed hashes.

The Survivor pick uses the yard's air rush and granite impact. To regenerate
those WAVs from their original procedural sources, use the protected bake
below with `--render-pick` in place of `--bake` first. The `rendered` rows
in the edit sheet keep their native 24 kHz samples. Review changes against
the listening reference before updating the source and playback hashes.

Run from the TerraForest directory. The [lossless sources and cut sheet](../../authoring/stillwood)
record provenance and edit points in hundredths of a second. A `+` joins
two equal-length regions of the same take into one pre-mixed step. Grass,
snow and mud retain ground texture underneath the running impact. Use Python 3.10+
and FFmpeg with libvorbis. The reference build used FFmpeg 9.0.2.
`--check` renders in memory and compares all files and hashes. Omit it to
write the reviewed edits after a source or cut change.

```powershell
py -3 -B tools/build_stillwood.py --check
py -3 -B tools/build_credit_notices.py --check
```

After writing edits, rebuild the playback resource with Godot 4.7.2 through
the protected runner. The authoring and audio directories have a
`.gdignore` so the editor does not import duplicate versions.

```powershell
@'
import sys
from pathlib import Path
sys.path.insert(0, "tools")
import godot_process
from run import parse_args
engine = str(Path(parse_args([])[0].godot).resolve())
args = [engine, "--headless", "--log-file", "NUL", "--path", ".", "--script",
        "res://tools/bake_stillwood.gd", "--", "--bake"]
result = godot_process.run(args, timeout=90, capture_output=True, check=True)
print(result.stdout.decode("utf-8", "replace"))
'@ | py -3 -B -
```

The bake verifies source file hashes. It stores chopping, felling and both Survivor pick cues
losslessly, the other one-shots in QOA, and loops in Vorbis. Keep
`library.res` and `cues.module.json` together. The runtime verifies the
index hash before preparing the players.

```powershell
py -3 -B tools/run_godot_check.py stillwood --headless --require "STILLWOOD failures=0"
py -3 -B tools/run_godot_check.py grass_pickup_priority --headless --require "failures=0"
py -3 -B tools/run_godot_check.py player_survival --headless --require "PLAYER_SURVIVAL"
py -3 -B tools/run_godot_check.py stillwood_activity --headless --require "plays=1100 drops=0"
py -3 -B tools/run_godot_check.py audio_runtime --headless --require "AUDIO_RUNTIME checks=12 failures=0"
py -3 -B tools/run_godot_check.py stillwood_cost --headless --require "STEPS count=1600" -- --steps
py -3 -B tools/run_godot_check.py stillwood_session_cost --headless --require "SESSION actions=114 updates=72 drops=0" -- --steps
py -3 -B tools/run_godot_check.py stillwood_cost --headless --require "voices=7000 updates=1000 drops=0"
py -3 -B tools/run_godot_check.py stillwood_session_cost --headless --require "SESSION actions=86 updates=72 drops=0" -- --sustained
```

Use the [populated island check](../../docs/STILLWOOD_VALIDATION.md#reproduce-stillwood-playback)
to measure playback that continues across frames. See
[measurements and remaining checks](../../docs/AUDIO_STATUS.md) for the
current evidence and limitations. The [notice](NOTICE.txt) covers
the original CC0 audio and data. New code uses 0BSD.
