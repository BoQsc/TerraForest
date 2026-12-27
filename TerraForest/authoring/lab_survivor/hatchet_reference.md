# Right-hand hatchet study

TerraForest contributors, with OpenAI Codex and the built-in OpenAI
ImageGen tool, created these references for this lab study. The original
reference images, extracted palm skin, authored grip and associated pose
data are dedicated to the public domain under CC0-1.0 to the extent
permitted by law. Original script and shader code are 0BSD. Existing
survivor and TerraForest item sources retain their original terms.

* [Hand reference](hand_reference.png) was generated from text alone.
  SHA-256 `8c0eeec3b47ccdf127a6e1c38323cf5288415bddebd11b9a0c0a2baa15445ef9`.
  The open palm on the left supplies the inner skin. The new closed
  grip also samples the thumbnail and joint skin from the upper right.
  The lower panel is excluded. No reference mesh or external art is used.
* [One-handed target](hatchet_target.png) was generated from the
  [previous Godot view](../../.build/survivor-anatomy/20261222T214101220947Z/stand.webp)
  and the hand reference above. SHA-256
  `66616b42298e92176cb0b218268c465aea4da3ab0120947c2d85cdd13321befa`.
  It guides the silhouette only. Neither reference is game footage.

## Runtime asset

The [bake](bake_hatchet.gd) reads `res://.build/survivor-study.res`,
fits the right hand to the rack hatchet and writes
[hatchet_hand.res](../../addons/addon_character_calibration/anatomy/hatchet_hand.res).
It starts with the same `HandR`, `Rest.fit`, revised index and thumb
mapping as [05B](../../issues/h01-world-controls/README.md#05b-hatchet-grip).
It measures the shape of all 15 bands of each digit on the open hand.
For the index it samples the denser surface back onto those bands.
The posed skin retains its taper, the offset between the pad and the nail,
and all 75 link lengths. Each bone has a straight centre line. The changes
of direction occur at the joints.
The fit works in millimetres along the shaft, towards the blade and
across the handle. It seats the palm against the shaft, rolls the thumb
pad towards the fingertips and closes the thumb across the index and
middle fingers.
The nail beds turn under with the last bone of each finger. The fit allows
local pad compression. The study checks the cross sections against the
open fingers after contact and checks the breadth of the wrist and palm.
The grip sits higher on the same 51 cm tool so the hand can move closer
to the lens while the head of the hatchet stays in frame.

### Palm and handle

The [socket](../../addons/addon_character_calibration/anatomy/hatchet_grip.gd)
sits at (−2.2, 52.4, −22.3) mm in wrist space. Relative to the 05B
snapshot this brings the handle 10.6 mm towards the wrist and 9.7 mm
deeper into the palm. Both the offline fit and the equipped item use
this transform. Keep the handle and hand at unit relative scale.

`palm_support` projects two rows of the original palm onto the tapered
shaft faces. Vertices 791–807 run down from the thumb web and 831–846
follow the finger bases. The fit alternates these constraints with the
fingertip seats, separates compressed rows of skin and blends the thumb
pad into the heel. The contact lighting is baked again on this pose.
There is no contact solver in the game loop.

The [palm check](../../issues/h01-world-controls/README.md#palm-first-hatchet-grip)
excludes all digit faces. It checks the nearest skin at each of six
cross sections behind each finger and the extent of the near patch on
the thumb side. Use the same slot and lens when comparing the renders.
These measurements describe a fixed grasp. They do not predict pressure
or slip during a swing. Check runtime and authoring costs in the
[paired study](../../issues/h01-world-controls/README.md#palm-fit-cost).

### Fingertips and thumb

The [palm and fingertip fit](../../issues/h01-world-controls/README.md#hatchet-palm-and-fingertip-contact)
shapes the heel and ball of the thumb together with the four fingertip
seats. It spreads displacement across the underlying palm triangles.
The bake checks the hand against the actual shaft faces. The study also
measures how much of each pad lies within 0.7 mm of the opposing skin,
checks the finger sections near the webs and tests the turn between
neighbouring faces. These are geometric checks on a fixed grip. Inspect
the thumbnail in profile and the fingertips from below after each refit.

The [thumb base and palm](../../issues/h01-world-controls/README.md#thumb-base-and-palm)
share a continuous set of cross sections in `bake_hatchet.gd`.
`PALM_PAD` maps each starting vertex to the following row of positions
in the grip frame, in millimetres. Each row on the thumb starts at a
multiple of 16 from `THUMB_ROOT`. `shape_thumb_pad` works back from
ring 5 using the rest lengths and the three directions in `OPPOSITION`.
It recentres the skin on the resulting links. The first call to
`fit_thumb_rows` uses `SEAT_AXIS` and `SEAT_SECTIONS` from ring 8.
This temporary thumb sets the contact surface for `lower_fingers`.

The [carry thumb](../../issues/h01-world-controls/README.md#hatchet-thumb-shape)
replaces that surface after the other fingers are seated. Keep the palm
and rings 0 to 2 anchored. `CARRY_AXES` guides the centres from ring 3 to
8, then continues straight through the nail to the tip. `CARRY_SECTIONS`
describes the skin around each centre in the shaft frame. The baker
subtracts each section's mean to preserve the original link lengths.
Check the angle from ring 7 to the tip in the 4K carry view and check
the inside of the bend for compressed triangles. A straight tip can
still look flat when the whole thumb runs along the index finger.

Check the side profile along (0.1, 0.27, −1) in this frame, including a
grey render. The earlier fit made contact while leaving a deep groove
through the ball of the thumb. `check_thumb_pad` follows the surface
from X = −13 to +6 mm at Y = −32 mm and looks for gaps in the web from
below. Those limits describe this grip on item 2 only.

The [thumb tip comparison](../../issues/h01-world-controls/README.md#hatchet-thumb-tip)
uses the fifth view to reproduce the original end-on silhouette. The
terminal bone now turns towards the middle finger. Rings 5 through 14
have separate profiles for the pulp and the surface supporting the nail.
The nail sits on the existing hand mesh. Check its projected area from
both sides along with the taper, end clearance and area of pad contact.

The [skin and contact bake](grip_light.gd) makes a mipmapped 288 × 512
texture from `hand_reference.png`. The top 356 rows contain the palm
crop at (112, 396), originally 336 × 520 pixels, with the crease at
the thumb base blended from the closed grip. The bottom 156 rows hold
the 184 × 156 thumb chart and two curved strips of finger skin from the
same closed grip. The chart samples joint skin within (954, 61) to
(1063, 132) and nail colour within (900, 124) to (947, 160), in source
pixels from the top left. The bake adds the flexion creases, cuticle,
pale crescent and free edge, using one outline for colour and roughness.
The 104 × 82 and 104 × 74 strips
follow the knuckles within the skin boundary, excluding the dark gap
between fingers. Short procedural creases break up the folds at each
joint. Two rows of vertices with no secondary
coverage separate the thumb island from the palm. The four curled
fingernails use the survivor texture. All 1,488 primary thumb corners
retain their 05B coordinates and tints. The bake copies coverage to
both sides of the thumb seam after applying the shared 05B correction.

Each lit vertex samples 160 directions against the hand and the actual
item 2 mesh at bake time. The [shader](grip.gdshader) reads the whole
parts of absolute UV2 as light and secondary coverage in units of 1/255.
The fractional parts give the texture coordinates. A negative V marks
a nail. A negative U selects the same tint on both sides of the covered
thumb seam. The original 05B colours stay on the vertices.
Decode these values **before** interpolation and keep UV2 at
full precision. Equip binds the survivor skin. The original source
images stay in the ignored authoring directory.

The four curled fingers and most of the thumb move rigidly with the
tool. Skin below 24 mm on the hand's local Y axis blends into the wrist.
Beyond 140 mm up the arm, project each skin ring onto the bisector of
the elbow bend. Only correct points that would approach the opposite
side within 8% of their rest distance from the joint. This keeps the
crease from folding through itself as the hand moves closer to the lens.

Changing the grip socket, rack model, hand topology or shader calls for
a new bake and inspection. The study compares the new mesh against the
same underlying hand on every run. Empty hands, punches and other items
keep their own poses.

### Regenerate the grip

With the [study library](README.md#survivor-shape-and-workwear) present,
run this in PowerShell from `TerraForest`. The protected process checks the
folds and tests non-adjacent triangles against each other and the shaft
before saving. Repeating an unchanged bake preserves the existing file.

```powershell
@'
import sys, tempfile
from pathlib import Path
sys.path.insert(0, "tools")
from run import parse_args
import godot_process
config, _ = parse_args([])
with tempfile.TemporaryDirectory() as work:
    godot_process.run([str(config.godot), "--headless", "--path", ".",
        "--log-file", str(Path(work) / "bake.log"),
        "--script", "res://authoring/lab_survivor/bake_hatchet.gd"],
        check=True, timeout=60)
'@ | py -3 -B -
```

See the [palm-first review](../../issues/h01-world-controls/README.md#palm-first-hatchet-grip)
for the first-person comparison, contact checks and six grey and textured
angles. The [earlier 05B review](../../issues/h01-world-controls/README.md#05b-hatchet-grip)
records the hand before the palm refit.

## Hand reference prompt

```text
Create a photorealistic hand model reference sheet for a 3D survival game artist, landscape 3:2. An original studio photographic triptych of the SAME ungloved adult man's RIGHT hand. Ordinary, slightly work-worn light warm tan skin with a paler pink inner palm and subtly reddened fingertips, short clean squarish nails. Graphite gray seamless backdrop and diffuse white balanced soft studio light. All three are detailed photographs. No text, graphics, labels, borders, extra objects, or additional hands per panel. Just hands and part of forearms.

Left panel, full height and about 42 percent of the width: a direct orthographic flat scan of the open right hand, facing the PALM straight at the camera, upright fingers slightly splayed tips at top, wrist at bottom, THUMB on the viewer's RIGHT. Show the real soft crease lines of the inner palm, thenar eminence, interdigital webs, subtle fingerprints, transverse wrist folds. No hair, nails or prominent veins on the PALM. Include the whole palm and fingertips.

Large upper-right photo: looking through the owner's eyes down slightly at their right hand wrapped firmly around an upright, slim, dark ash wood hatchet handle about 26mm diameter. Natural close power grip. Forearm entering from lower right, thumb base coming from near the wrist facing the viewer and thumb crosses over the curled index and middle fingers. Tight grip, fingers realistically bent at distinct joints, knuckles close together and fingertips largely hidden against the base of palm. Little finger shortest at bottom, index on top. Handle extends beyond top and bottom edges. Neutral straight wrist. No axe head in view.
Lower-right photo: same closed right hand and vertical shaft, viewpoint rotated to see it from the opposite side to show the backs of knuckles in a descending arc and the web where the index meets thumb. Accurate anatomy, no gloves or jewelry. Frame the two closeups so each fist is large.
```

## One-handed target prompt

```text
A single detailed still, close-up first-person perspective of the player holding a hatchet one-handed in his bare RIGHT hand. Show exactly ONE hand, one forearm and one hatchet. Only the player's own view, no panels, no diagrams, no HUD, text or overlays. Use image 1 ONLY as design reference for the narrow dark wooden hatchet handle, black steel axe blade and soft blurred low-poly conifer forest. Completely replace that image's old hand. Match the grip of the UPPER RIGHT detail of image 2, the stocky overlapping thumb and the inner palm pad and the close knuckles. Make the grip large, crisp and clear in foreground, centered slightly right. Include the whole axe head above it. Slightly tilted upright wooden hatchet held in a secure one-handed power grip. Right forearm entering from lower right corner with a natural neutral wrist, inner wrist, short wrist creases and muscular ball of thumb, wrapping around the shaft. Photorealistic believable human hand anatomy, tightly curled fingers, index on top, short little finger below, nails mostly tucked tight against the palm. Thumb anchored on the palm side near the wrist, laid across the wrapped index and middle fingers. Clear warm palmar skin, contact shadows, natural afternoon daylight. Camera looking forward and slightly down, quiet stationary survival game composition. No other hand in frame, no gloves.
```
