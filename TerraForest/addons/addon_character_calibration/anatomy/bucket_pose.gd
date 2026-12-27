# SPDX-License-Identifier: 0BSD
# Original study motion CC0-1.0. Use the existing TerraForest bail, pail
# and pickup. Preview poses only. Never read or change the water inventory.
extends RefCounted

const Straight=preload("right_straight.gd")
const Hatchet=preload("hatchet.gd")
const S=preload("../scale.gd")
const SOURCE:="res://addons/volumetric_water/bucket_model.gd"
# In the held meshes the grip is the origin. Both ears sit on this axis.
const HINGE:=Vector3(0.,-.220,0.)
const FLOOR:=Vector3(0.,-.437,0.)
const REACH:=.126
var pail:MeshInstance3D
var water:MeshInstance3D
var _previous:=0.
var _amount:=0.
var bail:MeshInstance3D
var pole:=Vector3.LEFT
# Only the disposable lab rack alternates a visual sample. A mounted
# world presentation gets its level and direction from the transaction.
var rehearsal:=false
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
var lift:=0.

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
	_open=Straight.make_gesture(left,c.body.open_left_hand().surface_get_array_len(0),Straight.Shape.SUPPORT,Straight.support_trial)
	# Measure the padded underside contact on the actual opened hand.
	var points:PackedVector3Array=_open.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
	for p in points:
		if Vector2(p.x,p.y-REACH).length()<.075:_pad=maxf(_pad,-p.z)
	return true

# Inventory updates arrive before the tip starts. Keep both samples so
# scooping can reveal the level on the return and pouring can drain it.
func fill(c:Node,amount:float)->void:
	if amount<0.:
		if water:water.hide()
		_amount=0.
		_previous=0.
		return
	if not prepare(c):return
	if not water:
		water=MeshInstance3D.new()
		water.name="BucketWater"
		water.mesh=_model.surface()
		water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bail.add_child(water)
	_previous=_amount
	_amount=clampf(amount,0.,1.)
	_display(_amount)

func _display(sample:float)->void:
	water.visible=sample>.001
	if water.visible:
		# PICKUP has the ears at the origin. During a tilt HELD shares
		# the grip origin of BAIL and the water follows the moving shell.
		var shell:=pail.transform if pail.visible else Transform3D(Basis.IDENTITY,-HINGE)
		water.transform=shell*_model.level(sample)

func begin(c:Node)->void:
	pouring=next_pour
	if rehearsal:
		_previous=float(pouring)
		_amount=1.-_previous
	_carry=bail.transform
	_from_grip=_carry.basis.orthonormalized().transposed()
	bail.mesh=_model.BAIL
	bail.position=Hatchet.SOCKET
	pail.transform=Transform3D.IDENTITY
	pail.show()
	if water:_display(_previous)
	_rest_left=c.study_hands.rest.left
	_saved_left=c.body.parts.HandL.mesh
	c.study_hands.rest.left=_open
	c.body.parts.HandL.mesh=_open

func end(c:Node,completed:bool)->void:
	if completed:next_pour=not pouring
	elif rehearsal:_amount=_previous
	pail.hide()
	if bail.mesh==_model.BAIL:
		bail.mesh=_model.PICKUP
		bail.transform=_carry
	if water:_display(_amount)
	c.study_hands.rest.left=_rest_left
	if c.body.parts.HandL.mesh==_open:c.body.parts.HandL.mesh=_saved_left
	_rest_left=null
	_saved_left=null

func advance(c:Node,t:float,third:=false)->void:
	# Lift the handle with the right arm, then let the shell swing about
	# the ears while the other palm lifts the floor. Tip away from the face.
	var release:=2.08 if pouring else 1.65
	var finish:=2.8 if pouring else 2.4
	lift=smoothstep(0.,.54,t)*(1.-smoothstep(release,finish,t))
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
	var angle:=-.11*lift-(.03 if pouring else .20)*lean
	if third:angle=-.79-.09*tip/deg_to_rad(100.)
	var shell:=Basis(Vector3.RIGHT,tip-(angle*lift if third else angle))
	pail.transform=Transform3D(shell,HINGE-shell*HINGE)
	if water:
		var factor:=smoothstep(.60,1.,t) if pouring else smoothstep(1.65,1.90,t)
		_display(lerpf(_previous,_amount,factor))
	var orientation:=Basis(Vector3.UP,PI+(.39 if third else .31))*Basis(Vector3.RIGHT,angle)*_from_grip
	_target=Transform3D(orientation,handle-orientation*Hatchet.SOCKET)
	c.body.parts.HandL.set_blend_shape_value(0,smoothstep(.02,.39,t)*(1.-smoothstep(release+.1,finish,t)))

func wrist(base:Transform3D)->Transform3D:
	return base.interpolate_with(_target,lift)

func grip_basis()->Basis:
	return _target.basis

# Evaluate after the primary wrist so the supporting palm follows the real
# grip even where the right elbow solver has limited the requested reach.
func off_hand(base:Transform3D,right:Transform3D,shoulder:=Vector3.INF)->Transform3D:
	var shell:=right*bail.transform*pail.transform
	var axes:=shell.basis.orthonormalized()
	var aim:=(-axes.x*.97+axes.z*.24).normalized()
	var down:=-axes.y
	if shoulder!=Vector3.INF:
		# The hand can rotate in the plane of the bottom without losing
		# contact. Solve shoulder–elbow–pad as two links when possible.
		var delta:=shell*FLOOR+down*_pad-shoulder
		var flat:=delta.slide(down)
		var span:=S.FOREARM+REACH
		var along:=(delta.length_squared()+span*span-S.ARM*S.ARM)/(2.*span)
		if flat.length_squared()>.0001:
			var dir:=flat.normalized()
			var cosine:=clampf(along/flat.length(),0.,1.)
			# Always use the left elbow solution. Selecting the nearest
			# tangent can flip to the opposite side halfway through a pour.
			var tangent:=down.cross(dir)
			var sine:=sqrt(1.-cosine*cosine)
			var target:=(dir*cosine+tangent*sine*smoothstep(0.,.20,sine)).normalized()
			aim=aim.slerp(target,.76).normalized()
	var hold:=Transform3D(Basis(aim.cross(down),aim,down),shell*FLOOR-aim*REACH+down*_pad)
	var pose:=base.interpolate_with(hold,weight)
	pose.origin.y-=.057*4.*weight*(1.-weight)
	pole=Vector3(-1.,-.32,.37).lerp(-aim+Vector3(0.,-.18,.06),weight)
	return pose
