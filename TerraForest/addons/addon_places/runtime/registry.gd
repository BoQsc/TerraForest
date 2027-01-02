# SPDX-License-Identifier: 0BSD
extends RefCounted
## Only the authoring compiler reads JSON. Runtime order is the stable map
## marker order. Placement and publication use the same persistent Place IDs.
const Index=preload("world_index.gd")
const ENABLED=Index.ENABLED
const NO_FIT="No surveyed site meets clearance and grading budgets"

static func start_marker(start:Dictionary,id:String)->Dictionary:
	if start.get("id","")==id and not id.is_empty():return start
	for alternate:Dictionary in start.get("alternatives",[]):
		if alternate.id==id:return alternate
	return {}

static func select_sites(generator:int,review_marker:int=0,start_id:String="") -> Array:
	var entries:=[]
	for row:Dictionary in Index.ENTRIES:
		if generator<row.generator:continue
		if row.site.DATA.has("start"):
			# Starting places reserve their lot first, only when requested.
			if row.marker==review_marker or (row.site.ENABLED and not start_marker(row.site.DATA.start,start_id).is_empty()):
				entries.push_front(row)
		elif row.site.ENABLED or row.marker==review_marker:entries.append(row)
	return entries

static func cache_key(entries:Array) -> String:
	var suffix:=""
	for row:Dictionary in entries:
		suffix+="|"+row.id+row.site.identity()
	return suffix

static func fit(entries:Array,core:RefCounted,reserved:Array,works:Dictionary,seed_value:int,result:Dictionary,progress:RefCounted) -> Dictionary:
	# Each successful site contributes exclusions to the next survey via
	# works.segments. Stop on invalid data. No-fit is an ordinary omission.
	var placed:={}
	var skipped:={}
	for row:Dictionary in entries:
		if progress!=null:progress.record("Surveying "+row.label)
		var site:Dictionary=row.site.fit_region(core,reserved,works,seed_value)
		if not site.ok:
			if row.site.DATA.has("start"):
				return {"ok":false,"reason":row.label+" could not be placed safely. Choose another starting location. "+str(site.reason)}
			if site.reason!=NO_FIT:return site
			skipped[row.id]=site.reason
			continue
		placed[row.id]=site
	if not skipped.is_empty():result["skipped_sites"]=skipped
	if not placed.is_empty():result["placed_sites"]=placed
	return {"ok":true,"count":placed.size()}

static func markers(entries:Array,plan:Dictionary,places:Array) -> void:
	if not plan.has("placed_sites"):return
	for row:Dictionary in entries:
		if plan.placed_sites.has(row.id):places.append(row.site.marker(plan.placed_sites[row.id]))

static func lots(plan:Dictionary,entries:Array=Index.ENTRIES) -> Array:
	var out:=[]
	if plan.has("placed_sites"):
		for row:Dictionary in entries:
			if plan.placed_sites.has(row.id):out.append(row.site.lot(plan.placed_sites[row.id]))
	return out

# Stable across rotations, new sheet order and later additions. Bit 41 is the
# existing bounded indoor cohort. Bit 48 separates Places from house, mine,
# tower and expedition keys. Each marker has a single instance in a world.
const PLACE_RESIDENT:=1<<48
const POPULATION_LIMIT:=2756

static func encounter_key(marker:int,slot:int)->int:
	return PLACE_RESIDENT | (1<<41) | (marker<<8) | slot

static func encounter_plan(plan:Dictionary,seed_value:int,entries:Array=Index.ENTRIES)->Array:
	var placed:Dictionary=plan.get("placed_sites",{})
	var anchors:=[]
	for row:Dictionary in entries:
		if not row.site.ENABLED or not placed.has(row.id):continue
		var residents:Array=row.site.DATA.get("encounters",{}).get("residents",[])
		if residents.is_empty():continue
		var site:Dictionary=placed[row.id]
		var yaw:float=-site.rotation*PI*.5
		var basis:=Basis(Vector3.UP,yaw)
		var pivot:=Vector3(.5,0,.5)
		for resident:Dictionary in residents:
			var key:=encounter_key(row.marker,resident.slot)
			# Independent deterministic draws. Never advance the world's RNG.
			if resident.chance<100 and ("%d/%d"%[seed_value,key]).hash()%100>=resident.chance:continue
			var at:Array=resident.at
			var local:=Vector3(at[0],at[1]+.002,at[2])
			var point:=Vector3(site.origin)+pivot+basis*(local-pivot)
			anchors.append({"key":key,"position":point,"yaw":yaw+deg_to_rad(resident.yaw),
					"pose":2 if resident.state=="lying" else 1,"awake":resident.state=="awake",
					"optional":resident.chance<100,"slot":resident.slot})
	return anchors

# Run once after legacy registrations. The native store owns spatial queries,
# the sanctuary, vitals, sleep, streaming and saves. No per-frame spawner.
static func publish_encounters(store:RefCounted,plan:Dictionary,seed_value:int)->Dictionary:
	var anchors:=encounter_plan(plan,seed_value)
	var before:int=store.statistics().slots
	var spare:=maxi(0,POPULATION_LIMIT-before)
	var skipped:=0
	if anchors.size()>spare:
		# Protect legacy IDs first. Share remaining space between sites by
		# slot, preferring certain placements over chance rolls.
		anchors.sort_custom(func(a:Dictionary,b:Dictionary):
			if a.optional!=b.optional:return b.optional
			return a.key<b.key if a.slot==b.slot else a.slot<b.slot)
		skipped=anchors.size()-spare
		anchors.resize(spare)
	var result:={"ok":true,"added":0,"awake":0,"sleeping":0,"sanctuary":0,"capacity":skipped}
	if anchors.is_empty():return result
	var registered:Dictionary=store.register_sleepers(anchors)
	if not registered.ok:return registered
	result.added=registered.added
	for i in anchors.size():
		var id:int=registered.ids[i]
		if id==0:
			result.sanctuary+=1
			continue
		# The keyed native insert creates sleeping records. Only initialise
		# NEW awake slots, never overwrite a survivor, injury or death.
		if id<=before:continue
		if anchors[i].awake:
			var record:Dictionary=store.resident(id)
			if not store.update_resident(id,record.position,record.yaw,record.vitals,PackedByteArray()):
				return {"ok":false,"reason":"Could not initialise awake Place resident"}
			result.awake+=1
		else:result.sleeping+=1
	return result

# Only the creation task publishes supplies. The ordinary pickup store owns
# the saved identity, guest projection and collection, including empty saves.
static func publish_pickups(pickups:Node3D,plan:Dictionary,entries:Array=Index.ENTRIES)->bool:
	var placed:Dictionary=plan.get("placed_sites",{})
	for row:Dictionary in entries:
		if not row.site.ENABLED or not row.site.DATA.has("pickups") or not placed.has(row.id):continue
		var lot:Dictionary=placed[row.id]
		var turn:=Basis(Vector3.UP,-lot.rotation*PI*.5)
		var pivot:=Vector3(.5,0,.5)
		for item:Dictionary in row.site.DATA.pickups:
			var at:Array=item.at
			var center:=Vector3(at[0],at[1]+.17,at[2])
			var point:=Vector3(lot.origin)+pivot+turn*(center-pivot)
			if pickups.spawn(item.item,pickups.to_local(point))<=0:return false
	return true

# Native entities store a position, not a pose. Project authored single
# tools using the saved gate and one of the four possible room rotations.
# Guests receive a full stack even for a single tool. Use exact coordinates
# on both peers. Nearby thrown items keep their normal presentation.
static func wall_tools(entries:Array=Index.ENTRIES)->Dictionary:
	var tools:={}
	for row:Dictionary in entries:
		if not row.site.ENABLED:continue
		for item:Dictionary in row.site.DATA.get("pickups",[]):
			if not item.has("lean"):continue
			var a:Array=item.at
			var offset:=Vector3(a[0],a[1]+.17,a[2]-row.site.PROFILE[7])
			if not tools.has(item.item):tools[item.item]=[]
			tools[item.item].append({"marker":row.marker,"offset":offset,"turn":item.turn,"lean":item.lean})
	return tools

static func wall_tool_pose(region:RefCounted,tools:Array,point:Vector3)->Dictionary:
	if region==null:return {}
	for tool:Dictionary in tools:
		var gate:Vector3=region.get_place_position(tool.marker)
		if not gate.is_finite():continue
		for turn in 4:
			var predicted:Vector3=gate+Basis(Vector3.UP,-turn*PI*.5)*tool.offset
			if predicted.distance_squared_to(point)<.00000025:
				return {"turn":(turn+int(tool.turn))%4,"lean":tool.lean}
	return {}

# Transform authored woodland circles once, during generation only. The native
# ecosystem keeps its ordinary candidate grid, masks, harvest IDs and save data.
static func grove_regions(plan:Dictionary,entries:Array=Index.ENTRIES) -> PackedVector3Array:
	var regions:=PackedVector3Array()
	var lots_by_id:Dictionary=plan.get("placed_sites",{})
	for row:Dictionary in entries:
		if not row.site.ENABLED or not row.landscape or not lots_by_id.has(row.id):continue
		var placement:Dictionary=lots_by_id[row.id]
		var circles:Array=row.site.DATA.landscape.get("groves",[])
		# Use the same half-cell rotation pivot as the gate and placed blocks.
		var turn:=Basis(Vector3.UP,-placement.rotation*PI*.5)
		var pivot:=Vector3(.5,0,.5)
		for circle:Array in circles:
			var point:Vector3=Vector3(placement.origin)+pivot+turn*(Vector3(circle[0],0,circle[1])-pivot)
			point=point.round()
			# Native scatter owns centres inside the playable region. Never move
			# an off-map group to an unrelated position at the world boundary.
			if point.x<2 or point.x>1998 or point.z<2 or point.z>1998:continue
			regions.append(Vector3(point.x,circle[2],point.z))
	return regions

# Resolve an exact local frame from the saved gate and grove centres. This
# also works on the simulation host where no landscape nodes are created.
# Never infer orientation from camera, nearest road or visit order.
static func stand_frame(gate:Vector3,gate_z:float,circles:Array,saved:Dictionary)->Transform3D:
	var match_count:=0
	var result:=Transform3D.IDENTITY
	for turn in 4:
		var basis:=Basis(Vector3.UP,-turn*PI*.5)
		var frame:=Transform3D(basis,gate-basis*Vector3(0,0,gate_z))
		var hits:=0
		for circle:Array in circles:
			var point:Vector3=(frame*Vector3(circle[0],0,circle[1])).round()
			if point.x<2 or point.x>1998 or point.z<2 or point.z>1998:continue
			if not saved.has(Vector3i(int(point.x),int(circle[2]),int(point.z))):
				hits=0
				break
			hits+=1
		if hits>=2:
			result=frame
			match_count+=1
	return result if match_count==1 else Transform3D(Basis.IDENTITY,Vector3.INF)

static func stand_cells(region:RefCounted,packet:PackedByteArray,density:float,entries:Array=Index.ENTRIES)->Dictionary:
	# The native scatterer has already validated this snapshot. Only the
	# bounded grove prefix is needed, never the trailing shoreline program.
	var cells:={}
	if region==null or packet.size()<8 or density<=0.:return cells
	var count:=packet.decode_u32(4)
	if count<2 or count>32 or packet.size()<8+count*12:return cells
	var saved:={}
	for i in count:
		var at:=8+i*12
		saved[Vector3i(packet.decode_u32(at),packet.decode_u32(at+4),packet.decode_u32(at+8))]=true
	for row:Dictionary in entries:
		if not row.site.ENABLED or not row.landscape:continue
		var land:Dictionary=row.site.DATA.landscape
		if not land.has("trees"):continue
		var gate:Vector3=region.get_place_position(row.marker)
		if not gate.is_finite():continue
		var frame:=stand_frame(gate,row.site.PROFILE[7],land.groves,saved)
		if not frame.origin.is_finite():continue
		for stem:Array in land.trees:
			# Each Place owns 256 durable slots above the 36,864 wild IDs.
			# Identity stays independent of ordering, tree count and paging.
			var id:=int(row.marker)*256+int(stem[0])
			if float((id*48271)%65521)/65521.>=density:continue
			var point:=frame*Vector3(stem[1],0,stem[2])
			if point.x<2 or point.x>1998 or point.z<2 or point.z>1998:continue
			point.y=0.
			var key:=Vector2i(floori(point.x/64.),floori(point.z/64.))
			if not cells.has(key):cells[key]=[]
			cells[key].append([id,point,float((id*137)%360)*PI/180.,stem[3]])
	return cells

static func register_models(structures:Node3D) -> bool:
	for row:Dictionary in Index.ENTRIES:
		if not row.site.ENABLED or not row.props:continue
		var site:Script=row.site
		if not site.register(structures,site.read_models(site.PATH+"props.res")):return false
		var fixtures:Script=load(site.PATH+"fixtures.gd")
		if fixtures==null or not fixtures.define(structures):return false
	return true

# Reject the whole request on missing models or excess external sources.
# A Place must never lose its final fixture because of catalogue order.
static func append_lights(world:Node3D,sources:Array) -> bool:
	var additions:Array[Dictionary]=[]
	var available:int=Index.SOURCE_LIMIT-sources.size()
	if available<0:return false
	for row:Dictionary in Index.ENTRIES:
		if row.site.ENABLED and row.props:
			var fixtures:Script=load(row.site.PATH+"fixtures.gd")
			if fixtures==null or fixtures.LIGHTS.size()>available:return false
			var requested:Array=fixtures.light_sources(world,available)
			if requested.size()!=fixtures.LIGHTS.size():return false
			additions.append_array(requested)
			available-=requested.size()
	sources.append_array(additions)
	return true

static func add_landscapes(cover:Node3D) -> void:
	var finishes:=ground_paths()
	var owners:={}
	for row:Dictionary in Index.ENTRIES:
		if not row.site.ENABLED or not row.landscape:continue
		var grounds:Node3D=load(row.site.PATH+"landscape.gd").new()
		grounds.name=row.key.to_pascal_case()+"Grounds"
		var path:String=row.site.PATH+"ground.gdshaderinc"
		if finishes.has(path):owners[path]=grounds
		cover.add_child(grounds)
	if not owners.is_empty():
		var selection:=GroundSelection.new()
		selection.name="PlaceSurfaces"
		selection.owners=owners
		cover.add_child(selection)

# Navigation is only available after archive restoration. Choose layers
# before publication of the first surface, and again if the map changes.
# No frame callback, per-chunk work or shader switch on player approach.
class GroundSelection extends Node:
	var owners:Dictionary
	var paths:=PackedStringArray()
	var cover:Node3D

	func _ready()->void:
		cover=get_parent()
		cover.terrain.initialized.connect(_select)
		cover.road_regions.plan_changed.connect(_select)
		if cover.terrain.world_ready:_select(null)

	func _select(_event:Variant)->void:
		var terrain:Node3D=cover.terrain
		if not terrain.world_ready or terrain.stopping or not terrain.material is ShaderMaterial:return
		var chosen:=PackedStringArray()
		for path:String in owners:
			var owner:Node3D=owners[path]
			if not cover.road_regions.get_place_position(owner.spec.marker).is_finite():continue
			owner.layer_prefix="plot_" if chosen.is_empty() else "plot_"+str(chosen.size())+"_"
			chosen.append(path)
		if paths==chosen:return
		var shader:Shader=preload("res://addons/volumetric_terrain/runtime_assets.gd").load_terrain_shader(chosen)
		if shader==null:
			push_error("Cannot prepare the published Place surfaces")
			return
		terrain.material.shader=shader
		paths=chosen

static func ground_paths() -> PackedStringArray:
	var paths:=PackedStringArray()
	for row:Dictionary in Index.ENTRIES:
		if row.site.ENABLED and row.finish:paths.append(row.site.PATH+"ground.gdshaderinc")
	return paths
