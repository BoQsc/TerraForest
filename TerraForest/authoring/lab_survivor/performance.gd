# SPDX-License-Identifier: 0BSD
# Sample only the isolated test actor. No inputs, collision results or sounds
# from a running game enter the file. Recorded performances are CC0-1.0.
extends RefCounted

const LAB = "res://addons/addon_character_calibration/anatomy/"
const Motion = preload(LAB+"tool_motion.gd")
const Arc = preload(LAB+"swing_arc.gd")
const Bare = preload(LAB+"unarmed_study.gd")
const Chop = preload(LAB+"hatchet_stroke.gd")
const Belt = preload(LAB+"study_belt.gd")
const DT := 1./60.
var s
var y
var c
var out := {"takes":{},"props":{},"studies":{},"details":{}}
var animated := {}
var children := {}
var wood := {}
var observe_only := false
var footing := ""
var lens := PackedFloat32Array()
var joints := PackedFloat32Array()
var vest := PackedFloat32Array()
var frames := PackedFloat32Array()
var keys := PackedFloat32Array()

func setup(snapshot) -> void:
	s = snapshot
	y = s.suite.yard
	c = y.character
	out.cut = s.blob.size()
	out.fov = c.view.fov
	out.stances = {}
	s.info.performance = out

# Retain the archived vertex colours when recording actions. The glTF
# skin atlas is built from the current signed charts in expand.py. These
# two compatibility blocks have no dependency on the playable lab's grip.
func tint() -> void:
	out.tints = {}
	for kind in ["base","closed"]:
		var stored:PackedByteArray = s.authored.bytes(s.authored.performance.tints[kind])
		s.suite.check(stored.size()==int(s.info.hands[kind].v[1]),"archived skin colours "+kind)
		out.tints[kind] = s.put(stored)

func mesh_data(mesh:Mesh,study:=false) -> Array:
	var result := []
	for i in mesh.get_surface_count():
		var surf:Dictionary = s.surface(mesh.surface_get_arrays(i))
		var mat := mesh.surface_get_material(i)
		surf.name = mesh.surface_get_name(i) if mesh is ArrayMesh else ""
		if mat is BaseMaterial3D:
			var col:Color = mat.albedo_color.srgb_to_linear()
			surf.color = [col.r,col.g,col.b,col.a]
			surf.metal = mat.metallic
			surf.rough = mat.roughness
			# Preserve flat vertex tints on props with no UV channel.
			# Some importers drop the colour path on these surfaces.
			if not study and mat.vertex_color_use_as_albedo and not surf.has("uv") and surf.has("c"):
				var colors:PackedColorArray = mesh.surface_get_arrays(i)[Mesh.ARRAY_COLOR]
				var swatches := {}
				var uv := PackedVector2Array()
				var flat := true
				var indices = mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
				for j in (indices.size() if indices!=null else colors.size()):
					var a:int = indices[j] if indices!=null else j
					var b:int = indices[j-j%3] if indices!=null else j-j%3
					if colors[a]!=colors[b]:flat = false
				for tint:Color in colors:
					if not swatches.has(tint):swatches[tint] = swatches.size()
					uv.append(Vector2(float(swatches[tint])+.5,.5))
				if flat and swatches.size()<=2048:
					var table := Image.create_empty(swatches.size(),1,false,Image.FORMAT_RGB8)
					for color:Color in swatches:
						table.set_pixel(swatches[color],0,color if mat.vertex_color_is_srgb else color.linear_to_srgb())
					for j in uv.size():uv[j].x /= float(swatches.size())
					surf.uv = s.put(uv.to_byte_array())
					surf.palette = s.put(table.save_png_to_buffer())
			if mat.albedo_texture:
				var img:Image = mat.albedo_texture.get_image()
				if img.is_compressed():img.decompress()
				img.clear_mipmaps()
				surf.png = s.put(img.save_png_to_buffer())
		elif mat is ShaderMaterial and mat.shader.resource_path.ends_with("/current_tool.gdshader"):
			var texture:Texture2D = mat.get_shader_parameter("wood_albedo")
			if texture:
				var img := texture.get_image()
				if img.is_compressed():img.decompress()
				img.clear_mipmaps()
				var png := img.save_png_to_buffer()
				var digest := preload("construction.gd").digest(png)
				if not wood.has(digest):wood[digest] = s.put(png)
				surf.wood = wood[digest]
		if study and mesh is ArrayMesh and mesh.get_blend_shape_count():
			surf.shapes = []
			for target in mesh.surface_get_blend_shape_arrays(i):
				surf.shapes.append(s.sculpt(target))
		result.append(surf)
	return result

# Optical frames use camera coordinates. The carried item stays in wrist
# space. Capture the camera reaction separately to avoid shaking it twice.
func sample(prop:String) -> void:
	# The exporter's skeleton follower can switch the source limb layers.
	# Leave the live mannequin in charge when rendering the comparison.
	if observe_only:return
	var inv:Transform3D = Transform3D.IDENTITY if c.third else c.view.transform.affine_inverse()
	var p:Dictionary = c.body.parts
	# Record the parameters while the original mannequin still owns its pose.
	if not out.has("sleeves"):out.sleeves = {}
	for tag in ["L","R"]:
		var sleeve:MeshInstance3D = p["UpperArm"+tag]
		if not out.sleeves.has(tag):
			var src:Dictionary = s.surface(sleeve.mesh.surface_get_arrays(0))
			var region:Vector2 = sleeve.mesh.surface_get_material(0).get_shader_parameter("bend_region")
			src.region = [region.x,region.y]
			out.sleeves[tag] = src
		for part in [p["Hand"+tag],sleeve]:
			for key in [&"joint_turn",&"joint_end"]:
				var q:Vector4 = part.get_instance_shader_parameter(key)
				joints.append_array(PackedFloat32Array([q.x,q.y,q.z,q.w]))
		joints.append(float(sleeve.get_instance_shader_parameter(&"sleeve_root")))
	if c.third:
		s.capture_frame(vest,p.Torso.transform)
		s.rig.follow()
		s.capture_bones(keys)
	elif prop in ["Pickaxe","Axe","Shovel"]:
		footing = "Low" if y.player.duck else "Stand"
		if footing=="Low" and lens.is_empty():
			var stance = c.body.crouch_pose
			s.suite.check(p.Pelvis.position.is_equal_approx(stance.HIPS[stance.Stance.WORKING]),"Working pelvis setback")
		if not out.stances.has(footing):
			out.stances[footing] = preload("footing.gd").stance(s,p)
		s.capture_frame(lens,inv)
		if not out.has("vest"):
			out.vest = []
			for i in p.Torso.mesh.get_surface_count():
				out.vest.append(s.surface(p.Torso.mesh.surface_get_arrays(i)))
		s.capture_frame(vest,inv*p.Torso.transform)
	for tag in ["L","R"]:
		for part in ["UpperArm","Forearm","Hand"]:
			s.capture_frame(frames,inv*p[part+tag].transform)
	var has_prop := not prop.is_empty()
	if has_prop and not out.props.has(prop):
		out.props[prop] = mesh_data(c.held_visual.mesh)
	for part in animated:
		var obj:MeshInstance3D = animated[part]
		if not out.details.has(part):out.details[part] = mesh_data(obj.mesh)
		if not children.has(part):children[part] = PackedFloat32Array()
		var local := obj.transform
		if part.ends_with("Morsel") and c.third:
			local = Transform3D(s.rig.wrist_socket(false),Vector3.ZERO)*local
		s.capture_frame(children[part],local)
		children[part].append(float(obj.visible))
	s.capture_frame(frames,c.held_visual.transform if has_prop else Transform3D.IDENTITY)
	for hand in [p.HandL,p.HandR]:
		frames.append(hand.get_blend_shape_value(0) if hand.get_blend_shape_count() else 0.)
	frames.append(c.view.h_offset)
	frames.append(c.view.v_offset)
	frames.append(float(has_prop and c.held_visual.visible))

func finish(label:String,prop:String,left:String,right:String,mark:=-1) -> void:
	if observe_only:
		animated.clear()
		c.view.h_offset = 0.
		c.view.v_offset = 0.
		return
	var take := {"frames":s.put(frames.to_byte_array()),"prop":prop,"poses":[left,right],"fps":60,"contact":mark}
	take.joints = s.put(joints.to_byte_array())
	joints.clear()
	if not footing.is_empty():
		take.stance = footing
		take.lens = s.put(lens.to_byte_array())
		take.vest = s.put(vest.to_byte_array())
		vest.clear()
		footing = ""
		lens.clear()
	if not children.is_empty():
		take.children = {}
		for part in children:take.children[part] = s.put(children[part].to_byte_array())
		animated.clear()
		children.clear()
	if c.third:
		take.keys = s.put(keys.to_byte_array())
		take.coat = s.put(vest.to_byte_array())
		vest.clear()
	out.takes[("" if c.third else "FP_")+label] = take
	frames.clear()
	keys.clear()
	c.view.h_offset = 0.
	c.view.v_offset = 0.

func show_pose() -> void:
	c.presentation.invalidate_body_pose()
	c.presentation.show_frame(1.,c.look_yaw,c.look_pitch,c.view)

func reset(item:int,external:bool,low:=false) -> void:
	c.third = external
	c.hands = true
	y._select_sample(item)
	c.look_pitch = 0.
	y.player.reset_at(Vector3(9,0,8),0.)
	c.reset_pose()
	for i in 36:
		if i%6==0:await s.suite.physics_frame
		s.suite.step(Vector3.ZERO,false,false,low)

func grounded(comparison=null) -> void:
	await reset(0,false)
	for i in 120:
		s.suite.step(Vector3.ZERO,false,false,false)
		sample("")
	finish("Ready","","","")
	var b := Bare.new()
	b.style = 2
	for label in ["Punch","PunchMiss","PunchStone","Shove","ShoveMiss"]:
		b.engage(y)
		b.pushing = label.begins_with("Shove")
		b.active = true
		b.marks = Bare.PUSH[1] if b.pushing else Bare.PUNCH[1]
		b.surface = label.ends_with("Stone")
		if not b.pushing:
			b._rest.right = b._fist
			y.body.parts.HandR.mesh = b._fist
		for i in ceili((b.marks.x+b.marks.y+b.marks.z)*60.)+1:
			b.elapsed = i*DT
			b.contact = b.elapsed>=b.marks.x and not label.ends_with("Miss")
			b._feedback.kick = maxf(0.,(.58 if b.surface else 1.)-(b.elapsed-b.marks.x)/.142) if b.contact else 0.
			show_pose()
			b.present(y)
			if comparison:await comparison.frame(label,i,ceili(b.marks.x*60.))
			sample("")
		finish(label,"","","" if b.pushing else "Fist",ceili(b.marks.x*60.))
		b.clear(y)
	b.leave(y)

func hatchet(comparison=null) -> void:
	await reset(2,false)
	var h := Chop.new()
	h.rest = y.body.carry_pose
	h._draw = 1.
	h.arc = Arc.new()
	h.arc.select(3)
	h.arc.align_tools = true
	c.presentation.gesture = h
	for label in ["Hatchet","HatchetStone","HatchetMiss"]:
		h.active = false
		h.start()
		for i in (72 if label=="Hatchet" else 64):
			h.elapsed = i*DT
			h._display = h.elapsed
			h.caught = i>=27 and label!="HatchetMiss"
			h.stone = h.caught and label=="HatchetStone"
			if h.caught and not h.stone:h._duration = 1.17
			show_pose()
			h.feedback(c.view,0.)
			if comparison:await comparison.frame(label,i,27)
			sample("Hatchet")
		finish(label,"Hatchet","","PowerGrip",27)
	c.presentation.gesture = null

func rack(comparison=null) -> void:
	for external in [false,true]:
		for prop in ["Punch","Place","Hatchet","Hammer","Assembly","Torch","Scoop","Pour"]:
			if not external and prop in ["Punch","Hatchet"]:continue
			var item:int = {"Punch":0,"Place":0,"Hatchet":2,"Hammer":3,"Assembly":4,"Torch":6,"Scoop":7,"Pour":7}[prop]
			await reset(item,external)
			var m := Motion.new()
			m.prepare(c)
			m.arc = Arc.new()
			if item==6 or item==2:m.arc.select(3)
			m.arc.align_tools = true
			m.bucket.next_pour = prop=="Pour"
			if item==7:
				m.bucket.fill(c,float(m.bucket.next_pour))
				m.bucket.rehearsal = true
				animated = {"BucketShell":m.bucket.pail,"Water":m.bucket.water}
			m.start(c,prop=="Place")
			s.suite.check(m.active,"rack "+prop)
			if not m.active:return
			var model:String = "Bucket" if item==7 else (prop if item else "")
			var mark := ceili(m.contact*60.)
			for i in ceili(m.duration*60.):
				m.resisted = i>=mark and item in [2,3,6]
				m.hard_stop = m.resisted and item==3
				m.advance(c,0. if i==0 else DT)
				show_pose()
				if not external and m.arc.style:m.arc.transfer(c.view,m.elapsed,m.contact,m.duration,m.resisted,m.item)
				if comparison:await comparison.frame(prop,i,mark)
				sample(model)
			var right := "Point" if prop=="Place" else ("Fist" if not item else "PowerGrip")
			finish(prop,model,"Cradle" if item==7 else "",right,mark)
			m.cancel(c)
			# The rehearsal's water disc is parented to the reusable held
			# visual. Release that sample when the comparison changes items.
			if comparison and item==7:m.bucket.fill(c,-1.)
			y._select_sample(0)

func supplies(comparison=null) -> void:
	await reset(0,false)
	y.mount_belt()
	y.belt.hide()
	y.switch_rack()
	for external in [false,true]:
		c.third = external
		for slot in Belt.SAMPLES.size():
			var item:int = Belt.SAMPLES[slot]
			y.belt.select_belt_slot(slot)
			for i in 28:s.suite.step(Vector3.ZERO,false,false,false)
			var use = c.action_presenter()
			s.suite.check(c.held_item==item and use.begin_use(slot+1+int(external)*10,item),"belt "+str(item))
			if s.suite.failures:return
			var prop := "Supply"+str(item)
			var detail = use.supplies.details
			if item in [214,216]:animated = {"RightPage":detail._top,"LeftPage":detail._leaf}
			if item==217:animated = {"Stew":detail._top,"BeanMorsel":detail._portion}
			if item==219:animated = {"BerryMorsel":detail._portion}
			for i in 100:
				if i%25==0:await s.suite.physics_frame
				s.suite.step(Vector3.ZERO,false,false,false)
				if comparison:await comparison.frame("Use"+str(item),i,-1)
				sample(prop)
			var pose:String = s.info.hands.inventory.get(str(item),"PowerGrip")
			finish("Use"+str(item),prop,"Pinch" if item in [217,219] else ("Support" if slot>=5 else ""),pose)
	y.switch_rack()
	y._select_sample(0)

func reach() -> void:
	for external in [false,true]:
		await reset(0,external)
		for pickup in [false,true]:
			var use = c.action_presenter()
			use.reach_for(pickup)
			s.suite.check(use.active,"empty reach")
			for i in 48:
				s.suite.step(Vector3.ZERO,false,false,false)
				sample("")
			finish("Pickup" if pickup else "Interact","","Support","")

# Keep capsule travel separate from the in-place joint keys.
func routes() -> void:
	y.command(KEY_F2)
	for shot in [0,1,2,4,5,6]:
		var label:String = ["CrouchWalk","Sprint","Jump","","Stairs","Ladder","Swim"][shot]
		y.warp(2 if shot<4 else shot+2)
		if shot<4:
			y.player.reset_at(Vector3(9,0,13),0.)
			c.reset_pose()
		c.third = true
		c.hands = false
		y._select_sample(0)
		var count:int = [156,108,114,0,346,180,210][shot]
		var track := PackedVector3Array()
		var occupied := 0
		for i in range(-12,count):
			await s.suite.physics_frame
			var moving:bool = i>=6 and (shot>=4 or i<count-23)
			s.suite.step(Vector3.FORWARD if moving else Vector3.ZERO,shot==1 and i>=18 and i<70,
				shot==2 and i==26,shot==0 and i>=16 and i<121)
			if i<0:continue
			occupied += int(y.player.duck or y.player.swimming or y.player.climbing or y.body.on_steps or not y.player.supported)
			if i%2:continue
			s.capture_bones(keys)
			track.append(y.player.position)
		s.suite.check(shot==1 or occupied>0,label+" route")
		out.takes[label] = {"keys":s.put(keys.to_byte_array()),"capsule":s.put(track.to_byte_array()),"fps":30}
		keys.clear()
		print("GLB route ",label," active=",occupied)

# Store the optional fitting studies separately from the playtested skin.
func studio() -> void:
	var model := preload(LAB+"human.gd").new()
	s.suite.stage.add_child(model)
	s.suite.check(model.build(),"studio model")
	model.fit_girdle(true)
	model.upper_body = preload(LAB+"upper_body.gd").new().build(model)
	model.body.mesh = model.upper_body
	var suit := preload(LAB+"workwear.gd").new()
	suit.fit(model,true)
	suit.relaxed_posture = true
	suit.dress()
	model.body.mesh = preload(LAB+"survivor_portrait.gd").build(suit.clothes)
	suit.stand(1.)
	var gaze := preload(LAB+"torso_gaze.gd").new(model)
	var eye := PackedVector3Array()
	var elbows := PackedVector3Array()
	var original = s.rig
	s.rig = model
	for i in 216:
		gaze.pose(i/30.)
		elbows.append(Vector3(suit.arms.get_blend_shape_value(0),suit.arms.get_blend_shape_value(1),suit.arms.get_blend_shape_value(2)))
		eye.append(Vector3(gaze.direction.x,gaze.direction.y,gaze.closure))
		s.capture_bones(keys)
	out.takes.StudioGaze = {"keys":s.put(keys.to_byte_array()),"eyes":s.put(eye.to_byte_array()),"fps":30}
	keys.clear()
	for i in 60:
		suit.walk(float(i)*suit.PERIOD/60.)
		elbows.append(Vector3(suit.arms.get_blend_shape_value(0),suit.arms.get_blend_shape_value(1),suit.arms.get_blend_shape_value(2)))
		s.capture_bones(keys)
	out.takes.StudioWalk = {"keys":s.put(keys.to_byte_array()),"fps":60./suit.PERIOD}
	keys.clear()
	out.studies = {"elbows":s.put(elbows.to_byte_array()),"body":mesh_data(model.body.mesh,true),"arms":mesh_data(suit.arms.mesh,true)}
	s.rig = original
	model.free()

func more() -> void:
	await grounded()
	await hatchet()
	await rack()
	if s.suite.failures:return
	await supplies()
	if s.suite.failures:return
	await reach()
	tint()
	print("GLB props ",out.props.keys()," takes=",out.takes.size()," bytes=",s.blob.size())
	await routes()
	studio()
	print("GLB full takes=",out.takes.size()," bytes=",s.blob.size())
