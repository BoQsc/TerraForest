# SPDX-License-Identifier: 0BSD
extends RefCounted
## Physical approach and return. Only simulated engine input is used. Work
## through the real actor, interaction, collision and durability services.
const Review=preload("site_review.gd")
const Actions=preload("asset_actions.gd")
var tree:SceneTree
var game:Node
var report:Dictionary
var entry:Dictionary
var frame:Transform3D
var opened:={}
var hinges:Dictionary
var exercise:Dictionary

func check(ok:bool,reason:String)->bool:
	return tree.check(ok,reason)

func run(flow:RefCounted)->void:
	tree=flow.tree
	game=flow.game
	report=flow.report
	entry=flow.entry
	frame=flow.site_frame
	hinges=entry.site.DATA.get("hinges",{})
	if tree.request.mode=="damage":
		exercise=Review.recipe(entry.site).get("damage",{})
		if not check(not exercise.is_empty(),"declare a tool target in review.json"):return
	report.opened=opened
	var player:CharacterBody3D=game.player
	var motor:RefCounted=game.movement
	var guide:Dictionary=Review.crossing(game.terrain.backend.native,frame,entry.site,game.generated_region.store)
	if not check(guide.ok,str(guide.get("reason","street access"))):return
	report.access=guide.access
	var link:Dictionary=report.get("road_connection",{})
	if link.get("kind")=="driveway":
		if not check(guide.access.has("road") and absf(guide.access.road-link.edge[1])<=.5,
				"driveway and walking survey agree on road edge"):return
	var normal:bool=game.is_physics_processing()
	var door_ticks:bool=game.doors.is_physics_processing()
	game.set_physics_process(false)
	game.doors.set_physics_process(false)
	game._clear_motion()
	player.velocity=Vector3.ZERO
	player.position=frame*guide.origin+Vector3.UP*.08
	game.terrain.focus=player.position
	var ready:=false
	for tick in 600:
		await tree.physics_frame
		if tick>3 and game.terrain.player_region_ready(player.position) and game.structures.is_collision_region_ready(
				AABB(player.position-Vector3(3,2,3),Vector3(6,5,6))):
			ready=true
			break
	if not check(ready and (player.collision_mask&15)==15,"live street collision"):return
	# Gate interactions happen only on foot within normal reach.
	var path:Dictionary=await Review.walk(tree,player,motor,frame,guide.stops,operate)
	report.route=path.route
	game.doors.set_physics_process(door_ticks)
	game.set_physics_process(normal)
	if not check(path.ok,path.get("reason","street traversal")):return
	if not exercise.is_empty():check(report.has("repaired") and (not exercise.destroy or report.has("removed")),"reviewed prop actions")
	report.motion_us=path.motion_us
	report.ticks=path.ticks
	var total:=0
	for kind:String in hinges:
		total+=int(report.expected.get(entry.key+"/"+kind+"/v1",0))
	check(total==opened.size(),"walk operated every authored door")
	check(player.is_on_floor() and absf(player.position.y-frame.origin.y-guide.origin.y)<.12,"returned to approach start")

func operate(goal:Vector3)->bool:
	if not exercise.is_empty() and not report.has("repaired") and goal.is_equal_approx(Review.point(exercise.at)):
		if not await Actions.exercise(self,exercise):return false
	var eye:Vector3=game.player.position+Vector3.UP*1.52
	var pending:=[]
	for kind:String in hinges:
		var key:String=entry.key+"/"+kind+"/v1"
		if not check(game.doors.types.has(key),"hinge registration "+key):return false
		var leaf:Dictionary=game.doors.types[key]
		var batch:Node3D=leaf.collection
		for id:int in batch.get_ids():
			var token:=key+":"+str(id)
			if opened.has(token):continue
			var pose:PackedFloat32Array=batch.get_instance(id)
			if not check(pose.size()==12,"resident door"):return false
			if leaf.state.is_open(id):
				if not check(not leaf.state.is_moving(id),"stable open hinge"):return false
				opened[token]={"pose":Array(pose),"restored":true}
				continue
			var point:=Vector3(pose[3],pose[7],pose[11])+Vector3.UP
			if point.distance_to(eye)>2.94:continue
			var hit:Dictionary=game.structures.blocks.raycast_scene(eye,eye+eye.direction_to(point)*3.0,7,[game.player.get_rid()],true)
			if not check(hit.get("collider")==batch and game.doors.aimed_id(hit)==id,"native door ray "+token+" at "+str(goal)):return false
			var before:String=game.doors.describe(hit)
			if not check(before.contains("Open") and not leaf.state.is_open(id),"closed "+token):return false
			var protected_area:=AABB(point-Vector3.ONE*.2,Vector3.ONE*.4)
			var denied:Dictionary=game.doors.start_swing(leaf,id,protected_area)
			if not check(not denied.ok and batch.get_instance(id)==pose,"obstructed swing "+token):return false
			game.app_focused=true
			if not check(game.doors.try_interact(hit) and leaf.state.is_moving(id),"operate "+token):return false
			pending.append([leaf,id,pose,token,eye.distance_to(point)])
	if pending.is_empty():return true
	for tick in 100:
		await tree.physics_frame
		game.doors.update(1./60.)
		if pending.all(func(v):return not v[0].state.is_moving(v[1])):break
	for row:Array in pending:
		var leaf:Dictionary=row[0]
		var id:int=row[1]
		var now:PackedFloat32Array=leaf.collection.get_instance(id)
		if not check(leaf.state.is_open(id) and not leaf.state.is_moving(id)
				and not leaf.state.is_blocked(id) and now.size()==12 and now!=row[2],"finished "+str(row[3])):return false
		opened[row[3]]={"distance":row[4],"goal":str(goal),"pose":Array(now)}
		print("PLACES DOOR ",row[3]," at ",goal)
	return true
