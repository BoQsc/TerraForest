# SPDX-License-Identifier: 0BSD
extends "res://tests/game_session_scene_process.gd"
## Frozen G04 workload:600 physical steps/mode;4096-cell bulk update followed
## by a32-cell paid native site publication. Complete frame walls include
## receive/preparation/commit/collider/subscribers/deferred drawing and waiting.
## Local input timestamps never substitute for server/remote sample age.
var _phase:=""
var _last_us:=0
var _frames:Array=[]
var _streams:Array=[]
var _physics_cost:Array=[]
var _source_cost:Array=[]
var _body_latency:Array=[]
var _draw_latency:Array=[]
var _input_us:=0
var _input_position:=Vector3.ZERO
var _body_seen:=false
var _draw_seen:=false
var _summaries:Dictionary={}
var _operations:Array=[]
var _native_tick:=0
var _site_round:=0
var _blocked_samples:Array=[]
var _remote_samples:Array=[]
func timed(label:String,operation:Callable)->Variant:
	var started:=Time.get_ticks_usec();var result:Variant=operation.call()
	_operations.append({"operation":label,"start_us":started,"elapsed_us":Time.get_ticks_usec()-started})
	print("QOS_OPERATION ",JSON.stringify(_operations[-1]));return result
func percentile(values:Array,p:float)->float:
	if values.is_empty():return INF
	values.sort();return values[mini(values.size()-1,int(ceil(values.size()*p))-1)]
func _frame()->void:
	if _phase.is_empty():return
	var now:=Time.get_ticks_usec()
	if _last_us>0:_frames.append((now-_last_us)/1000.0)
	_last_us=now
	if session!=null and session.mode!="idle":
		_streams.append(maxi(session._stats.coordination_last_us,session._stats.present_last_us)/1000.0)
		_physics_cost.append(session._stats.stream_last_us/1000.0);_source_cost.append(session._stats.source_last_us/1000.0)
		if _input_us>0 and not session.stats().view_ready:
			_blocked_samples.append({"at_us":now,"pending_ms":(now-_input_us)/1000.0});_input_us=0
		if role=="writer" and _frames.size()%30==0:
			for other:int in source._avatars:
				_remote_samples.append({"entity":other,"native":source.native_owner.actor_state(other),"local_latest_server_tick":source._last_tick,"receive_age_ms":(now-source._last_received_us)/1000.0,"interpolation_delay_ms":100})
	if _input_us>0 and not _body_seen and world.player.global_position.distance_squared_to(_input_position)>.000001:
		_body_latency.append((now-_input_us)/1000.0);_body_seen=true
func _draw()->void:
	if _phase.is_empty() or _input_us==0 or _draw_seen:return
	if world.player.global_position.distance_squared_to(_input_position)>.000001:
		_draw_latency.append((Time.get_ticks_usec()-_input_us)/1000.0);_draw_seen=true
func sample_input(tick:int)->void:
	world.app_focused=true;world.session_menu.set_open(false);Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if tick%60==1:
		key(KEY_D,false);key(KEY_A,false)
		_input_position=world.player.global_position;_input_us=Time.get_ticks_usec();_body_seen=false;_draw_seen=false
		if session.mode!="idle" and not session.stats().view_ready:
			_blocked_samples.append({"tick":tick,"at_us":_input_us});_input_us=0
		key(KEY_D if (tick/60)%2==0 else KEY_A,true)
func start_capture(name:String)->void:
	_frames=[];_streams=[];_physics_cost=[];_source_cost=[];_body_latency=[];_draw_latency=[];_blocked_samples=[];_remote_samples=[];_last_us=0;_input_us=0;_phase=name
func finish_capture(name:String)->Dictionary:
	_phase=""
	var result:Dictionary={"frame_ms":_frames.duplicate(),"stream_ms":_streams.duplicate(),"body_ms":_body_latency.duplicate(),"draw_ms":_draw_latency.duplicate(),"frame_p99_ms":percentile(_frames.duplicate(),.99),"frame_max_ms":_frames.max() if not _frames.is_empty() else INF,"stream_p95_ms":percentile(_streams.duplicate(),.95),"stream_p99_ms":percentile(_streams.duplicate(),.99),"body_p99_ms":percentile(_body_latency.duplicate(),.99),"draw_p99_ms":percentile(_draw_latency.duplicate(),.99)}
	result.complete_physics_ms=_physics_cost.duplicate();result.source_simulation_ms=_source_cost.duplicate()
	result.collision_unavailable_samples=_blocked_samples.duplicate();result.remote_samples=_remote_samples.duplicate()
	_summaries[name]=result;return result
func phase(name:String)->Dictionary:
	start_capture(name)
	for tick in range(1,601):await physics_frame;sample_input(tick)
	key(KEY_D,false);key(KEY_A,false)
	await RenderingServer.frame_post_draw
	return finish_capture(name)
func native_input_tick(_frame:int,_delta:float)->void:
	_native_tick+=1
	for identity:int in [1001,1002]:
		var row:Dictionary=source._actors[identity]
		var direction:Vector3=Vector3.RIGHT if identity==1001 else Vector3.FORWARD
		if ((_native_tick-1)/60)%2==1:direction=-direction
		source.accept_intent(identity,source.native_owner.make_input(_native_tick,direction,0.0,0.0,0,0.0,1))
	source.simulate(_native_tick,1)
func native_control(warmup:bool=false)->Dictionary:
	var anchor:Vector3=world.focus
	check(domain.host(root,port).ok,"native control uses the existing standalone M05 owner with no remote recipients")
	check(source.begin(world,true) and source.establish_view(1) and source.admit_actor(1001,1,1,false) and source.admit_actor(1002,2,1,false),"native control binds exactly two real authority bodies through the same component/motor")
	_native_tick=0;world.package_context.physics_tick.connect(native_input_tick)
	var label:="authority_native_warmup" if warmup else "authority_native_control"
	start_capture(label)
	await workload(false)
	check(await wait_until(func()->bool:return _native_tick>=(120 if warmup else 600),15000),"native warmup/control completes its declared fixed-input phase")
	var result:Dictionary=finish_capture(label)
	world.package_context.physics_tick.disconnect(native_input_tick)
	source.stop();check(domain.leave(),"native control releases its actual component and sole transport before session admission")
	world.set_interest(PackedVector3Array([anchor]))
	await physics_frame;await physics_frame
	return result
func game_server()->void:
	check(await wait_until(func()->bool:return not read("observer_prepared").is_empty() and not read("writer_prepared").is_empty(),90000),"QoS peers prepare the actual island")
	domain=domain_owner();process_frame.connect(_frame)
	await native_control(true)
	var native:Dictionary=await native_control()
	check(session.host(root,port,2).ok,"QoS authority starts its real shared session")
	write("invitations",{"writer":session.grant_player(),"observer":session.grant_player()})
	var admitted:bool=await wait_until(func()->bool:return active_count()==2,45000)
	check(admitted,"QoS clients finish verified baseline admission")
	if not admitted:return
	domain=domain_owner()
	var initial:Dictionary=session.grant_domain(session.roster()[0].principal,"example.shared_building",-1)
	print("QOS_INITIAL_GRANT ",JSON.stringify(initial))
	check(initial.ok,"first explicit grant over existing committed geometry reserves its role before automatic reader callbacks")
	check(await wait_until(func()->bool:return session.domain_roles().size()==2,10000),"the native control's committed geometry automatically admits both initial view-only domains")
	for grant:Dictionary in session.roster():
		var visible:=false
		for existing:Dictionary in session.domain_roles():
			if existing.principal==grant.principal and existing.read_only:visible=true
		check(visible,"QoS receives its automatically granted read-only geometry view without a duplicate role grant")
	check(await wait_until(func()->bool:return read("qos_quiet_begin").get("ok",false),25000),"authority records its equivalent fixed-input quiet control")
	start_capture("authority_quiet")
	check(await wait_until(func()->bool:return read("qos_bulk_begin").get("ok",false),45000),"fixed-input local and impaired-input controls precede bulk admission")
	var quiet:Dictionary=finish_capture("authority_quiet")
	start_capture("authority_bulk")
	await workload(true)
	check(await wait_until(func()->bool:return read("qos_writer_done").get("ok",false),15000),"rendered writer completes the frozen frame window")
	var loaded:Dictionary=finish_capture("authority_bulk")
	check(loaded.frame_ms.size()>=450 and native.frame_ms.size()>=450 and quiet.frame_ms.size()>=450,"authority full-frame windows include identical native authoring/save/publication outside transport callbacks")
	check(loaded.stream_p95_ms<=1 and loaded.stream_p99_ms<=2,"authority stream coordination meets frozen1/2ms percentiles with full physical work separately recorded")
	check(loaded.frame_p99_ms-native.frame_p99_ms<=2 and loaded.frame_max_ms-native.frame_max_ms<=8,"authority added network bulk/publication meets frozen2/8ms full-frame limits against equivalent native control")
	write("qos_authority_result",{"phases":_summaries,"operations":_operations,"stats":session.stats(),"adapter":session._adapter()._stats,"scope":"Actual authority complete frames versus the same two-body fixed-input native motor and M05 authoring/save/paid placement without remote domain recipients. Quiet movement is also recorded, not substituted for equivalent work."})
	print("QOS_AUTHORITY ",JSON.stringify({"native_p99":native.frame_p99_ms,"bulk_p99":loaded.frame_p99_ms,"added_worst":loaded.frame_max_ms-native.frame_max_ms,"stream_p95":loaded.stream_p95_ms,"stream_p99":loaded.stream_p99_ms}))
	process_frame.disconnect(_frame)
	write("qos_server_done",{"ok":true,"stats":session.stats()})
func workload(shared:bool)->void:
	var authority:RefCounted=domain.authoritative_document()
	check(timed("new_bulk_scene",authority.new_scene.bind(1,true)).ok,"QoS opens the real native authoring owner")
	var edits:=PackedInt32Array();edits.resize(4096*4)
	for i in 4096:edits[i*4]=i%16;edits[i*4+1]=(i/16)%16;edits[i*4+2]=i/256;edits[i*4+3]=97
	# Native deltas contain both before/after records;4096 in one delta exceed
	# the existing128KiB allowance. Use two admitted deltas, no budget increase.
	var first:Dictionary=timed("first_2048",authority.apply_compound.bind(1,edits.slice(0,2048*4),[]))
	var second:Dictionary=timed("second_2048",authority.apply_compound.bind(1,edits.slice(2048*4),[]))
	print("QOS_BULK ",JSON.stringify([first,second]))
	check(first.ok and second.ok,"4096 native authoring edits enter two production-budgeted bulk deltas")
	if shared:check(await wait_until(func()->bool:return read("writer_bulk_applied").get("ok",false) and read("observer_bulk_applied").get("ok",false),10000),"both live moving peers install the complete native bulk change")
	else:await create_timer(1.0).timeout
	check(timed("new_site_scene",authority.new_scene.bind(1,true)).ok,"QoS starts its separate paid site definition")
	edits.resize(32*4)
	for i in 32:edits[i*4]=i%8;edits[i*4+1]=i/8;edits[i*4+2]=0;edits[i*4+3]=97
	check(timed("wall_32",authority.apply_compound.bind(1,edits,[])).ok and timed("save_variant",domain.request.bind(domain.save_variant,["M06 QoS wall"])).ok,"native variant publication follows bulk without a test-only codec")
	var asset:Resource=domain._variants[-1]
	var inventory:RefCounted=world.package_context.state_owner("player_loadout")
	var empty:RefCounted=load("res://addons/player_runtime/item_catalog.gd").create_inventory()
	var costs:Dictionary=ClassDB.instantiate("NativePrefabPlacement").compile_costs(asset,world.construction_recipes())
	check(costs.ok and inventory.restore_storage_snapshot(empty.capture_storage_snapshot()) and inventory.grant_items(costs.costs,inventory.snapshot().revision).ok,"QoS uses actual compiled costs and canonical inventory")
	var at:=Vector3i((world.focus+Vector3(8,4,8+4*_site_round)).floor());_site_round+=1
	check(timed("configure_site",domain.configure_site.bind(world.structures.blocks,{},inventory,at,Vector3i(8,4,1),world.construction_recipes(),world.construction_protections,world.construction_site_ready)).ok,"QoS grants a real resident collision site")
	var inspected:Dictionary=load("res://addons/tf_content/prefab_definition.gd").inspect(asset,load("res://addons/tf_content/prefab_definition.gd").models(domain._context()))
	var placed:Dictionary=timed("place",domain.request.bind(domain.place,[inspected.id,inspected.fingerprint,at,0,"%032x"%_site_round]))
	print("QOS_PLACE ",JSON.stringify(placed))
	check(placed.ok and await wait_until(func()->bool:return domain._placement.outcome(1,placed.get("ticket","")).get("status")=="placed",10000),"QoS paid placement reaches native terminal publication")
	if shared:write("qos_site_done",{"at":[at.x,at.y,at.z]})
func game_client()->void:
	if role=="writer":
		process_frame.connect(_frame);RenderingServer.frame_post_draw.connect(_draw)
		world.fly=false
		world.yaw=0.0;world.pitch=0.0
		for tick in 60:await physics_frame
		await phase("local")
	check(await wait_until(func()->bool:return not read("invitations").is_empty(),100000),"QoS invitation arrives")
	check(session.join(root,port,read("invitations")[role].token).ok and await wait_until(func()->bool:return session.mode=="joined" and session.stats().view_ready,15000),"QoS joins the original prepared collision view")
	domain=domain_owner()
	var domain_ready:bool=await wait_until(func()->bool:return domain.replication()!=null and domain.replication().ready,30000)
	check(domain_ready,"QoS building domain is baseline-ready before measurement")
	if not domain_ready:return
	if role=="writer":
		for tick in 60:await physics_frame
		write("qos_quiet_begin",{"ok":true})
		write("fault_profile_0",{"rtt_ms":0,"jitter_ms":0,"loss":0.0,"duplicate":0.0,"bursts":false})
		await phase("quiet")
		write("fault_profile_1",{"rtt_ms":50,"jitter_ms":20,"loss":.01,"duplicate":.02,"bursts":true})
		await phase("delayed")
		write("fault_profile_2",{"rtt_ms":100,"jitter_ms":20,"loss":.05,"duplicate":.02,"bursts":true})
		await phase("impaired")
		write("fault_restore",{"ok":true})
		for tick in 60:await physics_frame
		write("qos_bulk_begin",{"ok":true})
		var completion:=func(_revision:int)->void:
			if domain.projected_document().document.get_cell(Vector3i(15,15,15))==97:write("writer_bulk_applied",{"ok":true})
		domain.replication().updated.connect(completion)
		await phase("bulk")
		domain.replication().updated.disconnect(completion)
		var local:Dictionary=_summaries.local;var loaded:Dictionary=_summaries.bulk
		check(loaded.frame_ms.size()>=500 and _summaries.quiet.frame_ms.size()>=500,"whole frames include receive through deferred rendering for the full frozen window")
		check(loaded.stream_p95_ms<=1 and loaded.stream_p99_ms<=2,"stream coordination/application meets frozen1/2ms percentiles; complete source physics recorded separately")
		check(loaded.frame_p99_ms-local.frame_p99_ms<=2 and loaded.frame_max_ms-local.frame_max_ms<=8,"bulk added whole-frame p99 and worst stall meet frozen2/8ms limits against local/native control")
		check(loaded.body_ms.size()>=2 and loaded.draw_ms.size()>=2 and loaded.body_p99_ms<=34 and loaded.draw_p99_ms<=50,"local input reaches actual body and drawing independently of server acknowledgement")
		for profile:String in ["quiet","delayed","impaired"]:
			var trace:Dictionary=_summaries[profile]
			check(trace.body_ms.size()>=2 and trace.draw_ms.size()>=2 and trace.body_p99_ms<=34 and trace.draw_p99_ms<=50 and not trace.remote_samples.is_empty(),"ready local body/draw and separate remote sample age recorded under actual UDP profile "+profile)
		check(not read("qos_site_done").is_empty() and session.stats().view_ready and source.native_owner.actor_state(session.entity).get("baseline",false),"measured native collider publication releases its exact matching player baseline")
		write("qos_result",{"phases":_summaries,"stats":session.stats(),"adapter":session._adapter()._stats,"scope":"One rendered client and two data/physics peers through actual UDP0/50/100ms RTT with jitter/loss/duplicates/bursts. Complete frame walls include readiness pauses. Body/draw share one process clock; unavailable collision samples are explicitly recorded. Remote tick/sample/receive age and100ms interpolation delay are separate; no cross-process wall-clock synchronization or one-way latency claim."})
		print("QOS ",JSON.stringify({"local_p99":local.frame_p99_ms,"bulk_p99":loaded.frame_p99_ms,"added_worst":loaded.frame_max_ms-local.frame_max_ms,"stream_p99":loaded.stream_p99_ms,"body_p99":loaded.body_p99_ms,"draw_p99":loaded.draw_p99_ms}))
		write("qos_writer_done",{"ok":true});process_frame.disconnect(_frame);RenderingServer.frame_post_draw.disconnect(_draw)
	else:
		var deadline:=Time.get_ticks_msec()+55000;var tick:=0
		while read("qos_writer_done").is_empty() and Time.get_ticks_msec()<deadline:
			await physics_frame;tick+=1
			var state:Dictionary=source.native_owner.actor_state(session.entity)
			var sequence:int=((int(state.head)+1)&0xffffffff) if state.get("has_input",false) else 1
			session.submit_intent(source.identity,source.native_owner.make_input(sequence,Vector3.FORWARD if ((tick-1)/60)%2==0 else Vector3.BACK,0.0,0.0,0,0.0,session.view))
			if domain.projected_document().document.get_cell(Vector3i(15,15,15))==97 and read("observer_bulk_applied").is_empty():write("observer_bulk_applied",{"ok":true})
	check(await wait_until(func()->bool:return read("qos_server_done").get("ok",false),15000),"QoS authority and peers finish without a stalled stream")
