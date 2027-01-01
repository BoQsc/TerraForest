# SPDX-License-Identifier: 0BSD
extends Node3D
## Recycle the oldest marks. Use projected marks on models whose collision
## boxes can sit well outside their visible surfaces.
const Surface = preload("bullet_surface.gd")

const LIMIT := 96
const LIFETIME := 24.0
const SIZE := 0.055
var quad: QuadMesh
var material: ShaderMaterial
var _marks: Array[Dictionary] = []
var _observed := false
# Inspectors can retain an entry across frames. Keep the public age field
# live once the list has been shared, without walking every unobserved mark.
var holes: Array[Dictionary]:
	get:
		if not _observed:
			_observed=true
			_update_ages()
		return _marks
var cursor := 0
var clock := 0.0
var live := 0
var projection: GradientTexture2D
var tracking := {}
var movers := {}
var attached := {}
var blocks: Node3D
var block_marks := {}

func _ready() -> void:
	name = "BulletHoles"
	quad = QuadMesh.new(); quad.size = Vector2(SIZE, SIZE)
	material = ShaderMaterial.new()
	material.shader = preload("res://addons/player_runtime/bullet_mark.gdshader")
	set_process(false)

func add(point: Vector3, normal: Vector3, soft: bool = false, target: Dictionary = {}) -> bool:
	if not point.is_finite() or not normal.is_finite() or normal.length_squared() < .01: return false
	var entry: Dictionary
	if _marks.size() < LIMIT:
		var fresh := MeshInstance3D.new(); fresh.mesh = quad; fresh.material_override = material
		fresh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fresh); entry = {"node": fresh, "expires": 0.0}; _marks.append(entry)
	else:
		entry = _marks[cursor]; cursor = (cursor + 1) % LIMIT
	var node: MeshInstance3D = entry.node
	if not block_marks.is_empty(): block_marks.erase(node)
	entry.expires = clock + LIFETIME
	entry.age=0.0
	live = mini(live+1,LIMIT)
	set_process(true)
	if attached.has(node) or tracking.has(node):_release(node)
	if entry.has("decal"):entry.decal.hide()
	var n := normal.normalized()
	var axes := Basis.looking_at(-n, Vector3.FORWARD if absf(n.y)>.99 else Vector3.UP)
	axes = axes.rotated(n,randf()*TAU)
	node.global_transform = Transform3D(axes.scaled(Vector3.ONE * (1.45 if soft else 1.0)),point+n*.003)
	if target.has("anchor"):
		node.hide()
		if not target.has("flat_frame"):return _project(entry,target)
		var pose:=_pose(target)
		if not pose.origin.is_finite():return false
		_bind(node,target,pose)
	if target.has("cell"):
		if blocks==null:
			blocks=target.blocks
			blocks.changed.connect(_cells_changed)
		block_marks[node]=target.cell
	if node.mesh==null: node.mesh = quad
	node.set_instance_shader_parameter("soft_ground",soft)
	node.set_instance_shader_parameter("seed",randf()*100.0)
	node.set_instance_shader_parameter("fade",1.0)
	node.show()
	return true

func _cells_changed() -> void:
	if block_marks.is_empty(): return
	for node: MeshInstance3D in block_marks.keys():
		if not blocks.get_cell(block_marks[node]):
			node.hide()
			block_marks.erase(node)

func _pose(binding: Dictionary) -> Transform3D:
	var missing := Transform3D(Basis.IDENTITY, Vector3.INF)
	if not is_instance_valid(binding.anchor) or not binding.anchor.is_inside_tree(): return missing
	if binding.has("fleet"):
		var vehicles: Node = binding.anchor
		if vehicles.activation!=null and vehicles.activation.residents.has(binding.id):
			return vehicles.activation.residents[binding.id].global_transform
		var record: Dictionary = vehicles.fleet.get_record(binding.id)
		return record.pose if record.get("present",false) else missing
	if binding.has("id"): return Surface.pose(binding.anchor,binding.id)
	return binding.anchor.global_transform

func _release(node: MeshInstance3D) -> void:
	if tracking.has(node):
		var key:int=tracking[node]
		var parent:Node3D=movers[key].root
		tracking.erase(node)
		node.reparent(self,false)
		if parent.get_child_count()==0:
			movers.erase(key)
			parent.queue_free()
	block_marks.erase(node)
	if attached.has(node):
		var batch: Node3D=attached[node].anchor
		if is_instance_valid(batch): batch.changed.disconnect(_move.bind(batch))
		attached.erase(node)

func _move(batch: Node3D) -> void:
	for node: MeshInstance3D in attached.keys():
		var binding: Dictionary=attached[node]
		if binding.anchor!=batch: continue
		var pose := _pose(binding)
		if not pose.origin.is_finite():
			node.hide()
			_release(node)
		else:
			node.global_transform=pose*binding.offset

func _project(entry: Dictionary, target: Dictionary) -> bool:
	var pose := _pose(target)
	if not pose.origin.is_finite(): return false
	var node: MeshInstance3D = entry.node
	if projection==null:
		projection = GradientTexture2D.new()
		projection.width=64
		projection.height=64
		projection.fill=GradientTexture2D.FILL_RADIAL
		projection.fill_from=Vector2(.5,.5)
		projection.fill_to=Vector2(1,.5)
		var gradient := Gradient.new()
		gradient.offsets=PackedFloat32Array([0,.27,.39,.5,.74,1])
		gradient.colors=PackedColorArray([Color("080604"),Color("120f0d"),Color("302921"),Color("c2af9399"),Color("63523e44"),Color("63523e00")])
		projection.gradient=gradient
	if not entry.has("decal"):
		var decal := Decal.new()
		decal.texture_albedo=projection
		decal.normal_fade=.5
		decal.upper_fade=.1
		decal.lower_fade=.1
		decal.rotation.x=PI/2
		node.add_child(decal)
		entry.decal=decal
	var depth: float = target.get("depth",.16)
	node.mesh=null
	entry.decal.position.z=-depth*.43
	entry.decal.size=Vector3(.075,depth,.075)
	entry.decal.modulate=Color.WHITE
	entry.decal.show()
	_bind(node,target,pose)
	node.show()
	return true

func _bind(node:MeshInstance3D, target:Dictionary, pose:Transform3D)->void:
	var binding := {"anchor":target.anchor,"offset":pose.affine_inverse()*node.global_transform}
	if target.has("id"): binding.id=target.id
	if target.has("fleet"): binding.fleet=true
	if binding.has("id") and not binding.has("fleet"):
		attached[node]=binding
		binding.anchor.changed.connect(_move.bind(binding.anchor),CONNECT_REFERENCE_COUNTED)
	else:
		# Follow one transform per body. Keep marks owned by the pool, even
		# when a parked car is promoted to a new physics body or removed.
		var key:int=-binding.id if binding.has("fleet") else binding.anchor.get_instance_id()
		if not movers.has(key):
			var parent:=Node3D.new()
			add_child(parent)
			parent.global_transform=pose
			movers[key]={"root":parent,"binding":binding,"pose":pose}
		tracking[node]=key
		node.reparent(movers[key].root,false)
		node.transform=binding.offset

func clear() -> void:
	for entry in _marks:
		if not tracking.has(entry.node):entry.node.queue_free()
	for group:Dictionary in movers.values():group.root.queue_free()
	movers.clear()
	_marks.clear(); cursor = 0
	if _observed:
		_marks=[]
		_observed=false
	for node: MeshInstance3D in attached.keys(): _release(node)
	tracking.clear()
	block_marks.clear()
	live=0
	set_process(false)

func _update_ages() -> void:
	for mark in _marks:
		mark.age=clampf(LIFETIME-(mark.expires-clock),0,LIFETIME)

func _process(delta: float) -> void:
	clock+=delta
	if _observed:_update_ages()
	# The ring is already in expiry order. Sleep past the non-fading tail.
	var first := cursor+_marks.size()-live
	for i in live:
		var entry: Dictionary = _marks[(first+i)%_marks.size()]
		var remaining: float = entry.expires-clock
		if remaining>5: break
		var node: MeshInstance3D = entry.node
		if remaining<=0:
			node.hide()
			_release(node)
			live-=1
		elif node.mesh==null and entry.has("decal"):
			entry.decal.modulate=Color(1,1,1,remaining/5)
		elif node.visible:
			node.set_instance_shader_parameter("fade",remaining/5)
	if live==0: set_process(false)
	if movers.is_empty(): return
	for group:Dictionary in movers.values():
		var pose := _pose(group.binding)
		if not pose.origin.is_finite():
			for node:MeshInstance3D in group.root.get_children():
				node.hide()
				_release(node)
		elif pose!=group.pose:
			group.root.global_transform=pose
			group.pose=pose
