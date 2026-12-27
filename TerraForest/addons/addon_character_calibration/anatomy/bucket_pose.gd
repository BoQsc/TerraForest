# SPDX-License-Identifier: 0BSD
# Original study motion CC0-1.0. Use the existing TerraForest bail, pail
# and pickup. Preview poses only. Never read or change the water inventory.
extends RefCounted

const Straight=preload("right_straight.gd")
const Hatchet=preload("hatchet.gd")
const SOURCE:="res://addons/volumetric_water/bucket_model.gd"
# In the held meshes the grip is the origin. Both ears sit on this axis.
const HINGE:=Vector3(0.,-.220,0.)
const FLOOR:=Vector3(0.,-.437,0.)
const REACH:=.126
var pail:MeshInstance3D
var bail:MeshInstance3D
var pole:=Vector3.LEFT
var next_pour:=false
var pouring:=false
var weight:=0.
var tip:=0.
var _model:Script
var _carry:Transform3D
var _from_grip:Basis
var _rest_left:Mesh
var _saved_left:Mesh
var _open:ArrayMesh
var _pad:=0.
var _target:Transform3D
var _raise:=0.

func prepare(c:Node)->bool:
	if pail:return true
	if not ResourceLoader.exists(SOURCE):return false
	_model=load(SOURCE)
	if not _model or c.held_visual.mesh!=_model.PICKUP:return false
	bail=c.held_visual
	pail=MeshInstance3D.new()
	pail.name="TippingBucket"
	pail.mesh=_model.HELD
	pail.hide()
	bail.add_child(pail)
	var left:Mesh=c.study_hands.rest.left
	_open=Straight.make_gesture(left,left.surface_get_array_len(0),Straight.Shape.SUPPORT)
	# Measure the padded underside contact on the actual opened hand.
	var points:PackedVector3Array=_open.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
	for p in points:
		if Vector2(p.x,p.y-REACH).length()<.075:_pad=maxf(_pad,-p.z)
	return true

func begin(c:Node)->void:
	pouring=next_pour
	_carry=bail.transform
	_from_grip=_carry.basis.orthonormalized().transposed()
	bail.mesh=_model.BAIL
	bail.position=Hatchet.SOCKET
	pail.transform=Transform3D.IDENTITY
	pail.show()
	_rest_left=c.study_hands.rest.left
	_saved_left=c.body.parts.HandL.mesh
	c.study_hands.rest.left=_open
	c.body.parts.HandL.mesh=_open

func end(c:Node,completed:bool)->void:
	if completed:next_pour=not pouring
	pail.hide()
	if bail.mesh==_model.BAIL:
		bail.mesh=_model.PICKUP
		bail.transform=_carry
	c.study_hands.rest.left=_rest_left
	if c.body.parts.HandL.mesh==_open:c.body.parts.HandL.mesh=_saved_left
	_rest_left=null
	_saved_left=null

func advance(c:Node,t:float)->void:
	# Lift the handle with the right arm, then let the shell swing about
	# the ears while the other palm lifts the floor. Tip away from the face.
	var release:=2.08 if pouring else 1.65
	var finish:=2.8 if pouring else 2.4
	_raise=smoothstep(0.,.54,t)*(1.-smoothstep(release,finish,t))
	weight=smoothstep(.04,.51,t)*(1.-smoothstep(release,finish-.09,t))
	var lean:=0.
	var handle:=Vector3(.071,.030,-.337)
	if pouring:
		lean=smoothstep(.48,1.22,t)*(1.-smoothstep(1.65,2.14,t))
		tip=deg_to_rad(100.)*lean
		handle=handle.lerp(Vector3(.048,.020,-.371),lean)
	else:
		lean=smoothstep(.53,.97,t)*(1.-smoothstep(1.13,1.72,t))
		tip=deg_to_rad(75.)*lean
		handle=handle.lerp(Vector3(.044,-.039,-.380),lean)
	var angle:=-.11*_raise-(.03 if pouring else .20)*lean
	var shell:=Basis(Vector3.RIGHT,tip-angle)
	pail.transform=Transform3D(shell,HINGE-shell*HINGE)
	var orientation:=Basis(Vector3.UP,PI+.31)*Basis(Vector3.RIGHT,angle)*_from_grip
	_target=Transform3D(orientation,handle-orientation*Hatchet.SOCKET)
	c.body.parts.HandL.set_blend_shape_value(0,smoothstep(.02,.39,t)*(1.-smoothstep(release+.1,finish,t)))

func wrist(base:Transform3D)->Transform3D:
	return base.interpolate_with(_target,_raise)

# Evaluate after the primary wrist so the supporting palm follows the real
# grip even where the right elbow solver has limited the requested reach.
func off_hand(base:Transform3D,right:Transform3D)->Transform3D:
	var shell:=right*bail.transform*pail.transform
	var axes:=shell.basis.orthonormalized()
	var aim:=(-axes.x*.97+axes.z*.24).normalized()
	var down:=-axes.y
	var hold:=Transform3D(Basis(aim.cross(down),aim,down),shell*FLOOR-aim*REACH+down*_pad)
	var pose:=base.interpolate_with(hold,weight)
	pose.origin.y-=.057*4.*weight*(1.-weight)
	pole=Vector3(-1.,-.32,.37).lerp(-aim+Vector3(0.,-.18,.06),weight)
	return pose
