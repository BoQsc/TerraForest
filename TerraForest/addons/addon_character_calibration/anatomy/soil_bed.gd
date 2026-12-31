# SPDX-License-Identifier: 0BSD
# Original lab soil, clods and granular impact cues CC0-1.0.
extends Node3D

const SITE := Vector3(-4.65,.004,6.65)
const HEIGHT := .235
const COUNT := 19
var cuts:=0
var tops:=PackedVector3Array()
var depths:=PackedFloat32Array()
var ground:=MultiMesh.new()
var debris:=MultiMesh.new()
var load_node:MeshInstance3D
var dirt:Mesh
var lifted:=false
var age:=3.
var at:Vector3
var side:Vector3
var pending:=false
var released_at:=0.
var velocities:=PackedVector3Array()
var spins:Array[Basis]=[]
var sound_at:=0
var cues:Array[AudioStreamPlayer]=[]
var host:Node

func _batch(mesh:MultiMesh,n:int,owner_node:Node3D) -> MultiMeshInstance3D:
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_colors=true
	mesh.mesh=dirt
	mesh.instance_count=n
	var part:=MultiMeshInstance3D.new()
	part.multimesh=mesh
	owner_node.add_child(part)
	return part

func _ready() -> void:
	host=get_parent()
	global_position=SITE
	var ball:=SphereMesh.new()
	ball.radius=1.
	ball.height=2.
	ball.radial_segments=5
	ball.rings=1
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=1.
	ball.material=mat
	dirt=ball
	var rng:=RandomNumberGenerator.new()
	rng.seed=417
	_make_bed(rng)
	_batch(debris,COUNT,self)
	for i in COUNT:
		var speed:=.38+.17*(i%4)
		velocities.append(Vector3(cos(i*2.4)*speed,.4+.22*(i%5),sin(i*2.4)*speed))
		spins.append(Basis(Vector3.RIGHT,i))
		debris.set_instance_color(i,Color("59351e").lerp(Color("b58555"),rng.randf()*.6).srgb_to_linear())
	for i in 3:
		var s:=AudioStreamPlayer.new()
		s.stream=_sound(i)
		add_child(s)
		cues.append(s)
	reset()

func bind(tool:MeshInstance3D) -> void:
	if is_instance_valid(load_node) and load_node.get_parent()==tool:return
	# Use one ordinary equipment mesh so both foreground paths apply
	# the same depth protection to the load as to the steel beneath it.
	var clumps:=SurfaceTool.new()
	clumps.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 13:
		var t:=float(i)/12.
		var size:=.014+.005*sin(4.*i)
		var pos:=Vector3(.031-.004*t,.097+.064*t,.019*sin(2.4*i))
		clumps.append_from(dirt,0,Transform3D(Basis.from_scale(Vector3(size,size*1.35,size)),pos))
	var earth:=StandardMaterial3D.new()
	earth.albedo_color=Color("69432a")
	earth.roughness=1.
	load_node=MeshInstance3D.new()
	load_node.mesh=clumps.commit()
	load_node.material_override=earth
	load_node.hide()
	tool.add_child(load_node)

const COLS := 29
const ROWS := 23
const PITCH := .061
var mound:=ArrayMesh.new()
var vertices:=PackedVector3Array()
var faces:=PackedInt32Array()
var shades:=PackedColorArray()
var surface:=StandardMaterial3D.new()

func _make_bed(rng:RandomNumberGenerator) -> void:
	var bed:=MeshInstance3D.new()
	bed.mesh=mound
	surface.vertex_color_use_as_albedo=true
	surface.roughness=1.
	bed.material_override=surface
	add_child(bed)
	for j in ROWS:
		for k in COLS:
			var x:=(k-14)*PITCH+rng.randf_range(-.016,.016)
			var z:=(j-11)*PITCH+rng.randf_range(-.016,.016)
			var r:=Vector2(x/.83,z/.64).length()
			var y:=HEIGHT*(1.-smoothstep(.42,.996,r))+rng.randf_range(-.021,.014)
			if r>=.998:y=-.01
			var idx:=tops.size()
			tops.append(Vector3(x,y,z))
			shades.append(Color("905236").lerp(Color("382315"),rng.randf()).srgb_to_linear())
			if j and k:
				faces.append_array(PackedInt32Array([idx-COLS-1,idx-COLS,idx,idx-COLS-1,idx,idx-1]))
	depths.resize(tops.size())
	vertices.resize(tops.size())
	_batch(ground,tops.size(),self)
	for i in tops.size():
		ground.set_instance_color(i,shades[i]*1.18)

# Work only on a cut or reset. Expose the very same triangles to the ray.
func _rebuild() -> void:
	var norms:=PackedVector3Array()
	norms.resize(tops.size())
	for i in tops.size():
		var v:=tops[i]-Vector3.UP*depths[i]
		vertices[i]=v
		var r:=.003+.013*pow(.5+.5*sin(i*57.1),2.)
		if v.y<=.01:r=0.
		ground.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(r*1.36,r*.82,r)),v))
	for j in range(0,faces.size(),3):
		var a:=faces[j]
		var b:=faces[j+1]
		var c:=faces[j+2]
		var normal:=(vertices[c]-vertices[a]).cross(vertices[b]-vertices[a])
		norms[a]+=normal
		norms[b]+=normal
		norms[c]+=normal
	for i in norms.size():norms[i]=norms[i].normalized()
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_COLOR]=shades
	arrays[Mesh.ARRAY_NORMAL]=norms
	arrays[Mesh.ARRAY_INDEX]=faces
	mound.clear_surfaces()
	mound.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)

func reset() -> void:
	cuts=0
	age=3.
	pending=false
	lifted=false
	debris.visible_instance_count=0
	if is_instance_valid(load_node):load_node.hide()
	depths.fill(0.)
	_rebuild()

func probe(origin:Vector3,aim:Vector3,max_distance:float) -> Dictionary:
	if aim.y>-.18:return {}
	var o:=to_local(origin)
	var near:=o+aim*((HEIGHT+.03-o.y)/aim.y)
	var far:=o+aim*minf(-o.y/aim.y,max_distance)
	var lo:=near.min(far)/PITCH
	var hi:=near.max(far)/PITCH
	var best:=max_distance
	var found:=false
	for j in range(maxi(0,floori(lo.z)+10),mini(ROWS-1,ceili(hi.z)+12)):
		for k in range(maxi(0,floori(lo.x)+13),mini(COLS-1,ceili(hi.x)+15)):
			var f:=(j*(COLS-1)+k)*6
			for i in 2:
				var pos=Geometry3D.ray_intersects_triangle(o,aim,vertices[faces[f]],vertices[faces[f+1]],vertices[faces[f+2]])
				f+=3
				if pos==null or pos.y<.001:continue
				var t:=o.distance_to(pos)
				if t<best:
					best=t
					found=true
	if not found:return {}
	return {"collider":self,"position":origin+aim*best,"normal":Vector3.UP}

func _cue(which:int,pitch:float) -> void:
	var player:=cues[which]
	player.pitch_scale=pitch
	if host.live:player.play()
	host.cue.emit(player.stream,pitch)

func dig(point:Vector3) -> bool:
	var place:=to_local(point)
	var removed:=0.
	for i in tops.size():
		var v:=tops[i]-place
		var drop:=(1.-smoothstep(.085,.295,Vector2(v.x,v.z).length()))*.086
		var amount:=minf(drop,tops[i].y-.019-depths[i])
		if amount<=0.:continue
		depths[i]+=amount
		removed+=amount
	if removed<.0001:return false
	_rebuild()
	at=place
	pending=false
	cuts+=1
	age=0.
	lifted=false
	sound_at=1
	_cue(0,1.04 if cuts%2 else .91)
	return true

func advance(pick:RefCounted,dt:float) -> void:
	if age>=3.:return
	age+=dt
	if lifted:
		_scatter(age-released_at)
		return
	var active:bool=pick and pick.mounted and pick.shovel and pick.motion.active and pick.response==pick.Contact.SOIL
	if is_instance_valid(load_node):load_node.visible=active and age>=.062
	if not active:
		pending=false
		debris.visible_instance_count=0
		age=3.
		return
	if sound_at==1 and age>=.25:
		_cue(1,.95 if cuts%2 else 1.08)
		sound_at=2
	if age>=.87:
		# Walking and looking around restore the simulation pose here.
		# Wait for the final grip solve before detaching the visible load.
		pending=true
	elif age<=.45:
		_scatter(age)
	else:debris.visible_instance_count=0

func spill(pick:RefCounted,right:Vector3) -> void:
	if not pending or not pick or not pick.mounted or not pick.shovel:return
	pending=false
	lifted=true
	released_at=age
	load_node.hide()
	at=to_local(pick.haft.tool.to_global(Vector3(.027,.143,0)))
	side=right
	_cue(2,1.05 if cuts%2 else .96)
	_scatter(0.)

func _scatter(elapsed:float) -> void:
	# The slab is y=0 in bed coordinates. A high throw needs a longer
	# flight than the low contact spray. Never chase the player in flight.
	var flying:=false
	var travel:=at+Vector3.DOWN*4.9*elapsed*elapsed
	if lifted:travel+=side*(1.12*elapsed)
	var roll:=Basis(Vector3.RIGHT,elapsed*14.)
	for i in COUNT:
		var pos:=travel+velocities[i]*elapsed
		if pos.y>0.:flying=true
		var r:=(.012+.006*(i%4))*smoothstep(0.,.075,pos.y)
		if not lifted:r*=1.-smoothstep(.32,.45,elapsed)
		debris.set_instance_transform(i,Transform3D((roll*spins[i]).scaled(Vector3(r,r*.8,r*1.32)),pos))
	debris.visible_instance_count=COUNT if flying else 0
	if lifted and not flying:age=3.

# Dull blade entry, gravel sliding on steel, then a short rain of clods.
static func _sound(which:int) -> AudioStreamWAV:
	var wave:=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=24000
	var pcm:=PackedByteArray()
	pcm.resize(2*[7344,11640,10080][which])
	var rng:=RandomNumberGenerator.new()
	rng.seed=7541+which
	var low:=0.
	var mid:=0.
	var grain:=0.
	for i in pcm.size()/2:
		var t:=i/24000.
		var n:=rng.randf_range(-1.,1.)
		low+=.087*(n-low)
		mid+=.51*(n-mid)
		if rng.randf()<.006:grain=rng.randf_range(.15,1.)
		grain*=.976
		var v:float
		if which==0:
			v=(.49*sin(TAU*t*(121.-233.*t))+.1*sin(2400.*t))*exp(-34.*t)
			v+=(1.2*low+.27*mid+.32*grain*n)*exp(-13.*t)
		elif which==1:
			v=(.55*low+.18*mid+.25*grain*n)*sin(PI*t/.485)*(1.+.27*sin(65.*t))
		else:v=(1.87*low+.46*mid)*grain*exp(-5.*t)
		pcm.encode_s16(i*2,roundi(clampf(v,-.96,.96)*27800.))
	wave.data=pcm
	return wave
