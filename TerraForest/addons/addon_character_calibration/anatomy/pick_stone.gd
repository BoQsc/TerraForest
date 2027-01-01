# SPDX-License-Identifier: 0BSD
# Disposable work samples. Original geometry, choreography and effects CC0-1.0.
extends Node3D

const Attack = preload("res://addons/player_runtime/world_attack.gd")
const Woodland = preload("res://addons/world_ecosystem/woodland_mesh.gd")
const Stroke = preload("hatchet_stroke.gd")
const SITE := Vector3(-3.56,.004,4.52)
const HEALTH := 60
const SIZE := Vector3(2.85,4.9,2.95)
const CHIPS := 22
const LOG_SITE := Vector3(-1.84,.004,4.64)
const HEIGHT := 1.43
const RADIUS := .32
const THUD := 4
const CHOP := 5
const CLANG := 6
const SPLIT := 7
const BANK := "res://addons/stillwood/"
const TIMBER_BREAK := "res://addons/addon_character_calibration/anatomy/foley/timber_break.wav"
const TIMBER_PITCH := [.94,1.10,1.04,.93,1.21,.97,1.13]
const VARIATION := [1.,.976,1.028,.989]
const RUSH_PITCH := .82
signal cue(wave:AudioStreamWAV,pitch:float)

var remaining := HEALTH
var materials := false
var timber := HEALTH
var chops:Array[AudioStreamWAV] = []
var knocks:Array[AudioStreamWAV] = []
var taps:Array[AudioStreamWAV] = []
var _wood_count := 0
var post:StaticBody3D
var splinters:MultiMesh
var sparks:MultiMesh
var wood_age := 4.
var cut:Vector3
var grain:Vector3
var chips := 13
var flakes := 0
var edge := false
var work_ray := PhysicsRayQueryParameters3D.new()
var durability:RefCounted = ClassDB.instantiate("NativeWorldDurability")
var solid := StaticBody3D.new()
var stone := MultiMesh.new()
var fragments := MultiMesh.new()
var surfaces:Array[Mesh] = []
var granite:ShaderMaterial
var age := 4.
var spot:Vector3
var normal:Vector3
var sounds:Array[AudioStreamPlayer] = []
var live := false
var rush := false
var tug := false
var warm := 0

var soil:Node3D

func _ready() -> void:
	position = SITE
	var source := Woodland.build(0,false)
	granite = preload("res://addons/world_ecosystem/boulder_material.tres").duplicate()
	# Reuse the game's actual cut geometry. Drive the scaled specimen from
	# simulation time so the same fractures play in interactive and fixed ticks.
	var cutter = ClassDB.instantiate("NativeBoulderFracture")
	if not cutter.configure(source,granite,durability):
		cutter.free()
		push_error("Missing granite fracture mesh")
		return
	for i in 4:surfaces.append(cutter.stage_mesh(i))
	cutter.free()
	_batch(stone,surfaces[0],1)
	stone.set_instance_transform(0,Transform3D(Basis.from_scale(SIZE),Vector3.UP*.60))
	stone.set_instance_custom_data(0,Color(0,0,0,0))
	granite.set_shader_parameter("cover_clock",4.)
	_batch(fragments,Woodland.build(0,false,false,true),CHIPS)
	fragments.visible_instance_count = 0
	add_child(solid)
	solid.position.y = .60
	var shape := CollisionShape3D.new()
	var faces := source.get_faces()
	for i in faces.size():faces[i] *= SIZE
	var shell := ConcavePolygonShape3D.new()
	shell.backface_collision = true
	shell.set_faces(faces)
	shape.shape = shell
	solid.add_child(shape)
	if materials:
		_make_post()
		_prepare_wood()
	for i in (8 if materials else 4):
		var speaker := AudioStreamPlayer.new()
		add_child(speaker)
		sounds.append(speaker)
	if materials:
		# The source yard also runs directly before the editor imports WAVs.
		# Mount the whole break once so the last strike does no file I/O.
		if FileAccess.file_exists(TIMBER_BREAK):
			sounds[SPLIT].stream = AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(TIMBER_BREAK))
		elif ResourceLoader.exists(TIMBER_BREAK):
			sounds[SPLIT].stream = load(TIMBER_BREAK)

func _batch(batch:MultiMesh,mesh:Mesh,count:int,finish:Material=null) -> void:
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = count
	var renderer := MultiMeshInstance3D.new()
	renderer.multimesh = batch
	renderer.material_override = finish if finish else granite
	add_child(renderer)

func _make_post() -> void:
	post = StaticBody3D.new()
	add_child(post)
	post.position = LOG_SITE-SITE+Vector3.UP*HEIGHT*.5
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.height = HEIGHT
	shape.radius = RADIUS
	collider.shape = shape
	post.add_child(collider)
	# Hewn bark strips and concentric end grain. Keep the collision radius
	# within a few millimetres of every ridge on the trunk.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := StandardMaterial3D.new()
	bark.vertex_color_use_as_albedo = true
	bark.cull_mode = BaseMaterial3D.CULL_DISABLED
	bark.roughness = .95
	st.set_material(bark)
	for i in 64:
		var a := TAU*i/64.
		var b := TAU*(i+1)/64.
		var p := Vector3(cos(a),0.,sin(a))*(RADIUS+.005*cos(21.*a))
		var q := Vector3(cos(b),0.,sin(b))*(RADIUS+.005*cos(21.*b))
		var up := Vector3.UP*HEIGHT*.5
		st.set_normal((p+q).normalized())
		st.set_color(Color("855936").darkened(.25+.16*sin(a*29.)+.09*cos(a*7.)))
		for v in [p-up,p+up,q+up,q+up,q-up,p-up]:st.add_vertex(v)
		st.set_normal(Vector3.UP)
		for k in 14:
			var f := k/14.
			var g := (k+1)/14.
			st.set_color(Color("644329") if k==13 else Color("daa669").darkened(.15+.075*cos(3.*k)))
			for v in [p*f,p*g,q*g,q*g,q*f,p*f]:st.add_vertex(up+v)
	var trunk := MeshInstance3D.new()
	trunk.mesh = st.commit()
	post.add_child(trunk)
	splinters = MultiMesh.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("e7b578")
	_batch(splinters,BoxMesh.new(),CHIPS,wood)
	splinters.visible_instance_count = 0
	sparks = MultiMesh.new()
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color("ffc059")
	hot.emission_enabled = true
	hot.emission = Color("ff9c36")
	hot.emission_energy_multiplier = 2.
	_batch(sparks,BoxMesh.new(),5,hot)
	sparks.visible_instance_count = 0

func restore() -> void:
	if soil:soil.reset()
	if post:
		sounds[SPLIT].stop()
		durability.forget("timber")
		timber = HEALTH
		post.show()
		post.collision_layer = 1
		wood_age = 4.
		splinters.visible_instance_count = 0
		sparks.visible_instance_count = 0
	durability.forget("sample")
	remaining = HEALTH
	solid.collision_layer = 1
	stone.mesh = surfaces[0]
	stone.set_instance_transform(0,Transform3D(Basis.from_scale(SIZE),Vector3.UP*.60))
	stone.set_instance_custom_data(0,Color(0,0,0,0))
	granite.set_shader_parameter("cover_clock",4.)
	fragments.visible_instance_count = 0
	age = 4.

func probe(start:Vector3,aim:Vector3,item:int) -> Dictionary:
	work_ray.from = start
	work_ray.to = start+aim*Attack.work_reach(item)
	var hit:=get_world_3d().direct_space_state.intersect_ray(work_ray)
	if soil and item==5:
		var limit:float=Attack.work_reach(item) if hit.is_empty() else start.distance_to(hit.position)
		var patch:Dictionary=soil.probe(start,aim,limit)
		if not patch.is_empty():return patch
	return hit

func contact(yard:Node,hit:Dictionary,item:int) -> int:
	if soil and hit.collider==soil and item==5:
		return yard.Contact.SOIL if soil.dig(hit.position) else yard.Contact.AIR
	var wood:bool = post!=null and hit.collider==post
	if not wood and hit.collider!=solid:return yard.Contact.AIR
	if not (timber if wood else remaining):return yard.Contact.AIR
	var amount := Attack.material_damage(item,"wood" if wood else "stone")
	var result:Dictionary = durability.hit("timber" if wood else "sample",HEALTH,amount)
	if not result.ok:return yard.Contact.AIR
	if wood:
		timber = result.remaining
		cut = to_local(hit.position)
		grain = hit.normal
		wood_age = 0.
		flakes = (0 if item==0 else clampi(amount/2,2,15)) if timber else CHIPS
		_scatter_wood()
		_wood_hit(item,yard.long_axe)
		if not timber:
			post.collision_layer = 0
			post.hide()
		yard.infected.message("Wood   %d / %d" % [timber,HEALTH] if timber else "Wood split")
		return yard.Contact.WOOD
	remaining = result.remaining
	spot = to_local(hit.position)
	normal = hit.normal
	age = 0.
	var stage := 3 if not remaining else (2 if remaining<=HEALTH/2 else (1 if remaining<=45 else 0))
	stone.mesh = surfaces[stage]
	var angle := fposmod(atan2(spot.z,spot.x),TAU)*.4/TAU
	stone.set_instance_custom_data(0,Color(0,stage+angle,0,0))
	granite.set_shader_parameter("cover_clock",0.)
	chips = (0 if item==0 else clampi(roundi(13.*amount/30.),1,13)) if remaining else CHIPS
	edge = materials and item in [2,3,5]
	_scatter()
	if item==1:_sound(1,1. if remaining else .89)
	elif edge:_sound(CLANG,.82 if yard.long_axe else (1.26 if item==5 else (1.08 if item==2 else .93)))
	else:_sound(THUD,1.23 if item else 1.)
	if not remaining:
		solid.collision_layer = 0
		_sound(3,.92)
	yard.infected.message("Stone   %d / %d" % [remaining,HEALTH] if remaining else "Stone broken")
	return yard.Contact.STONE

func _scatter_wood() -> void:
	var t := wood_age
	if t>.53:
		splinters.visible_instance_count = 0
		return
	splinters.visible_instance_count = flakes
	for i in flakes:
		var axis := Vector3(cos(2.4*i),.27,sin(2.4*i)).normalized()
		var speed := grain*(.61+.12*(i%5))+axis*(1.17+.28*(i%6))+Vector3.UP*(.21+.29*(i%7))
		var pos := cut+grain*.015+t*(speed+Vector3.DOWN*5.8*t)
		var size := Vector3(.016,.043+.011*(i%6),.012)*(1.-smoothstep(.31,.53,t))
		var spin := Basis(axis,t*(10.+i)).scaled_local(size)
		splinters.set_instance_transform(i,Transform3D(spin,pos))

func _scatter() -> void:
	if sparks:
		sparks.visible_instance_count = 5 if edge and age<.15 else 0
		for i in sparks.visible_instance_count:
			var v := normal*1.6+Vector3(cos(i*2.4)*2.65,.32+.65*i,sin(i*2.4)*2.65)
			var size := Vector3(.011,.011,.074)*(1.-smoothstep(.057,.15,age))
			var at := spot+normal*.018+age*(v+Vector3.DOWN*4.9*age)
			sparks.set_instance_transform(i,Transform3D(Basis.looking_at(v+Vector3.DOWN*9.8*age).scaled_local(size),at))
	if age>.69:
		fragments.visible_instance_count = 0
		return
	var count := chips
	fragments.visible_instance_count = count
	for i in count:
		var axis := Vector3(cos(2.4*i),.3,sin(2.4*i)).normalized()
		var speed := normal*(.52+.13*(i%4))+axis*(.68+.21*(i%5))+Vector3.UP*(.33+.24*(i%7))
		var at := spot+normal*.012+age*(speed+Vector3.DOWN*5.7*age)
		var size := (.044+.016*(i%6))*(1.-smoothstep(.42,.69,age))*minf(1.,.32+.053*chips)
		at.y = maxf(size*.18,at.y)
		fragments.set_instance_transform(i,Transform3D(Basis(axis,age*(13.+i)).scaled(Vector3.ONE*size),at))

func advance(pick:RefCounted,dt:float) -> void:
	if soil:soil.advance(pick,dt)
	# Stage samples outside contact. Even the shortest tool has its impact
	# ready on tick six. Preserve the existing pick swish, ring and split.
	if warm<sounds.size():
		match warm:
			0,2:sounds[warm].stream = Stroke.sound(warm)
			1,3:sounds[warm].stream = _granite(warm==3)
			CHOP:
				if chops.is_empty():sounds[warm].stream = _surface_sound(warm)
			SPLIT:
				if not sounds[warm].stream:sounds[warm].stream = _surface_sound(warm)
			_:sounds[warm].stream = _surface_sound(warm)
		warm += 1
	if wood_age<=.53:
		wood_age += dt
		_scatter_wood()
	if age<2.65:
		age += dt
		granite.set_shader_parameter("cover_clock",age)
		if not remaining and age<.88:
			# The final split drops into a low pile. Preserve the shader's
			# independent fragment rolls and move the bed under gravity.
			var drop := clampf((age-.075)/.39,0.,1.)
			var fall := drop*drop
			var size := SIZE*Vector3(1.+.17*fall,1.,1.+.17*fall)
			var bounce := .032*sin(31.*(age-.465))*exp(-12.*(age-.465)) if age>.465 else 0.
			stone.set_instance_transform(0,Transform3D(Basis.from_scale(size),Vector3.UP*(.60-fall*1.04+bounce)))
		if fragments.visible_instance_count or (sparks and sparks.visible_instance_count):_scatter()
	# Held strokes can start on the same tick that recovery ends. Rearm
	# both sounds during the lift even if there was no idle tick.
	if not pick or not pick.mounted or not pick.motion.active or pick.motion.elapsed-pick.motion.contact < -pick.RUSH_LEAD:
		rush = false
		tug = false
		return
	if not rush:
		_sound(0,RUSH_PITCH)
		rush = true
	if not tug and pick.response==pick.FLESH and pick.motion.elapsed-pick.motion.contact>=.19:
		_sound(2,.76)
		tug = true

# Reuse the packaged Stillwood foley. Keep only the work clips, with
# the same 228 ms of edit lead removed as in the world mixer. Copy the
# trimmed PCM once on entry so the cue and live playback agree exactly.
func _prepare_wood() -> void:
	if not ResourceLoader.exists(BANK+"library.res"):return
	var library:Resource = load(BANK+"library.res")
	if not library or library.get_meta("index_sha256","")!=FileAccess.get_sha256(BANK+"cues.module.json"):return
	var groups:Dictionary = library.get_meta("groups",{})
	for key in ["work/chop","work/beam","work/hammer"]:
		if not groups.has(key) or groups[key].is_empty():return
		for clip in groups[key]:
			if not (clip is AudioStreamWAV):return
	for clip:AudioStreamWAV in groups["work/chop"]:
		if clip.format!=AudioStreamWAV.FORMAT_16_BITS or clip.get_length()<.4:
			chops.clear()
			return
		var cut_wave := AudioStreamWAV.new()
		cut_wave.format = clip.format
		cut_wave.mix_rate = clip.mix_rate
		cut_wave.stereo = clip.stereo
		cut_wave.data = clip.data.slice(roundi(.228*clip.mix_rate)*(4 if clip.stereo else 2))
		chops.append(cut_wave)
	knocks.assign(groups["work/beam"])
	taps.assign(groups["work/hammer"])

func _wood_hit(item:int,long_axe:bool) -> void:
	if chops.is_empty():
		_sound(CHOP if item else THUD,.84 if long_axe else (1.07 if item else .90))
	else:
		var cutting := item==1 or item==2
		var bank := chops if cutting else (taps if item in [3,4,5] else knocks)
		var pitch:float = (.87 if long_axe else TIMBER_PITCH[item])*VARIATION[_wood_count%VARIATION.size()]
		var player := sounds[CHOP]
		player.stream = bank[_wood_count%bank.size()]
		player.volume_db = (-2. if not item else (-.5 if cutting else -1.5))
		_sound(CHOP,pitch)
	# The baked cue leaves 60 ms for the tool before the fibers give way.
	if not timber:_sound(SPLIT,.96 if long_axe else 1.)
	_wood_count += 1

func _sound(index:int,pitch:float) -> void:
	var player := sounds[index]
	player.pitch_scale = pitch
	if live:player.play()
	cue.emit(player.stream,pitch)

# Knuckle, timber, ringing steel and a final split. Local deterministic
# noise keeps these short impacts independent of the encounter's RNG.
static func _surface_sound(kind:int) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 24000
	var rng := RandomNumberGenerator.new()
	rng.seed = 2701+kind
	var data := PackedByteArray()
	data.resize(16800)
	var low := 0.
	for i in 8400:
		var t := i/24000.
		var n := rng.randf_range(-1.,1.)
		low += .17*(n-low)
		var tap := (n-low)*exp(-160.*t)
		var sample := 0.
		match kind:
			THUD:
				sample = .22*tap+(.7*low+.58*sin(686.*t+1.9*(1.-exp(-100.*t))))*exp(-36.*t)
			CHOP:
				sample = .67*tap+(1.15*low+.41*sin(960.*t)+.19*sin(2040.*t))*exp(-27.*t)
			CLANG:
				sample = .52*tap+(1.07*low+.31*sin(1306.*t))*exp(-34.*t)
				sample += (.17*sin(9257.*t)+.11*sin(15413.*t)+.075*sin(21280.*t))*exp(-11.*t)
			SPLIT:
				var crack := exp(-90.*absf(t-.026))+exp(-110.*absf(t-.071))+exp(-74.*absf(t-.145))
				sample = .53*n*crack+(.38*sin(510.*t)+low)*exp(-12.*t)
		sample *= smoothstep(0.,.0004,t)*(1.-smoothstep(.26,.35,t))
		data.encode_s16(i*2,roundi(clampf(sample,-1.,1.)*28000.))
	wave.data = data
	return wave

static func _granite(breaking:bool) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 24000
	var rng := RandomNumberGenerator.new()
	rng.seed = 1907
	var data := PackedByteArray()
	data.resize(24000)
	var low := 0.
	for i in 12000:
		var t := i/24000.
		var noise := rng.randf_range(-1.,1.)
		low += .133*(noise-low)
		var grit := noise-low
		var sample := 0.
		if breaking:
			var bounce := maxf(0.,sin(89.*t+1.6*sin(47.*t)))
			sample = (low*1.35+.23*grit)*(.31+bounce)*exp(-5.*t)*smoothstep(.01,.05,t)
		else:
			sample = (.52*grit+.37*sin(1441.*t))*exp(-107.*t)
			sample += (.46*sin(649.*t+1.3*sin(124.*t))+1.16*low)*exp(-27.*t)
			sample += .155*(sin(10271.*t)+.53*sin(16615.*t))*exp(-12.*t)
		var fade := smoothstep(0.,.0004,t)*(1.-smoothstep(.39,.5,t))
		data.encode_s16(i*2,roundi(clampf(sample,-1.,1.)*29500.*fade))
	wave.data = data
	return wave
