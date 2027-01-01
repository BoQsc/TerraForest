# SPDX-License-Identifier: 0BSD
extends RefCounted
const Display=preload("human_display.gd")
const Scale=preload("res://addons/addon_character_calibration/scale.gd")

static func create(parent:Node3D,slots:Array,driver:bool,boat:bool=false,selection:RefCounted=null)->Node3D:
	var human:=Display.create(parent,slots,selection,_pose.bind(driver))
	human.scale=Vector3.ONE*.9
	if boat:
		human.position=Vector3(0,-.55,.75 if driver else -.75)
	else:
		human.position=Vector3(.43 if driver else -.43,-.5,.15)
		_seat_fittings(human,driver)
		_show_cabin(parent,human)
	return human

static func _pose(rig:Node3D,original:bool,driver:bool)->void:
	if original:
		_pose_original(rig,driver)
		return
	# Seat-relative pose in the lab's -Z frame. Keep the standing hip origin
	# and the authored link lengths, then refit the continuous skin and outfit.
	var body:Node3D=rig.body
	# Distance levels share the source joints and materials. The same
	# instance parameters still drive the seat bends and covered scalp.
	var levels:Dictionary=preload("res://addons/addon_character_calibration/anatomy/survivor_package.gd").seated_meshes()
	for part:String in levels:
		var node:MeshInstance3D=body.parts[part] if body.parts.has(part) else body.parts.Head.get_node(part)
		node.mesh=levels[part]
		# Preserve the brim, eyelids and sleeve contours in wide cabin views.
		node.lod_bias=.18 if part in ["Head","EyeL","EyeR","UpperArmL","UpperArmR"] else .1
	var hip:Vector3=body.parts.Pelvis.position
	for side:float in [-1.,1.]:
		var tag:="L" if side<0 else "R"
		var thigh:=hip+Vector3(.098*side,0,0)
		var knee:=thigh+Vector3(.042*side,-.04,-.446).normalized()*.45
		var ankle:=knee+Vector3(0,-.443,-.079).normalized()*.45
		body.bone("Thigh"+tag,thigh,knee)
		body.bone("Shin"+tag,knee,ankle)
		body.parts["Boot"+tag].position=ankle
		var shoulder:Vector3=body.parts["UpperArm"+tag].position
		var wrist:=hip+Vector3(side*.16,.253 if driver else .118,-.235 if driver else -.22)
		var elbow:Vector3=body.hinge(shoulder,wrist,Vector3(side,-1.,.55),Scale.ARM,Scale.FOREARM)
		body.bone("UpperArm"+tag,shoulder,elbow)
		body.bone("Forearm"+tag,elbow,wrist)
		var palm:Basis=body.frame(Vector3(-.18*side,-.14,-1.))*Basis(Vector3.UP,-side*.87)
		body.parts["Hand"+tag].transform=Transform3D(palm,wrist)
	body.fit_skin()
	if rig.wardrobe:rig.wardrobe.sync_pose()

static func _pose_original(human:Node3D,driver:bool)->void:
	human.animation_player.play(human.clips["Idle"]);human.animation_player.advance(0);human.animation_player.pause()
	var skeleton:Skeleton3D=human.model.find_children("*","Skeleton3D",true,false)[0]
	for bone:String in ["LeftUpLeg","RightUpLeg"]:_bend(skeleton,bone,Vector3.RIGHT,-PI*.48)
	for bone:String in ["LeftLeg","RightLeg"]:_bend(skeleton,bone,Vector3.RIGHT,PI*.48)
	skeleton.force_update_all_bone_transforms()
	var hips:Vector3=skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin
	for side:String in ["Left","Right"]:
		var sign_value:float=1 if side=="Left" else -1
		var hand:Vector3=hips+Vector3(sign_value*.16,.18 if driver else .19,.33 if driver else .28)
		_arm(skeleton,side,hand,Vector3(sign_value,-.3,-.2))

# SUV 06 has dedicated glazing. Preserve every body and door material.
# Reduce its tint only during occupancy, across both seats.
const CABIN:=&"_tf_seated_cabin"
static func _show_cabin(car:Node3D,human:Node3D)->void:
	var glass:=car.get_node_or_null("VehicleVisual/RuntimeBody/Glass") as MeshInstance3D
	if not glass:return
	if not car.has_meta(CABIN):
		var original:=glass.get_active_material(0) as BaseMaterial3D
		if not original or glass.material_override!=null:return
		var view:=original.duplicate() as BaseMaterial3D
		view.albedo_color.a=original.albedo_color.a*.5
		glass.material_override=view
		car.set_meta(CABIN,{"count":0,"parts":[glass],"view":view})
	var state:Dictionary=car.get_meta(CABIN)
	state.count+=1
	human.tree_exiting.connect(_leave_cabin.bind(car),CONNECT_ONE_SHOT)

static func _leave_cabin(car:Node3D)->void:
	if not is_instance_valid(car) or not car.has_meta(CABIN):return
	var state:Dictionary=car.get_meta(CABIN)
	state.count-=1
	if state.count>0:return
	for part:MeshInstance3D in state.parts:
		if is_instance_valid(part) and part.material_override==state.view:part.material_override=null
	car.remove_meta(CABIN)

static func _bend(skeleton:Skeleton3D,name:String,axis:Vector3,angle:float)->void:
	var index:=skeleton.find_bone(name)
	if index<0:return
	var local_axis:Vector3=skeleton.get_bone_global_rest(index).basis.inverse()*axis
	skeleton.set_bone_pose_rotation(index,skeleton.get_bone_pose_rotation(index)*Quaternion(local_axis.normalized(),angle))

static func _arm(skeleton:Skeleton3D,side:String,target:Vector3,pole:Vector3)->void:
	var upper:=skeleton.find_bone(side+"Arm");var lower:=skeleton.find_bone(side+"ForeArm");var hand:=skeleton.find_bone(side+"Hand")
	if upper<0 or lower<0 or hand<0:return
	var root:Vector3=skeleton.get_bone_global_pose(upper).origin
	var elbow:Vector3=skeleton.get_bone_global_pose(lower).origin
	var wrist:Vector3=skeleton.get_bone_global_pose(hand).origin
	var a:=root.distance_to(elbow);var b:=elbow.distance_to(wrist)
	var axis:Vector3=(target-root).normalized();var distance:=clampf(root.distance_to(target),absf(a-b)+.001,a+b-.001)
	var along:float=(a*a-b*b+distance*distance)/(2*distance)
	var bend:Vector3=(pole-axis*pole.dot(axis)).normalized()
	var joint:Vector3=root+axis*along+bend*sqrt(maxf(0,a*a-along*along))
	_aim(skeleton,upper,lower,joint)
	_aim(skeleton,lower,hand,root+axis*distance)

static func _aim(skeleton:Skeleton3D,bone:int,child:int,target:Vector3)->void:
	var pose:Transform3D=skeleton.get_bone_global_pose(bone)
	var from:Vector3=(skeleton.get_bone_global_pose(child).origin-pose.origin).normalized()
	var desired:Quaternion=Quaternion(from,(target-pose.origin).normalized())*pose.basis.get_rotation_quaternion()
	var parent:=skeleton.get_bone_parent(bone)
	if parent>=0:desired=skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion().inverse()*desired
	skeleton.set_bone_pose_rotation(bone,desired);skeleton.force_update_all_bone_transforms()

static func _seat_fittings(human:Node3D,driver:bool)->void:
	# Small original cabin fittings, visual only; the chassis remains the sole
	# collider. Parent to this occupant so ordinary pooled car bodies stay clean.
	var fittings:=Node3D.new();human.add_child(fittings);fittings.transform=human.transform.affine_inverse()
	var material:=StandardMaterial3D.new();material.albedo_color=Color("20272a");material.roughness=.9
	var x:float=.43 if driver else -.43
	for item:Array in [[Vector3(.5,.12,.5),Vector3(x,.29,.13)],[Vector3(.5,.5,.12),Vector3(x,.61,-.12)]]:
		var box:=BoxMesh.new();box.size=item[0];box.material=material
		var view:=MeshInstance3D.new();view.mesh=box;fittings.add_child(view);view.position=item[1]
	if driver:
		var ring:=TorusMesh.new();ring.inner_radius=.13;ring.outer_radius=.155;ring.rings=16;ring.ring_segments=8;ring.material=material
		var wheel:=MeshInstance3D.new();wheel.mesh=ring;fittings.add_child(wheel);wheel.position=Vector3(x,.55,.437);wheel.rotation.x=PI/2
		var spoke:=BoxMesh.new();spoke.size=Vector3(.27,.025,.025);spoke.material=material
		var hub:=MeshInstance3D.new();hub.mesh=spoke;fittings.add_child(hub);hub.position=wheel.position
