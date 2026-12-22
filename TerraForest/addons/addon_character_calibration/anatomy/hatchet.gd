# SPDX-License-Identifier: 0BSD
# Original carry motion CC0-1.0. Transforms use the same camera-local
# wrist convention as hand_rest.gd. No camera or motor animation.
extends RefCounted

# Centres of two handle cross sections on the rack mesh, in metres.
# The origin of the pickup bounds is several centimetres off the shaft.
const LOWER:=Vector3(-.027471,-.094113,0)
const UPPER:=Vector3(-.034593,-.027980,0)
const GRIP:=LOWER+(UPPER-LOWER)*.36
const LENGTH:=.51
const RACK_SOCKET:=Vector3(0,.086,.023)
const SOCKET:=Vector3(0,.086,-.023)
# Rotate the palm around the handle toward the forearm, then counterturn
# the attachment. Both rotations use the same shaft axis.
const WRAP:=.26
var _wrap:=Basis(Vector3.RIGHT,WRAP)
var _wrist_offset:=RACK_SOCKET-_wrap*SOCKET

var _right:Mesh

func grip_mesh(source:Mesh)->Mesh:
	# The study bake reflects GripR in Z to meet the generic +Z socket.
	# Undo that reflection once so the thumb stays above the curled fingers
	# and the palm faces inward. Keep the rig and tool transforms right-handed.
	if _right:return _right
	var arrays:=source.surface_get_arrays(0)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	for i in points.size():
		points[i].z*=-1.
		normals[i].z*=-1.
		tangents[4*i+2]*=-1.
		tangents[4*i+3]*=-1.
	for i in range(0,indices.size(),3):
		var first:=indices[i]
		indices[i]=indices[i+2]
		indices[i+2]=first
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TANGENT]=tangents
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,source.surface_get_material(0))
	_right=mesh
	return _right

static func attachment(span:float)->Transform3D:
	# The top of the tool exits past the index, and the edge faces over
	# the knuckles. Align the local tangent through the grip.
	var shaft:=(UPPER-LOWER).normalized()
	var cut:=shaft.cross(Vector3.BACK)
	var axes:=Basis(Vector3.UP,Vector3.LEFT,Vector3.BACK)*Basis(cut,shaft,Vector3.BACK).transposed()
	var fitted:=Basis(Vector3.RIGHT,-WRAP)*axes.scaled(Vector3.ONE*LENGTH/span)
	return Transform3D(fitted,SOCKET-fitted*GRIP)

var breath:=0.
var run:=0.
var lag:=0.
var moving:=0.
var brake:=0.
var momentum:=0.

func reset()->void:
	breath=0.
	run=0.
	lag=0.
	moving=0.
	brake=0.
	momentum=0.

func advance(dt:float,speed:float,step:float)->void:
	# Let the head trail the hand, then carry briefly past it at a stop.
	# All blends are in seconds. Only the player's gait drives the swing.
	breath=fmod(breath+1.65*dt,TAU)
	var pace:=clampf(speed/9.9,0.,1.)
	var prior:=moving
	moving=lerpf(moving,pace,1.-exp(-dt*13.))
	momentum=momentum*exp(-dt*8.)+maxf(0.,prior-moving)
	brake=lerpf(brake,momentum,1.-exp(-dt*18.))
	run=lerpf(run,smoothstep(3.,8.,speed),1.-exp(-dt*7.))
	lag=lerpf(lag,step,1.-exp(-dt*12.))

func wrist(side:float,beat:float)->Transform3D:
	var inhale:=sin(breath)
	if side<0.:
		var low:=Vector3(-.313,-.175,-.166)+Vector3(.013,.035,-.028)*beat*(.4+run)
		var fingers:=Vector3(-.07,-.32+.08*beat,-.94).normalized()
		var across:=Vector3(.74,.29,.29).slide(fingers).normalized()
		return Transform3D(Basis(across,fingers,across.cross(fingers)),low)
	var drive:=lerpf(beat,lag,.42)*(1.+run)
	var lift:=beat*beat-.4*absf(beat)
	var palm:=Vector3(.281,-.179,-.310)
	palm+=Vector3(.0011,.0023,-.0012)*inhale
	palm+=Vector3(.013,-.033,.013)*run+Vector3(-.012,-.037,-.047)*brake
	palm+=Vector3(-.009,.008,-.014)*drive+Vector3(.003,.010,-.002)*lift
	var handle:=Vector3(.142+.08*run+.045*lag,1.,.092-.19*run-.073*lag-.24*brake+.012*inhale).normalized()
	var edge:=Vector3(-.57+.07*lag-.11*run,0,-1).slide(handle).normalized()
	var basis:=Basis(-handle,edge,edge.cross(handle))
	# Move the wrist across the shaft so the blade keeps its existing path.
	return Transform3D(basis*_wrap,palm+basis*_wrist_offset)

func elbow(side:float)->Vector3:
	return Vector3(side,-.32,.37)
