# SPDX-License-Identifier: 0BSD
# Local display preference only. The save and multiplayer item IDs stay intact.
extends RefCounted

const WeaponView=preload("weapon_view.gd")
const Library=preload("res://addons/tf_content/asset_library.gd")
static var ASSETS:=Library.role_map("clyoan","first_person")
static var TITLES:=Library.role_map("clyoan","title")
const DEFAULT:=true
const Parts=preload("res://addons/player_runtime/first_person_parts.gd")
const PREVIOUS_BODY:="res://addons/addon_character_calibration/survivor.res"
var _borrowed:Parts
var enabled:=DEFAULT
var settings_path:=""
var _world_item:=0
var _carry_only:=false
var toggle:CheckButton
var host:Node
var view:WeaponView
const Cache=preload("res://addons/player_runtime/presentation_cache.gd")
var _views:=Cache.new()
var _resources:Dictionary
var _pending:Dictionary
var _carried:Dictionary
var _warming:WeaponView
var _warm_queue:Array[int]=[]
var _failed:Dictionary

func prepare(combat:Node,path:String)->void:
	host=combat
	settings_path=path
	var config:=ConfigFile.new()
	if not path.is_empty() and config.load(path)==OK:
		var value:Variant=config.get_value("weapons","clyoan",DEFAULT)
		if value is bool:enabled=value
	Library.preferences.enable("clyoan",enabled)
	host.game.tool_view.equipped.connect(_equipped)
	host.tree_exiting.connect(_shutdown)

func add_control(parent:Control)->void:
	toggle=CheckButton.new()
	toggle.name="ClyoanWeapons"
	toggle.text="Clyoan weapons · VORAN and KORVEN"
	toggle.tooltip_text="Use VORAN for PX9 and KORVEN for Ranger AR on Survivor, inventory icons and dropped weapons. Ammunition stays the same."
	toggle.button_pressed=enabled
	toggle.toggled.connect(set_enabled)
	parent.add_child(toggle)
	if parent.has_node("PlannedDeprecations"):
		parent.move_child(toggle,parent.get_node("PlannedDeprecations").get_index()-2)

func set_enabled(value:bool)->void:
	if not settings_path.is_empty():
		var config:=ConfigFile.new()
		var error:=config.load(settings_path)
		if error==OK or error==ERR_FILE_NOT_FOUND:
			config.set_value("weapons","clyoan",value)
			error=config.save(settings_path)
		if error!=OK:
			toggle.set_pressed_no_signal(enabled)
			host.game._show_lake_notice("Could not save weapon selection")
			return
	enabled=value
	Library.preferences.enable("clyoan",value)
	if _world_item:_label(_world_item,false)
	if toggle:toggle.set_pressed_no_signal(value)
	host.game.player_view.prepare_equipment(true)
	sync()
	if view:host.game._show_lake_notice(hint())

func hint()->String:
	if host.game.equipped_tool==8:return "KORVEN · Hold left for automatic fire · Right to aim · R reload · G drop · Ranger cartridges"
	return "VORAN · Hold left to fire · Right to aim · R reload · I inspect · G drop · PX9 cartridges"

# A world weapon can remain visible after the fitted pair is released.
# Keep the belt and counter on the same viewer-local presentation.
func show_world_item(item:int,carry_only:bool)->void:
	var next:=item if item in TITLES else 0
	if _world_item==next and (not next or _carry_only==carry_only):return
	var previous:=_world_item
	_world_item=next
	_carry_only=carry_only
	if not view:_label(next if next else previous,false)

func _label(item:int,active:bool)->void:
	var hud:Node=host.game.player_hud
	if not is_instance_valid(hud) or host.game.shutdown_requested:return
	var world:bool=not active and enabled and _world_item!=0 and _world_item==host.game.equipped_tool
	if world:
		item=_world_item
		active=true
	hud.weapon_carry_only=world and _carry_only
	hud.equipped_weapon_name=TITLES[item] if active else ""
	hud.equipped_weapon_id=item if active else 0
	# On a live character switch the camera can become current one tick
	# after equip. Correct only the pending weapon notice.
	var game:Node=host.game
	if Time.get_ticks_msec()<game._lake_notice_until:
		if active and not hud.weapon_carry_only and game._lake_notice==game.session_menu.DESCRIPTIONS.get(item):
			game._show_lake_notice(hint())
		elif (not active or hud.weapon_carry_only) and game._lake_notice.begins_with(TITLES[item]+" · "):
			game._lake_notice_until=0
	if not hud.equipping_inventory:hud.refresh.call_deferred()

func _equipped(item:int)->void:
	if item in ASSETS and enabled:sync()
	else:withdraw()

func withdraw()->void:
	if not is_instance_valid(view):return
	_release()

func _release()->void:
	if not is_instance_valid(view):return
	if view.tree_exiting.is_connected(_release):view.tree_exiting.disconnect(_release)
	var item:=view.current
	if host.reload_weapon==item:host.cancel_reload()
	view.unmount()
	Cache.park(view)
	view=null
	if _borrowed:
		var renderer:Node=host.game.first_person_view
		if is_instance_valid(renderer) and renderer.parts==_borrowed:
			renderer.parts=null
			_borrowed.dispose()
		_borrowed=null
	_label(item,false)

func available()->bool:
	var game:Node=host.game
	var item:int=game.equipped_tool
	if not enabled or item not in ASSETS or _failed.has(item) or game.character_driver==null:return false
	var c:Node3D=game.character_driver
	if game.motion_driver!=null or game.world_vehicle.driving or game.player_life.dead \
			or game.shutdown_requested or game.loading_active or not c.hands or not c.view.current:return false
	if c.body.survivor_library==PREVIOUS_BODY:
		# The earlier shipped Survivor exposes arm roots but has no tool
		# action presenter. Its hands never supply vertices to this weapon.
		return c.survivor and c.visible and c.first_person_parts_visible() and not c.custom \
			and not c.player.swimming and not c.player.climbing
	return not c.third and game.tool_view.presenter!=null and game.tool_view.presenter.available() \
		and game.first_person_view.parts!=null and game.first_person_view.parts.source==c

func _matches(character:Node3D,node:Node3D)->bool:
	if not node:return false
	if character.body.survivor_library==PREVIOUS_BODY:return true
	var hands:RefCounted=character.study_hands
	if not hands:return false
	var package:=hands.get_script().get_script_constant_map().get("Package") as Script
	return package!=null and package.ready() and node.get_meta("survivor_sha256","")==package.library.get_meta("source_sha256","")

# Refresh membership only when ownership changes. Multiple stacks share
# one model. Explicitly disabled addons do not request new resources.
func inventory_changed(items:Dictionary)->void:
	var game:Node=host.game
	if game.motion_driver!=null:return
	_carried.clear()
	for item:int in ASSETS:
		if items.has(item):_carried[item]=true
	if view and not _carried.has(view.current):withdraw()
	_views.retain(_carried)
	for item:int in _resources.keys():
		if not _carried.has(item):_resources.erase(item)
	if not enabled or not game.character_driver:return
	for item:int in _carried:
		if _resources.has(item):
			_instance(item)
		else:
			_request(item)

func _request(item:int)->void:
	if _pending.has(item) or _failed.has(item):return
	if ResourceLoader.load_threaded_request(ASSETS[item],"PackedScene")!=OK:
		_failed[item]=true
		return
	_pending[item]=true
	if not host.get_tree().process_frame.is_connected(_prepare_next):
		host.get_tree().process_frame.connect(_prepare_next)

func _shutdown()->void:
	if host.get_tree().process_frame.is_connected(_prepare_next):
		host.get_tree().process_frame.disconnect(_prepare_next)
	# Every accepted threaded request needs one retrieval, even on early quit.
	for item:int in _pending:ResourceLoader.load_threaded_get(ASSETS[item])
	_pending.clear()

func _prepare_next()->void:
	var game:Node=host.game
	for item:int in _pending.keys():
		var path:String=ASSETS[item]
		if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		var scene:=ResourceLoader.load_threaded_get(path) as PackedScene
		_pending.erase(item)
		if _carried.has(item) and enabled and game.character_driver and not game.shutdown_requested:
			if not scene:
				_failed[item]=true
				break
			_resources[item]=scene
			var actor:=_instance(item)
			if actor and game.loading_active:_warm_queue.append(item)
		break
	if _pending.is_empty():host.get_tree().process_frame.disconnect(_prepare_next)

# The normal loading cover lets each material draw once through the
# actual first-person pass without equipping it or changing inventory.
func warm_loading()->void:
	var game:Node=host.game
	if is_instance_valid(_warming):
		_warming.unmount()
		Cache.park(_warming)
	_warming=null
	if _warm_queue.is_empty():return
	if not enabled or not game.character_driver:
		_warm_queue.clear()
		return
	var renderer:Node=game.first_person_view
	if not renderer.parts or not game.character_driver.view.current or not game.loading_layer.visible or game.loading_layer.layer<=renderer.canvas.layer:
		_warm_queue.clear()
		return
	var actor:=_views.find(_warm_queue.pop_front(),game.character_driver.view) as WeaponView
	if actor:
		_warming=actor
		actor.mount(renderer.parts,false)
		actor._process(actor.DRAW)
		Cache.wake(actor)

func previewing()->bool:
	return is_instance_valid(_warming) and host.game.loading_layer.visible \
		and host.game.loading_layer.layer>host.game.first_person_view.canvas.layer

func warming()->bool:
	return enabled and (not _pending.is_empty() or _warming!=null or not _warm_queue.is_empty())

func leave_character()->void:
	show_world_item(0,false)
	withdraw()
	if is_instance_valid(_warming):_warming.unmount()
	_warming=null
	_warm_queue.clear()
	_views.retain({})
	_failed.clear()

func _instance(item:int)->WeaponView:
	var game:Node=host.game
	var eye:Node3D=game.character_driver.view
	var actor:=_views.find(item,eye) as WeaponView
	if actor:return actor
	if not _resources.has(item):
		# A pickup can arrive before the HUD reports its new revision.
		if not _carried.has(item):game.player_view.prepare_equipment()
		if _carried.has(item):_request(item)
		return null
	var scene:PackedScene=_resources.get(item)
	var node:Node3D=scene.instantiate() if scene else null
	if not _matches(game.character_driver,node):
		if node:node.free()
		_failed[item]=true
		game._show_lake_notice(TITLES[item]+" unavailable for this Survivor build. Use Original.")
		return null
	actor=WeaponView.new()
	actor.current=item
	actor.name="Clyoan"+TITLES[item]
	actor.rifle_reload_finished.connect(host.finish_reload)
	actor.handgun_event.connect(game.tool_view.human.handgun_event.emit)
	_views.add(item,eye,actor)
	actor.prepare(node)
	return actor

func sync()->void:
	var game:Node=host.game
	var item:int=game.equipped_tool
	if is_instance_valid(view) and view.current!=item:withdraw()
	if not available():
		withdraw()
		return
	if is_instance_valid(view):return
	var actor:=_instance(item)
	if not actor:return
	if not game.first_person_view.parts:
		var p:Dictionary=game.character_driver.body.parts
		_borrowed=Parts.new(game.character_driver,[p.UpperArmL,p.UpperArmR,p.ForearmL,p.ForearmR,p.HandL,p.HandR])
		game.first_person_view.parts=_borrowed
	view=actor
	view.mount(game.first_person_view.parts,item==9 and host.displayed_count(9)==0)
	Cache.wake(view)
	view.tree_exiting.connect(_release)
	_label(item,true)
