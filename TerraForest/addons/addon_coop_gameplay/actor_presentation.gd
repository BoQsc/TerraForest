# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/replication_source.gd"
## Two native typed values per actor: public held item and accepted action tick.
## Inventories, tool wear and gameplay mutations remain in their original owners.
var _profiles:WeakRef
var _motion:WeakRef
var _scene:WeakRef
var _authority:=false
var _actors:Dictionary={}
var _visuals:Dictionary={}
var _tick:=0
func prepare(context:RefCounted,profiles:RefCounted)->bool:
	_profiles=weakref(profiles);required=true;world_view_required=true
	return register_source(context,context.package_id+".carried") and profiles.bind_presentation(self) and context.provide("player.presentation",identity,self) and context.provide("player.avatar.default",context.package_id+".avatar",self)
func create_avatar(_entity:int,_generation:int)->Node3D:
	var scene:Node=_scene.get_ref() if _scene!=null else null
	var provider:String=scene.player_view.selection.active if scene and scene.get("player_view") else "lab"
	var avatar=load("res://addons/characters/runtime/remote_avatar.gd").new(provider)
	if scene!=null and scene.get("player_hud")!=null:avatar.item_catalog=scene.player_hud.addon_catalog
	return avatar
func begin(scene:Node,authority:bool)->bool:
	if scene==null or native_owner!=null:return false
	var scope:RefCounted=_scope.get_ref() if _scope!=null else null
	if scope==null:return false
	for provider:Dictionary in scope.world.packages.entries("replication.source"):
		if provider.value.has_method("presentation_views"):_motion=weakref(provider.value);break
	if _motion==null:return false
	_scene=weakref(scene);_authority=authority
	return bind_owner(ClassDB.instantiate("NativeReplicatedValues"))
func admit_actor(principal:int,entity:int,generation:int,_local:bool)->bool:
	if _actors.has(principal) or entity<1 or generation<1:return false
	_actors[principal]={"entity":entity,"generation":generation,"slot":-1,"inventory":null,"revision":-1,"item":0,"action":0}
	return true
func select(state:Dictionary,slot:int)->Dictionary:
	if not _authority or native_owner==null or not _actors.has(state.get("principal",0)):return {"ok":false,"reason":"Public player view unavailable"}
	var row:Dictionary=_actors[state.principal]
	if state.get("generation",0)!=row.generation or not state.get("inventory") is RefCounted or slot< -1 or slot>=32:return {"ok":false,"reason":"Invalid held slot"}
	var inventory:RefCounted=state.inventory
	# A selected slot is a read of the current authoritative inventory, not an
	# inventory transaction. Its contents can change while this intent travels.
	row.inventory=weakref(inventory);row.slot=slot;row.revision=-1;_refresh(row)
	_publish(row,state.origin)
	return {"ok":true,"changed":false,"revision":inventory.get_revision()}
func action(state:Dictionary,placing:bool=false)->void:
	if not _authority or not _actors.has(state.get("principal",0)):return
	var row:Dictionary=_actors[state.principal]
	if row.generation!=state.get("generation",0):return
	row.action=-maxi(1,_tick) if placing else maxi(1,_tick)
	_publish(row,state.origin)

# Only the already replicated swing tick is public. Spectators can match
# the shovel contact to that cue without seeing a ticket or inventory slot.
func shovel_action(principal:int)->int:
	var row:Dictionary=_actors.get(principal,{})
	return maxi(0,row.action) if row.get("item")==5 else 0

func _refresh(row:Dictionary)->void:
	var inventory:RefCounted=row.inventory.get_ref() if row.inventory!=null else null
	if inventory==null:row.item=0;return
	var revision:int=inventory.get_revision()
	if row.revision==revision:return
	row.revision=revision;row.item=0
	if row.slot>=0:
		var selected:Dictionary=inventory.snapshot().slots[row.slot]
		if selected.count>0:row.item=int(selected.item)
func _publish(row:Dictionary,position:Vector3)->void:
	if not position.is_finite():return
	var cell:=position.snapped(Vector3(4,4,4))
	for index in 2:
		var key:int=row.entity*2+index;var value:int=row.item if index==0 else row.action
		var previous:Dictionary=native_owner.get_value(key)
		if not previous.get("ok",false) or previous.generation!=row.generation or previous.value!=value or previous.position!=cell:native_owner.set_value(key,row.generation,cell,value)
func simulate(tick:int,_view:int)->bool:
	_tick=tick
	if not _authority:return true
	var motion:RefCounted=_motion.get_ref() if _motion!=null else null
	if motion==null:return false
	for principal:int in _actors:
		var row:Dictionary=_actors[principal];var before:int=row.item;_refresh(row)
		if before!=row.item or tick%12==0:_publish(row,motion.interest_position(principal))
	return true
func present(_delta:float)->void:
	var motion:RefCounted=_motion.get_ref() if _motion!=null else null
	var scene:Node=_scene.get_ref() if _scene!=null else null
	if motion==null or scene==null or native_owner==null:return
	var views:Dictionary=motion.presentation_views();var alive:Dictionary={}
	for entity:int in views:
		var view:Dictionary=views[entity];var held:Dictionary=native_owner.get_value(entity*2)
		if not held.get("ok",false) or held.generation!=view.generation or not held.value is int:continue
		if view.node.has_method("present_carried"):
			var action:Dictionary=native_owner.get_value(entity*2+1)
			var cue:int=action.value if action.get("ok",false) and action.generation==view.generation and action.value is int else 0
			var elapsed:=fposmod(motion.presentation_tick()-absf(float(cue)),4294967296.0) if cue!=0 else -1.0
			if view.node.present_carried(held.value,cue,elapsed):continue
		if preload("res://addons/player_runtime/item_catalog.gd").placement_only(held.value):continue
		alive[entity]=true
		var root:Node3D=_visuals[entity].root.get_ref() if _visuals.has(entity) else null
		if root==null or root.get_parent()!=view.node:
			if root!=null:root.queue_free()
			root=Node3D.new();root.name="CarriedItem";view.node.add_child(root);root.position=Vector3(.32,-.4,-.35)
			var mesh:=MeshInstance3D.new();root.add_child(mesh)
			_visuals[entity]={"root":weakref(root),"mesh":weakref(mesh),"item":-1}
		var visual:Dictionary=_visuals[entity]
		if visual.item!=held.value:
			var mesh:Mesh=scene.pickups.meshes.get(held.value,scene.pickups.meshes.get(0)) if scene.get("pickups")!=null else null
			var instance:MeshInstance3D=visual.mesh.get_ref()
			instance.mesh=mesh;instance.visible=held.value>0 and mesh!=null;visual.item=held.value
			if mesh!=null:
				var size:float=float(mesh.get_meta("authored_scale",1.0));instance.scale=Vector3.ONE*size;instance.position=-mesh.get_aabb().get_center()*size
		root.rotation=Vector3(0,0,-.35)
		var cue:Dictionary=native_owner.get_value(entity*2+1)
		var tick:float=motion.presentation_tick()
		if cue.get("ok",false) and cue.generation==view.generation and cue.value is int and cue.value!=0 and tick>=0:
			var elapsed:=fmod(tick-absf(float(cue.value))+4294967296.0,4294967296.0)
			var duration:=18.0 if cue.value<0 else 36.0
			if elapsed<duration:root.rotation.x=-sin(elapsed/duration*PI)*1.1
	for entity:int in _visuals.keys():
		if not alive.has(entity):
			var root:Node3D=_visuals[entity].root.get_ref()
			if root!=null:root.queue_free()
			_visuals.erase(entity)
func retire_actor(principal:int,entity:int,generation:int)->void:
	if not _actors.has(principal) or _actors[principal].entity!=entity or _actors[principal].generation!=generation:return
	_actors.erase(principal)
	if _authority and native_owner!=null:
		native_owner.erase_value(entity*2,generation);native_owner.erase_value(entity*2+1,generation)
func stop()->void:
	for row:Dictionary in _visuals.values():
		var root:Node=row.root.get_ref()
		if root!=null:root.queue_free()
	_visuals.clear();_actors.clear();_scene=null;_motion=null;_tick=0;super.stop()
