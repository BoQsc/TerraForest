# SPDX-License-Identifier: 0BSD
# Sample the yard solvers once. All instances, including network replicas,
# then advance the same tracks by actual distance and contact time.
extends RefCounted

const Rig=preload("res://addons/characters/runtime/zombie_a_rig.gd")
const Sleep=preload("res://addons/characters/runtime/assets/Zombie.sleepers.res")
const Driver=Rig.Driver
const Gait=Driver.Gait
const Pressure=Driver.Pressure
const Injury=Driver.Injury
const Zombie=preload("res://addons/characters/runtime/zombie.gd")
const WALK:=Gait.STRIDE/Zombie.DRAG_WALK_REFERENCE_SPEED
const TIMES:={"Idle":3.0,"Walk":WALK,"Alert_Walk":Gait.HEAVY_STEP/Zombie.DRAG_WALK_REFERENCE_SPEED,
	"Limp_L":WALK,"Limp_R":WALK,"Hit":.56,"To_Crawl":Injury.RISE,"Crawl":1.6,
	"Crawl_Idle":2.5,"Crawl_Hit":.52,"Climb_Ladder":2.0,"Jump":1.2}
const LOOP:=["Idle","Walk","Alert_Walk","Limp_L","Limp_R","Crawl","Crawl_Idle","Climb_Ladder"]
var rig:Skeleton3D
var body:Driver
var joints:Dictionary
var rest:Array[Transform3D]=[]
var initial:Array[Transform3D]=[]
var data:Array[Array]=[]
var mirror:=PackedInt32Array()

func build(actor:Skeleton3D,asset:MeshLibrary,meshes:Dictionary)->bool:
	rig=actor
	body=Driver.new(rig,417)
	joints=body.gait.joints
	initial=poses()
	for i in rig.get_bone_count():
		var label:=String(rig.get_bone_name(i))
		var opposite:=label.replace("_R","_L") if label.ends_with("_R") else label.replace("_L","_R")
		mirror.append(rig.find_bone(opposite))
		rest.append(rig.get_bone_global_rest(i).affine_inverse())
	if not Rig.aliases(rig):return false
	for mesh:ArrayMesh in meshes.values():
		for i in mesh.get_surface_count():
			data.append(mesh.surface_get_arrays(i))
	var motion:=AnimationLibrary.new()
	var sleepers:=AnimationLibrary.new()
	var actions:={}
	for key:String in TIMES:
		var name:="Zombie_"+key
		var anim:=sample(key,TIMES[key],key in LOOP,false)
		if key in ["Walk","Alert_Walk","Limp_L","Limp_R"]:
			var hip:=anim.find_track("Rig:LeftUpLeg",Animation.TYPE_ROTATION_3D)
			if hip<0 or anim.track_get_key_count(hip)<30:
				push_error("Missing gait samples in "+key)
				return false
		motion.add_animation(name,anim)
		actions[name]={"duration_seconds":anim.length,"loop":key in LOOP}
	for spec:Dictionary in Rig.ATTACKS.values():
		var name:String=spec.clip
		# Distinct gameplay contacts can share the exact same posed curve.
		var anim:Animation
		if spec.has("alias"):
			anim=motion.get_animation(Rig.ATTACKS[spec.alias].clip)
			if not anim or not is_equal_approx(anim.length,spec.duration_seconds):return false
		else:
			anim=sample(name.trim_prefix("Zombie_"),spec.duration_seconds,false,false)
		motion.add_animation(name,anim)
		actions[name]={"duration_seconds":anim.length,"loop":false,"contact_time_seconds":spec.contact_time_seconds}
	motion.add_animation("Zombie_Attack",motion.get_animation(Rig.ATTACKS.right.clip))
	motion.add_animation("Zombie_Walk_Drag_Right",motion.get_animation("Zombie_Walk"))
	for name:String in Sleep.get_animation_list():
		var base:=Sleep.get_animation(name)
		var anim:=sample(name.trim_prefix("Zombie_"),base.length,name.begins_with("Zombie_Sleep_"),true)
		sleepers.add_animation(name,anim)
	asset.set_meta("motion",motion)
	asset.set_meta("sleepers",sleepers)
	asset.set_meta("contract",{"actions":actions,"crawl":{"authored_speed_mps":.46}})
	return true

func sample(key:String,duration:float,looped:bool,sleeping:bool)->Animation:
	var clip:=Animation.new()
	clip.length=duration
	clip.loop_mode=Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
	var steps:=ceili(duration*30.)
	var envelopes:=PackedVector3Array()
	# The original actor includes relaxed digits absent from the T-pose.
	for id in initial.size():rig.set_bone_pose(id,initial[id])
	body.gait.bad_leg=-1. if key=="Limp_L" else (1. if key=="Limp_R" else 0.)
	body.injury.phase=0.
	body.injury.flinch=10.
	body.gait.upright(0.,false,0.,10.,10.)
	rig.force_update_all_bone_transforms()
	if key.begins_with("Attack"):
		body.pressure.reset()
		var grab:=key=="Attack_Both"
		body.pressure.kind=Pressure.CLUTCH if grab else Pressure.SWIPE
		body.pressure.windup=Pressure.CLUTCH_MARK if grab else Pressure.SWIPE_MARK
		body.pressure.caught=grab
		body.pressure.brace(body.gait)
	if key=="To_Crawl":body.gait.fall.begin(body.gait)
	for id in rig.get_bone_count():
		for type in [Animation.TYPE_ROTATION_3D,Animation.TYPE_POSITION_3D]:
			var track:=clip.add_track(type)
			clip.track_set_path(track,NodePath("Rig:"+String(rig.get_bone_name(id))))
	for k in range(steps+1):
		var u:=float(k)/steps
		var t:=duration*u
		if looped and k==steps:
			pose(key,0.,0.)
		else:pose(key,t,u)
		for id in rig.get_bone_count():
			clip.rotation_track_insert_key(id*2,t,rig.get_bone_pose_rotation(id))
			clip.position_track_insert_key(id*2+1,t,rig.get_bone_pose_position(id))
		if sleeping:
			var bounds:=skin_bounds().grow(.007)
			envelopes.append(bounds.position)
			envelopes.append(bounds.size)
	if sleeping:
		clip.set_meta("skin_envelopes",envelopes)
		clip.set_meta("envelope_hz",steps/duration)
	# Preserve every changing curve, including loops whose first and
	# last samples coincide. Only a constant track can use a single key.
	for track in clip.get_track_count():
		var first:Variant=clip.track_get_key_value(track,0)
		var constant:=true
		for i in range(1,clip.track_get_key_count(track)):
			if clip.track_get_key_value(track,i)!=first:
				constant=false
				break
		if constant:
			for i in range(clip.track_get_key_count(track)-1,0,-1):clip.track_remove_key(track,i)
	return clip

func pose(key:String,t:float,u:float)->void:
	match key:
		"Walk","Limp_L","Limp_R":body.gait.upright(t,false,u*Gait.STRIDE,10.,10.)
		"Alert_Walk":body.gait.upright(t,true,Gait.FIRST_CATCH+Gait.HEAVY_STEP*(1.+u),10.,10.)
		"Attack_Left","Attack_Right","Attack_Both":
			body.pressure.sample_attack(body.gait,body.strike,body.injury,t,t)
			if key=="Attack_Left":
				var flip:=Basis(Vector3.LEFT,Vector3.UP,Vector3.BACK)
				var source:=poses()
				for id in source.size():
					var tr:=source[mirror[id]]
					rig.set_bone_pose(id,Transform3D(flip*tr.basis*flip,flip*tr.origin))
		"To_Crawl":
			body.injury.fall_pose(body.gait,minf(t,Injury.DROP))
			if t>Injury.DROP:rise(t,smoothstep(Injury.DROP,Injury.RISE,t),true)
		"Crawl","Crawl_Idle","Crawl_Bite","Crawl_Hit":
			body.injury.phase=u if key=="Crawl" else 0.
			body.injury.flinch=t if key=="Crawl_Hit" else 10.
			body.injury.crawl_pose(body.gait,t,t if key=="Crawl_Bite" else -1.)
		"Hit":body.gait.upright(t,false,0.,t,10.)
		"Jump","Climb_Ladder":
			body.gait.upright(t,false,0.,10.,10.)
			for leg in body.gait.legs:
				var level:float=sin(PI*u) if key=="Jump" else (.5+.5*leg.s*sin(TAU*u))
				rotate_joint(leg.hip,.85*level)
				rotate_joint(leg.knee,-1.2*level)
				rotate_joint(leg.upper,level*1.65 if key=="Climb_Ladder" else level*.5)
		_:
			body.gait.upright(t,false,0.,10.,10.)
			if key=="Idle":return
			var seated:=key.contains("Seated")
			var hip:Transform3D=rig.get_bone_pose(joints.Pelvis)
			hip.origin=Vector3(0,.46,.14) if seated else Vector3(0,.15,0)
			hip.basis=Basis(Vector3.RIGHT,-.18 if seated else PI/2)
			rig.set_bone_pose(joints.Pelvis,hip)
			for leg in body.gait.legs:
				rig.set_bone_pose_rotation(leg.hip,Quaternion(Vector3.RIGHT,1.64 if seated else .04))
				rig.set_bone_pose_rotation(leg.knee,Quaternion(Vector3.RIGHT,-1.49 if seated else -.09))
			if key.begins_with("Wake"):rise(t,smoothstep(.02,.98,u),key.ends_with("Crawl"))

func poses()->Array[Transform3D]:
	var result:Array[Transform3D]=[]
	for i in rig.get_bone_count():result.append(rig.get_bone_pose(i))
	return result

func rise(t:float,amount:float,crawl:bool)->void:
	var start:=poses()
	if crawl:body.injury.crawl_pose(body.gait,t,-1.)
	else:body.gait.upright(t,false,0.,10.,10.)
	for id in start.size():rig.set_bone_pose(id,start[id].interpolate_with(rig.get_bone_pose(id),amount))

func rotate_joint(id:int,angle:float)->void:
	rig.set_bone_pose_rotation(id,rig.get_bone_pose_rotation(id)*Quaternion(Vector3.RIGHT,angle))

func skin_bounds()->AABB:
	rig.force_update_all_bone_transforms()
	var xforms:Array[Transform3D]=[]
	var turn:=Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
	# Compose the local pose
	# directly so envelopes cannot see a cached global from an earlier key.
	var posed:Array[Transform3D]=[]
	for id in rest.size():
		var parent:=rig.get_bone_parent(id)
		posed.append((Transform3D.IDENTITY if parent<0 else posed[parent])*rig.get_bone_pose(id))
		xforms.append(turn*posed[id]*rest[id])
	var bounds:=AABB()
	for a in data:
		var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var ids:PackedInt32Array=a[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
		for i in vertices.size():
			var p:=Vector3.ZERO
			for j in range(4*i,4*i+4):
				if weights[j]>0.:p+=(xforms[ids[j]]*vertices[i])*weights[j]
			bounds=bounds.expand(p)
	return bounds
