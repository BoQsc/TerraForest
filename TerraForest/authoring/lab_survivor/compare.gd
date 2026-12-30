# SPDX-License-Identifier: 0BSD
# A disposable yard drives the left pane. Only a GLTFDocument, camera and
# AnimationPlayer drive the right pane. No attachment, pose or shader overrides.
extends RefCounted

const Snapshot = preload("snapshot.gd")
const LivePoses = preload("performance.gd")
const TILE := Vector2i(720,480)
const LIVE := 1<<17
const SAVED := 1<<18
const FLOOR := 1<<16
const ORDER := ["PickWide","PickDiagonal","PickWideMiss","PickWideLow","AxeChop","AxeChopStone","AxeChopFlesh","AxeChopLow","AxeChopLowStone",
	"ShovelDig","ShovelDigStone","ShovelDigLow","ShovelThrust","ShovelThrustSoil","Punch","Shove","Hatchet","Torch","Hammer","Scoop","Use214"]
const STILL := {"FP_PickWide":38,"PickWide":24,"FP_PickWideLow":38,"PickWideLow":38,
	"FP_AxeChop":40,"AxeChop":22,"AxeChopLow":40,"FP_AxeChopLow":40,"FP_ShovelDig":0,"FP_ShovelDigLow":36,"ShovelDigLow":36,
	"FP_AxeChopStone":44,"AxeChopStone":44,"FP_ShovelThrustSoil":51,"FP_Punch":14,"Punch":10,"FP_Hatchet":27,"FP_Scoop":80,"Use214":42}
var test
var c
var actor:Node3D
var player:AnimationPlayer
var skeleton:Skeleton3D
var eye:Camera3D
var live_cam:Camera3D
var body_cam:Camera3D
var live:SubViewport
var saved:SubViewport
var wrist_l:Node3D
var wrist_r:Node3D
var left_id:int
var right_id:int
var proof:bool
var sheet:Image
var clips := {}
var marks := {}
var errors := {}
var total_frames := 0
var peak := 0
var data_bytes := 0
var result:Image
var grip_error := Vector3.ZERO
var grip_samples := 0
var contacts := {}

func pane() -> SubViewport:
	var port := SubViewport.new()
	port.size = TILE
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	port.msaa_3d = Viewport.MSAA_2X
	test.stage.add_child(port)
	return port

func isolate(root:Node,mask:int) -> void:
	for m in root.find_children("*","VisualInstance3D",true,false):m.layers = mask

func setup() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var path := Snapshot.PART if proof and "--review-staged" in test.args else Snapshot.SOURCE
	var bytes := FileAccess.get_file_as_bytes(path)
	print("MATCH source=",Snapshot.Packet.digest(bytes))
	test.check(doc.append_from_buffer(bytes,"",state)==OK,"load saved GLB")
	if test.failures:return
	live = pane()
	saved = pane()
	test.stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for l in test.yard.find_children("*","Light3D",true,false):l.hide()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("34404b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f5f8ff")
	env.ambient_light_energy = 1.05
	for i in 2:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = Vector3(-34.,148.,0.) if not i else Vector3(-29.,-42.,0.)
		lamp.light_color = Color("fff3dc") if not i else Color("deeeff")
		lamp.light_energy = 1.23 if not i else .79
		lamp.light_cull_mask = (1<<20)-1
		test.stage.add_child(lamp)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(18.,18.)
	floor_mesh.mesh = plane
	floor_mesh.layers = FLOOR
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """shader_type spatial;
render_mode unshaded;
void fragment(){
	vec2 p = (UV-.5)*18.;
	vec2 t = 2.*p;
	vec2 d = abs(fract(t-.5)-.5)/max(fwidth(t),vec2(.0001));
	float line = 1.-smoothstep(.15,.83,min(d.x,d.y));
	float fade = 1.-smoothstep(.55,4.,length(p));
	float shadow = exp(-dot(p*p,vec2(4.,8.)));
	ALBEDO = vec3(.03434,.05127,.07036)+fade*(.016+.015*line-.023*shadow);
}"""
	floor_mesh.material_override = mat
	test.stage.add_child(floor_mesh)
	floor_mesh.position = Vector3(9,-.002,8)
	actor = doc.generate_scene(state,60.,false,false)
	saved.add_child(actor)
	isolate(actor,SAVED)
	if not proof:
		test.check(actor.find_child("ViewVest",true,false)!=null,"standing dig needs waist coverage")
		if test.failures:return
	eye = actor.find_child("FirstPerson",true,false)
	player = actor.get_node("AnimationPlayer")
	player.speed_scale = 0.
	skeleton = actor.find_children("*","Skeleton3D",true,false).front()
	left_id = skeleton.find_bone("Hand_L")
	right_id = skeleton.find_bone("Hand_R")
	wrist_l = actor.find_child("WristL",true,false)
	wrist_r = actor.find_child("WristR",true,false)
	test.check(skeleton.get_bone_count()==57 and left_id>=0 and right_id>=0,"imported hands")
	live_cam = Camera3D.new()
	live.add_child(live_cam)
	body_cam = Camera3D.new()
	saved.add_child(body_cam)
	for camera in [live_cam,body_cam,eye]:camera.environment = env
	eye.cull_mask = SAVED
	body_cam.cull_mask = SAVED|FLOOR
	result = Image.create_empty(TILE.x*2,TILE.y,false,Image.FORMAT_RGB8)
	if proof:sheet = Image.create_empty(624,208*STILL.size(),false,Image.FORMAT_RGB8)

func wants(label:String,external:bool) -> bool:
	if not ORDER.has(label):return false
	if external and label=="Shove":return false
	return true

func prepare(key:String,mark:int) -> void:
	isolate(c.body,LIVE)
	test.check(not c.rig_enabled and c.body.visible and not test.yard.rig_enabled,"live yard mannequin")
	test.check(player.has_animation(key),"saved action "+key)
	if test.failures:return
	if key.ends_with("Use214"):
		for part in c.held_visual.get_children():
			if part.name.begins_with("BucketWater"):
				test.check(not part.visible,"clear bucket before manual")
	player.play(key)
	clips[key] = []
	marks[key] = mark
	errors[key] = Vector3.ZERO
	live_cam.current = true
	live_cam.cull_mask = (LIVE|FLOOR) if c.third else LIVE
	if c.third:
		body_cam.current = true
		body_cam.fov = 34.
		live_cam.fov = body_cam.fov
		body_cam.near = .04
		live_cam.near = body_cam.near
		var focus := Vector3(0.,1.110,-.265)
		var offset := Vector3(-3.74,.44,-2.16)
		if key.contains("Low"):
			focus.y = .827
			offset *= .82
		elif key in ["Punch","Hatchet","Hammer","Scoop","Torch","Use214"]:
			focus.y = 1.01
			offset = Vector3(-2.70,.47,-2.65)
		body_cam.look_at_from_position(c.body.global_transform*(focus+offset),c.body.global_transform*focus,Vector3.UP)
		live_cam.global_transform = body_cam.global_transform
		actor.global_transform = c.body.global_transform
	else:
		eye.current = true
		live_cam.fov = c.view.fov
		live_cam.near = c.view.near
		test.check(is_equal_approx(eye.fov,live_cam.fov),"matching lens")
		# Align the camera's bind frame with the lab's optical frame for
		# equal incident light. The GLB animates its own lens response.
		actor.global_transform = c.view.global_transform*Transform3D(Basis.IDENTITY,-actor.find_child("Viewmodel",true,false).position)

# Compare the fitted wrist frame and slide itself, independent of vertex
# order after surface splitting. Read attachments only after the frame draws.
func check_fit(key:String) -> void:
	if not (key.contains("Pick") or key.contains("Axe") or key.contains("Shovel")):return
	for side in ["L","R"]:
		var id:String = ("Fit" if c.third else "")+"Shaft"+side
		if not contacts.has(id):contacts[id] = actor.find_child(id,true,false)
		var fitted:MeshInstance3D = contacts[id]
		var hand:MeshInstance3D = c.body.parts["Hand"+side]
		var actual:Transform3D = actor.global_transform.affine_inverse()*fitted.global_transform
		var expected:Transform3D = hand.transform
		if not c.third:
			expected = c.view.transform.affine_inverse()*expected
			actual.origin -= actor.find_child("Viewmodel",true,false).position
		grip_error.x = maxf(grip_error.x,actual.origin.distance_to(expected.origin))
		for axis in 3:
			grip_error.y = maxf(grip_error.y,actual.basis[axis].distance_to(expected.basis[axis]))
		var slide := fitted.get_blend_shape_value(fitted.find_blend_shape_by_name("Feed"))
		grip_error.z = maxf(grip_error.z,absf(slide-hand.get_blend_shape_value(0)))
		grip_samples+=1

func measure(key:String) -> void:
	var delta:Vector3 = errors[key]
	var parts:Dictionary = c.body.parts
	if c.third:
		delta.x = maxf(delta.x,parts.HandL.position.distance_to(skeleton.get_bone_global_pose(left_id).origin))
		delta.y = maxf(delta.y,parts.HandR.position.distance_to(skeleton.get_bone_global_pose(right_id).origin))
	else:
		var view:Transform3D = c.view.transform.affine_inverse()
		delta.x = maxf(delta.x,(view*parts.HandL.position).distance_to(wrist_l.position))
		delta.y = maxf(delta.y,(view*parts.HandR.position).distance_to(wrist_r.position))
		delta.z = maxf(delta.z,eye.global_position.distance_to(live_cam.get_camera_transform().origin))
	errors[key] = delta

func frame(label:String,tick:int,mark:int) -> void:
	if test.failures or not wants(label,c.third):return
	var key:String = label if c.third else "FP_"+label
	if proof and not STILL.has(key):return
	if tick==0:prepare(key,mark)
	if test.failures:return
	player.seek(tick/60.,true)
	if not c.third:
		live_cam.global_transform = c.view.global_transform
		live_cam.h_offset = c.view.h_offset
		live_cam.v_offset = c.view.v_offset
	measure(key)
	if proof and tick!=STILL[key]:return
	if tick==0 or proof:
		for warm in 2:await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check_fit(key)
	for side in 2:
		var image:Image = (saved if side else live).get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		if proof:
			image.resize(312,208,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),Vector2i(side*312,STILL.keys().find(key)*208))
		else:
			result.blit_rect(image,Rect2i(Vector2i.ZERO,TILE),Vector2i(side*TILE.x,0))
	if not proof:
		var jpeg := result.save_jpg_to_buffer(.955)
		data_bytes+=jpeg.size()
		clips[key].append(jpeg)
		test.check(clips[key].size()==tick+1,"aligned frame index")
	peak = maxi(peak,OS.get_static_memory_usage())
	total_frames+=1

func encode(external:bool) -> PackedByteArray:
	var jobs := []
	for label in ORDER:
		if not wants(label,external):continue
		var key:String = label if external else "FP_"+label
		var n:int = clips[key].size()
		test.check(n>1 and absi(roundi(player.get_animation(key).length*60.)+1-n)<=1,"clip span "+key)
		jobs.append([key,n,marks[key]])
	if test.failures:return PackedByteArray()
	var path := ProjectSettings.globalize_path(Snapshot.SOURCE.get_base_dir().path_join("encode_comparison.py"))
	var job := OS.execute_with_pipe("py.exe",PackedStringArray(["-3","-B",path]))
	test.check(not job.is_empty(),"motion encoder")
	if test.failures:return PackedByteArray()
	var io:FileAccess = job.stdio
	var header := JSON.stringify(jobs).to_utf8_buffer()
	io.store_32(header.size())
	io.store_buffer(header)
	for item in jobs:
		for jpeg in clips[item[0]]:
			io.store_32(jpeg.size())
			if not io.store_buffer(jpeg):
				test.check(false,"comparison stream")
				io.close()
				return PackedByteArray()
	var length := io.get_32()
	var out := PackedByteArray()
	while out.size()<length and length<=6144*1024:
		var chunk := io.get_buffer(mini(32768,length-out.size()))
		if chunk.is_empty():break
		out.append_array(chunk)
	io.close()
	if out.size()!=length or out.size()<32 or out.slice(4,8).get_string_from_ascii()!="ftyp":
		print("MATCH encoder ",out.slice(0,1200).get_string_from_utf8())
		test.check(false,"complete comparison MP4")
	return out

func run(suite) -> void:
	test = suite
	proof = "--rig-source-framing" in test.args
	c = test.yard.character
	test.yard.warp(2)
	test.yard.command(KEY_F2)
	var s := Snapshot.new()
	s.suite = test
	s.rig = test.yard.player_rig
	s.hands = c.study_hands
	s.info = {"hands":{"inventory":{}}}
	var poses := LivePoses.new()
	poses.setup(s)
	poses.observe_only = true
	setup()
	if test.failures:return
	c.body.fit_view_vest = true
	c.body.stable_view_arms = true
	c.body.crouch_pose.working = true
	c.body.select_crouch(c.body.crouch_pose.Stance.WORKING)
	c.hands = true
	var start := Time.get_ticks_usec()
	await s.tools(3,self)
	if not proof:
		await s.tools(1,self)
		await s.tools(2,self)
	await s.tools(4,self)
	if test.failures:return
	await poses.grounded(self)
	await poses.hatchet(self)
	await poses.rack(self)
	await poses.supplies(self)
	live.render_target_update_mode = SubViewport.UPDATE_DISABLED
	saved.render_target_update_mode = SubViewport.UPDATE_DISABLED
	print("MATCH frames=",total_frames," capture_us=",Time.get_ticks_usec()-start," retained_jpeg=",data_bytes," peak=",peak)
	print("MATCH grip samples=",grip_samples," (metres,axis,slide)=",grip_error)
	test.check(grip_samples>0 and grip_error.x<.0001 and grip_error.y<.001 and grip_error.z<.001,
		"matched fitted wrist frames and slide")
	for key in errors:
		print("MATCH ",key," frames=",clips[key].size()," max_mm(left,right,eye)=",errors[key]*1000.)
	if test.failures:return
	var outputs := {}
	if proof:
		test.check(total_frames==STILL.size(),"framing pairs")
		var jpeg := sheet.save_jpg_to_buffer(.81)
		if jpeg.size()>175*1024:jpeg = sheet.save_jpg_to_buffer(.63)
		test.check(jpeg.size()<193*1024,"bounded framing")
		outputs["framing.jpg"] = jpeg
	else:
		outputs["first-person.mp4"] = encode(false)
		if not test.failures:outputs["third-person.mp4"] = encode(true)
	if test.failures:return
	for file in outputs:
		print("MATCH ",file," ",outputs[file].size()," bytes")
		var stream := FileAccess.open(test.receipt.path_join(file),FileAccess.WRITE)
		test.check(stream and stream.store_buffer(outputs[file]),"save "+file)
		if stream:stream.close()
