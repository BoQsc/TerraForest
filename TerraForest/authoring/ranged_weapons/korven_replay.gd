# SPDX-License-Identifier: 0BSD
# Read back the saved PackedScene in a fresh process, without the
# procedural K20 take or solver. Check real skeleton and camera playback.
extends SceneTree

const TITLE:="KORVEN_Idle_Aim_Burst_Recovery"
const WIDTH:=304
const MARGIN:=8
const LABEL:=154
const TIMES:=[0,80,120,132,141,166,234,299]
const TAGS:=["Ready","Raising","Aimed","First shot","Cycling","Settling","Lowering","Return"]
var output:=""
var source:=""
var camera:Camera3D
var player:AnimationPlayer
var scene:Node3D
var base:Node3D
var spent:=0
var valid:=true

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--reopen="):source=arg.trim_prefix("--reopen=")
	if not "--temporary" in args or output.is_empty() or source.is_empty():
		quit(2)
		return
	replay.call_deferred()

func step(n:int) -> void:
	player.seek(float(n)/60.,true)
	await process_frame
	await RenderingServer.frame_post_draw

func put(file:String,pic:Image,budget:int) -> void:
	var quality:=.95
	var bytes:=pic.save_jpg_to_buffer(quality)
	while bytes.size()>budget*1024 and quality>.4:
		quality-=.04
		bytes=pic.save_jpg_to_buffer(quality)
	if bytes.size()>budget*1024:
		valid=false
		return
	var f:=FileAccess.open(output.path_join(file+".jpg"),FileAccess.WRITE)
	if not f or not f.store_buffer(bytes):valid=false
	spent+=bytes.size()

func sheet(canvas:Image,labels:Array,file:String,budget:int) -> void:
	var view:=SubViewport.new()
	view.size=canvas.get_size()
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var image:=TextureRect.new()
	image.texture=ImageTexture.create_from_image(canvas)
	image.size=view.size
	view.add_child(image)
	for label in labels:
		var text:=Label.new()
		text.text=label[2]
		text.position=Vector2(label[0],label[1])
		text.add_theme_font_size_override("font_size",18)
		text.add_theme_color_override("font_color",Color(label[3] if label.size()>3 else "e5ebf5"))
		view.add_child(text)
	await process_frame
	await RenderingServer.frame_post_draw
	var pic:=view.get_texture().get_image()
	pic.convert(Image.FORMAT_RGB8)
	put(file,pic,budget)
	view.free()

func overview() -> void:
	var board:=Image.create(2*576+3*MARGIN,4*(324+36)+MARGIN,false,Image.FORMAT_RGB8)
	board.fill(Color("12202e"))
	var labels:=[]
	for i in TIMES.size():
		var n:int=TIMES[i]
		await step(n)
		var snap:=root.get_texture().get_image()
		snap.convert(Image.FORMAT_RGB8)
		if n==0:
			put("reopened",snap,224)
			if not base.transform.is_equal_approx(Transform3D.IDENTITY):valid=false
		if n==120:
			var dot_node:=scene.find_child("HoloDot",true,false) as MeshInstance3D
			var target:Vector3=dot_node.global_transform*dot_node.get_aabb().get_center() if dot_node else base.global_transform*Vector3(0.,.14005,-.329)
			var error:=camera.unproject_position(target).distance_to(Vector2(snap.get_size())*.5)
			print("TAKE reopened sight error_px=",error)
			if error>.03:valid=false
		if n==132 and not scene.get_node("Muzzle").visible:valid=false
		if n==141 and not scene.get_node("Case2").visible:valid=false
		var x:int=MARGIN+(i%2)*(576+MARGIN)
		var y:int=MARGIN+(i/2)*360
		snap.resize(576,324,Image.INTERPOLATE_LANCZOS)
		board.blit_rect(snap,Rect2i(0,0,576,324),Vector2i(x,y+27))
		labels.append([x,y,TAGS[i]])
		labels.append([x+487,y,"%0.2f s"%(n/60.),"86e0d1"])
	await sheet(board,labels,"sequence",375)

func inspect(hand:int,reader) -> void:
	var right:=hand==1
	var wrist:Node3D=base.get_node("Primary" if right else "Support")
	var other:Node3D=base.get_node("Support" if right else "Primary")
	var gun:Node3D
	for child in base.get_children():
		if child!=wrist and child!=other:gun=child
	var skin:MeshInstance3D=wrist.get_node("Skin")
	other.hide()
	var input:=MeshInstance3D.new()
	wrist.add_child(input)
	var views:=[Vector3.BACK,Vector3.FORWARD,Vector3.LEFT if right else Vector3.RIGHT,
			Vector3.RIGHT if right else Vector3.LEFT,Vector3.UP]
	var titles:=["Back","Palm","Thumb edge","Little edge","Fingertips"]
	var native:="Corner" if right else "Round"
	var names:=["05B",native,"Grip","Burst","Mounted","Mounted","Return"]
	var phases:=["Fitted source","Fitted source","No rifle","No rifle","Idle","Burst","No rifle"]
	var ticks:=[0,0,0,132,0,132,299]
	var board:=Image.create(LABEL+5*(WIDTH+MARGIN),42+ticks.size()*(WIDTH+MARGIN),false,Image.FORMAT_RGB8)
	board.fill(Color("12202e"))
	var labels:Array=[[MARGIN,7,"RIGHT" if right else "LEFT","86e0d1"]]
	for k in 5:labels.append([LABEL+k*(WIDTH+MARGIN),7,titles[k]])
	var lights:Array=scene.find_children("*","DirectionalLight3D",true,false)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.224
	for row in ticks.size():
		player.seek(ticks[row]/60.,true)
		for j in scene.get_children():
			if j is Node3D and j!=base and j!=camera and not j is DirectionalLight3D:j.hide()
		input.visible=row<2
		skin.visible=row>=2
		if row<2:
			input.mesh=reader.hand(right,"Relaxed" if row==0 else native)
			var m:ShaderMaterial=input.mesh.surface_get_material(0).duplicate()
			m.set_shader_parameter("free_fingers",false)
			input.material_override=m
		gun.visible=row in [4,5]
		var y:int=42+row*(WIDTH+MARGIN)
		labels.append([MARGIN,y+WIDTH/2-24,names[row]])
		labels.append([MARGIN,y+WIDTH/2,phases[row],"a1bbd1"])
		for k in 5:
			var offset:Vector3=views[k]
			var pivot:=Vector3(0.,.075,-.036)
			var eye:=Transform3D(Basis.IDENTITY,pivot+offset*.55).looking_at(pivot,Vector3.BACK if k==4 else Vector3.UP)
			camera.global_transform=wrist.global_transform*eye
			for i in lights.size():
				lights[i].global_basis=camera.global_basis*Basis.from_euler(Vector3(-.65,-.70,0.) if i==0 else Vector3(-.15,1.32,0.))
			await process_frame
			await RenderingServer.frame_post_draw
			var snap:=root.get_texture().get_image()
			var h:=snap.get_height()
			var tile:=snap.get_region(Rect2i((snap.get_width()-h)/2,0,h,h))
			tile.convert(Image.FORMAT_RGB8)
			tile.resize(WIDTH,WIDTH,Image.INTERPOLATE_LANCZOS)
			board.blit_rect(tile,Rect2i(0,0,WIDTH,WIDTH),Vector2i(LABEL+k*(WIDTH+MARGIN),y))
	input.free()
	gun.show()
	other.show()
	skin.show()
	print("TAKE angles side=",hand," frames=",ticks.size()*5)
	await sheet(board,labels,"primary" if right else "support",585)

# Run the scene as saved. No manual seek, scheduler substitution or mute.
# The protected launch keeps the actual output on Godot's dummy device.
func auto_review() -> void:
	var sound:AudioStreamPlayer=scene.get_node("Burst")
	var muzzle:Node3D=scene.get_node("Muzzle")
	var seen:=[false,false,false,false]
	var samples:=0
	var loops:=0
	var heard:=false
	var previous:=0.
	var max_volume:=-200.
	var fired:=false
	var first_voice:=-1.
	var started:=Time.get_ticks_msec()
	root.add_child(scene)
	var assembly:Node3D=scene.get_node("KORVEN_Assembly")
	var cam:Camera3D=scene.get_node("FirstPerson")
	var rig:Skeleton3D=assembly.get_node("Primary/PrimaryRig")
	var full_curl:=0.
	var nearest:=1000.
	var angle_at_seam:=1000.
	while Time.get_ticks_msec()-started<18000:
		await process_frame
		if not player.is_playing() or player.current_animation!=TITLE:
			valid=false
			break
		var t:=player.current_animation_position
		if t<previous-1.:
			loops+=1
			nearest=assembly.position.length()*1000.
			angle_at_seam=rig.get_bone_pose_rotation(2).get_angle()
			break
		if sound.playing:
			if not heard:first_voice=t
			heard=true
		max_volume=maxf(max_volume,AudioServer.get_bus_peak_volume_left_db(0,0))
		if muzzle.visible:fired=true
		for i in 4:
			if scene.get_node("Case"+str(i+1)).visible:seen[i]=true
		full_curl=maxf(full_curl,rig.get_bone_pose_rotation(2).get_angle())
		previous=t
		samples+=1
	print("TAKE autoplay loop samples=",samples," loops=",loops," camera=",cam.current," fired=",fired," cases=",seen," first_voice=",first_voice," peak_db=",max_volume," curl_rad=",full_curl," seam_mm=",nearest," seam_rad=",angle_at_seam)
	if not cam.current or loops!=1 or not fired or seen.has(false):valid=false
	if first_voice<2.17 or first_voice>2.32 or max_volume< -50.:valid=false
	if nearest>.05 or angle_at_seam>.001 or full_curl<.01:valid=false
	player.stop()
	scene.free()
	for k in 6:await process_frame
	if valid:print("TAKE REPLAY PASS")
	quit(0 if valid else 1)

func replay() -> void:
	if not ResourceLoader.get_dependencies(source).is_empty():
		print("TAKE external scene dependencies")
		quit(1)
		return
	var packed:=ResourceLoader.load(source,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if not packed:
		quit(1)
		return
	scene=packed.instantiate()
	player=scene.get_node("AnimationPlayer")
	print("TAKE autoplay=",player.autoplay," dependencies=0")
	if player.autoplay!=TITLE:valid=false
	if "--take=play" in OS.get_cmdline_user_args():
		await auto_review()
		return
	player.autoplay=""
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	root.add_child(scene)
	base=scene.get_node("KORVEN_Assembly")
	camera=scene.get_node("FirstPerson")
	camera.current=true
	var a:=player.get_animation(TITLE)
	# Scrubbing isolated frames must not overlap queued sound voices.
	# Check the embedded cue before muting this process's inspection copy.
	var audio:=0
	for k in a.get_track_count():
		if a.track_get_type(k)==Animation.TYPE_AUDIO:
			var wav:=a.audio_track_get_key_stream(k,0) as AudioStreamWAV
			if not wav or wav.mix_rate!=48000 or not wav.stereo:valid=false
			a.track_set_enabled(k,false)
			audio+=1
	if audio!=1:valid=false
	player.play(TITLE)
	if a.length!=5. or a.get_track_count()!=77:valid=false
	await step(0)
	await step(0)
	await overview()
	# The clip itself has no dependency on this reader. The two
	# comparison rows use the original fitted checkpoint separately.
	if "--iron" not in OS.get_cmdline_user_args():
		var reader=load("res://authoring/lab_survivor/fitted.gd").new()
		if not reader.read_current():valid=false
		else:
			await inspect(0,reader)
			await inspect(1,reader)
	player.stop()
	scene.free()
	print("TAKE playback bytes=",spent," valid=",valid)
	if valid:print("TAKE REPLAY PASS")
	quit(0 if valid else 1)
