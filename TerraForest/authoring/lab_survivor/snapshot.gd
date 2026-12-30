# SPDX-License-Identifier: 0BSD
# Record motion on the authored hand shapes. This script runs only in
# the isolated rig test, after the gameplay and skin assertions.
extends RefCounted

const Packet = preload("construction.gd")
const LAB = "res://addons/addon_character_calibration/anatomy/"
const Reader = preload("fitted.gd")
var authored := Reader.new()
const SOURCE := "res://authoring/lab_survivor/survivor.glb"
const PART := "res://.build/survivor-profile.glb.part"
var performance
const LIMIT := 256*1024*1024
var blob := PackedByteArray()
var suite
var rig
var info := {}
var actor:Node3D
var fitted
var cameras := {}

func put(bytes:PackedByteArray) -> Array:
	var ref := [blob.size(),bytes.size()]
	blob.append_array(bytes)
	return ref

func surface(arrays:Array) -> Dictionary:
	var result := {}
	var slots := {"v":Mesh.ARRAY_VERTEX,"n":Mesh.ARRAY_NORMAL,"uv":Mesh.ARRAY_TEX_UV,
		"uv2":Mesh.ARRAY_TEX_UV2,"c":Mesh.ARRAY_COLOR,"b":Mesh.ARRAY_BONES,
		"w":Mesh.ARRAY_WEIGHTS,"i":Mesh.ARRAY_INDEX,"custom":Mesh.ARRAY_CUSTOM0}
	for key in slots:
		var slot:int = slots[key]
		if arrays[slot]!=null:
			result[key] = put(arrays[slot] if arrays[slot] is PackedByteArray else arrays[slot].to_byte_array())
	return result

# Performance capture also records garment morphs.
func sculpt(arrays:Array) -> Dictionary:
	return {"v":put(arrays[Mesh.ARRAY_VERTEX].to_byte_array()),"n":put(arrays[Mesh.ARRAY_NORMAL].to_byte_array())}

# Take the whole authored hand block, including each gesture's own weights,
# from the active GLB. A motion recapture must never regenerate the palm from
# the unbent construction mesh or from the order items happened to be used.
func hand_source(saved:PackedByteArray) -> bool:
	if not authored.read_current(saved):return false
	var palm:Array = authored.data.palm
	var end := int(palm[0])+int(palm[1])
	var first := int(authored.performance.cut)
	for part in authored.data.surfaces.values():first=mini(first,int(part.v[0]))
	if end!=first or end>authored.blob.size() or not blob.is_empty():return false
	info={"bones":[],"surfaces":{},"hands":authored.data.hands,"palm":palm}
	blob=authored.blob.slice(0,end)
	return true

func collect() -> void:
	for i in rig.get_bone_count():
		var rest:Transform3D = rig.get_bone_rest(i)
		suite.check(rest.basis.is_equal_approx(Basis.IDENTITY),"axis-aligned rest")
		info.bones.append([str(rig.get_bone_name(i)),rig.get_bone_parent(i),rest.origin.x,rest.origin.y,rest.origin.z])
	for part in rig.get_children():
		if not part is MeshInstance3D or not part.skin:continue
		var mesh:ArrayMesh = part.mesh
		for i in mesh.get_surface_count():
			info.surfaces[mesh.surface_get_name(i)] = surface(mesh.surface_get_arrays(i))
	for part in rig.get_node("Eyes").get_children():
		var arrays:Array = part.mesh.surface_get_arrays(0)
		var offset:Transform3D = part.transform
		offset.origin += rig.origins.Head
		arrays[Mesh.ARRAY_VERTEX] = offset*arrays[Mesh.ARRAY_VERTEX]
		arrays[Mesh.ARRAY_NORMAL] = Transform3D(offset.basis,Vector3.ZERO)*arrays[Mesh.ARRAY_NORMAL]
		info.surfaces[str(part.name)+"_0"] = surface(arrays)
	print("GLB inputs ",info.surfaces.keys()," poses=",info.hands.poses.size()," bytes=",blob.size())

# Record local joint transforms. The fitted hands already carry their own
# relaxed curl, so the finger joints stay in bind until edited by an animator.
func motion() -> void:
	var yard = suite.yard
	yard.warp(2)
	yard.player.reset_at(Vector3(9,0,8),0.)
	yard.character.reset_pose()
	var clips := {}
	for clip in ["Settle","Idle","Walk","Crouch"]:
		var keys := PackedFloat32Array()
		for tick in (24 if clip=="Settle" else 90):
			await suite.physics_frame
			suite.step(Vector3.FORWARD if clip=="Walk" else Vector3.ZERO,false,false,clip=="Crouch" and tick>=15 and tick<64)
			if tick%2 or clip=="Settle":continue
			capture_bones(keys)
		if not keys.is_empty():clips[clip] = put(keys.to_byte_array())
	info.clips = clips

func capture_bones(keys:PackedFloat32Array) -> void:
	for i in rig.get_bone_count():
		var p:Vector3 = rig.get_bone_pose_position(i)
		var q:Quaternion = rig.get_bone_pose_rotation(i)
		keys.append_array(PackedFloat32Array([p.x,p.y,p.z,q.x,q.y,q.z,q.w]))

func capture_frame(track:PackedFloat32Array,frame:Transform3D) -> void:
	for v in [frame.basis.x,frame.basis.y,frame.basis.z,frame.origin]:
		track.append_array(PackedFloat32Array([v.x,v.y,v.z]))

# Sample the working player presentation at its native contact marks. No
# enemy, damage, world, audio or input is involved. Both cameras solve their
# own wrists. Save the optical tracks separately from the full-body action.
func tools(variant:=0,comparison=null) -> void:
	const Pick = preload(LAB+"pickaxe.gd")
	const Haft = preload(LAB+"haft.gd")
	const Spade = preload(LAB+"spade.gd")
	const Motion = preload(LAB+"tool_motion.gd")
	var yard = suite.yard
	var c = yard.character
	if not variant:yard.command(KEY_F2)
	yard.body.stable_view_arms = true
	yard.body.crouch_pose.working = true
	yard.body.select_crouch(yard.body.crouch_pose.Stance.WORKING)
	c.hands = true
	if not variant:info.tools = {}
	for external in [false,true]:
		c.third = external
		for label in ["PickWide","PickDiagonal","AxeChop","ShovelDig","ShovelThrust",
				"PickWideLow","PickDiagonalLow","AxeChopLow","ShovelDigLow","ShovelThrustLow"]:
			var low:bool = label.ends_with("Low")
			if low and not external and not variant:continue
			var action:String = label.trim_suffix("Low")
			if variant==4 and action.begins_with("Pick"):continue
			var thrust:bool = action=="ShovelThrust"
			var suffix:String = ["","Miss","Stone" if thrust else "Flesh","","Soil" if thrust else "Stone"][variant]
			if comparison and not comparison.wants(label+suffix,external):continue
			var axe:bool = action=="AxeChop"
			var spade:bool = action.begins_with("Shovel")
			var digging:bool = action=="ShovelDig"
			var item := 5 if spade else (2 if axe else 1)
			yard._select_sample(item)
			c.look_pitch = -1.02 if digging else (-.15 if spade else -.39)
			yard.player.reset_at(Vector3(9,0,8),0.)
			c.reset_pose()
			for i in 32:
				if not variant or i%8==0:await suite.physics_frame
				suite.step(Vector3.ZERO,false,false,low)
			suite.check(not c.body.local_view if external else c.body.using_view_arms(),"presentation "+action)
			if suite.failures:return
			var stroke := Pick.new()
			stroke.shovel = spade
			stroke.haft = Spade.new() if spade else Haft.new()
			stroke.haft.chop = axe
			stroke.haft.drive_pick = not axe
			stroke.haft.quick = item==1
			stroke.haft.wrist_study = true
			stroke.haft.diagonal = item==1
			stroke.haft.loaded_pick = action=="PickWide"
			if spade:stroke.haft.digging = digging
			var clock := Motion.new()
			stroke.mount(c,clock,axe)
			stroke.begin(c)
			var mark := roundi(clock.contact*60.)
			var count := roundi(clock.duration*60.)+1
			var impact := Motion.Contact.STONE
			if axe:impact = Motion.Contact.WOOD
			if spade:impact = Motion.Contact.SOIL if digging else Motion.Contact.FLESH
			if variant==1:impact = Motion.Contact.AIR
			if variant==2:impact = Motion.Contact.FLESH if not spade or digging else Motion.Contact.STONE
			if variant==4:
				impact = Motion.Contact.SOIL if thrust else Motion.Contact.STONE
				if thrust:count = roundi((clock.contact+stroke.haft.SCOOP_RECOVERY)*60.)+1
			var frames := PackedFloat32Array()
			var keys := PackedFloat32Array()
			var p:Dictionary = c.body.parts
			for i in count:
				stroke._clock = i/60.
				if i>=mark:stroke.response = impact
				if i==mark and variant==4 and thrust:clock.duration = clock.contact+stroke.haft.SCOOP_RECOVERY
				c.presentation.invalidate_body_pose()
				c.presentation.show_frame(1.,c.look_yaw,c.look_pitch,c.view)
				if variant:
					clock.elapsed = stroke._clock
					clock.resisted = stroke.response!=Motion.Contact.AIR
					c.view.h_offset = 0.
					c.view.v_offset = 0.
					if not external:
						stroke.haft.transfer(c.view,clock)
						if clock.resisted:
							var age:float = stroke._clock-clock.contact
							var kick := maxf(0.,.8-age/.142)*smoothstep(0.,1./60.,age)
							c.view.h_offset += .011*kick
							c.view.v_offset += .021*kick
							if impact==Motion.Contact.STONE:c.view.v_offset += .014*sin(82.*age)*exp(-17.*age)
					if comparison:
						await comparison.frame(label+suffix,i,mark)
					else:performance.sample("Axe" if axe else ("Shovel" if spade else "Pickaxe"))
					continue
				if external:
					rig.follow()
					capture_bones(keys)
				for tag in ["L","R"]:
					for part in ["UpperArm","Forearm","Hand"]:
						capture_frame(frames,p[part+tag].transform)
				capture_frame(frames,c.held_visual.transform)
				frames.append(p.HandL.get_blend_shape_value(0))
				frames.append(p.HandR.get_blend_shape_value(0))
			if comparison:
				stroke.release(c)
				yard._select_sample(0)
				if suite.failures:return
				continue
			if variant:
				performance.finish(label+suffix,"Axe" if axe else ("Shovel" if spade else "Pickaxe"),"Slide","Slide",mark)
			elif not external:
				cameras[action] = c.view.transform
				info.tools[action] = {"item":item,"contact":mark,"fps":60,"view":put(frames.to_byte_array())}
			else:
				if low:info.tools[label] = info.tools[action].duplicate()
				info.tools[label].body = put(frames.to_byte_array())
				info.clips[label] = put(keys.to_byte_array())
			stroke.release(c)
			yard._select_sample(0)
	if not comparison:print("GLB two hand actions ",info.tools.keys())

func encode() -> PackedByteArray:
	var script := ProjectSettings.globalize_path(SOURCE.get_base_dir().path_join("pack_survivor.py"))
	var job := OS.execute_with_pipe("py.exe",PackedStringArray(["-3","-B",script]))
	if job.is_empty():return PackedByteArray()
	var io:FileAccess = job.stdio
	# Carry the signed hand packet by identity, not a second JSON encoding
	# of its sampling coordinates through the engine's Variant numbers.
	var metadata:=info.duplicate()
	metadata.erase("hands")
	metadata.erase("palm")
	metadata.hand_source=Packet.digest(blob.slice(0,int(info.palm[0])+int(info.palm[1])))
	for block in [JSON.stringify(metadata,"",true,true).to_utf8_buffer(),blob]:
		io.store_32(block.size())
		if not io.store_buffer(block):
			io.close()
			return PackedByteArray()
	var total := io.get_32()
	if total>LIMIT:print("GLB over limit ",total)
	var result := PackedByteArray()
	while result.size()<total and total<=LIMIT:
		var chunk := io.get_buffer(mini(131072,total-result.size()))
		if chunk.is_empty():break
		result.append_array(chunk)
	io.close()
	if result.size()!=total or result.size()<20 or result.decode_u32(0)!=0x46546c67:
		print("GLB encoder ",result.slice(0,2000).get_string_from_utf8())
		return PackedByteArray()
	return result

# GLTFDocument may reorder joints in tree order and emit named skin binds.
# Resolve each bind back to its joint, then check every parent and transform.
func inspect_skin(skeleton:Skeleton3D,skin:Skin) -> void:
	suite.check(skin.get_bind_count()==57,"complete skin")
	var seen := {}
	for i in skin.get_bind_count():
		var name := skin.get_bind_name(i)
		var bone := skeleton.find_bone(name) if name!=&"" else skin.get_bind_bone(i)
		if bone<0:
			suite.check(false,"missing bind "+str(i))
			continue
		var label := skeleton.get_bone_name(bone)
		var source:int = rig.find_bone(label)
		suite.check(source>=0 and not seen.has(label),"profile "+str(label))
		if source<0:continue
		seen[label] = true
		var parent:int = rig.get_bone_parent(source)
		var expected := -1 if parent<0 else skeleton.find_bone(rig.get_bone_name(parent))
		suite.check(expected==skeleton.get_bone_parent(bone),"parent "+str(label))
		var rest:Transform3D = rig.get_bone_global_rest(source)
		suite.check(rest.is_equal_approx(skeleton.get_bone_global_rest(bone)),"rest "+str(label))
		suite.check(rest.affine_inverse().is_equal_approx(skin.get_bind_pose(i)),"inverse "+str(label))

func inspect_bytes(output:PackedByteArray,original:PackedByteArray) -> void:
	var baker := load("res://tests/character_calibration.gd") as GDScript
	suite.check(baker and baker.can_instantiate(),"MeshLibrary baker script")
	var source := Packet.extract(output)
	suite.check(source==Packet.extract(original) and not source.is_empty(),"lossless construction source")
	fitted = preload("fitted.gd").new()
	suite.check(fitted.read_current(output),"recover wrist-space meshes")
	suite.check(fitted.blob==blob and fitted.performance.takes.size()==info.performance.takes.size(),"all live samples preserved")
	suite.check(fitted.pose("FP_PickWide",0).get("equipped",false),"recover first-person equipment")
	if suite.failures:return
	check_grips()
	var doc := GLTFDocument.new()
	var legacy := GLTFState.new()
	var folder := ProjectSettings.globalize_path(SOURCE.get_base_dir())+"/"
	suite.check(doc.append_from_buffer(source,folder,legacy)==OK and legacy.get_meshes().size()==13,"legacy MeshLibrary inputs")
	var state := GLTFState.new()
	suite.check(doc.append_from_buffer(output,"",state)==OK,"self-contained survivor")
	if suite.failures:return
	# Keep explicit rest keys when switching directly from a crouch
	# to a studio stance. Default pruning can leave the pelvis lowered.
	actor = doc.generate_scene(state,60.,false,false)
	suite.stage.add_child(actor)
	var skeletons := actor.find_children("*","Skeleton3D",true,false)
	suite.check(skeletons.size()==1,"single skeleton")
	if suite.failures:return
	var skeleton:Skeleton3D = skeletons.front()
	suite.check(skeleton.get_bone_count()==57,"57 imported joints")
	var weighted := {}
	var total := 0
	for part in actor.find_children("*","MeshInstance3D",true,false):
		if not part.skin:continue
		suite.check(part.get_node(part.skeleton)==skeleton,"one imported skin")
		inspect_skin(skeleton,part.skin)
		for i in part.mesh.get_surface_count():
			var a:Array = part.mesh.surface_get_arrays(i)
			for j in a[Mesh.ARRAY_VERTEX].size():
				total += 1
				var sum := 0.
				for k in range(j*4,j*4+4):
					var w:float = a[Mesh.ARRAY_WEIGHTS][k]
					sum += w
					if w>0.:weighted[a[Mesh.ARRAY_BONES][k]] = true
				suite.check(absf(sum-1.)<.0002,"weights normalised")
	for side in ["L","R"]:
		var part = actor.find_child("SkinHand"+side,true,false)
		suite.check(part!=null,"imported hand "+side)
		if not part:continue
		var expected:Mesh = authored.hand(side=="R")
		var base:PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var live:PackedVector3Array = expected.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var bind := skeleton.get_bone_global_rest(skeleton.find_bone("Hand_"+side))
		bind.basis *= rig.wrist_socket(side=="R")
		var points := {}
		for p in base:
			points[Vector3i((p*100000.).round())] = p
		var worst := 0.
		for p in live:
			var cell := Vector3i(((bind*p)*100000.).round())
			if points.has(cell):
				worst = maxf(worst,(bind*p).distance_to(points[cell]))
				continue
			var distance := INF
			for q in base:distance = minf(distance,(bind*p).distance_to(q))
			worst = maxf(distance,worst)
		print("GLB ",side," rest=",live.size()," imported=",base.size()," max_distance_m=",worst," morphs=",part.get_blend_shape_count())
		suite.check(worst<.00001,"05B hand shape")
		suite.check(part.get_blend_shape_count()==info.hands.poses.size()+3,"all hand morphs")
		for pose in ["Fist","PowerGrip","Feed","Point","Pinch"]:
			suite.check(part.find_blend_shape_by_name(pose)>=0,pose+" present")
		var targets:Array = part.mesh.surface_get_blend_shape_arrays(0)
		for i in targets.size():
			var coords:PackedVector3Array = targets[i][Mesh.ARRAY_VERTEX]
			suite.check(coords.size()==base.size(),"morph vertex count")
			var seen := {}
			for j in coords.size():
				var v := coords[j]
				suite.check(v.is_finite(),"finite shape")
				if not seen.has(base[j]):seen[base[j]] = v
				else:suite.check(v.distance_to(seen[base[j]])<.00001,"imported seam "+str(part.mesh.get_blend_shape_name(i)))
	var player:AnimationPlayer = actor.get_node_or_null("AnimationPlayer")
	suite.check(player and player.has_animation("Slide") and player.has_animation("Walk"),"playable clips")
	suite.check(weighted.size()==56,"all deform bones")
	print("GLB vertices=",total," weighted=",weighted.size()," clips=",player.get_animation_list() if player else [])

func capture(lens:Camera3D,target:Vector3,angle:Vector3,up:Vector3) -> Image:
	lens.look_at_from_position(actor.position+target+angle*2.,actor.position+target,up)
	for draw in 3:await RenderingServer.frame_post_draw
	var frame:Image = suite.stage.get_texture().get_image()
	frame.convert(Image.FORMAT_RGB8)
	return frame

# Four rows compare left/right relaxed and closed at identical scale.
func pairs(lens:Camera3D,player:AnimationPlayer) -> Image:
	player.stop()
	var skeleton:Skeleton3D = actor.find_children("*","Skeleton3D",true,false).front()
	skeleton.reset_bone_poses()
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(.64,.64,.64)
	grey.roughness = .8
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(53.,-33.,0.)
	fill.light_energy = .66
	suite.stage.add_child(fill)
	var tile := Vector2i(336,320)
	var sheet := Image.create_empty(tile.x*5,tile.y*4,false,Image.FORMAT_RGB8)
	suite.stage.size = tile
	lens.size = .222
	for mi in actor.find_children("*","MeshInstance3D",true,false):mi.hide()
	for i in 4:
		var hand:MeshInstance3D = actor.find_child("SkinHand"+("R" if i%2 else "L"),true,false)
		hand.show()
		hand.material_override = grey
		for k in hand.get_blend_shape_count():hand.set_blend_shape_value(k,0.)
		if i>=2:hand.set_blend_shape_value(hand.find_blend_shape_by_name("PowerGrip"),1.)
		var side := 1. if i%2 else -1.
		var target := Vector3((.84 if i<2 else .82)*side,1.43,0.)
		for j in 5:
			var dir:Vector3 = [Vector3.UP,Vector3.DOWN,Vector3.FORWARD,Vector3.BACK,Vector3.RIGHT*side][j]
			var frame := await capture(lens,target,dir,Vector3.UP if j==4 else Vector3.RIGHT*side)
			sheet.blit_rect(frame,Rect2i(Vector2i.ZERO,tile),tile*Vector2i(j,i))
		hand.material_override = null
		hand.hide()
	fill.free()
	for mi in actor.find_children("*","MeshInstance3D",true,false):mi.show()
	return sheet

# Recover the exact meshes from the embedded packet before checking the
# standard glTF import independently.
func check_grips() -> void:
	for right in [true,false]:
		var expected:Mesh = authored.hand(right)
		var restored:Mesh = fitted.hand(right)
		for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
			suite.check(expected.surface_get_arrays(0)[slot]==restored.surface_get_arrays(0)[slot],"rest slot "+str(slot))
		expected = authored.hand(right,"Slide")
		restored = fitted.hand(right,"Slide")
		for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
			suite.check(expected.surface_get_arrays(0)[slot]==restored.surface_get_arrays(0)[slot],"grip slot "+str(slot))
		var a:Array = expected.surface_get_blend_shape_arrays(0)[0]
		var b:Array = restored.surface_get_blend_shape_arrays(0)[0]
		suite.check(a[Mesh.ARRAY_VERTEX]==b[Mesh.ARRAY_VERTEX],"sliding fingers")
		for pose in (["Fist","Point"] if right else ["Support","Pinch","Cradle","LeftPoint"]):
			var mesh:Mesh = fitted.hand(right,pose)
			var target := authored.hand(right,pose)
			suite.check(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==target.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],"gesture "+pose)
		for action in ["FP_PickWide","AxeChopLowStone","FP_ShovelDigLow"]:
			var tick := int(fitted.performance.takes[action].contact)
			var ref:Dictionary = fitted.grip_reference(action,tick,right)
			suite.check(ref.pose=="Slide" and ref.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==expected.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],"fitted source "+action)
			suite.check(ref.wrist.is_finite() and is_equal_approx(ref.joint_turn.length(),1.) and is_equal_approx(ref.joint_end.length(),1.),"fitted wrist "+action)
	print("GLB restored both open, power and sliding grips independently")

func check_body(player:AnimationPlayer) -> void:
	var skeleton:Skeleton3D = actor.find_children("*","Skeleton3D",true,false).front()
	var worst := 0.
	var angle := 0.
	var samples := 0
	var count := 0
	for name in info.performance.takes:
		var take:Dictionary = info.performance.takes[name]
		if not take.has("keys"):continue
		var ref:Array = take.keys
		var frames:PackedFloat32Array = fitted.bytes(ref).to_float32_array()
		var n:int = frames.size()/(57*7)
		var beat := int(take.get("contact",-1))
		player.play(name)
		count+=1
		for i in [0,beat if beat>=0 else n/2,n-2]:
			player.seek(float(i)/take.fps,true)
			for k in 57:
				var joint:String = info.bones[k][0]
				if joint.begins_with("Thumb") or joint.begins_with("Index") or joint.begins_with("Middle") \
						or joint.begins_with("Ring") or joint.begins_with("Little"):continue
				var index := skeleton.find_bone(joint)
				var j:int = (i*57+k)*7
				var origin := Vector3(frames[j],frames[j+1],frames[j+2])
				var q := Quaternion(frames[j+3],frames[j+4],frames[j+5],frames[j+6]).normalized()
				var delta := origin.distance_to(skeleton.get_bone_pose_position(index))
				var turn := q.angle_to(skeleton.get_bone_pose_rotation(index).normalized())
				if delta>maxf(worst,.0002) or turn>maxf(angle,.003):
					print("GLB body drift ",name," ",joint," ",i," ",delta," ",turn)
				worst = maxf(worst,delta)
				angle = maxf(angle,turn)
				samples+=1
	print("GLB body checks=",samples," takes=",count," max_position_m=",worst," max_radians=",angle)
	suite.check(worst<.0002 and angle<.003,"imported body playback")
	player.stop()

func check_performance(player:AnimationPlayer) -> void:
	var eye := actor.find_child("FirstPerson",true,false) as Camera3D
	suite.check(eye!=null,"imported camera")
	if not eye:return
	player.speed_scale = 0.
	var worst := 0.
	var axis := 0.
	var samples := 0
	for name in info.performance.takes:
		suite.check(player.has_animation(name),"import "+name)
		if not name.begins_with("FP_") or not player.has_animation(name):continue
		var take:Dictionary = info.performance.takes[name]
		var ref:Array = take.frames
		var frames := blob.slice(ref[0],ref[0]+ref[1]).to_float32_array()
		var count := frames.size()/89
		var mark := clampi(take.contact,0,count-1)
		player.play(name)
		for tick in [0,count/3,mark,mini(mark+4,count-1),count-2]:
			player.seek(float(tick)/60.,true)
			for key in ["WristL","WristR","Equipment"]:
				if key=="Equipment" and take.prop.is_empty():continue
				var node := actor.find_child(key,true,false) as Node3D
				var off:int = tick*89+{"WristL":24,"WristR":60,"Equipment":72}[key]
				var v := frames.slice(off,off+12).to_byte_array().to_vector3_array()
				var actual := node.transform
				if key=="Equipment":actual *= node.get_node("ItemDimensions").transform
				if v[3].distance_to(actual.origin)>maxf(.0001,worst):
					print("GLB drift ",name," ",tick," ",key," ",v[3]," ",actual.origin)
				worst = maxf(worst,v[3].distance_to(actual.origin))
				for j in 3:
					if v[j].distance_to(actual.basis[j])>maxf(.001,axis):
						print("GLB rotation ",name," ",tick," ",key," ",v[j]," ",actual.basis[j])
					axis = maxf(axis,v[j].distance_to(actual.basis[j]))
				samples += 1
			for model in info.performance.props:
				var prop := actor.find_child("View"+model,true,false) as Node3D
				var visible:bool = model==take.prop and bool(frames[tick*89+88])
				if (prop.scale.x>.5)!=visible:
					suite.check(false,"visibility "+name+" "+model)
					return
	print("GLB playback checks=",samples," max_position_m=",worst," max_axis=",axis)
	suite.check(worst<.0001 and axis<.001,"saved camera-space wrist and item transforms")
	player.stop()

# No lab props, solver, wrist shaders or lens are attached to this scene.
func optical(lens:Camera3D,player:AnimationPlayer,names:Array) -> Image:
	var tile := Vector2i(384,252)
	suite.stage.size = tile
	var sheet := Image.create_empty(tile.x*4,tile.y*names.size(),false,Image.FORMAT_RGB8)
	var camera := actor.find_child("FirstPerson",true,false) as Camera3D
	camera.environment = lens.environment
	camera.current = true
	var row := 0
	for label in names:
		var action:String = "FP_"+label
		var spec:Dictionary = info.performance.takes[action]
		var count := int(spec.frames[1])/356
		var mark := int(spec.contact) if spec.contact>0 else count/2
		var frames := [0,roundi(mark*.64),mark,mark+roundi((count-mark)*.45)]
		player.play(action)
		for col in 4:
			player.seek(frames[col]/60.,true)
			for draw in 3:await RenderingServer.frame_post_draw
			var frame:Image = suite.stage.get_texture().get_image()
			frame.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(frame,Rect2i(Vector2i.ZERO,tile),tile*Vector2i(col,row))
		row+=1
	lens.current = true
	return sheet

func actions(lens:Camera3D,player:AnimationPlayer) -> Image:
	var tile := Vector2i(416,404)
	suite.stage.size = tile
	var sheet := Image.create_empty(tile.x*4,tile.y*5,false,Image.FORMAT_RGB8)
	var socket:Node3D = actor.find_child("ToolSocket",true,false)
	suite.check(socket!=null,"imported tool socket")
	if not socket:return sheet
	var row := 0
	lens.size = 2.45
	for action in info.tools:
		if action.ends_with("Low"):continue
		var spec:Dictionary = info.tools[action]
		player.play(action)
		var clip := player.get_animation(action)
		var mark:float = spec.contact/60.
		var times := [0.,mark*.56,mark,mark+(clip.length-mark)*.43]
		for col in 4:
			if col==3:player.play(action+"Low")
			player.seek(times[col],true)
			var active:String = info.performance.takes[action].prop
			for prop in info.performance.props:
				var selected := actor.find_child("Body"+prop,true,false) as Node3D
				suite.check((selected.scale.x>.5)==(active==prop),"body prop "+str(action)+" "+str(prop))
			var frame := await capture(lens,Vector3(0,1.06,-.34),Vector3(-1.,.13,-.54),Vector3.UP)
			sheet.blit_rect(frame,Rect2i(Vector2i.ZERO,tile),tile*Vector2i(col,row))
		row+=1
	return sheet

func review() -> void:
	# A fresh environment and a fixed camera, with no lab mesh in view.
	actor.position = Vector3(0,200,0)
	var lens := Camera3D.new()
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.far = 10.
	lens.environment = Environment.new()
	lens.environment.background_mode = Environment.BG_COLOR
	lens.environment.background_color = Color(.18,.21,.23)
	lens.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lens.environment.ambient_light_color = Color.WHITE
	lens.environment.ambient_light_energy = .53
	suite.stage.add_child(lens)
	lens.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-46.,138.,0.)
	light.light_energy = .84
	suite.stage.add_child(light)
	var player:AnimationPlayer = actor.get_node("AnimationPlayer")
	player.speed_scale = 0.
	var sheet := Image.create_empty(1920,1440,false,Image.FORMAT_RGB8)
	for i in 4:
		var target := Vector3(.839,1.45,0.)
		var offset := Vector3(.04,1.,-.66)
		if i==0:
			target = Vector3(0,.902,0)
			offset = Vector3(.10,.06,-1.)
			player.play("Idle")
			player.seek(.55,true)
		else:
			if i==1:
				player.stop()
				var skeleton:Skeleton3D = actor.find_children("*","Skeleton3D",true,false).front()
				skeleton.reset_bone_poses()
			if i>=2:
				player.play("Slide" if i==2 else "Fist")
				player.seek(.02 if i==2 else .5,true)
				offset = Vector3(.36,-.84,-.87) if i==2 else Vector3(.64,.74,-.45)
				target.x = .813
		lens.size = 2. if i==0 else .19
		var frame := await capture(lens,target,offset,Vector3.UP)
		sheet.blit_rect(frame,Rect2i(Vector2i.ZERO,frame.get_size()),Vector2i(i%2,i>>1)*frame.get_size())
	var pair := await pairs(lens,player)
	var moves := await actions(lens,player)
	var eye := await optical(lens,player,["PickWide","PickDiagonal","AxeChop","ShovelDig","ShovelThrust"])
	var more := await optical(lens,player,["Punch","Shove","Hatchet","Torch","Hammer","Scoop"])
	var belt := await optical(lens,player,["Use230","Use229","Use217","Use214","Use215"])
	var files := {"actions.jpg":more.save_jpg_to_buffer(.88),"belt.jpg":belt.save_jpg_to_buffer(.88),
		"view.jpg":eye.save_jpg_to_buffer(.89),"survivor.jpg":sheet.save_jpg_to_buffer(.92),"hands.jpg":pair.save_jpg_to_buffer(.90),
		"tools.jpg":moves.save_jpg_to_buffer(.89)}
	var total := 0
	for file in files:total+=files[file].size()
	suite.check(total<2850*1024,"bounded source review")
	if suite.failures:return
	for file in files:
		var stream := FileAccess.open(suite.receipt.path_join(file),FileAccess.WRITE)
		suite.check(stream and stream.store_buffer(files[file]),"save "+file)
		if stream:stream.close()

func run(test) -> void:
	suite = test
	rig = suite.yard.player_rig
	var saved := FileAccess.get_file_as_bytes(SOURCE)
	var start := Time.get_ticks_usec()
	suite.check(hand_source(saved),"current hand shapes and chart")
	if suite.failures:return
	collect()
	if info.is_empty() or suite.failures:
		suite.check(false,"collect source")
		return
	await motion()
	await tools()
	if suite.failures or info.tools.size()!=10 or info.clips.size()!=13:
		suite.check(false,"tool tracks")
		return
	# The material yard enables this when it selects Working. Capture the
	# same pelvis setback and boot plant without changing the v1 source.
	suite.yard.character.body.fit_view_vest = true
	performance = preload("performance.gd").new()
	performance.setup(self)
	for variant in [3,1,2,4]:await tools(variant)
	await performance.more()
	performance = null
	if suite.failures:return
	var output := encode()
	suite.check(not output.is_empty(),"encode survivor")
	if suite.failures:return
	var sha := Packet.digest(output)
	print("GLB bytes=",output.size()," SHA256=",sha," encode_us=",Time.get_ticks_usec()-start)
	if "--rig-source-check" in suite.args:
		suite.check(output==saved,"regenerated survivor matches asset")
		output = saved
	inspect_bytes(output,saved)
	if not actor:
		suite.check(false,"imported survivor")
		return
	if suite.failures:return
	if "--rig-source-review" in suite.args:await review()
	check_performance(actor.get_node("AnimationPlayer"))
	check_body(actor.get_node("AnimationPlayer"))
	if not suite.failures and "--rig-source-stage" in suite.args and saved!=output:
		suite.check(not FileAccess.file_exists(PART),"staging path must be free")
		if suite.failures:return
		var stream := FileAccess.open(PART,FileAccess.WRITE)
		suite.check(stream and stream.store_buffer(output),"stage source")
		if stream:stream.close()
		suite.check(FileAccess.get_sha256(PART)==sha,"staged digest")
	print("GLB complete peak=",OS.get_static_memory_peak_usage())
