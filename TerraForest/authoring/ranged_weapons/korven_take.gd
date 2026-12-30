# SPDX-License-Identifier: 0BSD
# K20 authoring only. Reuse the complete protected static assembly,
# including its material, camera registration and contact rejection.
extends "fitted_review.gd"
const SOURCE_HASH := "aa1b99408b9987e8efe1ff7dc8c86a004b2f7bb024ad51be5ec76d4cbba87b2f"

func run() -> void:
	var mode:=""
	for arg in args:
		if arg.begins_with("--take="):mode=arg.trim_prefix("--take=")
	var model:="korven" if "--iron" in args else "korven_holo"
	if not "--sculpt" in args or not "--narrow" in args or not "--rigid" in args:
		quit(2)
		return
	root.add_child(stage)
	stage.add_child(camera)
	if FileAccess.get_sha256(Reader.CURRENT)!=SOURCE_HASH or not reader.read_current():
		print("K20 fitted source changed")
		quit(1)
		return
	var profiles:Script=Profiles
	registered=profiles.get_script_constant_map().duplicate()
	registered.KORVEN_STATIC=Profiles.KORVEN_WRAP
	for suffix in ["PRIMARY_ARM","SUPPORT_ARM","PRIMARY_ROLL","SUPPORT_ROLL","PRIMARY_PALM","SUPPORT_PALM"]:
		registered["KORVEN_"+suffix]=registered["KORVEN_WRAP_"+suffix]
	for suffix in ["CAMERA","PRIMARY_CAMERA","SUPPORT_CAMERA"]:
		registered["KORVEN_"+suffix]=registered["KORVEN_ALTERNATE_"+suffix]
	rigid_profile="WRAP"
	paired=true
	rifle_only=true
	contact_static=true
	strain_reader=preload("../survivor_controls/hand_strain.gd")
	rigid_reader=preload("../survivor_controls/rigid_thumb.gd")
	guide=preload("guide_view.gd").new()
	guide.narrow=preload("thenar_width.gd")
	if mode not in ["check","sweep"]:studio()
	if not assemble(model) or not valid:
		print("K20 assembly failed")
		quit(1)
		return
	var eye_setting:Array=registered.KORVEN_CAMERA
	camera.position=eye_setting[0]*.001
	camera.look_at(eye_setting[1]*.001)
	camera.rotate_object_local(Vector3.FORWARD,deg_to_rad(eye_setting[3]))
	camera.fov=eye_setting[2]
	camera.near=.055
	if mode not in ["check","sweep"]:guide.light_study(stage,camera,false)
	# The hand remains the narrowed version. Drop the control copy held
	# by the old still comparison before measuring either branch.
	guide.cage=null
	guide.cage_material=null
	print("K20 source=",SOURCE_HASH," model=",model," camera=",camera.global_transform," fov=",camera.fov)
	for hand in hands:
		var x:=hand.skin.mesh.surface_get_arrays(0)
		print("K20 side=",hand.handed," count=",x[0].size()," vhash=",hash(x[0])," nhash=",hash(x[1])," ihash=",hash(x[Mesh.ARRAY_INDEX]))
	if mode=="rest":
		if "--sample" in args:valid=write_sample()
		await guide.measure(root,model+"-rest")
	else:
		var code:Script=load("res://authoring/ranged_weapons/korven_sequence.gd")
		if code==null or not code.can_instantiate():
			valid=false
		else:
			var sequence_driver=code.new()
			valid=await sequence_driver.perform(self,model,mode)
	if valid:print("TAKE PASS ",model," ",mode)
	else:print("TAKE FAIL ",model," ",mode)
	stage.free()
	quit(0 if valid else 1)

func write_sample() -> bool:
	var sample:=FileAccess.open(output.path_join("hands.bin"),FileAccess.WRITE)
	if not sample:return false
	for hand in hands:
		var x:=hand.skin.mesh.surface_get_arrays(0)
		var t:=hand.global_transform
		var m:=PackedVector3Array([t.basis.x,t.basis.y,t.basis.z,t.origin])
		var b:PackedVector3Array=hand.guard.bind
		if not sample.store_buffer(m.to_byte_array()):return false
		for data in [x[Mesh.ARRAY_VERTEX],x[Mesh.ARRAY_INDEX],b,hand.layout.digit,hand.layout.row]:
			var bytes:PackedByteArray=data.to_byte_array()
			sample.store_32(bytes.size())
			if not sample.store_buffer(bytes):return false
		for a in hand.layout.at:
			sample.store_32(a.size())
			if not sample.store_buffer(a.to_byte_array()):return false
	print("K20 bind fixture bytes=",sample.get_position())
	sample.close()
	return true
