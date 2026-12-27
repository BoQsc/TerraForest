# SPDX-License-Identifier: 0BSD
extends SceneTree
var game:Node
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1
 print(("PASS " if ok else "FAIL ")+label)
func _initialize()->void:run.call_deferred()
func ticks(count:int)->void:
 for i in count:
  await physics_frame
  game.app_focused=true
func run()->void:
 game=load("res://demo/world.tscn").instantiate();game.temporary_world=true;game.background_fps=60
 game.terrain.backend.disk_cache.enabled=false;root.add_child(game)
 current_scene=game
 root.get_node("WorldSession")._attach_optional_audio()
 var deadline:=Time.get_ticks_msec()+90000
 var stage:Node=game.get_node("WorldAudio")
 while (game.loading_active or not stage.initialized) and Time.get_ticks_msec()<deadline:await process_frame
 check(not game.loading_active,"temporary gameplay world ready")
 if game.loading_active or not stage.initialized:game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();quit(1);return
 game.combat.action_input_owned=func()->bool:return true
 check(game.combat.sound_stage==stage and stage.audio!=null,"PX9 uses Stillwood")
 var cues:Array[String]=[]
 game.tool_view.human.handgun_event.connect(func(event:String,_metadata:Dictionary):
  if not stage.HANDGUN.has(event):return
  var key:String=stage.HANDGUN[event]
  if stage.audio._channels.any(func(slot):return slot.handle and slot.key==key and slot.node is AudioStreamPlayer and slot.node.bus=="TerraForestWeapons"):
   cues.append(key))
 game.player_view.entry.finish();game._clear_motion();game.app_focused=true
 if game.session_menu.developer:game.session_menu.toggle_developer()
 game.session_menu.set_open(false);game.zombies.population_enabled=false;game.zombies.clear()
 game.fly=false
 var view:Node=game.player_view
 view.set_feel_enabled(false,false)
 var original_fov:float=game.camera.fov
 var aim_transform:Transform3D=game.camera.global_transform
 view.set_feel_enabled(true,false);view.shot_feedback();view._step_feel(.016)
 check(game.tool_view.transform!=Transform3D.IDENTITY,"enabled player-feel trial adds a visible firing impulse")
 check(game.camera.global_transform.is_equal_approx(aim_transform),"feel feedback preserves the physical aiming camera transform")
 view.set_feel_enabled(false,false)
 check(game.tool_view.transform==Transform3D.IDENTITY and is_equal_approx(game.camera.fov,original_fov),"feel toggle immediately restores original tool pose and FOV")
 view.set_feel_enabled(true,false)
 check(AudioServer.get_bus_index("TerraForestEffects")>=0,"existing general Effects bus is available")
 var weapons_bus:=AudioServer.get_bus_index("TerraForestWeapons")
 check(weapons_bus>=0 and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(weapons_bus)),.37),"world audio starts at 37 percent Weapons volume without preferences")
 var inventory:RefCounted=game.player_hud.inventory
 check(inventory.grant_items(PackedInt64Array([9,1,228,40]),inventory.snapshot().revision).ok,"native bag receives handgun and cartridges")
 check(game.player_hud.equip_item(9),"gameplay belt equips PX9")
 await ticks(80)
 check(game.tool_view.human.current==9 and game.combat.state.get_rounds(9)==0,"new handgun starts empty")
 check(game.combat.reload_slot>=0,"empty equipped handgun automatically starts reload without a trigger")
 var weapons_slider:HSlider=game.session_menu.pages["Audio"].get_node("WeaponsVolume")
 check(is_equal_approx(weapons_slider.value,.37),"Weapons slider shows the default gain")
 weapons_slider.value=0
 check(AudioServer.is_bus_mute(weapons_bus) and game.get_node("WorldAudio").bus_volume("Weapons")==0,"Weapons slider mutes the active reload and remembers zero volume")
 weapons_slider.value=.37
 check(not AudioServer.is_bus_mute(weapons_bus),"Weapons slider restores reload audio")
 await ticks(220)
 check(cues.count("gun/release")==1 and cues.count("gun/seat")==1,"one close magazine release and seating cue on the Weapons bus")
 check(game.combat.state.get_rounds(9)==15 and game.combat.rounds_in_bag(9)==25,"paired reload consumes exactly fifteen matching cartridges")
 check(game.combat.fire(),"host launches handgun projectile")
 check(game.combat.state.get_rounds(9)==14 and game.combat.shots==1,"one trigger consumes exactly one handgun round")
 check(stage.audio._channels.any(func(slot):return slot.handle and slot.key=="gun/sidearm" and slot.node is AudioStreamPlayer and slot.node.bus=="TerraForestWeapons"),"local shot plays directly on Weapons")
 var effects_bus:=AudioServer.get_bus_index("TerraForestEffects")
 var bus_gain:=AudioServer.get_bus_volume_db(effects_bus)
 game.get_node("WorldAudio").audio.set_volume("Effects",.4)
 check(is_equal_approx(AudioServer.get_bus_volume_db(effects_bus),linear_to_db(.4)),"existing Effects volume controller adjusts the firearm output bus")
 game.get_node("WorldAudio").audio.set_volume("Effects",db_to_linear(bus_gain))
 var first_fx:Node3D=game.tool_view.human.handgun_flash
 check(first_fx.bursts==1 and first_fx.lamp.visible,"confirmed shot emits one muzzle burst and light pulse")
 if "--vfx-capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
  first_fx.set_process(false);game.tool_view.human.set_process(false)
  await process_frame;await RenderingServer.frame_post_draw
  DirAccess.make_dir_recursive_absolute("res://reports/px9_flash")
  root.get_texture().get_image().save_png("res://reports/px9_flash/gameplay_flash.png")
  first_fx.set_process(true);game.tool_view.human.set_process(true)
 await ticks(30)
 check(not first_fx.lamp.visible and not first_fx.cards[0].visible and first_fx.bursts==1,"muzzle flash expires without repeat bursts from animation events")
 check(game.combat.state.get_rounds(9)==14,"released trigger does not repeat fire")
 var saved:PackedByteArray=game.combat.capture()
 check(game.combat.state.take_round(9) and game.combat.restore(saved) and game.combat.state.get_rounds(9)==14,"host combat save component restores pistol magazine")
 game.session_menu.set_open(true)
 check(not game.combat.fire() and not game.combat.reload(),"menus block handgun actions")
 game.session_menu.set_open(false);await ticks(30)
 var seated:=cues.count("gun/seat")
 check(game.combat.reload(),"partial reload starts")
 game.player_hud.equip_item(1);await ticks(110)
 check(game.combat.state.get_rounds(9)==14 and game.combat.rounds_in_bag(9)==25,"switching tools cancels reload without consuming cartridges")
 check(cues.count("gun/seat")==seated,"tool switch cancels the later magazine seating cue")
 check(game.player_hud.equip_item(9),"PX9 re-equips for held-trigger test")
 await ticks(80)
 var held_start_shots:int=game.combat.shots
 var held_start_bursts:int=game.tool_view.human.handgun_flash.bursts
 var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true
 Input.parse_input_event(press);Input.flush_buffered_events()
 await ticks(90)
 var held_rounds:int=game.combat.state.get_rounds(9)
 check(held_rounds<=12 and held_rounds>0,"holding left mouse repeats shots at the existing recoil cadence")
 check(game.tool_view.human.handgun_flash.bursts-held_start_bursts==game.combat.shots-held_start_shots,"held trigger emits exactly one muzzle burst per accepted shot")
 var human:Node=game.tool_view.human
 var actions:Array=[];human.px9.action_started.connect(func(action:String):actions.append(action))
 var shot_times:Array[float]=[]
 human.px9.action_started.connect(func(action:String):
  if action in ["fire","aim_fire","fire_last","aim_fire_last"]:shot_times.append(game.combat.timer))
 var aim:=InputEventMouseButton.new();aim.button_index=MOUSE_BUTTON_RIGHT;aim.pressed=true
 Input.parse_input_event(aim);Input.flush_buffered_events();await ticks(70)
 check(actions.has("aim_fire") and human.handgun_aiming,"held fire continues in aimed recoil after aim press")
 aim=InputEventMouseButton.new();aim.button_index=MOUSE_BUTTON_RIGHT;aim.pressed=false
 Input.parse_input_event(aim);Input.flush_buffered_events();await ticks(50)
 check(actions.has("fire") and not human.handgun_aiming,"aim release returns held fire to hip recoil")
 var longest_gap:=0.0
 for i in range(1,shot_times.size()):longest_gap=maxf(longest_gap,shot_times[i]-shot_times[i-1])
 print("Aim/fire maximum shot gap: ",longest_gap)
 check(shot_times.size()>=3 and longest_gap<.44,"aim press/release adds no delay to normal recoil cadence")
 var released:=cues.count("gun/release")
 check(game.combat.reload(),"reload interrupts recoil while the trigger remains held")
 var reload_shots:int=game.combat.shots
 await ticks(30)
 check(game.combat.shots==reload_shots and game.combat.reload_slot>=0,"held trigger cannot interrupt active reload")
 await ticks(15)
 await ticks(195)
 check(cues.count("gun/release")==released+1,"handgun reload releases the magazine once")
 check(game.combat.reload_slot<0 and game.combat.shots>reload_shots,"held fire resumes after reload completes")
 held_rounds=game.combat.state.get_rounds(9)
 press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=false
 Input.parse_input_event(press);Input.flush_buffered_events()
 await ticks(40)
 check(game.combat.state.get_rounds(9)==held_rounds,"releasing left mouse immediately stops repeated fire")
 game.session_menu.set_open(true)
 press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true
 Input.parse_input_event(press);Input.flush_buffered_events();await ticks(40)
 check(game.combat.state.get_rounds(9)==held_rounds,"menu blocks held-trigger repetition")
 press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=false
 Input.parse_input_event(press);Input.flush_buffered_events()
 game.session_menu.set_open(false);await ticks(40)
 while game.combat.state.get_rounds(9)>1:game.combat.state.take_round(9)
 released=cues.count("gun/release")
 seated=cues.count("gun/seat")
 check(game.combat.fire(),"last loaded round fires")
 await ticks(40)
 check(game.combat.reload_slot>=0,"last round automatically reloads after recoil even with trigger released")
 await ticks(220)
 check(cues.count("gun/release")==released+1 and cues.count("gun/seat")==seated+1,"reload after the last round adds one release and one seating cue")
 check(game.combat.state.get_rounds(9)>0,"automatic empty reload replenishes the magazine")
 game.session_menu.set_open(true)
 var reserve:int=game.combat.rounds_in_bag(9)
 if reserve>0:inventory.consume_items(PackedInt64Array([228,reserve]),inventory.snapshot().revision)
 while game.combat.state.get_rounds(9)>0:game.combat.state.take_round(9)
 game.session_menu.set_open(false);await ticks(40)
 var shots_before:int=game.combat.shots
 var flashes_before:int=human.handgun_flash.bursts
 press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true
 Input.parse_input_event(press);Input.flush_buffered_events();await ticks(60)
 check(game.combat.shots==shots_before and game.combat.reload_slot<0 and not actions.has("dry_fire"),"empty reserve neither shoots nor loops a dry-fire/reload animation")
 check(human.handgun_flash.bursts==flashes_before and not human.handgun_flash.lamp.visible,"empty trigger never emits a muzzle flash")
 press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=false
 Input.parse_input_event(press);Input.flush_buffered_events()
 game.shutdown_requested=true;check(await game.terrain.shutdown_after_edits(),"temporary world shuts down safely")
 game.free();await process_frame;await process_frame
 print("PX9_WORLD checks=",checks," failures=",failures);quit(1 if failures else 0)
