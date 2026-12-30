# SPDX-License-Identifier: 0BSD
# Static authoring trial. Share the original measured hinge axes and palm
# motion. Finish the IP bend before any of the nail-bearing sections.
extends RefCounted

const Pose=preload("../hand_rig/pose_rig.gd")
const IP_CURVE:=[0.,0.,0.,0.,0.,0.,.30,.58,.80,1.,1.,1.,1.,1.,1.,1.]

# Only for the thumb (base 17), with measured bind angles and no
# per-section roll. Pass both section and chord-midpoint coordinates from
# Pose.build. The distal pad, nail, tip and normals then share one rotation.
static func frame(rotations:Array[Basis],k:float)->Basis:
	var lo:=floori(k)
	var hi:=ceili(k)
	var result:=Basis.IDENTITY
	for j in 3:
		var w:Array=IP_CURVE if j==2 else Pose.WEIGHTS[j]
		result*=Basis.IDENTITY.slerp(rotations[17+j],lerpf(w[lo],w[hi],k-lo))
	return result
