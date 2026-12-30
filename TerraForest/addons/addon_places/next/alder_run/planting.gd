# SPDX-License-Identifier: 0BSD
extends "../../kits/woodland.gd"
## CC0-1.0. Broken woodland on three sides and a low, open gate.
func _plan()->void:
	rng.seed=720105
	clearings.clear()
	canopy_gaps.clear()
	# Paving, mill ramp, log bunks, dispatch steps, stairs and truck pull-in.
	keep_open(-20.32,-10.32,21.32,4.32)
	keep_open(-.32,-14.32,15.32,-9.8)
	keep_open(-15.35,4,19.34,9.34)
	keep_open(-15.35,9,8.35,11.37)
	keep_open(-20.35,4,-15.0,5.55)
	keep_open(-3.85,10,3.85,37.5)
	keep_open(9.4,8.85,15.75,13.2)
	# Keep the sign, the loading lane and the view through the entrance open.
	keep_open(-6,10,16.9,32,true)
	keep_open(-16.5,10,8,14.4,true)
	keep_open(19,-8,24,6,true)
	# Shelter the uphill edge. Leave small breaks between groups.
	for p in [Vector3(-23,3.45,-13),Vector3(-17,2.1,-13),Vector3(-11,3.55,-16),
			Vector3(-6,2.55,-13),Vector3(1,3.15,-19),Vector3(6,2.35,-17),
			Vector3(14,3.55,-19),Vector3(20,3.3,-13),Vector3(25,2.5,-11)]:
		copse(p.x,p.z,3.4,6,p.y)
	for p in [Vector3(-23,2.75,-6),Vector3(-26,3.3,-3),Vector3(-22,2.5,1.7),
			Vector3(-21,2.8,7.3),Vector3(-24.6,3.35,12.7),Vector3(-18,1.7,12.2),
			Vector3(25,3.6,-4),Vector3(24,2.6,4.9),Vector3(21.3,1.65,8.6),
			Vector3(25,3.25,12.8),Vector3(21,2.4,15.9)]:
		copse(p.x,p.z,2.85,5,p.y)
	# Low growth at the fence foot and lopsided islands along the gravel track.
	seam(Vector2(-16,11.76),Vector2(-3.9,11.76),.44,11,.94)
	seam(Vector2(4,11.6),Vector2(18.5,10.6),.66,11,.92)
	seam(Vector2(-20.85,-10),Vector2(-20.85,7),.67,10,1.24)
	seam(Vector2(21.96,-11),Vector2(22,9),.77,12,1.24)
	seam(Vector2(-19,-11),Vector2(-1,-11),.67,9,1.24)
	seam(Vector2(0,-15.3),Vector2(16,-15.3),.82,10,1.32)
	for p in [Vector3(-13.1,1.55,15.8),Vector3(-7.3,1.35,16.4),Vector3(-6,1.7,21.4),
			Vector3(-9,2.75,25.9),Vector3(18.6,1.52,12.2),Vector3(6,1.25,14.6),
			Vector3(8.7,1.72,21.5),Vector3(14.5,1.74,24.6)]:
		copse(p.x,p.z,2.45,4,p.y)
	for side:float in [-1.,1.]:
		seam(Vector2(side*5.45,13),Vector2(side*4.85,30),1.08,13,1.12)


	# Young growth beneath the mature canopy, from the rear tree line
	# down both shoulders. Keep gaps at the tracks and the dispatch sign.
	thicket(Vector2(-38,-31),Vector2(-13,-22),4.6,7)
	thicket(Vector2(-19,-20),Vector2(12,-29),4.1,8)
	thicket(Vector2(15,-22),Vector2(37,-34),4.3,6)
	thicket(Vector2(-29,-25),Vector2(-31,11),4.8,9)
	thicket(Vector2(32,-19),Vector2(28,16),5.4,8)
	thicket(Vector2(-33,18),Vector2(-14,23),3.7,6)
	thicket(Vector2(33,23),Vector2(22,16),3.2,4)
