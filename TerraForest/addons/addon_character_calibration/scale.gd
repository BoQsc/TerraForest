# SPDX-License-Identifier: 0BSD
extends RefCounted

const STAND := 1.80
const RADIUS := 0.34
const EYE := 1.68
const LOW := 1.10
const LOW_EYE := 1.0
const EYE_RATE := 6.0
const MARGIN := 0.004
const WALK := 5.5
const RUN := 9.9
const DUCK := 2.6
const FOV := 75.0
const SNAP := 0.35
const STEP := 0.30
const MAX_SLOPE := 48.0
const HIP := 0.98
const SHOULDER := 1.45
const SPAN := 0.42
const ARM := 0.30
const FOREARM := 0.26
const HAND := 0.185
const IPD := 0.062

# x, y, z and yaw in degrees. The last station uses key 0.
const START := [
    Vector4(0,0,3,0), Vector4(0,0,-1.8,0), Vector4(9,0,3,0),
    Vector4(0,0,13,180), Vector4(-11,0,5,0), Vector4(12,0,10,180),
    Vector4(16.5,0,-1.35,0), Vector4(-16,0,9.5,180),
    Vector4(-8,2.4,7.2,180), Vector4(5,0,8,180)
]
const STATIONS := ["Eye line", "Doorways", "Stairs", "Forest trail", "Slope tests", "Block bench", "Cottage steps", "Ladder", "Swim lane", "Tool rack"]
const BRIEF := [
    "C   Distance 1 / 3 / 6 m     E   Eye 1.68 / 1.65 m     F   Raise hands",
    "X   Swing the 1 m door     /     Hold Ctrl under the low lintel or raised floor",
    "Climb both solid flights   /   G switches continuous support and raw treads",
    "Follow the posts across the uneven trail   /   Shift to sprint",
    "Test 20°, 44°, 46° and 49°   /   The standing floor limit is 48°",
    "B toggles building   /   Q shape   R rotate   Left place   Right remove   Z undo",
    "Walk through the centre door and back.     Left   High step     Right   Crouch with Ctrl",
    "W   Climb to deck     S   Descend     Release to hang     Space   Jump off",
    "W   Enter and swim across     Ctrl   Dive     Space   Rise     Shift   Fast swim",
    "Y   Cycle samples and empty hand     F   Raise or lower     V   Check third person"
]
