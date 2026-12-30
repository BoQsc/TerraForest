# SPDX-License-Identifier: 0BSD
extends RefCounted
## Only the authoring compiler reads JSON. Runtime order is the stable map
## marker order. Placement and publication use the same persistent Place IDs.
const Index=preload("world_index.gd")
const ENABLED=Index.ENABLED
const NO_FIT="No surveyed site meets clearance and grading budgets"

static func select_sites(generator:int,review_marker:int=0) -> Array:
	var entries:=[]
	for row:Dictionary in Index.ENTRIES:
		if generator<row.generator:continue
		if row.site.ENABLED or row.marker==review_marker:entries.append(row)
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
