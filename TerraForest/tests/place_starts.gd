# SPDX-License-Identifier: 0BSD
extends "res://tests/expedition_room.gd"

const Recipe=preload("res://addons/world_runtime/world_recipe.gd")
const Form=preload("res://demo/world_creation_panel.gd")
const House=preload("res://addons/addon_places/next/bracken_house/site.gd")

class Browser extends "res://demo/worlds.gd":
	var submission:=PackedStringArray()
	func start_preparation(result:Dictionary,_slot:String)->void:
		submission=result.args

func choose(form:Control,id:String)->void:
	var menu:OptionButton=form.start_choice
	for index in menu.item_count:
		if menu.get_item_metadata(index)==id:
			check(not menu.is_item_disabled(index),"enabled start "+id)
			menu.select(index)
			menu.item_selected.emit(index)
			return
	check(false,"missing choice "+id)

func check_stands()->void:
	var gate_z:float=House.PROFILE[7]
	var land:Dictionary=House.DATA.landscape
	for turn in 4:
		var placement:={"origin":Vector3i(100,50,100),"rotation":turn}
		var pivot:=Vector3(.5,0,.5)
		var rot:=Basis(Vector3.UP,-turn*PI*.5)
		var origin:=Vector3(placement.origin)+pivot-rot*pivot
		var gate:=origin+rot*Vector3(0,0,gate_z)
		var centres:=Spawn.Places.grove_regions({"placed_sites":{House.DATA.id:placement}})
		var saved:={}
		for c in centres:saved[Vector3i(c)]=true
		var frame:=Spawn.Places.stand_frame(gate,gate_z,land.groves,saved)
		check(frame.is_equal_approx(Transform3D(rot,origin)),"tree stand follows saved rotation "+str(turn))
		check(not Spawn.Places.stand_frame(gate,gate_z,land.groves,{}).origin.is_finite(),"missing groves never plant trees")

func check_woodland()->void:
	check_stands()
	var path:=preload("res://addons/tf_content/asset_library.gd").role("place.next.bracken_house.woodland","planting")
	var garden:=preload("res://addons/addon_places/next/bracken_house/landscape.gd").new()
	if check(garden.sheet!=null and garden.sheet.resource_path==path,"published woodland feeds the installed house"):
		var points:PackedVector3Array=garden.sheet.get_meta("positions")
		var species:PackedInt32Array=garden.sheet.get_meta("species")
		var height:PackedFloat32Array=garden.sheet.get_meta("size")
		var clear_lane:=true
		var shoulders:=Vector2i.ZERO
		for i in points.size():
			var pt:=points[i]
			if pt.z>=4. and pt.z<=8.4 and absf(pt.x-.5)<2.55:clear_lane=false
			if pt.z>=8. and pt.z<=40.:
				var spread:=.34*height[i] if species[i] in [6,8] else 0.
				if absf(pt.x)<House.PROFILE[10]+spread:clear_lane=false
				if pt.z>15. and absf(pt.x)<10. and species[i]==8 and height[i]>2.5:
					shoulders[0 if pt.x<0 else 1]+=1
		check(clear_lane,"stairs and road approach clear of planting")
		check(shoulders.x>0 and shoulders.y>0,"tall hazel on both sides of the trail")
	garden.free()

func check_road_survey()->void:
	const Ground=preload("res://addons/addon_places/runtime/landscape.gd")
	check(Ground.driveway_retry_delay("pending",12)>0. and
			Ground.driveway_retry_delay("pending",Ground.MAX_SURVEY_RETRIES)==0. and
			Ground.driveway_retry_delay("unavailable",0)==0.,"bounded retry for slow structure reads only")
	var road:=PackedByteArray()
	var wet:=PackedByteArray()
	road.resize(3*Ground.DRIVE_SAMPLES)
	wet.resize(road.size())
	for lane in 3:
		for i in range(41,Ground.DRIVE_SAMPLES):road[lane*Ground.DRIVE_SAMPLES+i]=1
	var free_lane:=PackedByteArray([0])
	check(Ground.driveway_edge(road,wet,free_lane,18.).get("edge")==Vector3.ONE*38.5 and
			Ground.driveway_edge(road,wet,PackedByteArray(),18.).has("reason") and
			Ground.driveway_edge(road,wet,PackedByteArray([1]),18.).has("reason"),"require a complete clear approach")
	wet[15]=1
	check(Ground.driveway_edge(road,wet,free_lane,18.).has("reason"),"water still blocks access")

class Gate extends RefCounted:
	var position:Vector3
	func get_place_position(marker:int)->Vector3:
		return position if marker==House.DATA.marker else Vector3.INF

func check_provisions()->void:
	const Catalog=preload("res://addons/player_runtime/item_catalog.gd")
	const Pickup=preload("res://addons/world_runtime/material_pickups.gd")
	const Storage=preload("res://addons/world_runtime/world_persistence.gd")
	var first:RefCounted=Catalog.create_inventory()
	var other:RefCounted=Catalog.create_inventory()
	check(Catalog.grant_starter_loadout(first,true),"original construction kit available")
	var before:PackedByteArray=first.capture_storage_snapshot()
	check(not Spawn.prepare_belt(first,[[8,229,1],[9,5,2]]) and first.capture_storage_snapshot()==before,"invalid kit leaves inventory untouched")
	var t:=Time.get_ticks_usec()
	var ok:=Spawn.prepare_belt(first,House.DATA.start.belt)
	var us:=Time.get_ticks_usec()-t
	var slots:Array=first.snapshot().slots
	check(ok and slots[7].item==229 and slots[8].item==214 and slots[9].item==601 and slots[9].count==5 and
			slots.filter(func(stack):return stack.count!=0).size()==3,"apple manual and coins on 8 9 0 only")
	var host:=Pickup.new()
	var guest:=Pickup.new()
	root.add_child(host)
	root.add_child(guest)
	if not check(host.prepare(Storage.new(),first) and guest.prepare(Storage.new(),other),"ordinary pickup owners prepared"):
		host.free();guest.free();return
	var region:=Gate.new()
	var lot:={"origin":Vector3i(100,20,100),"rotation":1}
	var plan:={"placed_sites":{House.DATA.id:lot}}
	var tools:Dictionary=Spawn.Places.wall_tools()
	var center:=Spawn.point(lot,Vector3(2.65,14.17,-12.88))
	region.position=Spawn.point(lot,Vector3(0,0,House.PROFILE[7]))
	t=Time.get_ticks_usec()
	var published:=Spawn.Places.publish_pickups(host,plan)
	var publish_us:=Time.get_ticks_usec()-t
	var store:RefCounted=host.stores[5]
	var nearby:Dictionary=store.query_sphere(center,.05,4,32)
	if not check(published and nearby.ids.size()==1,"one real shovel beside the window"):
		host.free();guest.free();return
	var identity:int=store.persistent_id(nearby.ids[0])
	var unclaimed:PackedByteArray=store.capture_storage_snapshot()
	check(host._restore(unclaimed,5) and store.resolve_identity(identity)>0,"uncollected shovel survives reload")
	var pose:=Spawn.Places.wall_tool_pose(region,tools[5],center)
	if not check(pose.get("turn")==1 and pose.get("lean")==16 and
			Spawn.Places.wall_tool_pose(region,tools[5],center+Vector3.RIGHT*.01).is_empty(),"only exact wall position is tilted"):
		host.free();guest.free();return
	t=Time.get_ticks_usec()
	var transform:=host._wall_transform(5,center,pose)
	var fit_us:=Time.get_ticks_usec()-t
	var view:Dictionary=host.renderers[5].refresh(center,64.,4096)
	# Headless Godot keeps the selection but has no MultiMesh readback.
	# bracken_house --views --loft checks the uploaded transform on Forward+.
	check(view.get("rendered")==1 and view.ids[0]==store.resolve_identity(identity),"native renderer selects the authored shovel")
	var foot:=INF
	var rear:=INF
	for surface in host.meshes[5].get_surface_count():
		for v:Vector3 in host.meshes[5].surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var world:Vector3=transform*v
			foot=minf(foot,world.y)
			rear=minf(rear,114.-world.x)
	check(absf(foot-34.)<.002 and absf(rear)<.002,"shovel rests on the floor and against the rotated wall")
	var publisher:RefCounted=ClassDB.instantiate("NativePickupReplica")
	var receiver:RefCounted=ClassDB.instantiate("NativePickupReplica")
	var server:RefCounted=ClassDB.instantiate("NativeReplicationRegistry")
	var client:RefCounted=ClassDB.instantiate("NativeReplicationRegistry")
	var remote:RefCounted=guest.stores[5]
	check(publisher.configure(true,Transform3D.IDENTITY) and publisher.bind_batch(5,store,host.stacks[5]) and
			publisher.set_interest(PackedVector3Array([center])) and receiver.configure(false,Transform3D.IDENTITY) and
			receiver.bind_batch(5,remote,guest.stacks[5]) and server.register_source(1,publisher) and client.register_source(1,receiver)
			and server.set_interest(2,center,64) and server.refresh_sources(),"Place pickup replication prepared")
	var packet:PackedByteArray=server.collect(2,1)
	check(client.receive(1,packet,1) and server.acknowledge(2,1,client.receipt(1,packet)) and remote.resolve_identity(identity)>0 and
			Spawn.Places.wall_tool_pose(region,tools[5],remote.get_position(remote.resolve_identity(identity)))==pose,
			"late guest sees the same wall tool")
	var accept:=func(_v:Vector3):return true
	var reject:=func(_v:Vector3):return false
	var eye:=center+Vector3(-1.6,1.4,0)
	var contact:=center+host.visual_offset(5)
	var end:=eye+(contact-eye)*1.1
	check(not host.collect_aimed(eye,end,first,reject).ok and store.contains(store.resolve_identity(identity)),"blocked pickup stays in place")
	var collected:Dictionary=host.collect_aimed(eye,end,first,accept)
	check(collected.ok and first.snapshot().slots[0].item==5 and not host.collect_near(center,other,accept).ok,
			"one collection grants the shovel in slot one")
	check(server.refresh_sources() and client.receive(1,server.collect(2,1),2) and remote.resolve_identity(identity)==0,
			"authoritative collection removes the guest projection")
	var claimed:PackedByteArray=store.capture_storage_snapshot()
	var saved:PackedByteArray=first.capture_storage_snapshot()
	check(host._restore(claimed,5) and other.restore_storage_snapshot(saved) and other.snapshot().slots[0].item==5 and
			store.resolve_identity(identity)==0,"reload retains the carried shovel without restocking")
	print("PLACE_PROVISIONS belt_us=",us," seed_us=",publish_us," fit_us=",fit_us," saved_pickup_delta=",unclaimed.size()-claimed.size())
	host.free()
	guest.free()

const Field=preload("res://addons/volumetric_terrain/mesh_codec.gd")

func check_ground()->void:
	# The actual site planner, native bank packets, sound probe and contact brush.
	# Rebuild from the same seed each time. Never load a player's terrain.
	GDExtensionManager.load_extension("res://addons/volumetric_terrain/terrain_core.gdextension")
	var core:RefCounted=ClassDB.instantiate("TerrainCore")
	var seed_cmd:=Field.command(6,[1703,38])
	if not check(Field.reply_ok(core.execute(seed_cmd)),"fresh terrain for Bracken"):return
	var candidates:=PackedVector3Array()
	for x in [736,984,1224,620,1140,890,1360,460]:
		for z in [1220,680,1060,875,1470,530,1140,760]:
			candidates.append(Vector3(x,0,z))
	var site:=House.plan(core,House.asset(),candidates,[])
	if not check(site.ok,"Bracken ground survey"):return
	var packets:Array=ClassDB.instantiate("NativeGenerationEarthworks").compile(site.segments,[])
	var times:=PackedInt64Array()
	var before:=OS.get_static_memory_usage()
	for i in 15:
		if i:core.execute(seed_cmd)
		var start:=Time.get_ticks_usec()
		var stamp:Dictionary=core.bake_generated_earthworks(packets)
		times.append(Time.get_ticks_usec()-start)
		if not stamp.ok or stamp.completed!=packets.size():
			check(false,"Bracken grading failed")
			return
	times.sort()
	print("PLACE_GRADE ",site.origin," packets=",packets.size()," median_us=",times[7]," bytes=",OS.get_static_memory_usage()-before)
	var audio:=preload("res://addons/stillwood/world.gd").new()
	var soil:=true
	var rock:=true
	for offset in [Vector3(8,0,6),Vector3(-8,0,-6),Vector3(0,0,14)]:
		var top:Vector3=Vector3(site.origin)+offset
		var revision:int=core.execute(Field.command(13)).decode_u32(12)
		var hit:=Field.decode_density_ray(core.execute(Field.density_ray_command(top+Vector3.UP,top-Vector3.UP,64,revision,true)))
		if hit.status!="hit":
			check(false,"Bracken lawn contact")
			continue
		var probe:=Field.point_command(hit.position-hit.normal*.10)
		probe.encode_u32(0,26)
		var material:int=core.execute(probe).decode_u32(12)
		var sound:String=audio.CONTACT.get(audio.surface_name(material,hit,"dirt"),"")
		var dig:=Field.brush(hit.position,hit.position-hit.normal*.35,.65,Field.CONTACT_MINING_SHAPE,false,1)
		var items:=Field.excavation_samples(core.execute(dig))
		print("PLACE_DIG ",offset," sound=",sound," stone=",items[0]+items[1]," soil=",items[10])
		soil=soil and sound=="work/dig" and items[10]>0 and items[0]+items[1]==0
		var deep:=top-Vector3.UP*3.
		var below:=Field.excavation_samples(core.execute(Field.brush(deep,deep,.65,0,false,1)))
		rock=rock and below[1]>0 and below[10]==0
	audio.free()
	check(soil,"Bracken lawn and approach sound and yield topsoil")
	check(rock,"Bracken foundation retains stone beneath the soil")
	var saved:PackedByteArray=core.execute(Field.command(4))
	var restored:RefCounted=ClassDB.instantiate("TerrainCore")
	var load_field:=Field.command(5)
	load_field.append_array(saved.slice(12))
	check(Field.reply_ok(restored.execute(load_field)) and restored.execute(Field.command(4))==saved,"graded soil and excavation survive reload")
	check_soil_depth(core)

func check_soil_depth(core:RefCounted)->void:
	# Undeveloped ground outside Bracken. Compare the render payload with
	# the undug surface at the same XZ, including the bottom of a deep cut.
	var centre:=Vector3(583,49,1162)
	var region:=func():
		var epoch:int=core.execute(Field.command(13)).decode_u32(12)
		return Field.decode_mesh(core.build_owned_region(576,1152,16,1,32,64,epoch))
	var intact:Dictionary=region.call()
	if not check(intact.has("arrays"),"intact soil mesh"):return
	var top:PackedVector3Array=intact.arrays[Mesh.ARRAY_VERTEX]
	core.execute(Field.brush(centre,centre,3.,0,false,1))
	var cut:Dictionary=region.call()
	if not check(cut.has("arrays"),"excavated soil mesh"):return
	var points:PackedVector3Array=cut.arrays[Mesh.ARRAY_VERTEX]
	var colors:PackedColorArray=cut.arrays[Mesh.ARRAY_COLOR]
	var bands:=0
	var error:=0.
	for i in points.size():
		var p:=points[i]
		if p.distance_to(centre)>3.6:continue
		var nearest:=INF
		var depth:=0.
		for v in top:
			var d:=Vector2(v.x-p.x,v.z-p.z).length_squared()
			if d<nearest:
				nearest=d
				depth=v.y-p.y
		if nearest>.6 or depth<.2:continue
		bands|=1<<mini(2,floori(depth))
		error=maxf(error,absf(colors[i].a*8.-4.-depth))
	print("SOIL_DEPTH bands=",bands," max_error_m=",error)
	check(bands==7 and error<.12,"mesh retains continuous soil depth through the stone transition")

func run()->void:
	if not "--temporary" in OS.get_cmdline_user_args():quit(1);return
	check_ground()
	check_road_survey()
	check_woodland()
	check_provisions()
	var form:=Browser.new()
	root.add_child(form)
	form.name_field.text="StartReview_"+str(OS.get_process_id())
	form.seed_field.value=1703
	var initial:String=form.selected_start()
	check(initial==(House.DATA.start.id if House.ENABLED else Spawn.ROAD),"default follows admission")
	check(initial=="bracken_house.loft","new worlds default to the loft")
	check(not Spawn.unavailable(Spawn.FRONTIER,38,2).is_empty(),"island rejects the original civic house")
	check(not Spawn.unavailable("missing.start",38,2).is_empty(),"unknown start rejected")
	var key:=form.selected_preview_key()
	var selected:=Spawn.Places.select_sites(38,0,House.DATA.start.id)
	var road_sites:=Spawn.Places.select_sites(38,0,Spawn.ROAD)
	check(road_sites==Spawn.Places.select_sites(38) and road_sites.all(func(row):return row.site!=House),"older starts keep their original lots")
	check(not Recipe.from_arguments(PackedStringArray(["--world-start=missing.start"])).ok,"start requires a recipe")
	check(Recipe.encode(Recipe.planning(Recipe.DEFAULTS,Spawn.FRONTIER))==Recipe.encode(Recipe.DEFAULTS),"first entry preserves the terrain recipe")
	if House.ENABLED:
		check(selected.size()==road_sites.size()+1 and selected[0].site==House,"only selected starter reserves first lot")
		form.launch_selected(true)
		check(Recipe.from_arguments(form.submission).start_id==House.DATA.start.id,"default sent to generation")
		check(not Spawn.resolve(House.DATA.start.id,{},[],Vector3.ZERO).ok,"absent house cannot silently become road")
		choose(form,"bracken_house.bedroom")
		form.launch_selected(true)
		check(Recipe.from_arguments(form.submission).start_id=="bracken_house.bedroom" and
				Spawn.Places.select_sites(38,0,"bracken_house.bedroom")==selected,"bedroom remains selectable in the same house")
	choose(form,Spawn.ROAD)
	check(not House.ENABLED or key!=form.selected_preview_key(),"preview invalidates on change")
	var road:=Vector3(10,12,13)
	check(Spawn.resolve(Spawn.ROAD,{},[],road).position==road,"original outdoor point")
	form.launch_selected(true)
	var submitted:=Recipe.from_arguments(form.submission)
	check(submitted.ok and submitted.start_id==Spawn.ROAD and submitted.options.introduction==1,"road keeps island quest")
	Form.apply_style(form,Form.FRONTIER_EXPEDITION)
	choose(form,Spawn.FRONTIER)
	form.introduction.button_pressed=false
	form.launch_selected(true)
	submitted=Recipe.from_arguments(form.submission)
	check(submitted.ok and submitted.start_id==Spawn.FRONTIER and submitted.options.introduction==0,"upstairs without quest")
	Form.apply_style(form,Form.INHABITED_ISLAND)
	form.submission.clear()
	form.launch_selected(true)
	check(form.submission.is_empty() and form.start_note.visible,"incompatible choice refused explicitly")
	form.free()
	var classic:=Recipe.DEFAULTS.duplicate()
	classic.introduction=0
	var plan:Dictionary=preload("res://addons/world_runtime/world_generation_plan.gd").build(1703,33,true,true,"",Recipe.planning(classic,Spawn.FRONTIER))
	check(plan.get("ok",false) and Spawn.select(plan.get("sites",[])).ok,"trader-independent civic room fits")
	check(Spawn.legacy(Recipe.DEFAULTS)==Spawn.FRONTIER and Spawn.legacy(Recipe.INHABITED_ISLAND)==Spawn.ROAD,"legacy recipes retain starts")
	for turn in 4:
		var placement:={"origin":Vector3i(100,20,100),"rotation":turn}
		var marker:=Spawn.from_marker(placement,Spawn.Places.start_marker(House.DATA.start,"bracken_house.bedroom"))
		var loft:=Spawn.from_marker(placement,House.DATA.start)
		check(loft.position.distance_to(Spawn.point(placement,Vector3(.65,14,-6.25)))<.001 and
				loft.exit[1].distance_to(Spawn.point(placement,Vector3(.65,14,-13)))<.001,"loft faces rear window "+str(turn))
		check(marker.position.distance_to(Spawn.point(placement,House.asset().get_meta("wake_candidate")))<.001 and
				marker.exit[1].distance_to(marker.position)>1.,"rotated bedroom and heading "+str(turn))
		stage=Fixture.new()
		root.add_child(stage)
		stage.player=CharacterBody3D.new()
		stage.add_child(stage.player)
		var structures=preload("res://addons/structures/structures_world.gd").new()
		stage.add_child(structures)
		if not check(structures.prepare(),"collision fixture prepares"):stage.free();continue
		for catalog:String in ["furniture","ladder","storage","window","door","guardrail","fence"]:
			load("res://addons/structures/"+catalog+"_catalog.gd").register(structures)
		preload("res://addons/structures/pack_registry.gd").register(structures)
		var lot:Dictionary={"asset":Homes.Catalog.asset("house_c1"),"origin":placement.origin,"rotation":turn}
		var placer=ClassDB.instantiate("NativePrefabPlacement")
		var result:Dictionary=placer.place(structures.blocks,lot.asset,lot.origin,turn,structures.model_collections(),[])
		if not check(result.get("ok",false),"classic placement "+str(turn)+" "+str(result.get("reason",""))):stage.free();continue
		var focus:=Spawn.point(lot,Spawn.LOCAL)
		structures.blocks.set_focus(focus)
		structures.blocks.set_collision_radius(64)
		structures.blocks.flush_bakes()
		structures.set_model_focus(focus)
		var bounds:=AABB(focus-Vector3(25,10,25),Vector3(50,35,50))
		var deadline:=Time.get_ticks_msec()+15000
		while not structures.is_collision_region_ready(bounds) and Time.get_ticks_msec()<deadline:await process_frame
		await frames()
		check(Spawn.clear(stage,focus),"original bedroom clear "+str(turn))
		await exit_house(lot,structures)
		stage.free()
		await frames()
	print("PLACE_STARTS failures=",failures," checks=",checks," peak=",OS.get_static_memory_peak_usage())
	quit(1 if failures else 0)
