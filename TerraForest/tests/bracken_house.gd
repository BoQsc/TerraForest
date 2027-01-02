# SPDX-License-Identifier: 0BSD
extends "res://tests/places_studio.gd"
## Private Place review, native movement and standard in-memory storage.
## At most six JPEGs in the protected runner's normal receipt lifecycle.
const Draft=preload("res://addons/addon_places/next/bracken_house/author.gd")
const Site=preload("res://addons/addon_places/next/bracken_house/site.gd")
const Library=preload("res://addons/addon_places/library.gd")
const Review=preload("res://addons/addon_places/tools/site_review.gd")
var world:Node3D
const Starts=preload("res://addons/world_runtime/introduction_spawn.gd")
const Pickups=preload("res://addons/world_runtime/material_pickups.gd")
class StudioGate extends RefCounted:
	func get_place_position(marker:int)->Vector3:
		return Vector3(0,0,Site.PROFILE[7]) if marker==Site.DATA.marker else Vector3.INF
class Room extends Node3D:
	var generated_region=preload("res://addons/world_runtime/generated_region.gd").new()
var supplies:Pickups
var belt:RefCounted

func furnish_loft()->bool:
	# The studio places the authored prefab at the origin with no rotation.
	var room:=Room.new()
	root.add_child(room)
	room.generated_region.store=StudioGate.new()
	supplies=Pickups.new()
	room.add_child(supplies)
	var storage:=preload("res://addons/world_runtime/world_persistence.gd").new()
	belt=preload("res://addons/player_runtime/item_catalog.gd").create_inventory()
	var lot:={"origin":Vector3i.ZERO,"rotation":0}
	var plan:={"placed_sites":{Draft.ID:lot}}
	var start:=Starts.resolve(Site.DATA.start.id,plan,[],Vector3.ZERO)
	if not start.ok or not Starts.prepare_belt(belt,start.belt):return false
	if not supplies.prepare(storage,belt) or not Starts.Places.publish_pickups(supplies,plan):return false
	supplies.update_view(.12,start.position,true)
	return supplies.render_status[5].get("rendered")==1

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--temporary" in args:fail("Needs protected runner");return
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):output=arg.get_slice("=",1)
	if output.is_empty():fail("No receipt");return
	if "--planting" in args:
		var home:=Draft.PATH.get_base_dir()+"/"
		var uid:=home+"planting.gd.uid"
		if not FileAccess.file_exists(uid):
			FileAccess.open(uid,FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
		if not ClassDB.class_exists("NativePlaceGrounds"):
			if GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")!=OK:fail("Grounds");return
		if not preload("res://addons/addon_places/tools/bake_planting.gd").compile_sheet(home):fail("Planting");return
		print("BRACKEN PLANTING PASS")
		quit()
		return
	if not ClassDB.class_exists("NativePlayerMovement"):
		if GDExtensionManager.load_extension("res://addons/player_runtime/player_runtime.gdextension")!=OK:fail("Player");return
	world=preload("res://addons/structures/structures_world.gd").new()
	root.add_child(world)
	if not world.prepare():fail("Blocks");return
	for kind in ["furniture","ladder","storage","window","door","guardrail","fence"]:
		if load("res://addons/structures/"+kind+"_catalog.gd").register(world).is_empty():fail(kind);return
	if Draft.Packs.register(world).is_empty():fail("Packs");return
	var asset:Resource=Draft.new().build(world.blocks)
	if not asset:fail("Recipe");return
	var models:Array=asset.get_model_attachments()
	var records:PackedInt32Array=asset.get_records()
	var unique:={}
	var gables:=0
	for j in range(3,records.size(),4):
		if not unique.has(records[j]):unique[records[j]]=world.blocks.decode_block(records[j])
		var block:Dictionary=unique[records[j]]
		if block.is_empty():fail("Bad block");return
		if block.shape in [35,36] and records[j-1] in [-14,-1]:
			if block.appearance!=Draft.BOARDS:fail("Roof finish on the end wall");return
			gables+=1
		if block.shape==28 and records[j-1]==0 and block.rotation not in [1,9]:
			fail("Window trim projects across the opening");return
	if gables!=26:fail("Incomplete timber gables");return
	var stairs:=0
	var stonework:=0
	for j in range(3,records.size(),4):
		var block:Dictionary=unique[records[j]]
		var x:int=records[j-3]
		var y:int=records[j-2]
		var z:int=records[j-1]
		if x>=-1 and x<=1 and z in [4,5] and y==5-z:
			if block.shape!=3 or block.rotation!=2:fail("Lost native stair");return
			stairs+=1
		if z==3 and y in [0,1] and x>=-5 and x<=5:
			if block.shape!=1 or block.appearance!=Draft.LIMESTONE:fail("Broken porch apron");return
			stonework+=1
	if stairs!=6 or stonework!=22:fail("Incomplete porch substrate");return
	var counts:={}
	for model in models:
		if model.model.begins_with(Draft.Joinery.PREFIX):
			var kind:String=model.model.get_slice("/",2)
			counts[kind]=counts.get(kind,0)+1
	if counts.size()!=26 or counts.has("shutter_l") or counts.has("shutter_r"):
		fail("Expected the complete shutter-free exterior "+str(counts));return
	var expected:={"casement":33,"dormer":1,"flashing":1,"ridge":2,"rake_l":14,"rake_r":14,"post":12,
		"stair_cladding":1,"stair_rail":2,"plinth":4,"air_grille":2,"porch_column":4,"porch_beam":3}
	for kind in expected:
		if counts.get(kind)!=expected[kind]:fail("Unexpected coverage "+str(counts));return
	if counts.get("water_table",0)<20:fail("Missing sill returns");return
	print("PASS complete porch, eight dressed steps and foundation")
	print("PASS shutter-free timber gables, windows, corners and pitched edges ",counts)
	print("BRACKEN ",records.size()/4," cells ",unique.size()," styles ",models.size()," attachments")
	if not "--bake" in args:
		var lib:=Library.new()
		if not lib.prepare(ReviewContext.new()) or not lib.activate():fail("Library");return
		var copy:=lib.resolve(Draft.ID)
		if not copy.ok or copy.asset.get_records()!=records or copy.asset.get_model_attachments().size()!=models.size():
			fail("Rebuild or check library entry");return
		var saved:Array=copy.asset.get_model_attachments()
		for i in models.size():
			if models[i].model!=saved[i].model or not models[i].transform.is_equal_approx(saved[i].transform):
				fail("Wrong attachment "+str(i));return
		asset=copy.asset
		lib.deactivate()
	world.blocks.set_focus(Vector3(0,6,-6))
	world.blocks.set_collision_radius(70)
	var empty:PackedByteArray=world.capture_storage_snapshot()
	var placer:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	for yaw in ([3,2,1,0] if not "--views" in args else [0]):
		if not world.restore_storage_snapshot(empty):fail("Empty restore");return
		var timer:=Time.get_ticks_usec()
		var result:Dictionary=placer.place(world.blocks,asset,Vector3i.ZERO,yaw,world.model_collections(),[])
		print("PLACE ",yaw," usec=",Time.get_ticks_usec()-timer," ",result.get("reason",result.get("status","")))
		if not result.ok:
			var probe:Resource=asset.duplicate()
			var low:=0
			var high:=models.size()
			while high-low>1:
				var count:=int((low+high)/2)
				probe.configure_model_attachments(models.slice(0,count))
				var partial:Dictionary=placer.place(world.blocks,probe,Vector3i.ZERO,yaw,world.model_collections(),[])
				if partial.ok:
					low=count
					if not world.restore_storage_snapshot(empty):fail("Restore");return
				else:high=count
			fail("First failing attachment "+str(models[high-1]));return
	if "--bake" in args:
		if ResourceSaver.save(asset,Draft.PATH)!=OK:fail("Bake");return
	else:
		var snapshot:PackedByteArray=world.capture_storage_snapshot()
		print("RESTORE bytes=",snapshot.size())
		if snapshot.is_empty() or not world.restore_storage_snapshot(snapshot):fail("Restore");return
		world.blocks.flush_bakes()
		world.set_model_focus(Vector3(0,6,-6))
		for n in 30:await physics_frame
		if "--views" in args:
			var hinges:RefCounted=ClassDB.instantiate("NativeHingedDoors")
			var doors:Node3D=world.model("architecture/wooden_door/v1")
			for id in doors.get_ids():
				var door:PackedFloat32Array=doors.get_instance(id)
				if door[7]>5:hinges.toggle(doors,id,AABB())
			if "--loft" in args:
				if not furnish_loft():fail("Loft setup");return
				var tool:Dictionary=Site.DATA.pickups[0]
				var center:=Review.point(tool.at)+Vector3.UP*.17
				var expected_pose:=supplies._wall_transform(5,center,tool)
				var rendered:Transform3D=supplies.renderers[5].multimesh.get_instance_transform(0)
				if not rendered.is_equal_approx(expected_pose):
					fail("Unexpected native shovel pose "+str(rendered)+" expected "+str(expected_pose));return
				print("PASS native batch uses the wall pose")
				var shots:Array=Review.recipe(Site).views.filter(func(row):return row[0] in ["wake","shovel"])
				if shots.size()!=2 or not await photos({"views":shots},models):return
				if not await tour():return
			elif "--entrance" in args:
				if not await photos({"views":[
					["approach",[10.1,2.85,22.2],[0,9.8,-2],53],
					["entrance",[3.55,1.58,13.8],[.5,2.22,3.8],42],
					["treads",[-1.85,1.92,8.35],[.35,1.24,4.95],49],
					["masonry",[7.4,1.54,8.6],[4.26,1.38,3.85],40],
					["return",[12.6,1.72,4.8],[6.68,1.5,-1.7],45],
					["porch",[2.7,1.9,10],[.5,3.8,1.5],58]
				]},models):return
			elif "--details" in args:
				if not await photos({"views":[
					["storeys",[6.8,9.3,15.7],[.5,10.7,0],34],
					["shutters",[5.55,11.38,4.55],[4,12.02,0],38],
					["joint",[10.1,8.35,4.35],[6.68,9.5,-.4],41],
					["gable",[5.7,14.7,12.1],[.5,17.4,0],38],
					["eaves",[10.2,12.4,2.1],[6.6,14.85,-1.2],40],
					["roof",[12.2,20.25,8.75],[1.5,14,-4],55]
				]},models):return
			elif not await photos({"views":[
				["approach",[10.1,2.85,22.2],[0,9.8,-2],53],
				["wake",[4.75,7.37,-6.48],[2.22,7.35,-11.2],70],
				["porch",[2.7,1.9,10],[.5,3.8,1.5],58],
				["parlour",[-2,3.55,-4.02],[2.8,3.15,-1.7],74],
				["cellar",[-.32,-.35,-6.2],[-2,-.55,-12.4],64],
				["attic",[1,15.55,-10.55],[0,15.5,-1],70]
			]},models):return
		else:
			if not furnish_loft():fail("Loft setup");return
			if not await tour():return
	print("BRACKEN PASS peak_static=",Performance.get_monitor(Performance.MEMORY_STATIC_MAX))
	quit(0)

func tour()->bool:
	var door_set:Node3D=world.model("architecture/wooden_door/v1")
	var hinges:RefCounted=ClassDB.instantiate("NativeHingedDoors")
	for id in door_set.get_ids():hinges.toggle(door_set,id,AABB())
	for n in 6:await physics_frame
	var player:=CharacterBody3D.new()
	player.collision_mask=7
	player.collision_layer=8
	player.floor_snap_length=.35
	player.floor_max_angle=deg_to_rad(48)
	player.floor_constant_speed=true
	player.safe_margin=.004
	var capsule:=CapsuleShape3D.new()
	capsule.height=1.8
	capsule.radius=.34
	var collider:=CollisionShape3D.new()
	collider.position.y=.9
	collider.shape=capsule
	player.add_child(collider)
	player.position=Draft.SLEEP+Vector3.UP*.01
	root.add_child(player)
	var motor:RefCounted=ClassDB.instantiate("NativePlayerMovement")
	motor.set_step_radius(.34)
	var stops:Array[Vector3]=[]
	var loft:Array=Site.DATA.start.feet
	var reach:Array=Review.recipe(Site).collect.feet
	for p in [[2,6,-7.5],[-.47,6,-7.5],[-.47,6,-10.5],[-2,6,-10.5],
			[-2,10,-4.15],[-.48,10,-4.15],[-.48,10,-10.5],[-2,10,-10.5],
			[-2,14,-4.15],[.5,14,-3],loft,reach,loft,[.5,14,-3],[-2,14,-4.15],[-2,10,-10.5],
			[-.48,10,-10.5],[-.48,10,-4.15],[-2,10,-4.15],[-2,6,-10.5],
			[-.48,6,-10.5],[-.48,6,-4.15],[-2,6,-4.15],[-2,2,-10.5],
			[-.45,2,-10.5],[-.45,2,-4],[-1.56,2,-4],[-1.56,-2,-10.5],
			[-2,-2,-11.3],[-1.56,-2,-10.5],[-1.56,2,-4],[.5,2,-4],
			[.5,2,2],[.5,2,3.6],[.5,0,6.8]]:
		stops.append(Vector3(p[0],p[1],p[2]))
	var visit:=func(goal:Vector3)->bool:
		if not goal.is_equal_approx(Review.point(reach)):return true
		var taken:=supplies.collect_near(player.global_position+Vector3.UP*.5,belt,supplies.reachable_from.bind(player))
		supplies.update_view(.12,player.global_position,true)
		return taken.ok and belt.snapshot().slots[0].item==5 and supplies.render_status[5].rendered==0
	var trip:Dictionary=await Review.walk(self,player,motor,Transform3D.IDENTITY,stops,visit)
	if not trip.ok:fail("Stop "+str(trip.route.size())+" "+trip.reason);return false
	if belt.snapshot().slots[0].item!=5:fail("Missing shovel outside");return false
	print("PASS carried the shovel from the loft through the front door")
	print("PASS bedroom, loft start, shovel reach, cellar and porch exit")
	print("WALK stops=",trip.route.size()," ticks=",trip.ticks," movement_us=",trip.motion_us)
	# Exercise both sides of the actual stair beside the new stringers.
	var path:Array[Vector3]=[Vector3(-.44,0,6.8),Vector3(-.44,2,3.35),Vector3(1.44,2,3.35),Vector3(1.44,0,6.8)]
	var entry:Dictionary=await Review.walk(self,player,motor,Transform3D.IDENTITY,path)
	if not entry.ok:fail("Porch "+entry.reason);return false
	print("ENTRANCE stops=",entry.route.size()," ticks=",entry.ticks," movement_us=",entry.motion_us)
	return true

func scenery()->void:
	# Leave the cellar footprint open. The scenery is only a studio backdrop.
	for node in root.get_children():
		if node is DirectionalLight3D:
			node.rotation_degrees=Vector3(-25,58,0)
			node.light_energy=2.15
			node.directional_shadow_max_distance=66
		if node is WorldEnvironment:
			node.environment.ambient_light_energy=.55
			node.environment.ambient_light_color=Color("f9e3cb")
	for side in [-1,1]:
		surface("grass",Vector3(.5+side*38.5,-.05,-7),Vector2(64,14))
	surface("grass",Vector3(0,-.05,32),Vector2(144,64))
	surface("grass",Vector3(0,-.05,-46),Vector2(144,64))
	surface("gravel",Vector3(.5,-.02,16),Vector2(2.2,20))
	var src:=preload("res://addons/vegetation/source.gd").new()
	if not src.open():fail("Trees");return
	var trees:Mesh=src.mesh([src.material("res://addons/vegetation/bark.gdshader",0),
		src.material("res://addons/vegetation/surface.gdshader",1)])
	var rng:=RandomNumberGenerator.new()
	rng.seed=21073
	var poses:Array[Transform3D]=[]
	for i in 550:
		var x:=rng.randf_range(-43,43)
		var z:=rng.randf_range(-50,32)
		if absf(x-.5)<14.5 and z>-23 and z<10:continue
		if x>0 and x<32 and z>-12 and z<8:continue
		if z>0 and absf(x-.5)<3:continue
		if z>0 and absf(x-.46*z)<10 and z<=25:continue
		var scale:=rng.randf_range(.85,1.66)
		poses.append(Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*scale),Vector3(x,-.1,z)))
	scatter(trees,poses)
	for kind in [8,2]:
		var mesh:Mesh=preload("res://addons/world_ecosystem/woodland_mesh.gd").build(kind,false)
		mesh.surface_get_material(0).set_shader_parameter("wind_strength",0.)
		poses.clear()
		for i in (780 if kind==8 else 4700):
			var x:=rng.randf_range(-20,21)
			var z:=rng.randf_range(-20,25)
			if absf(x-.5)<6.65 and z>-14.1 and z<4:continue
			if z>0 and absf(x-.5)<(2.8 if z<7 else 1.28):continue
			var size:=rng.randf_range(.36,1.07)
			poses.append(Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*size),Vector3(x,-.055,z)))
		scatter(mesh,poses)
