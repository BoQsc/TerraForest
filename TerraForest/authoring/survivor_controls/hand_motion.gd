# SPDX-License-Identifier: 0BSD
# Inspect two self-contained imports at identical times and wrist-relative
# camera angles. No game, live hand logic, corrective shader or grip solver.
extends SceneTree

const SIZE:=Vector2i(720,576)
const PREVIOUS:="b3006ed3a996f7e9e1a38b34abccda53514496e91e519fe7416644be8ab4939c"
const CURRENT:="aa1b99408b9987e8efe1ff7dc8c86a004b2f7bb024ad51be5ec76d4cbba87b2f"
const PATHS:=["res://.build/survivor_hand_release/"+PREVIOUS+".glb","res://authoring/lab_survivor/survivor.glb"]
# A sweep across both surfaces, then saved open and closed actions.
# Each row sets clip, wrist, height, pivot, start and end azimuth, camera roll.
const SHOTS:=[
	["FP_Ready","OpenL",.270,Vector3(.013,.040,-.008),12.,148.,22.],
	["FP_Shove","OpenL",.244,Vector3(.023,.059,-.010),44.,116.,19.],
	["FP_PickWide","ShaftL",.248,Vector3(.003,.005,-.017),116.,153.,-24.],
	["AxeChopLow","FitShaftR",.259,Vector3(0.,-.005,-.016),-156.,-119.,34.],
	["FP_Use214","OpenR",.275,Vector3(-.016,.044,-.018),-68.,-115.,20.],
]

const PROPS:=["","","ViewPickaxe","BodyAxe","ViewSupply214"]

var panes:Array[SubViewport]=[]
var players:Array[AnimationPlayer]=[]
var cameras:Array[Camera3D]=[]
var anchors:Array[Array]=[]
var output:=""
var sheet:Image
var frames:=[]
var sections:=[]
var draft:=false
var checks:=0
var count:=0
var combined:=Image.create_empty(SIZE.x*2,SIZE.y,false,Image.FORMAT_RGB8)

func _initialize()->void:
	call_deferred("run")

func setup(i:int)->bool:
	var packet:=FileAccess.get_file_as_bytes(PATHS[i])
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(packet)
	if hash.finish().hex_encode()!=[PREVIOUS,CURRENT][i]:return false
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if doc.append_from_buffer(packet,"",state)!=OK:return false
	var actor:=doc.generate_scene(state,60.,false,false) as Node3D
	if actor==null:return false
	var vp:=SubViewport.new()
	vp.size=SIZE
	vp.own_world_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.msaa_3d=Viewport.MSAA_4X
	root.add_child(vp)
	panes.append(vp)
	vp.add_child(actor)
	var player:=actor.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if not player or player.get_animation_list().size()!=133:return false
	player.speed_scale=0.
	players.append(player)
	var lens:=Camera3D.new()
	vp.add_child(lens)
	lens.current=true
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	lens.near=.01
	lens.far=.93
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("21313c")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d5e6fc")
	env.ambient_light_energy=.42
	env.ssao_enabled=true
	env.ssao_radius=.018
	env.ssao_intensity=1.35
	lens.environment=env
	for v in [Vector3(-35.,-37.,1.43),Vector3(-15.,118.,.75)]:
		var light:=DirectionalLight3D.new()
		lens.add_child(light)
		light.rotation_degrees=Vector3(v.x,v.y,0)
		light.layers=(1<<SHOTS.size())-1
		light.light_cull_mask=light.layers
		light.light_energy=v.z
		light.light_color=Color("fff0df") if v.y<0 else Color("cedeef")
	cameras.append(lens)
	# Inspect the selected saved hand and held object without the other
	# arm blocking the close lens. Do not edit any mesh or animation track.
	for piece:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		piece.layers=0
		for k in SHOTS.size():
			if piece.name==SHOTS[k][1] or piece.name==PROPS[k]:piece.layers|=1<<k
	for name in PROPS:
		if name and not actor.find_child(name,true,false):return false
	var targets:=[]
	for shot in SHOTS:
		var target:=actor.find_child(shot[1],true,false) as MeshInstance3D
		if not target or not player.has_animation(shot[0]):return false
		targets.append(target)
	anchors.append(targets)
	return true

func draw(k:int,tick:int,total:int)->bool:
	var shot:Array=SHOTS[k]
	for player in players:player.seek(tick/60.,true)
	# Body-attached hands also need the skeleton and attachment update.
	if tick==0 or draft or not shot[0].begins_with("FP_"):
		await RenderingServer.frame_post_draw
	var a:Transform3D=anchors[0][k].global_transform
	var b:Transform3D=anchors[1][k].global_transform
	if not a.is_equal_approx(b) or absf(a.basis.determinant())<.96:
		print("FAIL mismatched attachment ",shot[0]," ",tick," ",a," ",b)
		return false
	var phase:=float(tick)/(total-1)
	var angle:=deg_to_rad(lerpf(shot[4],shot[5],smoothstep(0.,1.,phase)))
	var dir:=Vector3(sin(angle),.10,-cos(angle)).normalized()
	var focal:Vector3=a*shot[3]
	var eye:=focal+a.basis*dir*.44
	var up:=a.basis*Vector3.UP.rotated(dir,deg_to_rad(shot[6]))
	for lens in cameras:
		lens.size=shot[2]
		lens.look_at_from_position(eye,focal,up)
	if tick==0:
		for warm in 2:await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for i in 2:
		var snap:=panes[i].get_texture().get_image()
		if snap.get_size()!=SIZE:return false
		snap.convert(Image.FORMAT_RGB8)
		combined.blit_rect(snap,Rect2i(Vector2i.ZERO,SIZE),Vector2i(i*SIZE.x,0))
	count+=1
	checks+=3
	if not draft:frames.append(combined.save_jpg_to_buffer(.97))
	return true

func record()->bool:
	for k in SHOTS.size():
		var action:String=SHOTS[k][0]
		var total:=roundi(players[0].get_animation(action).length*60.)+1
		if total<2 or total>200 or total!=roundi(players[1].get_animation(action).length*60.)+1:return false
		for player in players:player.play(action)
		for lens in cameras:
			lens.cull_mask=1<<k
			lens.current=true
		var samples:Array=[0,roundi((total-1)*.5),total-1] if draft else range(total)
		for n in samples.size():
			if not await draw(k,samples[n],total):return false
			if draft:
				var tile:=combined.duplicate() as Image
				tile.resize(560,224,Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(tile,Rect2i(0,0,560,224),Vector2i(n*560,k*224))
		sections.append([action,total])
		print("ITEM ",action," samples ",samples.size()," saved ticks ",total)
	return true

func encode()->PackedByteArray:
	var path:=ProjectSettings.globalize_path("res://authoring/survivor_controls/hand_movie.py")
	var job:=OS.execute_with_pipe("py.exe",PackedStringArray(["-3","-B",path]))
	if job.is_empty():return PackedByteArray()
	var io:FileAccess=job.stdio
	var head:=JSON.stringify(sections).to_utf8_buffer()
	io.store_32(head.size())
	io.store_buffer(head)
	for jpeg:PackedByteArray in frames:
		io.store_32(jpeg.size())
		if not io.store_buffer(jpeg):
			io.close()
			return PackedByteArray()
	var left:=io.get_32()
	var out:=PackedByteArray()
	while left>0 and left<=3500*1024:
		var part:=io.get_buffer(mini(left,32768))
		if part.is_empty():break
		out.append_array(part)
		left-=part.size()
	io.close()
	if left!=0 or out.size()<32 or out.slice(4,8).get_string_from_ascii()!="ftyp":
		print("FAIL encoder ",out.slice(0,450).get_string_from_utf8())
		return PackedByteArray()
	return out

func run()->void:
	var args:=OS.get_cmdline_user_args()
	draft="--wristframes" in args
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
	if output.is_empty() or not "--temporary" in args or (not draft and not "--wristmovie" in args):
		quit(2)
		return
	if draft:sheet=Image.create_empty(1680,224*SHOTS.size(),false,Image.FORMAT_RGB8)
	for i in 2:
		if not setup(i):
			print("FAIL unchanged GLB import ",i)
			quit(1)
			return
	var started:=Time.get_ticks_usec()
	if not await record():
		print("FAIL paired playback")
		quit(1)
		return
	print("COST matched frames ",count," playback us ",Time.get_ticks_usec()-started," peak ",OS.get_static_memory_peak_usage())
	var data:=sheet.save_jpg_to_buffer(.92) if draft else encode()
	var name:="views.jpg" if draft else "hands.mp4"
	if data.size()<101 or data.size()>(420 if draft else 3500)*1024:
		print("FAIL output bound ",data.size())
		quit(1)
		return
	var dest:=FileAccess.open(output.path_join(name),FileAccess.WRITE)
	if not dest or not dest.store_buffer(data):
		quit(1)
		return
	dest.close()
	print("CONTROL ",checks," checks, 0 failures")
	print("CONTROL PASS")
	quit(0)
