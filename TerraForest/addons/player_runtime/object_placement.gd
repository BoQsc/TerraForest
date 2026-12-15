# SPDX-License-Identifier: 0BSD
extends Node3D
const Catalog=preload("res://addons/player_runtime/carried_object_catalog.gd")
const Barrel=preload("res://addons/player_runtime/combat_barrel.gd")
var game:Node
var action_input_owned:Callable
var entries:Dictionary={}
var free_placement:=false
var quarter_turns:=0
var preview:=MeshInstance3D.new()
var cells:=MultiMeshInstance3D.new()
var tint:=StandardMaterial3D.new()
var clock:=0.0
var last_item:=-1
var last_target:Dictionary={}
var probe:=Placement.new()
func prepare(host:Node)->void:
	game=host
	action_input_owned=func()->bool:return Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
	for item:int in Catalog.ITEMS:
		var entry:=Catalog.entry_for(item,game.model_entries())
		if not entry.is_empty():entries[item]=entry
	entries[222]={"mesh":Barrel.mesh(),"collection":game.combat.barrels,"scale":Vector3.ONE}
	tint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	preview.material_override=tint;preview.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(preview)
	var wire:=ImmediateMesh.new();wire.surface_begin(Mesh.PRIMITIVE_LINES)
	for axis in 3:
		for a in [-.5,.5]:
			for b in [-.5,.5]:
				var start:=Vector3.ZERO;start[axis]=-.5;start[(axis+1)%3]=a;start[(axis+2)%3]=b
				var end:=start;end[axis]=.5;wire.surface_add_vertex(start);wire.surface_add_vertex(end)
	wire.surface_end()
	cells.multimesh=MultiMesh.new();cells.multimesh.transform_format=MultiMesh.TRANSFORM_3D;cells.multimesh.mesh=wire
	cells.multimesh.instance_count=64;cells.multimesh.visible_instance_count=0;cells.material_override=tint
	cells.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(cells);hide()
func active()->bool:
	if game!=null and game.motion_driver!=null and (not game.construction_inventory.object_request.is_valid() or game.structure_mode or game.motion_driver.seated()):return false
	return game!=null and Catalog.supports(game.equipped_tool) and game.combat.active() and not game.player_life.dead and not game.session_menu.developer and not game.world_vehicle.driving and not game.player_view.entry.blocks_actions() and action_input_owned.is_valid() and action_input_owned.call()
static func occupied_cells(bounds:AABB)->Array[Vector3i]:
	var result:Array[Vector3i]=[]
	var low:=Vector3i((bounds.position+Vector3.ONE*.5+Vector3.ONE*.00001).floor())
	var high:=Vector3i((bounds.end+Vector3.ONE*.5-Vector3.ONE*.00001).floor())
	if (high.x-low.x+1)*(high.y-low.y+1)*(high.z-low.z+1)>64:return result
	for y in range(low.y,high.y+1):
		for z in range(low.z,high.z+1):
			for x in range(low.x,high.x+1):result.append(Vector3i(x,y,z))
	return result
func target()->Dictionary:
	if not entries.has(game.equipped_tool):return {"ok":false,"reason":"Object model unavailable"}
	var result:=probe.query(game,entries[game.equipped_tool],game.player,game.camera.global_position,-game.camera.global_basis.z,quarter_turns,free_placement)
	if result.ok and game.equipped_tool==222 and game.combat.barrels.region_stats().logical_instances>=256:
		result.ok=false;result.reason="Barrel limit reached"
	return result

## Both the preview and the authority use this query. It needs no local camera,
## HUD or preview nodes, including when a dedicated server owns the world.
class Placement extends RefCounted:
	const Site=preload("res://addons/structures/construction_target.gd")
	const Mount=preload("res://addons/structures/wall_object_placement.gd")
	var shape:=BoxShape3D.new()
	var overlap:=PhysicsShapeQueryParameters3D.new()
	func _init()->void:overlap.shape=shape
	func query(world:Node,entry:Dictionary,body:CharacterBody3D,start:Vector3,direction:Vector3,turns:int,free_mode:bool)->Dictionary:
		var excluded:Array[RID]=[body.get_rid()]
		var hit:Dictionary=world.structures.blocks.raycast_scene(start,start+direction*4,15,excluded)
		if hit.is_empty():return {"ok":false,"reason":"Aim at nearby ground or a building surface"}
		var wall:bool=entry.get("mount","floor")=="wall"
		var result:Dictionary
		if wall:
			result=Mount.target(entry,hit,0.0 if free_mode else 0.1,turns)
			result.ok=false
			if not result.has("transform"):return result
			if not Site.ready(world,result.bounds.grow(0.16)):result.reason="Placement area is still loading";return result
			if not Mount.supported(world.structures.blocks,entry,result.transform,excluded):result.reason="Mounting points need solid wall support";return result
		else:
			var basis:=Basis(Vector3.UP,turns*PI*.5)*Basis.from_scale(entry.scale)
			var local:AABB=Transform3D(basis,Vector3.ZERO)*entry.mesh.get_aabb()
			var anchor:Vector3=hit.position
			if not free_mode:anchor.x=roundf(anchor.x);anchor.z=roundf(anchor.z)
			anchor.y-=local.position.y
			result={"ok":false,"reason":"Placement area is still loading","transform":Transform3D(basis,anchor),"bounds":AABB(anchor+local.position,local.size)}
			if not Site.ready(world,result.bounds):return result
			var fit:Dictionary=world.structures.blocks.placement_support(result.bounds,hit.position,false,false,excluded)
			if not fit.ok:result.reason=fit.reason;return result
			result.transform.origin.y+=float(fit.offset_y);result.bounds.position.y+=float(fit.offset_y)
			if not Site.ready(world,result.bounds):return result
		var bounds:AABB=result.bounds
		if not world.construction_site_ready(bounds):result.reason="Move clear of the placement";return result
		for protected:AABB in world.construction_protections():
			if bounds.intersects(protected):result.reason="Move clear of the placement";return result
		overlap.exclude=excluded
		# Only floor support permits a small inset at the fitted contact surface.
		for mask:int in ([15] if wall else [14,1]):
			var inset:=0.0 if wall else (.04 if mask==14 else .12)
			shape.size=bounds.size*.96 if wall else Vector3(bounds.size.x*.96,maxf(.01,bounds.size.y-inset),bounds.size.z*.96)
			overlap.transform=Transform3D(Basis.IDENTITY,bounds.get_center()+Vector3.UP*inset*.5)
			overlap.collision_mask=mask
			if not world.get_world_3d().direct_space_state.intersect_shape(overlap,1).is_empty():
				result.reason="Object overlaps terrain or another placement";return result
		result.entry=entry
		result.protection=AABB(body.global_position+Vector3(-.4,0,-.4),Vector3(.8,1.8,.8))
		result.records=preload("res://addons/structures/paving_catalog.gd").records([entry.collection.global_transform.affine_inverse()*result.transform])
		result.ok=entry.collection.can_insert_instance(result.records,result.protection)
		result.reason="" if result.ok else "Object overlaps another placement or capacity is reached"
		return result

func refresh()->void:
	if not active():hide();last_target={};return
	show()
	if last_item!=game.equipped_tool:
		last_item=game.equipped_tool;preview.mesh=entries[last_item].mesh if entries.has(last_item) else null
	last_target=target();preview.visible=last_target.has("transform");cells.multimesh.visible_instance_count=0
	if not preview.visible:return
	preview.global_transform=last_target.transform
	tint.albedo_color=Color(.25,1,.6,.48) if last_target.ok else Color(1,.25,.18,.48)
	var occupied:=occupied_cells(last_target.bounds)
	for index in occupied.size():cells.multimesh.set_instance_transform(index,Transform3D(Basis.IDENTITY,Vector3(occupied[index])))
	cells.multimesh.visible_instance_count=occupied.size()
func place()->bool:
	if not active() or not game.combat.can_use():return false
	if game.motion_driver!=null:
		var hud:Node=game.player_hud
		var receipt:Dictionary=game.construction_inventory.object_request.call(hud.active_slot,game.equipped_tool,quarter_turns,free_placement,hud.inventory.snapshot().revision)
		game._show_lake_notice(receipt.get("reason","Placement unavailable"))
		if receipt.ok and not receipt.get("pending",false):hud.refresh()
		clock=0
		return receipt.ok
	# Recompute admission at the click; a displayed preview is never a receipt.
	var selected:=target()
	if not selected.get("ok",false):game._show_lake_notice(selected.get("reason","Placement unavailable"));return false
	var entry:Dictionary=selected.entry
	var id:int=game.construction_inventory.place_model(game.model_tool.history,entry.collection,game.player_hud.inventory,selected.records,selected.protection,PackedInt64Array([game.equipped_tool,1]))
	if id<=0:game._show_lake_notice("Placement changed or no carried object remains");return false
	game.terrain.changed_since_save=true
	game.player_hud.refresh()
	game.tool_view.place()
	clock=0
	return true
func handle_input(event:InputEvent)->bool:
	if not active():return false
	if event is InputEventKey and event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
		if event.physical_keycode==KEY_H:
			free_placement=not free_placement;clock=0;game._show_lake_notice("Objects: free placement" if free_placement else "Objects: building-grid placement");return true
		if event.physical_keycode==KEY_R:quarter_turns=(quarter_turns+1)%4;clock=0;return true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		if event.pressed:place()
		return true
	return false
func _process(delta:float)->void:
	if not active():hide();return
	clock-=delta
	if clock<=0:clock=.05;refresh()
