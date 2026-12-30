# SPDX-License-Identifier: 0BSD
# Local display preference only. The save and multiplayer item IDs stay intact.
extends RefCounted

const WeaponView=preload("weapon_view.gd")
const ASSETS:={9:"res://addons/addon_clyoan_weapons/voran.scn",8:"res://addons/addon_clyoan_weapons/korven.scn"}
const TITLES:={9:"VORAN",8:"KORVEN"}
const DEFAULT:=true
const Parts=preload("res://addons/player_runtime/first_person_parts.gd")
const PREVIOUS_BODY:="res://addons/addon_character_calibration/survivor.res"
var _borrowed:Parts
var enabled:=DEFAULT
var settings_path:=""
var toggle:CheckButton
var host:Node
var view:WeaponView
var _resources:Dictionary
var _failed:Dictionary

func prepare(combat:Node,path:String)->void:
	host=combat
	settings_path=path
	var config:=ConfigFile.new()
	if not path.is_empty() and config.load(path)==OK:
		var value:Variant=config.get_value("weapons","clyoan",DEFAULT)
		if value is bool:enabled=value
	host.game.tool_view.equipped.connect(_equipped)

func add_control(parent:Control)->void:
	toggle=CheckButton.new()
	toggle.name="ClyoanWeapons"
	toggle.text="Clyoan weapons · VORAN and KORVEN"
	toggle.tooltip_text="With Survivor in first person, equip PX9 for VORAN or Ranger AR for KORVEN. Each uses its usual cartridges."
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
	if toggle:toggle.set_pressed_no_signal(value)
	sync()
	if view:host.game._show_lake_notice(hint())

func hint()->String:
	if host.game.equipped_tool==8:return "KORVEN · Hold left for automatic fire · Right to aim · R reload · G drop · Ranger cartridges"
	return "VORAN · Hold left to fire · Right to aim · R reload · I inspect · G drop · PX9 cartridges"

func _label(item:int,active:bool)->void:
	var hud:Node=host.game.player_hud
	if not is_instance_valid(hud) or host.game.shutdown_requested:return
	hud.equipped_weapon_name=TITLES[item] if active else ""
	hud.equipped_weapon_id=item if active else 0
	# On a live character switch the camera can become current one tick
	# after equip. Correct only the pending weapon notice.
	var game:Node=host.game
	if Time.get_ticks_msec()<game._lake_notice_until:
		if active and game._lake_notice==game.session_menu.DESCRIPTIONS.get(item):
			game._show_lake_notice(hint())
		elif not active and game._lake_notice.begins_with(TITLES[item]+" · "):
			game._lake_notice_until=0
	if not hud.equipping_inventory:hud.refresh.call_deferred()

func _equipped(item:int)->void:
	if item in ASSETS and enabled:sync()
	else:withdraw()

func withdraw()->void:
	if not is_instance_valid(view):return
	var previous:=view
	_release()
	previous.queue_free()

func _release()->void:
	if not is_instance_valid(view):return
	if view.tree_exiting.is_connected(_release):view.tree_exiting.disconnect(_release)
	var item:=view.current
	if host.reload_weapon==item:host.cancel_reload()
	view.unmount()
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

func sync()->void:
	var game:Node=host.game
	var item:int=game.equipped_tool
	if is_instance_valid(view) and view.current!=item:withdraw()
	if not available():
		withdraw()
		return
	if is_instance_valid(view):return
	var path:String=ASSETS[item]
	if not _resources.has(item) and ResourceLoader.exists(path):_resources[item]=load(path) as PackedScene
	var scene:PackedScene=_resources.get(item)
	var node:Node3D=scene.instantiate() if scene else null
	if not _matches(game.character_driver,node):
		if node:node.free()
		_failed[item]=true
		game._show_lake_notice(TITLES[item]+" unavailable for this Survivor build. Use Original.")
		return
	if not game.first_person_view.parts:
		var p:Dictionary=game.character_driver.body.parts
		_borrowed=Parts.new(game.character_driver,[p.UpperArmL,p.UpperArmR,p.ForearmL,p.ForearmR,p.HandL,p.HandR])
		game.first_person_view.parts=_borrowed
	view=WeaponView.new()
	view.current=item
	view.name="Clyoan"+TITLES[item]
	view.rifle_reload_finished.connect(host.finish_reload)
	view.handgun_event.connect(game.tool_view.human.handgun_event.emit)
	game.character_driver.view.add_child(view)
	view.mount(node,game.first_person_view.parts,item==9 and host.displayed_count(9)==0)
	view.tree_exiting.connect(_release)
	_label(item,true)
