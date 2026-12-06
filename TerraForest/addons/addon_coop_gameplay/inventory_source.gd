# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/replication_source.gd"
var _profiles:WeakRef
var _scene:WeakRef
var _authority:=false
var _received:=false
var _component:="inventory"
var _native_class:="NativeSessionInventory"
var _state_section:="player_loadout"
var _receiver_profile:=0
var _revision_method:StringName=&"snapshot"
func prepare(context:RefCounted,profiles:RefCounted,component:String="inventory",native_class:String="NativeSessionInventory",state_section:String="player_loadout",revision_method:StringName=&"snapshot")->bool:
	_profiles=weakref(profiles);world_view_required=true;required=true
	_component=component;_native_class=native_class;_state_section=state_section
	_revision_method=revision_method
	return register_source(context,context.package_id+"."+component) and profiles.bind_private_source(component,self)
func begin(scene:Node,authority:bool)->bool:
	if scene==null or native_owner!=null:return false
	_scene=weakref(scene);_authority=authority
	var profiles:RefCounted=_profiles.get_ref() if _profiles!=null else null
	if profiles==null:return false
	if _component=="inventory":
		if "player_hud" in scene and not profiles.bind_controls(scene.player_hud):return false
		if "construction_inventory" in scene and not profiles.bind_construction(scene.construction_inventory):return false
		if scene.get("motion_driver")!=null:scene.motion_driver.refresh_authority_ui()
		if "player_hud" in scene and scene.get("motion_driver")!=null:scene.player_hud.enabled=scene.motion_driver.inventory_available() and not scene.session_menu.visible_ui()
		if "world_attack" in scene and "player_hud" in scene and not profiles.bind_attack(scene.world_attack):return false
		if profiles.containers()!=null:profiles.containers().bind_scene(scene,authority)
	var owner:RefCounted=ClassDB.instantiate(_native_class)
	if owner==null:return false
	if owner.has_method("configure"):
		var scope:RefCounted=_scope.get_ref();var schema:Object=scope.world.state_owner(_state_section)
		if schema==null or not owner.configure(schema,_revision_method):return false
	return bind_owner(owner)
func bind_profile(principal:int,profile:int)->bool:
	var profiles:RefCounted=_profiles.get_ref() if _profiles!=null else null
	if profiles==null or native_owner==null:return false
	if _authority:
		var owners:Dictionary=profiles.owners(principal)
		return owners.get("ok",false) and owners.profile==profile and owners.has(_component) and native_owner.bind_owner(profile,owners[_component])
	if _receiver_profile>0:return _receiver_profile==profile
	var scope:RefCounted=_scope.get_ref() if _scope!=null else null
	var context:RefCounted=scope.world if scope!=null else null
	var owner:Object=context.state_owner(_state_section) if context!=null else null
	if owner==null or not native_owner.bind_receiver(profile,owner):return false
	_receiver_profile=profile;return true
func received()->void:
	_received=true
	var scene:Node=_scene.get_ref() if _scene!=null else null
	if scene!=null and "player_hud" in scene:
		if _component=="inventory":
			scene.player_hud.authoritative_inventory_received()
			for key:String in ["storage","pack_storage"]:
				if key in scene and scene.get(key).opened:scene.get(key).refresh()
		elif _component=="progression":
			scene.player_hud.authoritative_progression_received()
		elif _component=="equipment":scene.player_hud.authoritative_equipment_received()
		elif _component=="survival":scene.player_hud.authoritative_survival_received()
func baseline_ready()->bool:return _received
func simulate(tick:int,_view:int)->bool:
	var profiles:RefCounted=_profiles.get_ref() if _profiles!=null else null
	if _component=="inventory" and profiles!=null:
		if _authority:profiles.advance_gather()
		profiles.advance_actions(tick)
	if _component=="survival" and profiles!=null and _authority and tick%60==0:profiles.advance_survival()
	if _component=="inventory" and profiles!=null and profiles.containers()!=null and tick%3==0:profiles.containers().advance()
	return true
func stop()->void:
	var profiles:RefCounted=_profiles.get_ref() if _profiles!=null else null
	if profiles!=null:profiles.source_stopped(self)
	_scene=null;_received=false;_receiver_profile=0;super.stop()
