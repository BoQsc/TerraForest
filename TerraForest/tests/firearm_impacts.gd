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
func run()->void:
    ProjectSettings.set_setting("terraforest/impact_effects_settings_path","")
    game=load("res://demo/world.tscn").instantiate();game.temporary_world=true;game.background_fps=60
    game.terrain.backend.disk_cache.enabled=false;root.add_child(game)
    current_scene=game
    root.get_node("WorldSession")._attach_optional_audio()
    var stage:Node=game.get_node("WorldAudio")
    var deadline:=Time.get_ticks_msec()+90000
    while (game.loading_active or game.needs_floor_spawn or not stage.initialized) and Time.get_ticks_msec()<deadline:await process_frame
    check(not game.loading_active and not game.needs_floor_spawn,"temporary world ready")
    if game.loading_active or game.needs_floor_spawn or not stage.initialized:quit(1);return
    check(stage==game.combat.sound_stage and stage.audio!=null,"combat uses Stillwood")
    stage.timer.stop()
    stage.reset_world()
    stage.suspended=false
    stage.audio.listener=game.camera.global_position
    game.set_physics_process(false);game.combat.set_physics_process(false);game.player_view.set_process(false);game._clear_motion()
    game.player_view.entry.finish();game.app_focused=true
    if game.session_menu.developer:game.session_menu.toggle_developer()
    game.session_menu.set_open(false);game.zombies.clear();game.zombies.population_enabled=false;game.zombies.enabled=true
    var fx:Node=game.impact_effects;fx.set_enabled(true,false);fx.set_style(0,false)
    var combat:Node=game.combat
    var folder:="res://reports/firearm_impacts"
    for argument:String in OS.get_cmdline_user_args():
        if argument.begins_with("--review-output="):folder=argument.trim_prefix("--review-output=")
    if DisplayServer.get_name()!="headless":DirAccess.make_dir_recursive_absolute(folder)
    var base:=Vector3i(game.player.global_position.floor())+Vector3i(0,6,0)
    var materials:=["brick","wood","concrete","metal"]
    const Capture=preload("res://tests/coop_capture.gd")
    var shots_before:int=combat.shots
    for i in 4:
        var cell:Vector3i=base+Vector3i(i*2,0,0)
        var word:int=game.structures.blocks.encode_block(1,0,i)
        check(game.structures.blocks.set_cells(PackedInt32Array([cell.x,cell.y,cell.z,word])),"native test block inserted: "+materials[i])
        var centre:=Vector3(cell)+Vector3.ONE*.5
        var hit:Dictionary=game.structures.blocks.raycast_cells(centre+Vector3.BACK*2,centre-Vector3.BACK*2)
        check(not hit.is_empty(),"native cell ray resolves surface: "+materials[i])
        if hit.is_empty():continue
        hit.collider=game.structures.blocks
        var before:int=fx.emitted_events
        var cue:String=["strike/chip","strike/pine","strike/chip","strike/iron"][i]
        var prior:=Capture.spatial_handle(stage,cue)
        combat.impact(hit,Vector3.FORWARD,28,10)
        check(fx.emitted_events==before+1 and fx.last_event.material==materials[i] and fx.last_event.firearm,"confirmed block hit emits one correctly classified compact burst: "+materials[i])
        check(fx.last_event.count<10 and Capture.spatial_handle(stage,cue)>prior,"small fragment budget and matching spatial audio: "+materials[i])
        check(game.world_attack.durability.damage(game.world_attack.block_key(cell),[90,60,120,180][i])==10,"feedback preserves single block damage: "+materials[i])
        if DisplayServer.get_name()!="headless":
            game.camera.global_position=centre+Vector3(.25,.20,1.7);game.camera.look_at(centre)
            await create_timer(.06).timeout;await RenderingServer.frame_post_draw
            root.get_texture().get_image().save_png(folder.path_join(materials[i]+".png"))
        fx.clear_emitters()
    check(combat.holes.holes.size()==4 and combat.holes.holes[0].node.material_override is ShaderMaterial,"hard surfaces receive irregular shader marks")
    var count:int=combat.holes.holes.size()
    var soil_before:=Capture.spatial_handle(stage,"strike/chip")
    combat.resolve_impact_feedback({"kind":"terrain","position":Vector3(base)+Vector3.UP*2,"normal":Vector3.UP})
    check(combat.holes.holes.size()==count+1 and Capture.spatial_handle(stage,"strike/chip")>soil_before and combat.holes.holes.back().node.scale.x>1,"soft ground leaves a wider scuff with the soil puff")
    count=combat.holes.holes.size()
    for kind in ["model","vehicle","tree"]:
        combat.resolve_impact_feedback({"kind":kind,"asset":"wood_door","position":Vector3(base),"normal":Vector3.FORWARD})
    check(combat.holes.holes.size()==count,"doors, vehicles and trees never acquire floating marks")
    var surfaces:CheckButton=game.session_menu.pages.Player.get_node("ProjectileSurfaces")
    check(surfaces.button_pressed and combat.projectile_surfaces,"window damage and surface marks start enabled in the Player menu")
    surfaces.button_pressed=false
    check(not combat.projectile_surfaces and combat.holes.holes.is_empty(),"Player can disable surface damage and clear old marks")
    surfaces.button_pressed=true
    check(combat.projectile_surfaces and combat.holes.holes.is_empty(),"Player can re-enable glass damage without restoring old marks")
    count=combat.holes.holes.size()
    var window:Node3D=game.structures.model(preload("res://addons/structures/window_catalog.gd").KEY)
    var pose:=Transform3D(Basis.IDENTITY,Vector3(base)+Vector3(0,0,4))
    var id:int=window.insert_instance(game.model_tool.records(pose,window),AABB())
    check(id>0,"production window inserted above the test ground")
    window.set_collision_focus(pose.origin)
    for tick in 12:await physics_frame
    var eye:=pose*Vector3(.34,1,1)
    var contact:Dictionary=game.structures.blocks.raycast_scene(eye,eye+Vector3.FORWARD*2,15,[],true)
    check(contact.get("collider")==window,"production ray resolves the window")
    if contact.get("collider")==window:
        var providers:Dictionary=game.persistence.store.providers
        var section:Dictionary=providers["window_damage_v1"]
        # A second protected process can replay the previous process's
        # public section against the same freshly placed native window.
        for arg:String in OS.get_cmdline_user_args():
            if not arg.begins_with("--window-section="):continue
            var data:=Marshalls.base64_to_raw(arg.trim_prefix("--window-section="))
            var accepted:bool=section.validator.validate_snapshot(data) and section.restore.call(data)
            check(accepted and combat.glass.stage(id)==2 and window.is_instance_visual_hidden(id),"fresh process restores the broken window from the saved section")
            var prior_hits:int=combat.hits
            var restored_contact:Dictionary=combat.impact(contact,Vector3.FORWARD)
            check(restored_contact.get("open",false) and combat.hits==prior_hits,"restored opening transmits the next shot without another hit")
            check(section.restore.call(PackedByteArray()) and not window.is_instance_visual_hidden(id),"empty legacy section returns the pane to intact")
        fx.clear_emitters()
        fx.set_breakup_enabled(true,false)
        combat.impact(contact,Vector3.FORWARD)
        check(combat.glass.stage(id)==1 and fx.last_event.material=="glass" and not fx.last_event.broken,"first contact cracks glass with a compact glass impact")
        var old_handle:=Capture.spatial_handle(stage,"work/shatter")
        combat.impact(contact,Vector3.FORWARD)
        check(combat.glass.stage(id)==2 and fx.last_event.broken and Capture.spatial_handle(stage,"work/shatter")>old_handle,"second contact shatters glass with spatial sound and fragments")
        check(combat.holes.holes.size()==count,"shattered glass leaves no floating impact")
        # Replay just this placement in the real save store's provider order.
        # The previous world has already been unloaded on a cold restore.
        var saved:PackedByteArray=section.capture.call()
        print("WINDOW_SECTION ",Marshalls.raw_to_base64(saved))
        window.remove_instances(PackedInt64Array([id]))
        section.restore.call(PackedByteArray())
        var restored:=false
        for key:String in providers:
            if key=="structures":
                var transforms:Array[Transform3D]=[pose]
                window.upsert_transforms(PackedInt64Array([id]),transforms)
            elif key=="window_damage_v1":
                restored=section.restore.call(saved)
        check(restored and section.public_state and combat.glass.stage(id)==2 and window.is_instance_visual_hidden(id),"world restore order keeps the broken window and its public state")
    window.remove_instances(PackedInt64Array([id]))
    fx.clear_emitters();fx.set_enabled(false,false)
    var pine_before:=Capture.spatial_handle(stage,"strike/pine")
    combat.resolve_impact_feedback({"kind":"block","material_id":1,"position":Vector3(base),"normal":Vector3.BACK})
    check(fx.pool.is_empty() and Capture.spatial_handle(stage,"strike/pine")>pine_before,"particle toggle suppresses particles while preserving impact sound")
    fx.set_enabled(true,false)
    count=combat.holes.holes.size()
    var zombie:Node3D
    for offset in [Vector3(0,0,3),Vector3(3,0,0),Vector3(-3,0,0),Vector3(0,0,-3),Vector3(4,0,4),Vector3(-4,0,-4)]:
        zombie=game.zombies.spawn_at(game.player.global_position+offset)
        if zombie!=null:break
    check(zombie!=null,"zombie target spawns on actual terrain")
    if zombie!=null:
        zombie.set_behavior(false);zombie.set_physics_process(false);zombie.animation_player.pause();zombie.skeleton.force_update_all_bone_transforms()
        var mesh:ArrayMesh=zombie._bake_cpu(zombie.part_meshes.torso,Transform3D.IDENTITY)
        var point:=mesh.get_aabb().get_center()
        var health:float=zombie.health
        var emitted:int=fx.emitted_events
        # A living zombie can also vocalize. Count only the contact voice.
        stage.audio.clear()
        check(combat.launch(point+Vector3.BACK*.6,Vector3.FORWARD,9),"native projectile launches at the visible torso")
        check(combat.projectiles.back().weapon==9,"in-flight projectile keeps its pistol feedback identity")
        combat.step_projectiles(.01)
        check(zombie.health<health and fx.emitted_events==emitted+1 and fx.last_event.material=="flesh","projectile damages actual zombie and emits one entrance burst")
        check(stage.audio._channels.filter(func(slot):return slot.handle and slot.key=="fight/strike").size()==1 and Capture.spatial_handle(stage,"fight/strike")>0 and combat.holes.holes.size()==count,"flesh impact sounds once and never leaves a floating bullet mark")
        for option:String in ["blood","reaction","animation"]:combat.pistol_trial.set_option(option,false,false)
        zombie.hit_reaction.clear();zombie._hit_timer=0
        health=zombie.health;emitted=fx.emitted_events
        check(combat.launch(point+Vector3.BACK*.6,Vector3.FORWARD,9),"second actual pistol hit launches with feedback disabled")
        combat.step_projectiles(.01)
        check(zombie.health<health and fx.emitted_events==emitted and not zombie.hit_reaction.is_active() and zombie._hit_timer==0,"live switches suppress blood and reactions without suppressing projectile damage")
        if DisplayServer.get_name()!="headless":
            game.camera.global_position=point+Vector3.BACK*2;game.camera.look_at(point)
            await create_timer(.05).timeout;await RenderingServer.frame_post_draw
            root.get_texture().get_image().save_png(folder.path_join("flesh.png"))
    check(combat.shots==shots_before,"impact cosmetics do not invent trigger shots")
    for i in 16:combat.resolve_impact_feedback({"kind":"block","material_id":3,"position":Vector3(base),"normal":Vector3.BACK})
    check(fx.pool.size()<=8 and stage.audio._channels.size()==stage.audio.CAP,"rapid hits retain bounded particle and audio pools")
    # Keep the 32 simultaneous metal hits out of the isolated sound checks.
    if "--vehicle-fleet" in OS.get_cmdline_user_args():
        await check_vehicle_marks(Vector3(base)+Vector3(0,0,9))
    combat.clear_transients()
    stage.reset_world()
    check(combat.holes.holes.is_empty() and combat.projectiles.is_empty(),"world reset clears marks and projectiles")
    var stopped:=true
    for slot in stage.audio._channels:stopped=stopped and not slot.handle and not slot.node.playing
    check(stopped,"world reset stops transient impact voices")
    game.shutdown_requested=true;check(await game.terrain.shutdown_after_edits(),"temporary world shuts down safely")
    game.free();await process_frame;await process_frame
    print("FIREARM_IMPACTS checks=",checks," failures=",failures);quit(1 if failures else 0)

func check_vehicle_marks(position:Vector3)->void:
    var vehicles:Node=game.world_vehicle
    var pool:Node=game.combat.holes
    var limit:=Time.get_ticks_msec()+15000
    while not vehicles.scene_ready() and Time.get_ticks_msec()<limit:await process_frame
    var id:int=vehicles.fleet.spawn(Transform3D(Basis.IDENTITY,position))
    var admitted:bool=vehicles.fleet_enabled and id>0 and vehicles.activation.admit(id,true)
    check(admitted,"fleet admits a vehicle in the temporary world")
    if not admitted:return
    var body:RigidBody3D=vehicles.activation.residents[id]
    body.freeze=true
    body.set_physics_process(false)
    for i in 3:await physics_frame
    pool.clear()
    var points:Array[Vector3]=[]
    var space:=body.get_world_3d().direct_space_state
    var start:=Time.get_ticks_usec()
    for i in 32:
        var point:=body.global_transform*Vector3((i%8-3.5)*.11,0,(floori(i/8.)-1.5)*.14)
        var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*3,point-Vector3.UP*2,4))
        if hit.get("collider")!=body:continue
        points.append(body.to_local(hit.position))
        game.combat.impact(hit,Vector3.DOWN)
    var setup:=Time.get_ticks_usec()-start
    var pose:=body.global_transform
    start=Time.get_ticks_usec()
    for i in 96:
        body.global_position=pose.origin+Vector3.RIGHT*sin(.1*i)*.14
        pool._process(1./60)
    var elapsed:=Time.get_ticks_usec()-start
    var marks:Array=pool.holes
    var follows:=points.size()==32 and marks.size()==32
    for i in mini(marks.size(),points.size()):
        follows=follows and marks[i].node.visible and marks[i].node.global_position.distance_to(body.to_global(points[i]))<.005
    print("FLEET_IMPACTS count=",points.size()," setup_us=",setup," update96_us=",elapsed)
    check(follows,"32 native chassis hits follow the live fleet body")
    var parked:bool=vehicles.sync_body(id,body) and vehicles.activation.retire(id)
    pool._process(1./60)
    check(parked and follows and marks[0].node.visible and marks[0].node.global_position.distance_to(vehicles.fleet.get_record(id).pose*points[0])<.005,"parking keeps the marks on the same saved vehicle")
