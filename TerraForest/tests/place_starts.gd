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

func run()->void:
	if not "--temporary" in OS.get_cmdline_user_args():quit(1);return
	check_road_survey()
	check_woodland()
	var form:=Browser.new()
	root.add_child(form)
	form.name_field.text="StartReview_"+str(OS.get_process_id())
	form.seed_field.value=1703
	var initial:String=form.selected_start()
	check(initial==(House.DATA.start.id if House.ENABLED else Spawn.ROAD),"default follows admission")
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
		var marker:=Spawn.from_marker(placement,House.DATA.start)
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
