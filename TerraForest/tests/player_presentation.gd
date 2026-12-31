# SPDX-License-Identifier: 0BSD
extends "res://tests/player_replication.gd"
var output:=""
class MotionView extends RefCounted:
	var view:Node3D
	func presentation_views()->Dictionary:return {42:{"generation":1,"node":view}}
	func presentation_tick()->float:return 3.0
func run()->void:
	if DisplayServer.get_name()!="headless":
		root.mode=Window.MODE_WINDOWED;root.size=Vector2i(640,360);root.content_scale_size=Vector2i(640,360)
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):output=argument.trim_prefix("--output=")
	for name in ["tf_runtime/tf_runtime","player_runtime/player_runtime"]:GDExtensionManager.load_extension("res://addons/"+name+".gdextension")
	if "--replica-cost" in OS.get_cmdline_user_args():
		await replica_cost()
		quit(1 if failures else 0)
		return
	var floor:=StaticBody3D.new();floor.collision_layer=1;floor.position.y=-.5
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(80,1,80);shape.shape=box;floor.add_child(shape);root.add_child(floor)
	await physics_frame;await physics_frame
	await corrections()
	await replay_correction()
	await camera_collision()
	clock_jitter()
	avatar_override()
	await character()
	floor.free();await process_frame
	quit(1 if failures else 0)

func generation()->int:
	return (RefCounted.new().get_instance_id() >> 24) & ((1 << 39)-1)

func replica_cost()->void:
	# The reference supplies the missing effect only in this isolated cost
	# comparison. Normal checks and the candidate must use the live attachment.
	var reference:bool="--reference-torch" in OS.get_cmdline_user_args()
	var avatar:Node3D=load("res://addons/characters/runtime/remote_avatar.gd").new("lab")
	root.add_child(avatar)
	avatar.process_mode=Node.PROCESS_MODE_DISABLED
	var camera:=Camera3D.new()
	root.add_child(camera);camera.position=Vector3(1.7,1.4,-3.8);camera.look_at(Vector3.UP);camera.current=true
	var display:Node=avatar.human
	avatar.present_motion(Vector3.RIGHT*2.,true,false,.1)
	avatar.present_carried(6,0,0)
	var flame:Node3D=display.torch_effects
	if reference:
		if flame!=null:
			check(false,"reference requires unmodified Survivor")
			avatar.free();camera.free();return
		flame=preload("res://addons/characters/runtime/torch_effects.gd").new()
		display.held_visual.add_child(flame)
		flame.position=Vector3.UP*(display.held_visual.mesh.get_aabb().end.y-.36)
		flame.set_burning(true)
		avatar._world_layers(flame)
	if not is_instance_valid(flame):
		check(false,"replicated Survivor has a torch")
		avatar.free();camera.free();return
	check(flame.burning and world_layers(flame),"replicated torch uses world layers")
	var probe:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	var viewport:=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	for block in 5:
		var before:PackedInt64Array=probe.thread_work()
		var memory:=OS.get_static_memory_usage()
		var start:=Time.get_ticks_usec()
		var created:=generation()
		for i in 600:
			avatar.present_carried(6,0,0)
			display._process(1./60.)
			flame.advance(1./60.)
		var allocations:=generation()-created-1
		var elapsed:=Time.get_ticks_usec()-start
		var retained:=OS.get_static_memory_usage()-memory
		var after:PackedInt64Array=probe.thread_work()
		print("REPLICA_CPU ",JSON.stringify({"block":block,"steps":600,"elapsed_us":elapsed,"cycles":after[0]-before[0],"cpu_us":after[1]-before[1],"allocations":allocations,"net_bytes":retained,"peak":OS.get_static_memory_peak_usage(),"pose":hash(display.held_visual.global_transform)}))
	var render:Dictionary=await measure_torch(viewport,flame,display)
	render.reference=reference
	render.peak=OS.get_static_memory_peak_usage()
	print("REPLICA_RENDER ",JSON.stringify(render))
	if not reference and "--compare-render" in OS.get_cmdline_user_args():
		await compare_torch_render(avatar,flame,viewport)
	avatar.free();camera.free()

func measure_torch(viewport:RID,flame:Node3D,display:Node=null,traveller:Node3D=null)->Dictionary:
	var gpu:=0.
	var cpu:=0.
	var draws:=0
	var primitives:=0
	for i in 150:
		if display:display._process(1./60.)
		if traveller:traveller.position.x=.5*sin(i*.04)
		flame.advance(1./60.)
		await RenderingServer.frame_post_draw
		if i<30:continue
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	check(gpu>0 and draws>0 and flame.lamp.light_energy>0,"visible torch render timing")
	return {"frames":120,"gpu_ms":gpu,"cpu_ms":cpu,"draws":draws,"primitives":primitives}

func compare_torch_render(avatar:Node3D,live:Node3D,viewport:RID)->void:
	# Replay identical travel from the same pose so both lights update
	# shadows. Keep the GPU busy between samples in this diagnostic only.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	var hand:MeshInstance3D=avatar.human.held_visual
	var control:=preload("res://addons/characters/runtime/torch_effects.gd").new()
	hand.add_child(control)
	control.position=Vector3.UP*(hand.mesh.get_aabb().end.y-.36)
	avatar._world_layers(control)
	check(live.global_transform.is_equal_approx(control.global_transform),"live torch matches reference placement")
	for pair in 12:
		for slot in 2:
			var candidate:bool=slot==pair%2
			live.set_burning(candidate)
			control.set_burning(not candidate)
			var active:Node3D=live if candidate else control
			active.clock=0.
			var render:Dictionary=await measure_torch(viewport,active,null,avatar)
			render.pair=pair
			render.live=candidate
			print("TORCH_PAIR ",JSON.stringify(render))
	control.free()

func corrections()->void:
	var authority:=body();var predicted:=body();var host:=owner();var client:=owner()
	host.set_view(1);client.set_view(1)
	host.attach(42,1,authority,0);client.attach(42,1,predicted,1);client.apply_records(host.drain_records())
	predicted.position.x+=.4
	await physics_frame
	client.predict(42,client.make_input(1,Vector3.RIGHT,0,0,0,0,1),1)
	host.submit_input(42,1,client.input_packet(42));host.authority_tick(1,1)
	var before:=predicted.position
	check(client.apply_records(host.drain_records()) and predicted.position.distance_to(authority.position)<.005,"authoritative reconciliation still corrects the actual body immediately")
	var offset:Vector3=client.presentation_offset(42,0)
	check(offset.length()>.3 and (predicted.position+offset).distance_to(before)<.005,"render residual preserves the previous visual pose without modifying physics")
	var physical:=predicted.transform;var previous:=offset.length();var decays:=true
	for i in 30:
		var value:Vector3=client.presentation_offset(42,1.0/60.0);decays=decays and value.length()<=previous+.00001;previous=value.length()
	check(decays and client.presentation_offset(42,0).length()<.001 and predicted.transform==physical,"residual converges smoothly and never integrates the physical body")
	predicted.position.x+=.3
	await physics_frame
	client.predict(42,client.make_input(2,Vector3.RIGHT,0,0,0,0,1),1);host.submit_input(42,1,client.input_packet(42));host.authority_tick(2,1);client.apply_records(host.drain_records())
	check(client.presentation_offset(42,0).length()>.2,"another correction is observable through native presentation state")
	client.presentation_offset(42,1.0)
	check(client.presentation_offset(42,0)==Vector3.ZERO,"long rendering stalls clear the residual instead of reappearing on the next frame")
	authority.position.x+=10
	await physics_frame
	host.authority_tick(3,1);client.apply_records(host.drain_records())
	check(client.presentation_offset(42,0)==Vector3.ZERO and predicted.position.distance_to(authority.position)<.005,"large authoritative relocations snap instead of gliding through geometry")
	check(client.set_view(2) and client.presentation_offset(42,0)==Vector3.ZERO,"fresh geometry views discard old presentation residuals")
	host.detach(42,1);client.detach(42,1);authority.free();predicted.free()
func replay_correction()->void:
	var authority:=body();var predicted:=body();var host:=owner();var client:=owner()
	host.set_view(1);client.set_view(1);host.attach(42,1,authority,0);client.attach(42,1,predicted,1);client.apply_records(host.drain_records())
	predicted.position.x+=.4
	for tick in range(1,13):
		await physics_frame
		var input:PackedByteArray=client.make_input(tick,Vector3.RIGHT,0,0,0,0,1)
		client.predict(42,input,1)
		if tick<=3:host.submit_input(42,1,input);host.authority_tick(tick,1)
	check(client.apply_records(host.drain_records()) and client.actor_state(42).replaying,"delayed state starts bounded native history replay")
	var before:=predicted.position
	await physics_frame
	client.predict(42,client.make_input(13,Vector3.RIGHT,0,0,0,0,1),1)
	check(client.actor_state(42).replaying and client.presentation_offset(42,0)==Vector3.ZERO,"unfinished replay retains current physics and publishes no partial visual correction")
	await physics_frame
	client.predict(42,client.make_input(14,Vector3.RIGHT,0,0,0,0,1),1)
	check(not client.actor_state(42).replaying and client.presentation_offset(42,0).length()>.3 and client.stats().replays>=10,"completed replay publishes one correction after its bounded history catches up")
	check(predicted.position.x<before.x and not client.resynchronization_required(),"replayed physics corrects drift without a new baseline or second body")
	host.detach(42,1);client.detach(42,1);authority.free();predicted.free()
class AvatarProvider extends RefCounted:
	func create_avatar(_entity:int,_generation:int)->Node3D:
		var node:=Node3D.new();node.name="CustomAvatar";return node
class AvatarScope extends RefCounted:
	var custom:=AvatarProvider.new()
	func entries(kind:String)->Array[Dictionary]:return [{"value":custom}] if kind=="player.avatar" else []
func avatar_override()->void:
	var bridge=load("res://addons/addon_game_session/player_bridge.gd").new();var scope:=AvatarScope.new();bridge._scope=weakref(scope)
	var node:Node3D=bridge._make_avatar(42,1)
	check(node.name=="CustomAvatar","explicit addon avatar provider retains priority over the installed character default")
	node.free();bridge.stop()
func clock_jitter()->void:
	var bridge=load("res://addons/addon_game_session/player_bridge.gd").new()
	bridge._observe_clock(100,1000000)
	check(is_equal_approx(bridge.presentation_tick(1000000),97.0),"healthy20Hz stream starts with one snapshot of interpolation delay")
	var previous:float=bridge.presentation_tick(1000000);var monotonic:=true;var sample:=1
	for frame in range(1,181):
		var now:=1000000+frame*16667
		while sample<60 and now>=1000000+sample*50000+[0,14000,-8000,9000][sample%4]:
			bridge._observe_clock(100+sample*3,1000000+sample*50000+[0,14000,-8000,9000][sample%4]);sample+=1
		var current:float=bridge.presentation_tick(now)
		monotonic=monotonic and current>=previous and current-previous<=1.101
		previous=current
	check(monotonic and bridge._clock_delay>=3 and bridge._clock_delay<=9,"arrival jitter adjusts bounded delay without rewinding or jumping the render clock")
	var received:int=bridge._last_received_us
	bridge._observe_clock(bridge._last_tick,received+5000)
	check(bridge._last_received_us==received,"duplicate/local-absent state does not reset clock anchoring")
	bridge.stop();bridge._observe_clock(0xfffffffe,1000000)
	previous=bridge.presentation_tick(1000000);bridge._observe_clock(1,1050000)
	var wrapped:float=bridge.presentation_tick(1050000)
	check(fposmod(wrapped-previous,4294967296.0)>2.6 and fposmod(wrapped-previous,4294967296.0)<3.4,"presentation remains continuous across native tick wrap")
	bridge.stop();check(bridge.presentation_tick()==-1,"stopped sessions retain no previous render timeline")
func camera_collision()->void:
	var pawn:=body();var wall:=StaticBody3D.new();wall.collision_layer=1;wall.position=Vector3(.6,1,0)
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.1,2,2);shape.shape=box;wall.add_child(shape);root.add_child(wall)
	await physics_frame;await physics_frame
	var driver=load("res://addons/player_runtime/player_driver.gd")
	var before:=pawn.transform
	var clipped:Vector3=driver._constrain_offset(pawn,1.68,Vector3.RIGHT)
	check(clipped.x>.4 and clipped.x<.5 and pawn.transform==before,"visual camera correction stops before real world geometry without moving the pawn")
	check(driver._constrain_offset(pawn,1.68,Vector3.LEFT)==Vector3.LEFT and driver._constrain_offset(pawn,1.68,Vector3.ZERO)==Vector3.ZERO,"unobstructed and settled camera corrections retain their exact offsets")
	pawn.free();wall.free()
func survivor_handoffs(avatar:Node3D)->void:
	var display:Node3D=avatar.human
	var eye:=Camera3D.new()
	root.add_child(eye)
	eye.position=Vector3.UP*1.68
	display.view=eye
	for third in [false,true,false]:
		display.third=third
		display.present_replica(1./60.,Vector3.ZERO,Vector3.ZERO,true,false)
		check(display.body.local_view!=third and display.presentation.is_local!=third and
			(display.body.parts.Head.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON)==third,
			"predicted Survivor body matches the active camera, third="+str(third))
	display.view=null
	eye.free()
	display.third=true
	display.body.first_person(false)
	avatar.present_carried(9,0,0)
	check(display.px9==display.firearm and display.px9.motion==display.firearm.clock and display.action_remaining>0.,
		"remote handgun exposes the mounted action clock")
	for i in 100:display._process(1./60.)
	avatar.present_carried(6,0,0)
	check(display.torch_effects==null and display.px9.motion.current_action=="holster","no flame before holster completes")
	for i in 100:display._process(1./60.)
	var flame:Node3D=display.torch_effects
	check(display.px9==null and flame!=null and flame.burning and world_layers(flame),"deferred torch lights on world layers")
	if not flame:return
	avatar.present_carried(0,0,0)
	check(not flame.burning and not flame.is_processing() and flame.lamp.light_energy==0.,"empty hand stops torch light and animation")
	avatar.present_carried(6,0,0)
	check(display.torch_effects==flame and flame.burning and flame.is_visible_in_tree(),"torch reuses its original emitter")

func character()->void:
	var provider=load("res://addons/addon_coop_gameplay/actor_presentation.gd").new()
	var survivor:Node3D=provider.create_avatar(42,1);root.add_child(survivor)
	var peer:Node3D=provider.create_avatar(43,1);root.add_child(peer)
	check(survivor.human.body.human and survivor.human.body.survivor_library==survivor.human.body.CURRENT,"default remote survivor")
	check(survivor.find_children("*","CollisionObject3D",true,false).is_empty() and survivor.find_children("*","Camera3D",true,false).is_empty(),"passive remote player")
	check(instance_from_id(survivor.get_meta("_tf_player_visual")).is_ancestor_of(survivor.human) and world_layers(survivor.human),"survivor visual and world layers")
	check(survivor.human.study_hands.current==peer.human.study_hands.current and survivor.human.body_mesh!=peer.human.body_mesh,"shared meshes and independent poses")
	peer.present_motion(Vector3.FORWARD,true,true,.2)
	peer.present_carried(2,1,0)
	peer.human._process(.05)
	check(peer.human.action_presenter().active and not survivor.human.action_presenter().active and peer.human.crouched,"replica pose isolation")
	peer.free()
	survivor_handoffs(survivor)
	survivor.free()
	# Exercise the exact existing R11 clip contract under explicit legacy selection.
	var avatar:Node3D=load("res://addons/characters/runtime/remote_avatar.gd").new("original");root.add_child(avatar)
	var camera:=Camera3D.new();camera.position=Vector3(1.7,1.4,-3.8);root.add_child(camera);camera.look_at(Vector3(0,1,0));camera.current=true
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-30,150,0);root.add_child(light)
	var environment:=WorldEnvironment.new();environment.environment=Environment.new();environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color(.16,.19,.22);environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=.7;root.add_child(environment)
	check(avatar.find_children("*","Skeleton3D",true,false).size()==1 and avatar.find_children("*","CollisionObject3D",true,false).is_empty(),"default provider creates the real character rig without another physics body")
	check(instance_from_id(avatar.get_meta("_tf_player_visual",0))==avatar.human,"default avatar retains the shared visual identity used by normal scene entry")
	check(world_layers(avatar.human),"remote body and clothing remain visible when the local body layer is culled")
	var other:Node3D=load("res://addons/characters/runtime/remote_avatar.gd").new("original");root.add_child(other)
	var first=avatar.human
	var second=other.human
	check(first.unarmed_body_mesh==second.unarmed_body_mesh and first.handgun_body_mesh==second.handgun_body_mesh,"entering interest reuses prepared body geometry")
	for library in [&"item_motion",&"px9_base",&"ranger"]:
		check(first.animation_player.get_animation_library(library)==second.animation_player.get_animation_library(library),"entering interest reuses composed animation library "+String(library))
	var previous:String=first.active_clip
	other.present_carried(1,0,0)
	check(first.animation_player!=second.animation_player and first.body_mesh!=second.body_mesh and first.clothing!=second.clothing and not is_same(first.clips,second.clips),"playback, appearance and clip lookup belong to each character")
	check(first.current!=second.current and first.active_clip==previous and first.body_mesh.mesh!=second.body_mesh.mesh,"changing a second character leaves the first pose and body unchanged")
	var prepared:WeakRef=weakref(first.unarmed_body_mesh)
	var composed:WeakRef=weakref(first.animation_player.get_animation_library(&"item_motion"))
	check_material_isolation(second)
	other.free()
	var host:=owner();var receiver:=owner();var pawn:=body();host.attach(42,1,pawn,0)
	var spawn:=func(_entity:int,_generation:int)->Node3D:return avatar
	var retire:=func(_entity:int,_generation:int,_hidden:bool)->void:pass
	receiver.configure_presentation(spawn,retire);receiver.apply_records(host.drain_records());receiver.present(0)
	await process_frame;await process_frame
	check(avatar.human.third_person and avatar.human.motion_override and avatar.human.body==null,"shared character animation consumes presentation motion without a fake controller")
	host.submit_input(42,1,host.make_input(1,Vector3.RIGHT,0,.2,0));host.authority_tick(1,0);receiver.apply_records(host.drain_records());receiver.present(1)
	for i in 4:await process_frame
	check(avatar.human.motion_velocity.x>5 and avatar.human.active_clip.contains("Walk"),"native replicated walking selects normal walking animation")
	check(is_equal_approx(avatar.look.pitch,.2) and avatar.look.head>=0,"replicated look pitch reaches the normal head-pose modifier")
	var motion:=MotionView.new();motion.view=avatar.view
	provider._motion=weakref(motion);provider._scene=weakref(root);provider.native_owner=ClassDB.instantiate("NativeReplicatedValues")
	provider.native_owner.set_value(84,1,Vector3.ZERO,1);provider.native_owner.set_value(85,1,Vector3.ZERO,0);provider.present(0)
	check(avatar.human.current==1 and provider._visuals.is_empty(),"ordinary public held-item source equips the rig without a duplicate floating item")
	for i in 8:await process_frame
	await photograph("standing_pickaxe")
	host.submit_input(42,1,host.make_input(2,Vector3.ZERO,0,0,4));host.authority_tick(2,0);receiver.apply_records(host.drain_records());receiver.present(2)
	for i in 12:await process_frame
	check(avatar.human.crouched and avatar.scale==Vector3.ONE and avatar.human.scale==Vector3.ONE and avatar.human.active_clip.contains("Crouch"),"remote crouch uses the authored pose without squashing the human mesh")
	await photograph("crouched_pickaxe")
	provider.native_owner.set_value(84,1,Vector3.ZERO,701)
	provider.present(0)
	check(avatar.human.current==701 and not avatar.human.held_item.visible and provider._visuals.is_empty(),"a remote table selection has no palm miniature or floating pickup")
	provider.native_owner.set_value(85,1,Vector3.ZERO,-2)
	provider.present(0)
	check(avatar.human.placement_active and avatar.human.active_clip=="FP_Place_Relaxed","remote object placement uses the empty-hand gesture")
	provider.native_owner.set_value(84,1,Vector3.ZERO,0)
	provider.present(0)
	check(avatar.human.placement_active,"clearing the paid remote slot preserves the placement cue")
	avatar.human._process(1.0)
	check(avatar.present_carried(999999,0,0) and avatar.human.held_item.visible and avatar.human.held_item.mesh==avatar.human.held_item.fallback,"unrecognized addon items retain the existing universal held-mesh fallback")
	check(not avatar.present_carried(4,0,0),"assembly tool retains its existing shared carried-mesh adapter")
	check(avatar.present_carried(9,0,0) and avatar.human.px9!=null and world_layers(avatar.human),"lazy handgun equipment preserves world visibility without another collision owner")
	avatar.present_carried(2,0,0)
	avatar.human._process(.05)
	avatar.present_carried(9,0,0)
	check(avatar.human.rifle_holster_item==9,"quick reselect keeps the final equipment request through the outgoing animation")
	var redrawn:=false
	for i in 120:
		avatar.human._process(1.0/60)
		if avatar.human.px9!=null and avatar.human.px9.motion.current_action=="equip":redrawn=true
	check(redrawn,"guest sees the returning equip clip when reselecting during a transition")
	check(avatar.human.current==9 and avatar.human.rifle_holster_item<0 and avatar.human.action_remaining<=0 and avatar.human.px9.motion.current_action!="holster","the guest rig settles on the last selected item without a stuck transition")
	avatar.present_carried(1,0,0)
	for i in 120:
		if avatar.human.action_remaining<=0:break
		await physics_frame
	avatar.present_carried(1,100,0)
	check(avatar.human.action_remaining>0 and not avatar.human.swing_clip.is_empty(),"accepted remote swing starts an actual authored action")
	avatar.present_carried(1,-101,0)
	check(not avatar.human.placement_active,"busy remote animation does not overlap another authored action")
	avatar.human.cancel_swing()
	avatar.present_carried(1,-101,1)
	check(avatar.human.placement_active,"accepted placement retries after the previous remote action releases the rig")
	avatar.present_carried(2,0,0)
	for i in 120:
		if avatar.human.action_remaining<=0:break
		await physics_frame
	avatar.present_carried(2,102,4294967294.0)
	check(avatar.human.action_remaining==0,"future replicated action waits for the delayed render clock")
	avatar.present_carried(2,102,0)
	check(avatar.human.action_remaining>0,"same action starts when the render clock reaches its tick")
	avatar.human.cancel_swing();avatar.present_carried(2,102,1)
	check(avatar.human.action_remaining==0,"consumed remote action cannot restart on another presentation frame")
	check_locomotion(avatar)
	provider.stop();receiver.detach(42,1);host.detach(42,1);pawn.free();avatar.free();camera.free();light.free();environment.free()
	spawn=Callable();retire=Callable();await process_frame
	check(prepared.get_ref()==null and composed.get_ref()==null,"last character releases prepared geometry and animation tracks")

func check_locomotion(avatar:Node3D)->void:
	var human:Node3D=avatar.human
	var skeleton:Skeleton3D=avatar.look.get_skeleton()
	var legs:PackedInt32Array=[]
	for i in skeleton.get_bone_count():
		if "Leg" in String(skeleton.get_bone_name(i)):legs.append(i)
	for item:int in [0,1,2,3,5,6,101,401]:
		avatar.present_carried(item,0,0)
		avatar.present_motion(Vector3.RIGHT*5.5,true,false,.2)
		for i in 100:human._process(1.0/60)
		var pose:Dictionary={}
		for bone:int in legs:pose[bone]=skeleton.get_bone_pose_rotation(bone)
		var rotation:=0.0
		for i in 16:
			human._process(1.0/60)
			for bone:int in legs:rotation=maxf(rotation,skeleton.get_bone_pose_rotation(bone).angle_to(pose[bone]))
		check(rotation>.08,"guest sees moving leg bones with held item %s, %s, radians %.3f"%[item,human.active_clip,rotation])
		avatar.present_motion(Vector3.ZERO,true,true,.2)
		for i in 15:human._process(1.0/60)
		check("Crouch" in human.active_clip,"guest sees crouch with held item %s, %s"%[item,human.active_clip])

func check_material_isolation(view:Node3D)->void:
	var shared:Mesh=view.handgun_body_mesh
	var base:=shared.surface_get_material(0)
	var custom:=StandardMaterial3D.new()
	var individual:Mesh=view.body_mesh.mesh.duplicate(false)
	individual.surface_set_material(0,custom)
	view.body_mesh.mesh=individual
	var layer=preload("res://addons/characters/runtime/px9/item_human_layer.gd")
	var result:=layer.apply_mesh_overrides(view.model,[{"mesh":"Human_Body"}],"",{"Human_Body":shared})
	check(result.passed and view.body_mesh.mesh!=shared and view.body_mesh.mesh.surface_get_material(0)==custom and shared.surface_get_material(0)==base,"a custom material binding never changes another character's prepared mesh")
	layer.restore_meshes(result.snapshots)
	check(view.body_mesh.mesh==individual,"removing a variant restores the character's own mesh")

func world_layers(node:Node)->bool:
	if node is GeometryInstance3D and ((node.layers&1)==0 or (node.layers&(1<<19))!=0):return false
	for child:Node in node.get_children():
		if not world_layers(child):return false
	return true
func photograph(name:String)->void:
	if output.is_empty() or DisplayServer.get_name()=="headless":return
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(640,360);root.content_scale_size=Vector2i(640,360)
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image.get_size()==Vector2i(640,360),"capture uses the declared640x360 viewport")
	check(image.save_jpg(output.path_join(name+".jpg"),.82)==OK,"bounded rendered "+name+" evidence captured")
