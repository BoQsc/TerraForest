# SPDX-License-Identifier: 0BSD
extends "../../kits/woodland.gd"
## Bracken House. Native trees own the canopy. These lower tiers follow
## the ground around the building, including in an already visited world.

func _plan()->void:
	rng.seed=720202
	clearings.clear()
	canopy_gaps.clear()
	# Leave the sill, back landing, full stair width and surveyed lane clear.
	keep_open(-6.48,-14.5,7.48,4.42)
	keep_open(-2.2,-19.5,1.9,-13.7)
	keep_open(-2.05,4.,3.05,8.4)
	keep_open(-1.5,7.8,1.5,41.)
	keep_open(-8.65,-16.3,9.3,6.6,true)
	keep_open(-3.4,4.,4.35,12.5,true)

	# Distant groups break up the grass between mature trunks. Stagger
	# their ends so the gaps don't line up with the upstairs windows.
	thicket(Vector2(-35,-29),Vector2(-16,-37),4.,8)
	thicket(Vector2(-18,-24),Vector2(12,-29),3.7,11)
	thicket(Vector2(8,-21),Vector2(31,-29),4.6,9)
	thicket(Vector2(-30,-19),Vector2(-23,11),5.4,11)
	thicket(Vector2(28,-18),Vector2(24,18),4.8,13)
	thicket(Vector2(-34,28),Vector2(-15,19),3.8,10)
	thicket(Vector2(16,26),Vector2(34,30),3.6,9)

	# Higher, overlapping fans at the roadside, with one narrow glimpse
	# of the asphalt from the stairs. The road and water masks still apply.
	thicket(Vector2(-26,30),Vector2(-3,33),2.6,12)
	thicket(Vector2(3.2,29),Vector2(24,32),3.1,11)
	thicket(Vector2(-16,25),Vector2(-3,19),2.6,8)
	thicket(Vector2(15,18),Vector2(3.6,23),2.9,8)
	thicket(Vector2(-4.3,32),Vector2(-3.2,25),.8,5)
	thicket(Vector2(3.1,16),Vector2(4.5,22),.7,4)

	# Smaller clearings close to the house. Keep the lower windows open.
	thicket(Vector2(-13,-17),Vector2(-12,10),2.2,10)
	thicket(Vector2(15,-13),Vector2(12,6),2.85,8)
	thicket(Vector2(-13,-18),Vector2(9,-20),1.7,7)
	for tuft:Vector3 in [Vector3(-8.8,2.4,8.8),Vector3(-5.3,1.65,7.3),
			Vector3(9.7,2.65,6.),Vector3(6.6,1.48,10.7),Vector3(-6.7,3.35,15.2),
			Vector3(9.6,2.65,16.3),Vector3(-4.38,2.55,24.),Vector3(4.,2.8,32.8)]:
		copse(tuft.x,tuft.z,2.45,5,tuft.y)

	# Low fronds encroach on the old gravel apron and trail edges.
	for side:float in [-1.,1.]:
		seam(Vector2(.5+side*7.7,-14),Vector2(.5+side*8.15,5),.95,12,1.28)
		seam(Vector2(.5+side*7.65,5.3),Vector2(.5+side*2.7,5.6),.62,7,1.05)
		seam(Vector2(.45+side*3.25,8),Vector2(side*2.3,27),.97,16,1.36)
		seam(Vector2(side*2.65,26),Vector2(side*3.35,36),1.08,6,1.15)
