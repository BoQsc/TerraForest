# SPDX-License-Identifier: 0BSD
extends RefCounted
const Rails=preload("res://addons/structures/mine_rail_catalog.gd")
const ID:="coal_mine"
const STATION_SLOTS:=10
# Local +Z enters the mountain. A timber loading station sits 48 m inside.
static func add_cells(cells:Dictionary,encoder:Node)->void:
	# A real personnel door seals the narrow entrance. Individual timber cells
	# remain independently destructible; the railway is broken at the threshold.
	for x in range(-2,3):
		for y in 4:
			if x==0 and y<2:continue
			cells[Vector3i(x,y,4)]=encoder.encode_block(1,0,1,3)
	# Loading-station canopy, posts and two low sorting benches. The mine floor
	# remains editable terrain and the central rail/walking aisle stays open.
	for x in [-6,6]:
		for z in [47,51,55]:
			for y in 5:cells[Vector3i(x,y,z)]=encoder.encode_block(5,0,1,3)
	for x in range(-6,7):
		for z in range(46,57):cells[Vector3i(x,5,z)]=encoder.encode_block(2,0,1,3)
	for x in [-5,5]:
		for z in [48,52,54]:cells[Vector3i(x,0,z)]=encoder.encode_block(2,0,1,3)
static func attachments()->Array:
	var result:Array=[{"model":"architecture/wooden_door/v1","transform":Transform3D(Basis.IDENTITY.scaled(Vector3(1,2.0/2.2,1)),Vector3(0,0,4.5))}]
	add_rail(result,"short",Vector3(.5,0,.5),0)
	add_rail(result,"short",Vector3(.5,0,6.5),0)
	for z in [8.5,12.5,16.5,20.5,24.5,28.5]:add_rail(result,"turnout" if z==16.5 else "straight",Vector3(.5,0,z),0)
	add_rail(result,"curve",Vector3(.5,0,32.5),0)
	for x in [-3.5,-7.5,-11.5]:add_rail(result,"straight",Vector3(x,0,36.5),-PI*.5)
	add_rail(result,"curve",Vector3(-15.5,0,36.5),-PI*.5)
	for z in [32.5,28.5,24.5]:add_rail(result,"straight",Vector3(-19.5,0,z),PI)
	add_rail(result,"curve",Vector3(-19.5,0,20.5),PI)
	for x in [-15.5,-11.5,-7.5]:add_rail(result,"straight",Vector3(x,0,16.5),PI*.5)
	for z in [38.5,42.5,46.5,50.5,54.5]:add_rail(result,"straight",Vector3(.5,0,z),0)
	# The last attachment is the east station heap. Its alternate stays
	# inside the station, one metre closer to the sorting benches.
	for position:Vector3 in [Vector3(3,0,31),Vector3(-22,0,29),Vector3(-3,0,57),Vector3(5,0,57.5)]:
		result.append({"model":preload("res://addons/exploration/coal_resource.gd").KEY,"transform":Transform3D(Basis.IDENTITY,position)})
	return result

const STATION_RESERVE:=Vector3(5,0,56.5)

static func station_alternative(asset:Resource,site:Dictionary,models:Dictionary,failed:Vector3)->Resource:
	# Identify this heap by its own native support samples. The same
	# transformation and proxy bounds are used in the full station survey.
	var rows:Array=asset.get_model_attachments()
	if rows.is_empty() or rows.back().model!=preload("res://addons/exploration/coal_resource.gd").KEY:return null
	var heap:Dictionary=rows.back()
	var single:Resource=ClassDB.instantiate("NativeBlockPrefab")
	if not single.configure_model_attachments([heap]):return null
	var probes:Dictionary=ClassDB.instantiate("NativePrefabPlacement").ground_model_samples(
			single,site.origin,site.rotation,models)
	if not probes.get("ok",false) or not probes.support.has(failed):return null
	var moved:Transform3D=heap.transform
	if moved.origin==STATION_RESERVE:return null
	moved.origin=STATION_RESERVE
	var mesh:=mesh_for(heap.model)
	if mesh==null or not asset.get_attachment_envelope().encloses(moved*mesh.get_aabb()):return null
	heap.transform=moved
	var alternative:=asset.duplicate()
	if not alternative.configure_model_attachments(rows):return null
	return alternative

static func add_rail(result:Array,part:String,position:Vector3,yaw:float)->void:
	result.append({"model":Rails.key(part),"transform":Transform3D(Basis(Vector3.UP,yaw),position)})
static func mesh_for(key:String)->Mesh:
	if key==preload("res://addons/exploration/coal_resource.gd").KEY:return preload("res://addons/exploration/coal_resource.gd").mesh()
	if key=="architecture/wooden_door/v1":return load(preload("res://addons/structures/props/world_art.gd").path("door"))
	for part:String in Rails.PARTS:
		if key==Rails.key(part):return Rails.mesh(part)
	return null

# The old rail line, supply containers, entrance and station are unchanged.
# Layout revision 2 adds an independently placeable lower prefab.
const LAST_SHIFT_COUNT:=16
static func extended(location:Dictionary)->bool:
	return location.get("layout","")==ID and location.get("residents",[]).size()==LAST_SHIFT_COUNT

static func layout(site:Dictionary)->Dictionary:
	return ClassDB.instantiate("NativeBlackridge").layout(site.origin,site.rotation)

static func lower_entry(entry:Dictionary,plan:Dictionary)->Dictionary:
	var result:=entry.duplicate(true)
	var bounds:AABB=entry.bounds
	var bottom:float=entry.origin.y-9
	if bottom<4 or bottom>=bounds.position.y:return {}
	bounds.size.y+=bounds.position.y-bottom
	bounds.position.y=bottom
	result.bounds=bounds
	result.residents.append_array(plan.keys)
	return result

static func lower_prefab(blocks:Node)->Resource:
	var prefab:Resource=ClassDB.instantiate("NativeBlockPrefab")
	var cells:PackedInt32Array=ClassDB.instantiate("NativeBlackridge").timbers(blocks)
	if cells.is_empty() or not prefab.configure(cells):return null
	var gate:={"model":"architecture/wooden_door/v1","transform":Transform3D(Basis.IDENTITY.scaled(Vector3(1,2.0/2.2,1)),Vector3(10,-6,50.5))}
	if not prefab.configure_model_attachments([gate]):return null
	if not prefab.configure_attachment_envelope((gate.transform*mesh_for(gate.model).get_aabb()).grow(.01)):return null
	return prefab

static func install(game:Node,site:Dictionary,plan:Dictionary)->Dictionary:
	var asset:=lower_prefab(game.structures.blocks)
	if asset==null:return {"ok":false,"reason":"Invalid Blackridge timbers."}
	var placed:Dictionary=ClassDB.instantiate("NativePrefabPlacement").place(game.structures.blocks,asset,site.origin,site.rotation,game.structures.model_collections(),[])
	if not placed.get("ok",false):return placed
	var lake:int=game.lakes.add_lake(plan.pool.position,Vector3i(plan.pool.size),1.0,plan.level,plan.seed)
	return {"ok":lake>0,"lake":lake,"reason":"" if lake>0 else "No space for the mine sump."}

static func water_volume(game:Node,plan:Dictionary)->int:
	# Rendered contact pages can lag the authored volume during loading.
	var packet:=preload("res://addons/world_runtime/location_capture.gd").patch(game.lakes.water,"water",[Vector3i(plan.pool.position*2),Vector3i(plan.pool.size*2)])
	return packet.decode_u64(40) if packet.size()>=96 else -1

static func upgrade_journal(store:RefCounted,entry:Dictionary,introduce:bool,limit:int=1048576)->bool:
	if not extended(entry):return false
	var packet:PackedByteArray=ClassDB.instantiate("NativeBlackridge").extend_journal(store.capture_storage_snapshot(),entry.key,entry.bounds,entry.residents)
	if packet.is_empty() or packet.size()>limit or not store.restore_storage_snapshot(packet):return false
	var state:Dictionary=store.snapshot()
	if introduce and state.phase==0 and state.introduction==0 and state.cycle==0:
		return store.initialize_introduction(state.revision).ok
	return true

# A trailhead is a place on an existing, connected street. Never publish the
# remaining walk as road geometry (which would alter vegetation and driving).
const STOP_ID:=249
static func road_stop(plan:Dictionary,entry:Dictionary)->Vector3:
	for road:Dictionary in plan.get("roads",[]):
		if is_equal_approx(float(road.width),4.0) and Vector3(road.b).distance_to(entry.marker)<4:return road.a
	for place:Dictionary in plan.get("places",[]):
		if place.id==STOP_ID and place.title=="Blackridge road stop":return place.position
	return Vector3.INF

static func survey_stop(plan:Dictionary,marker:Vector3)->Dictionary:
	var home:=Vector3.INF
	for place:Dictionary in plan.places:
		if place.id==STOP_ID:return {}
		if place.id==250:home=place.position
	if not home.is_finite() or plan.places.size()>=256:return {}
	var graph:RefCounted=ClassDB.instantiate("NativeRoadJourney")
	if not graph.configure_service(plan.roads).get("ok",false):return {}
	return select_stop(graph,home,marker)

static func select_stop(graph:RefCounted,home:Vector3,marker:Vector3)->Dictionary:
	var candidates:PackedVector3Array=graph.service_stops(home,marker,450)
	for stop:Vector3 in candidates:
		var outward:Dictionary=graph.route(home,stop,80)
		if not outward.get("ok",false):continue
		var points:PackedVector3Array=outward.points
		var back:Dictionary=graph.route(stop,points[0],1,stop-points[-2])
		if not back.get("ok",false) or points.size()+back.points.size()>8192:continue
		if (stop-points[-2]).normalized().dot((back.points[1]-stop).normalized())<.8:continue
		return {"id":STOP_ID,"title":"Blackridge road stop","position":stop,"detail":"Free trader return ride. Walk toward the mine marker, about %d m away. Board here again to go home."%roundi(marker.distance_to(stop))}
	return {}

static func install_stop(region:RefCounted,entry:Dictionary,expected:Vector3=Vector3.INF)->bool:
	var plan:Dictionary=region.get_plan()
	if road_stop(plan,entry).is_finite():return false
	var stop:=survey_stop(plan,entry.marker)
	if stop.is_empty() or (expected.is_finite() and expected!=stop.position):return false
	plan.places.append(stop)
	return region.set_plan(plan.seed,plan.generator,plan.places,plan.roads)

static func on_foot(game:Node,entry:Dictionary)->bool:
	return extended(entry) and not road_stop(game.generated_region.store.get_plan(),entry).is_finite()

# Local dressing is rebuilt from the authoritative journal. Physical supports
# and the door are ordinary persisted blocks and placements.
class Shift extends Node3D:
	var bell:Node3D
	var house:Node3D
	var entry:Dictionary
	var last_ring:=-10000

	func _part(parent:Node3D,mesh:Mesh,at:Vector3,tint:Color,glow:=false)->MeshInstance3D:
		var piece:=MeshInstance3D.new();piece.mesh=mesh;piece.position=at
		var material:=StandardMaterial3D.new();material.albedo_color=tint
		material.metallic=.48;material.roughness=.54
		if glow:material.emission_enabled=true;material.emission=tint;material.emission_energy_multiplier=2.2
		piece.material_override=material;piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(piece);return piece

	func _box(parent:Node3D,size:Vector3,at:Vector3,color:Color,lit:=false)->MeshInstance3D:
		var shape:=BoxMesh.new();shape.size=size
		return _part(parent,shape,at,color,lit)

	func _label(parent:Node3D,at:Vector3,words:String,angle:float)->void:
		var board:=Label3D.new();board.text=words;board.font_size=42;board.pixel_size=.004
		board.modulate=Color("f9d690");board.outline_modulate=Color("301f18")
		board.outline_size=9;board.position=at;board.rotation.y=angle
		board.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(board)

	func _lamp(parent:Node3D,at:Vector3,color:Color)->void:
		_box(parent,Vector3(.14,.23,.14),at,color,true)
		_box(parent,Vector3(.21,.045,.21),at+Vector3.UP*.13,Color("3a281d"))
		_box(parent,Vector3(.21,.045,.21),at-Vector3.UP*.13,Color("3a281d"))
		_box(parent,Vector3(.036,.5,.036),at+Vector3.UP*.38,Color("433835"))
		var light:=OmniLight3D.new();light.position=at;light.light_color=color
		light.omni_range=6;light.light_energy=1.35;light.shadow_enabled=false
		light.distance_fade_enabled=true;light.distance_fade_begin=22;light.distance_fade_length=6
		parent.add_child(light)

	func prepare(site:Dictionary)->void:
		entry=site
		var center:=Vector3(.5,0,.5)
		var basis_at:=Basis(Vector3.UP,-site.rotation*PI*.5)
		global_transform=Transform3D(basis_at,Vector3(site.origin)+center-basis_at*center)
		house=Node3D.new();add_child(house)
		_label(house,Vector3(-9.5,3.88,22.94),"WEIGH HOUSE    03",PI)
		_label(house,Vector3(-9.5,3.88,28.06),"←   DRY PATH",0)
		_box(house,Vector3(1.7,.45,.08),Vector3(-11.5,1.58,23.13),Color("422e23"))
		_label(house,Vector3(-11.5,1.58,23.075),"WALK  →",PI)
		_box(house,Vector3(2.24,.49,.09),Vector3(-11.5,3.2,34.06),Color("533428"))
		_label(house,Vector3(-11.5,3.2,33.99),"↓   LOWER BELL",PI)
		_lamp(house,Vector3(-11.5,2.53,34.32),Color("ffa54c"))
		_lamp(house,Vector3(-11.5,3.2,23.19),Color("ffb054"))
		_lamp(house,Vector3(-7.5,3.2,27.19),Color("ffb054"))
		_lamp(house,Vector3(-13.84,.61,45.46),Color("ffb054"))
		_lamp(house,Vector3(10.63,-2.36,42.4),Color("ffd785"))
		# A tipped tub on the wet side, off the fall recovery shelf.
		var tub:=Node3D.new();add_child(tub);tub.position=Vector3(-6.6,-2.34,24.5);tub.rotation=Vector3(.2,.52,-.45)
		var rust:=Color("803e24")
		_box(tub,Vector3(1.05,.14,1.56),Vector3.ZERO,rust)
		_box(tub,Vector3(.1,.65,1.56),Vector3(-.5,.36,0),rust)
		_box(tub,Vector3(.1,.65,1.56),Vector3(.5,.36,0),rust)
		_box(tub,Vector3(1,.65,.1),Vector3(0,.36,.73),rust)
		_box(tub,Vector3(1,.65,.1),Vector3(0,.36,-.73),rust)
		var rim:=Color("362d29")
		_box(tub,Vector3(1.16,.065,.09),Vector3(0,.68,.73),rim)
		_box(tub,Vector3(1.16,.065,.09),Vector3(0,.68,-.73),rim)
		_box(tub,Vector3(.1,.065,1.56),Vector3(-.5,.68,0),rim)
		_box(tub,Vector3(.1,.065,1.56),Vector3(.5,.68,0),rim)
		var wheel:=CylinderMesh.new();wheel.height=.1;wheel.top_radius=.23;wheel.bottom_radius=.23
		_part(tub,wheel,Vector3(-.56,-.1,.48),rim).rotation.z=PI*.5
		_part(tub,wheel,Vector3(-.56,-.1,-.48),rim).rotation.z=PI*.5
		_box(tub,Vector3(.065,.64,.12),Vector3(-.56,.36,0),rim)
		_box(tub,Vector3(.1,.09,2.8),Vector3(-.43,-.29,0),rim)
		_box(tub,Vector3(.1,.09,2.8),Vector3(.43,-.29,0),rim)
		var drops:=GPUParticles3D.new();drops.amount=12;drops.lifetime=1.35;drops.position=Vector3(-6.3,3.8,23.7)
		var rain:=ParticleProcessMaterial.new();rain.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
		rain.emission_box_extents=Vector3(.6,.1,.4);rain.gravity=Vector3(0,-9.8,0);drops.process_material=rain
		var streak:=BoxMesh.new();streak.size=Vector3(.013,.085,.013)
		var sheen:=StandardMaterial3D.new();sheen.albedo_color=Color("c1e6f4");streak.material=sheen
		drops.draw_pass_1=streak;drops.visibility_aabb=AABB(Vector3(-1,-7,-1),Vector3(2,8,2))
		drops.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(drops)
		bell=Node3D.new();add_child(bell);bell.position=Vector3(9.5,-4.45,51.25)
		var brass:=CylinderMesh.new();brass.height=.38;brass.top_radius=.105;brass.bottom_radius=.245;brass.radial_segments=18
		_part(bell,brass,Vector3.ZERO,Color("d69337"))
		var lip:=CylinderMesh.new();lip.height=.046;lip.top_radius=.26;lip.bottom_radius=.28;lip.radial_segments=18
		_part(bell,lip,Vector3.DOWN*.2,Color("ffc970"))
		_box(bell,Vector3(.09,.65,.09),Vector3.DOWN*.02,Color("714022"))
		_box(bell,Vector3(.12,.1,.5),Vector3(0,.29,-.13),Color("714022"))
		_label(bell,Vector3(1,.81,-.19),"SHIFT BELL   /   WAY OUT",0)
		_lamp(bell,Vector3(2,.33,.15),Color("ffc162"))

	func refresh(blocks:Node)->void:
		house.visible=blocks.get_cell(Vector3i(to_global(Vector3(-11.5,1.5,23.5)).floor()))!=0
		bell.visible=blocks.get_cell(Vector3i(to_global(Vector3(9.5,-4.5,50.5)).floor()))!=0

	func ring()->bool:
		if Time.get_ticks_msec()-last_ring<1200:return false
		last_ring=Time.get_ticks_msec()
		var motion:=create_tween()
		motion.tween_property(bell,"rotation:z",.25,.12)
		motion.tween_property(bell,"rotation:z",-.17,.2)
		motion.tween_property(bell,"rotation:z",.08,.22)
		motion.tween_property(bell,"rotation:z",0.,.24)
		return true
