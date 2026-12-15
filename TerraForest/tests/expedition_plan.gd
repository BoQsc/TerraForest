# SPDX-License-Identifier: 0BSD
extends SceneTree
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
# Follow both directions with the production steering commands at a fixed
# timestep. This exercises the steering envelope, stopping distances and the
# baked road footprint. The saved island check separately drives a real car.
func follow_leg(points:PackedVector3Array,pose:Transform3D,region:RefCounted)->Dictionary:
	var pilot:RefCounted=ClassDB.instantiate("NativeRoadJourney")
	if not pilot.follow(points):return {}
	var speed:=0.0
	var tested:=Vector3.INF
	var samples:Array=[]
	const STEP:=1.0/60
	for tick in 108000:
		var direction:=pose.basis.z
		var control:Dictionary=pilot.advance(pose,direction*speed,STEP,true,true)
		var cursor:int=control.cursor
		if control.state=="arrived":
			var coverage:PackedByteArray=region.placement_mask(samples,0)
			if coverage.has(0):print("ISLAND_TRIP_MISS ",[samples[coverage.find(0)].origin,samples.size()])
			return {"pose":pose,"covered":coverage.size()==samples.size() and not coverage.has(0),"ticks":tick}
		if control.state!="following" and not (control.state=="blocked" and speed>0):
			print("ISLAND_TRIP_STALL ",[cursor,pose.origin,control.state,points[cursor],points[cursor+1],speed])
			return {}
		if pose.origin.distance_squared_to(tested)>1:
			tested=pose.origin
			for dx:float in [-1.,0.,1.]:
				for dz:float in [-1.9,0.,1.9]:samples.append(Transform3D(Basis.IDENTITY,pose*Vector3(dx,0,dz)))
		speed=maxf(0.,speed+(float(control.throttle)*3.2-float(control.brake)*8.-.09)*STEP)
		pose.basis=Basis(Vector3.UP,speed*STEP*tan(float(control.steer)*.4537856055)/2.726)*pose.basis
		pose.origin+=pose.basis.z*speed*STEP
		pose.origin.y=points[cursor].y+.8
	return {}

func drive_legs(world_seed:int,plan:Dictionary,outbound:PackedVector3Array,home:PackedVector3Array)->void:
	var region:RefCounted=ClassDB.instantiate("NativeGeneratedRegion")
	if not region.set_plan(world_seed,38,plan.navigation.places,plan.navigation.roads):check(false,"native trip surface");return
	var direction:=outbound[1]-outbound[0]
	var result:=follow_leg(outbound,Transform3D(Basis(Vector3.UP,atan2(direction.x,direction.z)),outbound[0]),region)
	check(result.get("covered",false),"outbound steering reaches the marked stop inside the road footprint")
	if result.is_empty():return
	var back:=follow_leg(home,result.pose,region)
	check(back.get("covered",false),"same vehicle heading drives back inside the road footprint")
	print("ISLAND_TRIP_TICKS ",[result.ticks,back.get("ticks",0)])

func run()->void:
	var world_seed:=1703
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--plan-seed="):world_seed=argument.trim_prefix("--plan-seed=").to_int()
	var options:Dictionary=preload("res://addons/world_runtime/world_recipe.gd").DEFAULTS.duplicate()
	var island:bool="--island" in OS.get_cmdline_user_args()
	if island:
		const Recipe=preload("res://addons/world_runtime/world_recipe.gd")
		options=Recipe.INHABITED_ISLAND.duplicate()
		check(Recipe.encode(options).decode_u32(4)==9,"legacy island keeps v9")
		options.introduction=1
		var bytes:=Recipe.encode(options)
		check(bytes.size()==44 and bytes.decode_u32(4)==11 and Recipe.codec().decode(bytes)==options,"island expedition round trips independently")
	var worker:=Thread.new()
	worker.start(preload("res://addons/world_runtime/world_generation_plan.gd").build.bind(world_seed,38 if island else preload("res://demo/world_launch.gd").terrain_generator(true,true),true,true,"",options))
	while worker.is_alive():await process_frame
	var plan:Dictionary=worker.wait_to_finish()
	check(plan.get("ok",false),"default recipe fits terrain: "+str(plan.get("reason","")))
	if not plan.get("ok",false):print("EXPEDITION_PLAN_REJECTION ",plan)
	if plan.get("ok",false):
		var anchor:=Vector3.INF
		for place:Dictionary in plan.navigation.places:
			if place.id==250:anchor=place.position
		check(anchor.is_finite(),"new default has resident trader")
		var coal:Dictionary={}
		for location:Dictionary in plan.get("exploration",{}).get("sites",[]):
			if location.id=="coal_mine":coal=location
		check(not coal.is_empty(),"new default includes real coal workings")
		if coal.is_empty():print("EXPLORATION_REJECTIONS ",plan.get("exploration",{}))
		var planner:RefCounted=ClassDB.instantiate("NativeRoadJourney")
		check(planner.configure(plan.navigation.roads,12).get("ok",false),"published road graph configures")
		if not coal.is_empty():check(coal.get("last_shift",false),"new mine includes the lower workings")
		if island and not coal.has("road_access"):
			check(coal.has("approach"),"remote island has a surveyed pedestrian entrance")
			var marker:Vector3=Vector3(coal.origin)+preload("res://addons/exploration/cave_layouts.gd").turn(Vector3(.5,0,-5.5),coal.rotation)
			var stop:=preload("res://addons/exploration/coal_mine.gd").road_stop(plan.navigation,{"marker":marker})
			check(planner.configure_service(plan.navigation.roads).ok,"service approach uses surveyed wide bends")
			var outward:Dictionary=planner.route(anchor,stop,80)
			print("ISLAND_TRIP ",[world_seed,anchor,marker,stop,stop.distance_to(marker),outward.get("distance_m",0)])
			check(stop.is_finite() and stop.distance_to(marker)<=450 and outward.get("ok",false),"island has a drive to a nearby marked stop")
			if outward.get("ok",false):
				var back:Dictionary=planner.route(stop,outward.points[0],1,stop-outward.points[-2])
				check(back.get("ok",false) and back.points[-1]==outward.points[0],"return reaches the actual pickup bay")
				check(not planner.pickup_stops(outward.points[0],anchor).is_empty(),"bounded parking candidates beside trader")
				if back.get("ok",false):drive_legs(world_seed,plan,outward.points,back.points)
		elif not coal.is_empty():
			var marker:Vector3=Vector3(coal.origin)+preload("res://addons/exploration/cave_layouts.gd").turn(Vector3(.5,0,-5.5),coal.rotation)
			check(coal.has("road_access"),"coal mine has a surveyed footpath from its vehicle stop")
			var outward:Dictionary=planner.route(anchor,coal.road_access.start,80)
			print("EXPEDITION_ROUTE ",{"anchor":anchor,"mine":marker,"stop":coal.road_access.start,"reason":outward.get("reason",""),"distance":outward.get("distance_m",0)})
			check(outward.get("ok",false),"trader has a connected road stop near mine")
			if outward.get("ok",false):
				var back:Dictionary=planner.route(outward.points[-1],outward.points[0],1,outward.points[-1]-outward.points[-2])
				check(back.get("ok",false),"mine stop has a forward drivable return route")
				if island and back.get("ok",false):drive_legs(world_seed,plan,outward.points,back.points)
	print("EXPEDITION_PLAN checks=",checks," failures=",failures);quit(1 if failures else 0)
