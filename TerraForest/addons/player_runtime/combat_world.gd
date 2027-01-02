# SPDX-License-Identifier: 0BSD
extends Node3D
signal firearm_impact(target:Dictionary)
var sound_stage:Node
var pistol_trial=preload("res://addons/player_runtime/pistol_trial.gd").new()
var pistol_reticle:Control
const WEAPON_ADDON:="res://addons/addon_clyoan_weapons/selection.gd"
var weapon_addon:RefCounted
var sever_random:=RandomNumberGenerator.new()
const Barrel=preload("res://addons/player_runtime/combat_barrel.gd")
const Ballistics = preload("bullet_path.gd")
const Glazing = preload("window_damage.gd")
const Durability=preload("res://addons/player_runtime/durability_catalog.gd")
const RIFLE:=7
const AMMO:=221
const WEAPONS={9:{"title":"PX9 ECLIPSE","ammo":228,"capacity":15,"interval":.22,"speed":170.0,"damage":28,"block_damage":10},7:{"title":"CARBINE","ammo":221,"interval":.4,"speed":180.0,"damage":35,"block_damage":18},8:{"title":"RANGER AR","ammo":223,"interval":.10,"speed":240.0,"damage":24,"block_damage":12}}
const PROJECTILE_LIMIT:=64
const FAST_DETONATIONS_PER_TICK:=16
const DENSE_DETONATIONS_PER_TICK:=4
const MIN_BARREL_DISTANCE:=384
const WORLD_BARREL_DISTANCE:=3072 # Covers the diagonal of the 2 km square world.
var game:Node
# Input ownership is supplied by the host, allowing non-mouse controllers and
# offscreen validation without changing the desktop pointer.
var action_input_owned:Callable
var state:RefCounted
var barrels:Node3D
var effects=preload("res://addons/player_runtime/destruction_effects.gd").new()
var integrity=preload("res://addons/player_runtime/structural_integrity.gd").new()
var projectiles:Array[Dictionary]=[]
var tracer_geometry:BoxMesh
var tracer_material:StandardMaterial3D
var detonations:Array[int]=[]
var _recovered_damage:Dictionary={}
var _recovered_models:Dictionary={}
var craters:=Barrel.CraterQueue.new()
var fast_chains:=false
var standard_chain_delay:=0.0
var barrel_distance:=WORLD_BARREL_DISTANCE
var warming_chain:=false
var chain_settings_path:="user://barrel_chains.cfg"
var blast_jobs:Array[Dictionary]=[]
var destruction_trace=preload("res://addons/player_runtime/destruction_trace.gd").new()
var destruction_coordinator:RefCounted
var native_blast_batches:=not OS.get_cmdline_user_args().has("--legacy-blast-batches")
var blast_water_settling:=true
var destruction_commit_active:=false
var reload_slot:=-1
var reload_epoch:=-1
var reload_weapon:=-1
var session_reload:Callable
var session_reload_request:=-1
var session_reload_pose:Callable
var session_fire:Callable
var session_effect:Callable
var session_blast:Callable
var session_hit:Callable
var _held_slot:=-1
var _held_item:=-1
var _aim_held:=false
var _session_next:=0
var session_counts:Dictionary={}
var reload_revision:=-1
var shot_random:=RandomNumberGenerator.new()
var epoch:=-1
var timer:=0.0
var next_shot:=0.0
var hits:=0
var shots:=0
var holes:Node3D
var glass := Glazing.new()
var projectile_surfaces := true
var surface_assets := {}
var surface_materials := {}
var explosions:=0
var destroyed_blocks:=0
var ammo_label:Control
var integrity_toggle:CheckButton
var restored_support_pending:=true
func prepare_impacts() -> void:
	holes=preload("res://addons/player_runtime/bullet_holes.gd").new()
	add_child(holes)
	glass.attach(game.structures.model(Glazing.KEY),game.structures.model(Glazing.CASEMENT))
	if projectile_surfaces:glass.prepare_pattern()
	for key: String in game.structures._models:
		surface_assets[game.structures._models[key]]=key

func prepare(host:Node)->bool:
	game=host;state=ClassDB.instantiate("NativeCombatState")
	if game.temporary_world or ProjectSettings.get_setting("terraforest/offscreen_session",false):
		chain_settings_path=""
	load_chain_setting()
	if ResourceLoader.exists(WEAPON_ADDON):
		var script:=load(WEAPON_ADDON) as Script
		if script and script.can_instantiate():
			weapon_addon=script.new()
			weapon_addon.prepare(self,game.player_view.selection.settings_path)
	pistol_trial.load_settings();sever_random.randomize()
	pistol_reticle=preload("res://addons/player_runtime/pistol_crosshair.gd").new()
	game.player_hud.add_child(pistol_reticle)
	game.player_hud.views_changed.connect(_bind_hud)
	# HUD construction follows combat preparation; bind the baseline on first tick.
	destruction_coordinator=ClassDB.instantiate("NativeDestructionCoordinator")
	action_input_owned=func()->bool:return Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
	if state==null or destruction_coordinator==null or barrels==null:return false
	game.terrain.edit_measured.connect(_trace_terrain_publication)
	game.terrain.edit_resolved.connect(_crater_resolved)
	game.lakes.settling_enabled=func()->bool:return blast_water_settling
	game.lakes.settling_active=func()->bool:return blast_water_settling and active()
	add_child(effects);effects.blocks=game.structures.blocks;integrity.attach(game,self)
	prepare_impacts()
	game.tool_view.human.rifle_reload_finished.connect(finish_reload)
	shot_random.randomize()
	var components:Array[Dictionary]=[
		{"name":"combat","capture":capture,"restore":restore,"validator":state,"empty":state.capture_storage_snapshot()},
		{"name":"barrel_craters_v1","capture":craters.capture_snapshot,"restore":craters.restore_snapshot,"validator":craters,"empty":PackedByteArray()}
	]
	return game.persistence.register_components(components)
func register_window_damage()->bool:
	# SaveStore restores in registration order. Window IDs must already exist
	# when glazing reconciles its records with the native placement batch.
	return game.persistence.register_component("window_damage_v1",glass.capture_snapshot,glass.restore_snapshot,glass,PackedByteArray(),true)
func capture()->PackedByteArray:
	# A reentrant save must not pair committed damage with the old job cursor.
	# The persistence coordinator rejects this capture and preserves its checkpoint.
	if destruction_commit_active:return PackedByteArray()
	if not state.set_blast_jobs(blast_jobs):push_error("Combat destruction queue could not be captured");return PackedByteArray()
	return state.capture_storage_snapshot()
func restore(bytes:PackedByteArray)->bool:
	if not state.restore_storage_snapshot(bytes):return false
	cancel_reload();clear_transients();integrity.reset()
	blast_jobs.assign(state.get_blast_jobs());epoch=game.terrain.epoch;restored_support_pending=true
	if integrity_toggle!=null:integrity_toggle.set_pressed_no_signal(state.integrity_enabled())
	return true
func add_pistol_controls(menu:CanvasLayer,parent:Node)->void:
	if weapon_addon:weapon_addon.add_control(menu.pages.get("Addons",parent))
	pistol_trial.add_controls(menu,parent)
func add_controls(menu:CanvasLayer,parent:Node)->void:
	var surfaces := CheckButton.new()
	surfaces.name="ProjectileSurfaces"
	surfaces.text="Bullet marks, breakable glass and penetration"
	surfaces.tooltip_text="For this session, shots can break windows and pass through one thin surface. The host controls damage. Broken windows stay broken."
	surfaces.button_pressed=projectile_surfaces
	surfaces.toggled.connect(set_projectile_surfaces)
	parent.add_child(surfaces)
	var chains:=CheckButton.new()
	chains.name="FastBarrelChains"
	chains.text="Fast barrel chain reactions"
	chains.tooltip_text="Up to 16 barrels can explode in one physics tick, including separate chains. Terrain craters follow. Large chains may lower the frame rate."
	chains.button_pressed=fast_chains
	chains.toggled.connect(set_fast_chains)
	parent.add_child(chains)
	var distance_label:Label=menu.label(parent,barrel_distance_label())
	var distance:=HSlider.new()
	distance.name="BarrelSimulationDistance"
	distance.min_value=MIN_BARREL_DISTANCE
	distance.max_value=WORLD_BARREL_DISTANCE
	distance.step=128
	distance.value=barrel_distance
	distance.tooltip_text="How far from you saved barrels are kept ready and explosions can be heard. An active chain can keep going beyond this distance."
	distance.accessibility_name="Barrel simulation distance in metres"
	distance.value_changed.connect(func(metres:float):
		set_barrel_distance(roundi(metres))
		distance_label.text=barrel_distance_label())
	parent.add_child(distance)
	integrity_toggle=CheckButton.new();integrity_toggle.text="Structural integrity and collapse (optional)"
	integrity_toggle.tooltip_text="Check nearby blocks after building, mining and explosions. Unsupported blocks fall. Off by default; saved with this world."
	integrity_toggle.button_pressed=state.integrity_enabled();integrity_toggle.toggled.connect(set_integrity);parent.add_child(integrity_toggle)
	menu.label(parent,"Firearms: hold left mouse to fire · right mouse aims · R reloads. Craft a PX9 handgun, Carbine or Ranger assault rifle and matching cartridges, or use Dev Bag. Equip a barrel and right-click loaded ground to place it.")
func set_projectile_surfaces(enabled: bool) -> void:
	if projectile_surfaces==enabled: return
	projectile_surfaces=enabled
	if enabled:glass.prepare_pattern()
	# A legacy quad left on the glass would float after the sheet breaks.
	if holes!=null: holes.clear()

func load_chain_setting()->void:
	var config:=ConfigFile.new()
	if not chain_settings_path.is_empty():config.load(chain_settings_path)
	fast_chains=config.get_value("barrels","fast_chains",false)==true
	var stored:Variant=config.get_value("barrels","simulation_metres",WORLD_BARREL_DISTANCE)
	barrel_distance=clampi(snappedi(stored,128),MIN_BARREL_DISTANCE,WORLD_BARREL_DISTANCE) if stored is int else WORLD_BARREL_DISTANCE
	_apply_barrel_distance()

func barrel_distance_label()->String:
	if barrel_distance==WORLD_BARREL_DISTANCE:return "Barrel simulation distance · Whole world (3,072 m)"
	return "Barrel simulation distance · %d m"%barrel_distance

func _apply_barrel_distance()->void:
	if is_instance_valid(barrels):barrels.set_minimum_paging_radius(WORLD_BARREL_DISTANCE if warming_chain else barrel_distance)

func set_barrel_distance(metres:int)->void:
	barrel_distance=clampi(snappedi(metres,128),MIN_BARREL_DISTANCE,WORLD_BARREL_DISTANCE)
	_apply_barrel_distance()
	_save_chain_settings()

func set_fast_chains(enabled:bool)->void:
	fast_chains=enabled
	_save_chain_settings()

func _save_chain_settings()->void:
	if chain_settings_path.is_empty():return
	var config:=ConfigFile.new()
	config.set_value("barrels","fast_chains",fast_chains)
	config.set_value("barrels","simulation_metres",barrel_distance)
	var result:=config.save(chain_settings_path)
	if result!=OK:push_warning("Could not save barrel chain setting: "+error_string(result))

func set_integrity(enabled:bool)->void:
	state.set_integrity_enabled(enabled);integrity.reset();game.terrain.changed_since_save=true
	if enabled:integrity.changed(AABB(game.player.global_position-Vector3.ONE,Vector3.ONE*2))
func active()->bool:
	return game!=null and game.terrain.world_ready and not game.loading_active and not game.shutdown_requested and game.app_focused and not game.session_menu.visible_ui() and not game.player_hud.inventory_open and not game.storage.opened and not game.benchmark_enabled
func mounted_weapon()->bool:
	return weapon_addon!=null and is_instance_valid(weapon_addon.view) and weapon_addon.available()

func weapon_view()->Node:
	if weapon_addon and is_instance_valid(weapon_addon.view):return weapon_addon.view
	return game.tool_view.human

func can_use()->bool:
	if not active() or game.session_menu.developer or game.world_vehicle.driving or game.player_view.entry.blocks_actions():return false
	if not action_input_owned.is_valid() or not action_input_owned.call():return false
	if mounted_weapon():return game._on_foot_available(true)
	return game._model_edit_available(true)
func handle_input(event:InputEvent)->bool:
	if game.equipped_tool in WEAPONS:
		if game.equipped_tool==9 and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_I:
			if can_use():weapon_view().handgun_action("inspect")
			return true
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_R:reload();return true
		if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			if event.button_index==MOUSE_BUTTON_LEFT and event.pressed:fire()
			return true
	if game.equipped_tool==Barrel.ITEM and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		if event.pressed:place_barrel()
		return true
	return false
func rounds_in_bag(weapon:int=0)->int:
	if weapon==0:weapon=game.equipped_tool if game.equipped_tool in WEAPONS else RIFLE
	var ammunition:int=WEAPONS.get(weapon,WEAPONS[RIFLE]).ammo
	var total:=0
	for slot:Dictionary in game.player_hud.inventory.snapshot().slots:
		if slot.item==ammunition:total+=int(slot.count)
	return total
func fire()->bool:
	if game.get("motion_driver")!=null:return _request_session_shot()
	var weapon:int=game.equipped_tool
	if not can_use() or weapon not in WEAPONS or reload_slot>=0 or timer+.000001<next_shot or projectiles.size()>=PROJECTILE_LIMIT:return false
	var human:=weapon_view()
	if human.current!=weapon or human.action_remaining>0:return false
	if state.get_rounds(weapon)<=0:
		next_shot=timer+.4
		if weapon!=9 or rounds_in_bag(9)>0:reload()
		return false
	var eye:Camera3D=game.character_driver.view if mounted_weapon() else game.camera
	var origin:Vector3=eye.global_position
	var direction:Vector3=-eye.global_basis.z
	if weapon==8:
		var spread:=tan(deg_to_rad(.25 if human.rifle_aiming else 1.15))
		var radius:=sqrt(shot_random.randf())*spread;var angle:=shot_random.randf()*TAU
		direction=(direction+eye.global_basis.x*cos(angle)*radius+eye.global_basis.y*sin(angle)*radius).normalized()
	if not launch(origin,direction,weapon):return false
	if not state.take_round(weapon):return false
	_local_fire_feedback(weapon)
	shots+=1;next_shot=timer+float(WEAPONS[weapon].interval);game.terrain.changed_since_save=true
	game.zombies.hear_noise(origin,64);_shot_sound(origin,weapon)
	return true
func _local_fire_feedback(weapon:int)->void:
	var human:=weapon_view()
	if weapon==9:human.handgun_empty=displayed_count(weapon)==0
	human.rifle_action("Fire" if human.rifle_aiming else "HipFire")
	if weapon==9:
		human.flash_handgun() # Only confirmed shots produce light/gas.
		if pistol_reticle!=null:pistol_reticle.shot()
	game.player_view.shot_feedback()
func _shot_sound(origin:Vector3,weapon:int,local:=true)->void:
	if is_instance_valid(sound_stage):
		sound_stage.gunshot(origin,weapon,local)

func cancel_session_input()->void:
	_held_slot=-1;_held_item=-1;_aim_held=false
	if game!=null:game.tool_view.human.rifle_aiming=false
func session_input(event:InputEvent)->bool:
	if not session_fire.is_valid() or game.equipped_tool not in WEAPONS:return false
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			_aim_held=event.pressed and can_use()
			game.tool_view.human.rifle_aiming=_aim_held
		elif event.pressed and can_use():
			_held_slot=game.player_hud.active_slot;_held_item=game.equipped_tool
			_request_session_shot()
		else:_held_slot=-1
		return true
	return handle_input(event)
func _request_session_shot()->bool:
	var item:int=game.equipped_tool
	if not session_fire.is_valid() or not can_use() or game.motion_driver.seated() or item not in WEAPONS or reload_slot>=0:return false
	if Time.get_ticks_usec()<_session_next or game.tool_view.human.current!=item or game.tool_view.human.action_remaining>0:return false
	if displayed_count(item)<=0:
		_session_next=Time.get_ticks_usec()+250000
		if rounds_in_bag(item)>0:reload()
		return false
	var result:Dictionary=session_fire.call(game.player_hud.active_slot,item,game.player_hud.inventory.snapshot().revision,_aim_held)
	if not result.ok:
		_session_next=Time.get_ticks_usec()+50000
		return false
	_session_next=Time.get_ticks_usec()+roundi(float(WEAPONS[item].interval)*1000000.0)
	if not result.get("pending",false):confirm_session_shot(result)
	return true
func confirm_session_shot(result:Dictionary)->void:
	if not result.get("ok",false) or not session_fire.is_valid():return
	# The listen host already played its sound when accepting the shot.
	# A guest owns its sound through the same receipt as the local animation.
	if not session_effect.is_valid() and WEAPONS.has(result.get("fired",-1)):
		_shot_sound(game.camera.global_position,result.fired)
	if result.get("fired",-1)==game.equipped_tool and result.get("slot",-1)==game.player_hud.active_slot and can_use():
		_local_fire_feedback(game.equipped_tool)

# Only the world owner calls this after resolving the actor and inventory.
func launch_shared(context:RefCounted,owner:RefCounted,principal:int,aiming:bool)->bool:
	var item:int=context.item
	if not session_effect.is_valid() or owner.get_rounds(item)<=0:return false
	var direction:Vector3=context.direction
	if item==8:
		var axes:=Basis.looking_at(direction,Vector3.UP)
		var spread:=tan(deg_to_rad(.25 if aiming else 1.15))
		var radius:=sqrt(shot_random.randf())*spread;var angle:=shot_random.randf()*TAU
		direction=(direction+axes.x*cos(angle)*radius+axes.y*sin(angle)*radius).normalized()
	if not launch(context.origin,direction,item):return false
	if not owner.take_round(item):
		var refused:Dictionary=projectiles.pop_back()
		refused.view.queue_free();return false
	var projectile:Dictionary=projectiles.back()
	projectile.actor=context;projectile.principal=principal;projectile.omit=context.body.get_rid()
	shots+=1;game.terrain.changed_since_save=true
	game.zombies.hear_noise(context.origin,64);_shot_sound(context.origin,item,context.body==game.player)
	session_effect.call(["shot",principal,item,context.origin,direction])
	return true
func present_session_effect(event:Array,nearby:bool=true)->void:
	var point:Vector3=event[3]
	match event[0]:
		"shot":
			if WEAPONS.has(event[2]):_shot_sound(point,event[2],false)
		"blast":
			effects.explosion(point);_blast_sound(point)
		"impact":
			if not event[4] is Dictionary:return
			var data:Dictionary=event[4]
			if data.get("kind") not in ["block","terrain","model","vehicle","tree","surface"]:return
			if data.get("material") not in ["brick","wood","concrete","metal","stone","soil","sand","snow","asphalt","iron","copper","foliage","flesh","glass"]:return
			if not data.get("normal") is Vector3 or not data.normal.is_finite() or data.normal.length_squared()<.01:return
			if not data.get("mark") is bool:return
			var target := Ballistics.receive(game,glass,data,point)
			if nearby and not target.is_empty(): _present_impact(target,data.material,data.mark)
		"zombie":
			# Preserve the confirmed effect type, using this viewer's setting.
			var pistol:bool=event[2]==9
			_present_impact({"kind":"zombie","position":point,"normal":event[4],"pistol_splash":pistol,"blood":not pistol or pistol_trial.values.blood},"flesh",false)
		"surface":
			resolve_impact_feedback({"kind":event[0],"position":point,"normal":event[4]})
func reload()->bool:
	var weapon:int=game.equipped_tool
	# The animation can finish before the host's new count arrives.
	# Keep both R and the empty-magazine auto reload idle until the receipt.
	if session_reload_request>=0:return false
	if not can_use() or weapon not in WEAPONS or reload_slot>=0 or displayed_count(weapon)>=int(WEAPONS[weapon].get("capacity",30)):return false
	reload_revision=game.player_hud.inventory.snapshot().revision
	if rounds_in_bag(weapon)<=0:game._show_lake_notice("No matching cartridges · craft or find ammunition");return false
	if not weapon_view().rifle_action("Reload"):return false
	reload_slot=game.player_hud.active_slot;reload_epoch=game.terrain.epoch;reload_weapon=weapon
	if session_reload_pose.is_valid():session_reload_pose.call(reload_slot,weapon,reload_revision,true)
	if weapon!=9 and is_instance_valid(sound_stage):sound_stage.reload_action(false)
	return true
func finish_reload()->void:
	if reload_slot<0:return
	if not can_use() or game.equipped_tool!=reload_weapon or game.player_hud.active_slot!=reload_slot or game.terrain.epoch!=reload_epoch:cancel_reload();return
	if game.get("motion_driver")!=null:
		if session_reload.is_valid():
			var result:Dictionary=session_reload.call(reload_slot,reload_weapon,reload_revision)
			if result.get("pending",false):session_reload_request=result.request
			game._show_lake_notice(result.reason)
			if result.ok and not result.get("pending",false):game.player_hud.refresh()
		cancel_reload(false);return
	var count:=mini(int(WEAPONS[reload_weapon].get("capacity",30))-state.get_rounds(reload_weapon),rounds_in_bag(reload_weapon))
	var inventory:RefCounted=game.player_hud.inventory
	if count>0 and inventory.consume_items(PackedInt64Array([WEAPONS[reload_weapon].ammo,count]),inventory.snapshot().revision).ok:
		state.load_rounds(count,reload_weapon);
		if reload_weapon!=9 and is_instance_valid(sound_stage):sound_stage.reload_action(true)
		if reload_weapon==9:weapon_view().handgun_empty=false
		game.terrain.changed_since_save=true;game.player_hud.refresh()
	reload_slot=-1;reload_weapon=-1
func cancel_reload(interrupted:bool=true)->void:
	if interrupted and reload_slot>=0 and session_reload_pose.is_valid():
		session_reload_pose.call(reload_slot,reload_weapon,reload_revision,false)
	reload_slot=-1;reload_weapon=-1
	if game!=null:weapon_view().cancel_rifle_reload()
func launch(origin:Vector3,direction:Vector3,weapon:int=RIFLE)->bool:
	if weapon not in WEAPONS or not origin.is_finite() or not direction.is_finite() or direction.length_squared()<.9 or projectiles.size()>=PROJECTILE_LIMIT:return false
	var tracer:=MeshInstance3D.new()
	if not projectile_surfaces or tracer_geometry==null:
		var mesh:=BoxMesh.new()
		mesh.size=Vector3(.018,.018,.6)
		var material:=StandardMaterial3D.new()
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color=Color(1,.83,.3)
		if projectile_surfaces:
			tracer_geometry=mesh
			tracer_material=material
		tracer.mesh=mesh
		tracer.material_override=material
	else:
		tracer.mesh=tracer_geometry
		tracer.material_override=tracer_material
	tracer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tracer);tracer.global_position=origin
	# Capture the shot's payload: equipping another weapon cannot change a bullet in flight.
	projectiles.append({"weapon":weapon,"position":origin,"velocity":direction.normalized()*float(WEAPONS[weapon].speed),"damage":int(WEAPONS[weapon].damage),"block_damage":int(WEAPONS[weapon].block_damage),"age":0.0,"view":tracer,"epoch":game.terrain.epoch})
	return true
func step_projectiles(delta:float)->void:
	for index in range(projectiles.size()-1,-1,-1):
		var bullet:Dictionary=projectiles[index];var start:Vector3=bullet.position
		bullet.age+=delta;var end:Vector3=start+bullet.velocity*delta;bullet.velocity.y-=9.8*delta
		var bounds:=AABB(start.min(end)-Vector3.ONE*.1,(start-end).abs()+Vector3.ONE*.2)
		var remove:bool=bullet.epoch!=game.terrain.epoch or bullet.age>2 or not game._actor_collision_ready(bounds)
		while not remove:
			# Consume only the travelled part of the panel, including when
			# the entry and exit fall on different physics ticks.
			if bullet.has("panel_exit"):
				if (end-bullet.panel_exit).dot(bullet.velocity)<0: break
				start=bullet.panel_exit
				bullet.erase("panel_exit")
			if start.distance_squared_to(end)<.000000000001: break
			var omit:Array=bullet.skip if bullet.has("skip") else [bullet.get("omit",game.player.get_rid())]
			var solid:Dictionary=game.structures.blocks.raycast_scene(start,end,15,omit,true)
			var zombie:Dictionary=game.zombies.pick(start,end,omit)
			if not zombie.is_empty() and (solid.is_empty() or start.distance_squared_to(zombie.position)<=start.distance_squared_to(solid.position)+.001):
				var before:float=zombie.zombie.health
				var pistol:bool=bullet.get("weapon",0)==9
				var response:Dictionary={}
				if bullet.has("actor"):zombie.attacker_origin=bullet.actor.origin
				if pistol:response={"reaction":pistol_trial.values.reaction,"animation":pistol_trial.values.animation,"force_sever":pistol_trial.extra_sever(zombie.part,sever_random.randf())}
				if game.zombies.apply_hit(zombie,bullet.damage,bullet.velocity.normalized(),"firearm",response):
					var lost:float=before-maxf(0,zombie.zombie.health)
					resolve_impact_feedback({"kind":"zombie","pistol_splash":pistol,"blood":not pistol or pistol_trial.values.blood,"position":zombie.position,"normal":zombie.get("normal",-bullet.velocity.normalized())})
					var xp:=mini(15,ceili(lost))+(25 if not zombie.zombie.alive else 0) if lost>0 else 0
					if bullet.has("actor"):
						if session_hit.is_valid():session_hit.call(bullet,zombie,xp)
					else:
						if pistol and pistol_reticle!=null:pistol_reticle.confirmed_hit()
						if xp>0:game.player_hud.award_experience(xp)
						game.player_hud.show_target_damage("Zombie · "+str(zombie.part).replace("_"," "),maxi(0,ceili(zombie.zombie.health)),int(zombie.zombie.PARTS.torso.health))
				hits+=1;remove=true
				game.terrain.changed_since_save=true
			elif solid.is_empty(): break
			else:
				var direction := start.direction_to(end)
				var target := impact(solid,direction,bullet.damage,bullet.block_damage)
				if not target.has("open") and (not projectile_surfaces or not Ballistics.cross_surface(game,bullet,target,direction)):
					remove=true
				elif not bullet.has("panel_exit"):
					# Ignore only the pierced placement, never the whole batch.
					if omit.size()>Ballistics.MAX_SKIPS or not solid.has("rid"):
						remove=true
					else:
						omit.append(solid.rid)
						bullet.skip=omit
						start=solid.position
		if remove:bullet.view.queue_free();projectiles.remove_at(index);continue
		bullet.position=end;bullet.view.global_position=end
		var forward: Vector3=bullet.velocity.normalized()
		bullet.view.look_at(end+forward,Vector3.FORWARD if absf(forward.y)>.99 else Vector3.UP)
func impact(hit:Dictionary,direction:Vector3,damage:int=35,block_damage:int=18)->Dictionary:
	var target: Dictionary={}
	if hit.has("position"):
		target=firearm_target(hit,direction)
		if Glazing.supports(target.get("asset")) and glass.contact(target,direction,projectile_surfaces):
			if target.has("open"): return target
			game.terrain.changed_since_save=true
		resolve_impact_feedback(target)
	hits+=1
	if hit.get("collider")==barrels:
		damage_barrel(barrels.placement_for_body(hit.rid),damage)
	if hit.get("collider")==game.structures.blocks and hit.has("cell"):
		var cell:Vector3i=hit.cell;damage_block(cell,game.structures.blocks.get_cell(cell),block_damage,hit.position-direction,3)
	return target
func firearm_target(hit:Dictionary,direction:Vector3)->Dictionary:
	var target:Dictionary={"kind":"surface","position":hit.position,"normal":hit.get("normal",-direction)}
	var collider=hit.get("collider")
	if is_instance_valid(collider) and collider.has_meta("impact_material"):target.impact_material=collider.get_meta("impact_material")
	if not projectile_surfaces and collider!=null and collider==barrels:
		target.kind="vehicle"
		return target
	if collider==game.structures.blocks and hit.has("cell"):
		var blocks: Node3D=game.structures.blocks
		var block: Dictionary=blocks.decode_block(hit.word if hit.has("word") else blocks.get_cell(hit.cell))
		target.kind="block"
		target.material_id=block.get("material",0)
		if not projectile_surfaces: return target
		target.cell=hit.cell
		target.blocks=blocks
		if target.material_id==1 and block.shape==Ballistics.PANEL:
			target.panel_axis=blocks.global_basis*blocks.shape_orientation(block.rotation).y
		return target
	if collider==null or (collider is Node and game.terrain.is_ancestor_of(collider)):
		target.kind="terrain"
	elif collider==game.vegetation.trunk_collision:
		target.kind="tree"
		if projectile_surfaces and hit.has("rid"): Ballistics.bind_model(target,collider,collider.placement_for_body(hit.rid))
	elif surface_assets.has(collider) or (projectile_surfaces and collider.is_class("NativeStaticBatch")):
		# Boulders and external scenery own independent native batches.
		var asset: String=surface_assets[collider] if surface_assets.has(collider) else collider.stats().asset_id
		target.kind="model"
		target.asset=asset
		if not surface_materials.has(asset):
			surface_materials[asset]="metal" if collider==barrels else Durability.model_profile(asset,game.structures.object_definitions).material
		target.material=surface_materials[asset]
		if hit.has("rid") and (projectile_surfaces or (Glazing.supports(asset) and not glass.records.is_empty())):
			Ballistics.bind_model(target,collider,collider.placement_for_body(hit.rid))
	else:
		var vehicles: Node=game.world_vehicle
		var vehicle_id: int=vehicles.hit_identity(collider,hit.get("rid",RID()))
		if collider==vehicles.car or vehicle_id>0:
			target.kind="vehicle"
			if projectile_surfaces: Ballistics.bind_vehicle(target,vehicles,vehicle_id)
		elif projectile_surfaces and (collider is StaticBody3D or collider is RigidBody3D):
			if not collider.has_meta("zombie") and not collider.has_meta("actor"):
				target.anchor=collider
	return target
func resolve_impact_feedback(target:Dictionary)->void:
	if not target.get("position",Vector3.INF).is_finite() or not target.get("normal",Vector3.ZERO).is_finite() or target.get("normal",Vector3.ZERO).length_squared()<.01:return
	var material:String="flesh" if target.get("kind")=="zombie" else "stone"
	match target.get("kind",""):
		"block":material=["brick","wood","concrete","metal"][clampi(int(target.get("material_id",0)),0,3)]
		"tree":material="wood"
		"vehicle":material="metal"
		"model":material="metal" if "metal" in target.get("asset","") else target.get("material","stone")
		"terrain":material="soil" if target.normal.y>.65 else "stone"
	if target.has("stage"):material="glass"
	elif target.get("impact_material")=="flesh":material="flesh"
	elif target.get("asset")==Barrel.KEY:material="metal"
	elif is_instance_valid(game.impact_effects):material=game.impact_effects.material_for(target)
	if material.is_empty():material="stone"
	var mark:bool=material not in ["flesh","foliage","glass"] and (target.get("kind") in ["block","terrain"] or target.has("anchor"))
	if not projectile_surfaces and target.get("kind")=="model" and not target.has("anchor"):
		mark=material not in ["flesh","foliage","glass"] and not "door" in target.get("asset","")
		target.static_mark=mark
	if session_effect.is_valid():
		if target.get("kind")=="zombie":
			session_effect.call(["zombie",0,9 if target.get("pistol_splash",false) else 0,target.position,target.normal])
		else:
			# Send the resolved surface once. A guest's terrain sample belongs
			# to its own crosshair and may be nowhere near this contact.
			session_effect.call(["impact",0,0,target.position,Ballistics.message(target,material,mark)])
	_present_impact(target,material,mark)

func _present_impact(target:Dictionary,material:String,mark:bool)->void:
	if is_instance_valid(sound_stage):
		if target.get("stage")==Glazing.BROKEN and sound_stage.has_method("tool_contact"): sound_stage.tool_contact({"material":"glass"},target.position,false)
		else: sound_stage.impact(target.position,material)
	target.resolved_material=material
	firearm_impact.emit(target)
	if holes!=null and mark and material not in ["flesh","foliage","glass"]:
		if target.kind in ["block","terrain"] or target.has("anchor") or target.get("static_mark",false):
			holes.add(target.position,target.normal,material in ["soil","sand","snow"],target)
func barrel_position(id:int)->Vector3:
	var pose:PackedFloat32Array=barrels.get_instance(id)
	return barrels.to_global(Vector3(pose[3],pose[7],pose[11])) if pose.size()==12 else Vector3.INF
func damage_barrel(id:int,damage:int)->bool:
	if id<=0 or not barrel_position(id).is_finite() or barrels.is_removal_protected(id):return false
	var result:Dictionary=game.world_attack.durability.hit("model:%s:%d"%[Barrel.KEY,id],50,damage)
	if not result.ok:return false
	game.terrain.changed_since_save=true
	if result.destroyed and destruction_trace.enabled:
		destruction_trace.trigger(game.terrain.epoch,id,Engine.get_physics_frames(),Time.get_ticks_usec())
	if result.destroyed and id not in detonations and detonations.size()<craters.LIMIT:detonations.append(id)
	return true
func place_barrel()->bool:
	return game.equipped_tool==Barrel.ITEM and game.object_placement.place()
func damage_block(cell:Vector3i,word:int,damage:int,origin:Vector3,force:float)->bool:
	if word==0 or damage<=0 or game.structures.blocks.get_cell(cell)!=word:return false
	var material:int=game.structures.blocks.decode_block(word).material
	var key:String=game.world_attack.block_key(cell)
	var quote:Dictionary=game.world_attack.durability.quote_hit(key,Durability.BLOCK_MAXIMUM[material],damage)
	if not quote.ok:return false
	if quote.destroyed:return demolish(cell,word,origin,force)
	if not game.world_attack.durability.hit(key,Durability.BLOCK_MAXIMUM[material],damage).ok:return false
	game.terrain.changed_since_save=true
	return true
func demolish(cell:Vector3i,word:int,origin:Vector3,force:float)->bool:
	if not preload("res://addons/player_runtime/world_mutations.gd").demolish(game,cell,word):return false
	_demolished(cell,word,origin,force);return true
func _demolished(cell:Vector3i,word:int,origin:Vector3,force:float)->void:
	game.world_attack.durability.forget(game.world_attack.block_key(cell))
	effects.block(cell,word,origin,force);destroyed_blocks+=1;game.terrain.changed_since_save=true
func detonate(id:int)->bool:
	if destruction_commit_active:return false
	destruction_commit_active=true
	var consumed:=_detonate(id)
	if consumed:game.structures.blocks.set_blast_region_interest(Vector3i.ZERO,false,false)
	destruction_commit_active=false
	return consumed

func _detonate(id:int)->bool:
	var base:=barrel_position(id)
	if not base.is_finite():
		if not barrels.is_instance_paged_out(id):return true
		_warm_chain_pages()
		return false
	var center:=base+Vector3.UP*.5
	# Damage and excavation query authoritative stores, not nearby actor bodies.
	# Actor readiness follows the player and must not pause an ignited chain.
	# The terrain edit and block transactions retain their own publication and
	# water admission checks; no collision streaming radius is enlarged here.
	if barrels.is_removal_protected(id):return true
	if blast_jobs.size()>=32 or craters.pending.size()>=craters.LIMIT:return false
	# Range queries only see resident placements. Wait before consuming the source
	# so a chain crossing a cold page can still discover the next barrel.
	if not barrels.placement_neighborhood_ready(base,6.0):
		_warm_chain_pages()
		return false
	var origin:=Vector3i((center-Vector3.ONE*5).floor())
	if not game.structures.blocks.set_blast_region_interest(origin,false,true):return false
	var prefab:Resource=game.structures.blocks.capture_prefab(origin,Vector3i(12,12,12))
	if prefab==null:return false
	# The same native density edit, publication, water, vegetation and save path
	# as mining. The environmental admission does not pay mining rewards.
	var measured:=Time.get_ticks_usec()
	var crater_point:=base+Vector3.UP*.2
	# A busy terrain worker must not block propagation, at either pace.
	# Keep the ordinary immediate path when no earlier excavation is owed.
	var deferred:bool=fast_chains or not craters.pending.is_empty() or not game.mining_rewards.excavate_blast(crater_point,3.5)
	if not barrels.remove_instances(PackedInt64Array([id])):return false
	if deferred:craters.pending.append({"id":id,"point":crater_point})
	game.terrain._record_stage("blast terrain admission",(Time.get_ticks_usec()-measured)/1000.0)
	measured=Time.get_ticks_usec()
	# Water wake-up belongs to the shared committed terrain-edit listener.
	# Mining and explosions therefore use the same revision and pause rules.
	var trace_identity:=""
	if destruction_trace.enabled:
		trace_identity=destruction_trace.trigger(game.terrain.epoch,id,Engine.get_physics_frames(),Time.get_ticks_usec())
		if not deferred:destruction_trace.admitted(trace_identity,game.terrain.edit_ticket,Engine.get_physics_frames(),Time.get_ticks_usec())
	game.model_tool.history.clear_history();game.world_attack.durability.forget("model:%s:%d"%[Barrel.KEY,id])
	var records:PackedInt32Array=state.blast_cells(prefab.get_records(),origin,center,5.0)
	if not records.is_empty():
		var job:Dictionary={"records":records,"offset":0,"center":center}
		if destruction_trace.enabled:job.trace_identity=trace_identity
		blast_jobs.append(job)
	elif destruction_trace.enabled:destruction_trace.blocks_complete(trace_identity,Engine.get_physics_frames(),Time.get_ticks_usec())
	game.terrain._record_stage("blast authoritative records",(Time.get_ticks_usec()-measured)/1000.0)
	measured=Time.get_ticks_usec()
	# The same centre offset applies to both objects. Query the actual
	# placement store, including distant objects with no current physics RID.
	var nearby:PackedInt64Array=ClassDB.class_call_static("NativeStaticBatch",&"origins_in_radius",barrels,base,6.0)
	for other:int in nearby:
		if other not in detonations:damage_barrel(other,50)
	for zombie:Node3D in game.zombies.residents.duplicate():
		var point:=zombie.global_position+Vector3.UP*.9;var distance:=point.distance_to(center)
		if distance>7:continue
		var direction:Vector3=(point-center).normalized()
		game.zombies.apply_hit({"zombie":zombie,"part":"torso","position":point},maxf(1,180*(1-distance/7)),direction,"blast")
	var distance:float=game.player.global_position.distance_to(center)
	if session_blast.is_valid():
		session_blast.call(center)
		session_effect.call(["blast",0,0,center,Vector3.UP])
	elif distance<7:
		var damage:=80*(1-distance/7)
		game.zombie_target.receive_zombie_attack(damage);game._show_lake_notice("Blast hit · %d damage"%roundi(damage))
	game.terrain._record_stage("blast nearby actors",(Time.get_ticks_usec()-measured)/1000.0)
	measured=Time.get_ticks_usec()
	effects.explosion(center);_blast_sound(center);game.zombies.hear_noise(center,96)
	game.terrain._record_stage("blast presentation",(Time.get_ticks_usec()-measured)/1000.0)
	explosions+=1;game.terrain.changed_since_save=true;return true

func _warm_chain_pages()->void:
	if warming_chain:return
	warming_chain=true
	_apply_barrel_distance()

func step_detonations(delta:float=1.0/60.0)->void:
	standard_chain_delay=maxf(0,standard_chain_delay-delta)
	var limit:=FAST_DETONATIONS_PER_TICK if fast_chains else 1
	# Keep short chains responsive. Amortize larger waves and their effects
	# when either the ignition frontier or queued terrain work is already deep.
	if fast_chains and (detonations.size()>32 or craters.pending.size()>32):limit=DENSE_DETONATIONS_PER_TICK
	for index in limit:
		if detonations.is_empty():break
		if not fast_chains and standard_chain_delay>0:break
		if not detonate(detonations[0]):break
		detonations.pop_front()
		if not fast_chains:standard_chain_delay=.12
	if warming_chain and detonations.is_empty():
		warming_chain=false
		_apply_barrel_distance()
	_submit_next_crater()

func _submit_next_crater()->void:
	if craters.pending.is_empty() or craters.ticket>=0 or game.terrain.pending_edit:return
	# Give a queued tool strike a tick to submit without indefinitely holding
	# every explosion behind a strike that is itself waiting on water.
	var crater:Dictionary=craters.pending[0]
	var now:=Time.get_ticks_msec()
	if not crater.has("waiting_since"):
		crater.waiting_since=now
		if game.has_method("has_waiting_mining_strike") and game.has_waiting_mining_strike():return
	# Amortize terrain publication only for a dense backlog. Keep FIFO,
	# avoid joining distant craters and fall back to a single on refusal.
	var submitted:=0
	if craters.pending.size()>=32 and not destruction_trace.enabled and game.get("motion_driver")==null and game.mining_rewards.has_method("excavate_blasts") and not crater.get("single",false):
		var centers:=PackedVector3Array([crater.point])
		for index in range(1,4):
			var point:Vector3=craters.pending[index].point
			if point.distance_squared_to(crater.point)>100:break
			centers.append(point)
		if centers.size()>1 and game.mining_rewards.excavate_blasts(centers,3.5):submitted=centers.size()
	if submitted==0 and game.mining_rewards.excavate_blast(crater.point,3.5):submitted=1
	if submitted>0:
		craters.submitted=submitted
		craters.ticket=game.terrain.edit_ticket
		if destruction_trace.enabled:
			var identity:=destruction_trace.trigger(game.terrain.epoch,crater.id,Engine.get_physics_frames(),Time.get_ticks_usec())
			destruction_trace.admitted(identity,craters.ticket,Engine.get_physics_frames(),Time.get_ticks_usec())
	else:
		var status:Variant=game.terrain.get("water_edit_status")
		if status==ERR_BUSY:
			var remaining:int=game.lakes.water.get_ocean_edit_remaining()
			if remaining<int(crater.get("remaining_regions",2147483647)):
				crater.remaining_regions=remaining
				crater.waiting_since=now
		# Renew the same remote region leases while the sampler is advancing.
		# Rotating active work lets its two-second residency leases expire.
		var stall_ms:=10000 if status==ERR_BUSY else 1000
		if now-int(crater.waiting_since)>=stall_ms:
			if not crater.get("reported_wait",false):
				print("[Barrel crater] Waiting at ",crater.point," water status=",status," remaining regions=",crater.get("remaining_regions",-1))
				crater.reported_wait=true
			crater.waiting_since=now
			if craters.pending.size()>1:
				crater.erase("waiting_since")
				crater.erase("remaining_regions")
				craters.pending.push_back(craters.pending.pop_front())

func _crater_resolved(outcome:Dictionary)->void:
	if craters.ticket<0 or outcome.ticket!=craters.ticket or outcome.epoch!=game.terrain.epoch:return
	craters.ticket=-1
	var completed:=craters.submitted
	craters.submitted=0
	if outcome.status!="rejected":
		for index in completed:craters.pending.pop_front()
		game.terrain.changed_since_save=true
	elif completed>1:
		# A worker rejection may be specific to the combined edit. Keep
		# every point queued and retry the head on its own before rotating.
		craters.pending[0].single=true
	elif craters.pending.size()>1:
		var retry:Dictionary=craters.pending.pop_front()
		retry.erase("waiting_since")
		craters.pending.push_back(retry)

func step_blasts()->void:
	if destruction_commit_active or blast_jobs.is_empty():return
	var job:Dictionary=blast_jobs[0]
	var origin:=Vector3i((Vector3(job.center)-Vector3.ONE*5).floor())
	if not game.structures.blocks.set_blast_region_interest(origin,true,true):return
	if not native_blast_batches:
		_step_blasts_legacy();return
	var started:=Time.get_ticks_usec()
	destruction_commit_active=true
	var result:Dictionary=destruction_coordinator.execute(game.structures.blocks,game.world_attack.durability,job.records,job.offset,job.center,24)
	if not result.ok:
		destruction_commit_active=false;return
	if result.damage_changed:game.terrain.changed_since_save=true
	var removed:PackedInt32Array=result.removed
	var forces:PackedFloat64Array=result.forces
	for at in range(0,removed.size(),4):
		_demolished(Vector3i(removed[at],removed[at+1],removed[at+2]),removed[at+3],job.center,forces[at/4])
	job.offset=result.offset
	if job.offset>=job.records.size():
		if destruction_trace.enabled:destruction_trace.blocks_complete(job.get("trace_identity",""),Engine.get_physics_frames(),Time.get_ticks_usec())
		blast_jobs.pop_front()
		game.structures.blocks.set_blast_region_interest(Vector3i.ZERO,true,false)
	destruction_commit_active=false
	game.terrain._record_stage("combat native store transaction",float(result.store_us)/1000.0)
	game.terrain._record_stage("combat blast batch",(Time.get_ticks_usec()-started)/1000.0)

func _step_blasts_legacy()->void:
	if blast_jobs.is_empty():return
	var started:=Time.get_ticks_usec()
	var job:Dictionary=blast_jobs[0];var records:PackedInt32Array=job.records
	var end:int=mini(job.offset+24*4,records.size())
	var removed:=PackedInt32Array();var hits_to_apply:Array[Dictionary]=[];var debris:Array[Dictionary]=[]
	var revision:int=game.structures.blocks.survey_revision_id()
	for at in range(job.offset,end,4):
		var cell:=Vector3i(records[at],records[at+1],records[at+2])
		var word:int=records[at+3]
		if word==0 or game.structures.blocks.get_cell(cell)!=word:continue
		var distance:float=(Vector3(cell)+Vector3.ONE*.5).distance_to(job.center)
		var damage:=maxi(1,roundi(300*(1-distance/5)))
		var maximum:int=Durability.BLOCK_MAXIMUM[game.structures.blocks.decode_block(word).material]
		var key:String=game.world_attack.block_key(cell)
		var quote:Dictionary=game.world_attack.durability.quote_hit(key,maximum,damage)
		if not quote.ok:continue
		if quote.destroyed:
			removed.append_array(PackedInt32Array([cell.x,cell.y,cell.z,word]));debris.append({"cell":cell,"word":word,"force":9*(1-distance/6)})
		else:hits_to_apply.append({"key":key,"maximum":maximum,"damage":damage})
	# A rejected water/readiness admission must not consume damage or the saved
	# cursor. Retry the same batch against the then-current world on the next tick.
	if not removed.is_empty() and not game.structures.blocks.erase_cells(removed,revision):return
	for hit:Dictionary in hits_to_apply:
		if game.world_attack.durability.hit(hit.key,hit.maximum,hit.damage).ok:game.terrain.changed_since_save=true
	for item:Dictionary in debris:_demolished(item.cell,item.word,job.center,item.force)
	job.offset=end
	if job.offset>=records.size():
		if destruction_trace.enabled:destruction_trace.blocks_complete(job.get("trace_identity",""),Engine.get_physics_frames(),Time.get_ticks_usec())
		blast_jobs.pop_front()
		game.structures.blocks.set_blast_region_interest(Vector3i.ZERO,true,false)
	game.terrain._record_stage("combat blast batch",(Time.get_ticks_usec()-started)/1000.0)
func _trace_terrain_publication(measurement:Dictionary)->void:
	if destruction_trace.enabled:
		destruction_trace.terrain_complete(int(measurement.ticket),Engine.get_physics_frames(),Time.get_ticks_usec(),measurement)

func clear_transients()->void:
	standard_chain_delay=0
	warming_chain=false
	_apply_barrel_distance()
	if is_instance_valid(effects.blocks):
		effects.blocks.set_blast_region_interest(Vector3i.ZERO,false,false)
		effects.blocks.set_blast_region_interest(Vector3i.ZERO,true,false)
	destruction_trace.reset()
	for bullet in projectiles:bullet.view.queue_free()
	projectiles.clear();detonations.clear();blast_jobs.clear();effects.clear()
	if holes!=null:holes.clear()
func _physics_process(delta:float)->void:
	if game==null:return
	if epoch!=game.terrain.epoch:
		epoch=game.terrain.epoch;clear_transients();cancel_reload();integrity.reset()
		craters.restore_snapshot(PackedByteArray())
		glass.restore_snapshot(PackedByteArray())
		restored_support_pending=true
	if pistol_reticle!=null and pistol_reticle.baseline==null and game.help.get_parent()!=null:
		pistol_reticle.baseline=game.help.get_parent().get_node_or_null("Crosshair")
	if glass.records.size()>Glazing.VISIBLE_LIMIT: glass.update_focus(game.camera.global_position)
	if weapon_addon and (game.equipped_tool in weapon_addon.ASSETS or weapon_addon.view):weapon_addon.sync()
	var human:=weapon_view()
	var running:=active();effects.step(delta,running)
	if pistol_reticle!=null:pistol_reticle.update_state(delta,game.equipped_tool==9 and pistol_trial.values.crosshair and not game.player_view.active and can_use(),human.rifle_aiming,Vector2(game.player.velocity.x,game.player.velocity.z).length(),not game.world_vehicle.driving)
	if ammo_label!=null:ammo_label.visible=running and game.equipped_tool in WEAPONS
	human.rifle_aiming=game.equipped_tool in WEAPONS and can_use() and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if reload_slot>=0 and (not can_use() or game.equipped_tool!=reload_weapon or game.player_hud.active_slot!=reload_slot):cancel_reload()
	if not running:return
	_step_simulation(delta)
	if game.equipped_tool==9:
		human.handgun_empty=state.get_rounds(9)==0
		# Finish last-shot recoil, then reload without requiring another click.
		# Throttle empty-reserve checks and never play a dry-fire action.
		if human.handgun_empty and reload_slot<0 and timer>=next_shot and can_use() and human.current==9 and human.action_remaining<=0:
			next_shot=timer+.25
			if rounds_in_bag(9)>0:reload()
	if game.equipped_tool in WEAPONS and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):fire()
	_update_label()
func session_step(delta:float,authority:bool)->void:
	if game.shutdown_requested or game.loading_active or not game.terrain.world_ready:return
	if glass.records.size()>Glazing.VISIBLE_LIMIT: glass.update_focus(game.camera.global_position)
	effects.step(delta,true)
	if authority:_step_simulation(delta)
func _step_simulation(delta:float)->void:
	if restored_support_pending:
		restored_support_pending=false
		if state.integrity_enabled():integrity.changed(AABB(game.player.global_position-Vector3.ONE,Vector3.ONE*2))
	timer+=delta;step_projectiles(minf(delta,.05));step_blasts()
	step_detonations(delta)
	if blast_jobs.is_empty():integrity.step()
	# Reconstruct ignited barrels after save/load from their native durability.
	if int(timer)!=int(timer-delta) and detonations.is_empty():
		var damage:Dictionary=game.world_attack.durability.damage_patch_state()
		var models:Dictionary=barrels.placement_patch_state()
		if damage!=_recovered_damage or models!=_recovered_models:
			recover_ignited_barrels()
			_recovered_damage=damage
			_recovered_models=models
func displayed_count(item:int)->int:return session_counts.get(item,state.get_rounds(item))
func session_hud(seated:bool,delta:float=0.0)->void:
	var human:Node=game.tool_view.human
	if pistol_reticle!=null and pistol_reticle.baseline==null and game.help.get_parent()!=null:
		pistol_reticle.baseline=game.help.get_parent().get_node_or_null("Crosshair")
	var allowed:bool=not seated and session_fire.is_valid() and game.equipped_tool in WEAPONS and can_use()
	if not allowed or (_held_slot>=0 and (_held_slot!=game.player_hud.active_slot or _held_item!=game.equipped_tool)):cancel_session_input()
	if _aim_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):_aim_held=false
	human.rifle_aiming=allowed and _aim_held
	if _held_slot>=0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):_held_slot=-1
	if allowed and (_held_slot>=0 or (game.equipped_tool==9 and displayed_count(9)==0 and rounds_in_bag(9)>0)):_request_session_shot()
	if pistol_reticle!=null:pistol_reticle.update_state(delta,allowed and game.equipped_tool==9 and pistol_trial.values.crosshair and not game.player_view.active,human.rifle_aiming,Vector2(game.player.velocity.x,game.player.velocity.z).length(),not seated)
	if reload_slot>=0 and (seated or not can_use() or game.equipped_tool!=reload_weapon or game.player_hud.active_slot!=reload_slot):cancel_reload()
	if seated or not session_reload.is_valid() or not active():
		if ammo_label!=null:ammo_label.hide()
		return
	if game.equipped_tool==9:game.tool_view.human.handgun_empty=displayed_count(9)==0
	_update_label()
func _bind_hud() -> void:
	var views: RefCounted = game.player_hud.presentation
	pistol_reticle.visibility_layer = 1 if views.uses_shared("crosshair") else 0
	ammo_label = views.view("ammunition")
	if ammo_label != null and not ammo_label.has_method("present_ammunition"):
		ammo_label = null

func _update_label()->void:
	if ammo_label == null: return
	var item: int = game.equipped_tool
	ammo_label.visible = item in WEAPONS and not game.player_hud.inventory_open and not game.session_menu.visible_ui()
	if ammo_label.visible:
		var title:String=game.player_hud.equipped_weapon_name if game.player_hud.equipped_weapon_id==item else WEAPONS[item].title
		ammo_label.present_ammunition(title, displayed_count(item), int(WEAPONS[item].get("capacity",30)), rounds_in_bag(), reload_slot >= 0)

func recover_ignited_barrels()->void:
	for id:int in barrels.get_ids(true):
		if detonations.size()>=craters.LIMIT:break
		if game.world_attack.durability.damage("model:%s:%d"%[Barrel.KEY,id],50)>=50 and id not in detonations:detonations.append(id)

func _blast_sound(point:Vector3)->void:
	if is_instance_valid(sound_stage):sound_stage.explosion(point)
