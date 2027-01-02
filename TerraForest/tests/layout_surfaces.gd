# SPDX-License-Identifier: 0BSD
extends "res://tests/layout_world.gd"
const Tokens=preload("res://addons/volumetric_terrain/surface_tokens.gd")

var blast_centers:Dictionary={}
var strokes:=0
var publications:=0

func track_blast(outcome:Dictionary)->void:
	if outcome.status=="rejected":return
	publications+=1
	for member:Dictionary in game.terrain.latest_edit_members:
		var brush:Dictionary=member.descriptor
		if brush.command==2 and brush.shape==0 and not brush.add and brush.radius==3.5:
			strokes+=1
			blast_centers[Vector3(brush.a[0],brush.a[1],brush.a[2])]=true

func heights(points:PackedVector3Array)->PackedVector3Array:
	var token:int=Tokens.allocate()
	var replies:Array=[]
	var callback:=func(id:int,p:PackedVector3Array,_n:PackedVector3Array,_e:int,_r:int):
		if token==id:replies.append(p)
	game.terrain.surface_batch_ready.connect(callback)
	var submitted:=false
	for tick in 240:
		if not submitted:submitted=game.terrain.request_surface_batch(points,token)
		await process_frame
		if not replies.is_empty():break
	game.terrain.surface_batch_ready.disconnect(callback)
	return replies.front() if not replies.is_empty() else PackedVector3Array()

func density(points:PackedVector3Array)->PackedFloat32Array:
	var token:int=Tokens.allocate()
	var replies:Array=[]
	var callback:=func(result:Dictionary):
		if token==result.token:replies.append(result)
	game.terrain.density_batch_ready.connect(callback)
	var submitted:=false
	for tick in 480:
		if not submitted:submitted=game.terrain.request_density_scan(points,token,0,true)
		await process_frame
		if not replies.is_empty():break
	game.terrain.density_batch_ready.disconnect(callback)
	return replies.front().values if not replies.is_empty() and replies.front().status=="ok" else PackedFloat32Array()

func build(panel:Control,index:int)->void:
	var began:=Time.get_ticks_usec()
	var memory:=OS.get_static_memory_usage()
	var first_open:bool=panel._build_mode==null
	panel._build_button.pressed.emit()
	if first_open:check(panel._build_mode.selected==0,"terrain is the default build mode")
	panel._build_mode.select(index)
	panel._build_mode.item_selected.emit(index)
	panel._build_dialog.hide()
	panel._build_dialog.confirmed.emit()
	var frames:=0
	while panel._building and frames<2400:
		await process_frame
		frames+=1
	print("GROUND publication_us=",Time.get_ticks_usec()-began," frames=",frames," live_delta=",OS.get_static_memory_usage()-memory," feedback=",panel.feedback.text)

func world_revisions()->PackedInt64Array:
	var revisions:=PackedInt64Array([game.structures.blocks.survey_revision_id()])
	for batch:Node3D in game.structures.all_model_collections().values():
		revisions.append(batch.survey_revision_id())
	return revisions

func exercise_layout(session:RefCounted,panel:Control,_p:Vector3,_forward:Vector3)->void:
	var batch:Node3D=game.combat.barrels
	var prior:int=batch.get_ids(true).size()
	game.fly=false
	game.player.global_position=Vector3(1058.5,204.01,1055.14)
	game.camera.look_at(game.camera.global_position+Vector3.BACK)
	# Occupied ceiling, missing floor, wall, clear floor and another storey
	# directly overhead. All are real block cells in the in-memory world.
	var cells:=PackedInt32Array()
	for x in [1054,1056,1058,1060,1062]:
		for y in [199,203,207]:
			if x!=1058 or y!=203:cells.append_array(PackedInt32Array([x,y,1058,1]))
	cells.append_array(PackedInt32Array([1056,205,1058,1,1060,204,1058,1]))
	if not check(game.structures.blocks.set_cells(cells),"indoor floor fixture"):return
	if not check(session.repeat_objects(1,Vector2i(5,1),Vector2(2,2),session.revision()).ok,"repeat indoor row"):return
	await build(panel,1)
	var ids:PackedInt64Array=batch.get_ids(true)
	var placed:=ids.slice(prior)
	for id in placed:print("FLOOR ",game.combat.barrel_position(id))
	if not check(placed.size()==2 and game.combat.barrel_position(placed[0]).is_equal_approx(Vector3(1054.5,204.001,1058.5)) and game.combat.barrel_position(placed[1]).is_equal_approx(Vector3(1062.5,204.001,1058.5)),"floor stays on the same storey and skips walls, holes and low ceilings"):return
	await build(panel,1)
	if not check(batch.get_ids(true).slice(prior)==placed and panel.feedback.text.contains("No clear supported spaces"),"occupied and blocked spaces refuse a second copy"):return
	if not check(batch.remove_instances(placed),"clear indoor test objects"):return
	session.undo(1)
	session.select_parts(1,AABB(),PackedInt32Array([0]))
	var request:Dictionary=session.begin_layout(1,session.revision())
	if not check(request.ok and session.advance_layout(1).ok,"start ground survey"):return
	session.repeat_objects(1,Vector2i(2,1),Vector2(2,2),session.revision())
	check(not session.advance_layout(1).ok and batch.get_ids(true).size()==prior,"changing the draft cancels an outstanding survey")
	session.undo(1)
	session.select_parts(1,AABB(),PackedInt32Array([0]))
	var focus:=Vector3(900,0,1500)
	var ground:=await heights(PackedVector3Array([focus]))
	if not check(ground.size()==1,"ground anchor"):return
	game.player.global_position=ground[0]+Vector3.UP*.1
	game.terrain.focus=game.player.global_position
	game.structures.set_model_focus(game.player.global_position)
	var stable:=0
	var revision:=world_revisions()
	for tick in 600:
		await physics_frame
		game.app_focused=true
		var current:=world_revisions()
		stable=stable+1 if current==revision and game.terrain.player_region_ready(game.player.global_position) else 0
		revision=current
		if stable>=60:break
	if not check(stable>=60,"terrain, building and model pages ready at the field"):return
	game.camera.look_at(game.camera.global_position+Vector3.BACK)
	# A full block immediately above this patch of soil is the new support.
	game.player.global_position=Vector3(901.5,ground[0].y+.1,1500.14)
	var paving:=PackedInt32Array([901,56,1503,1])
	if not check(game.structures.blocks.set_cells(paving),"paving fixture"):return
	# Let the new block chunk publish before opening the workshop.
	for tick in 30:await physics_frame
	await build(panel,0)
	placed=batch.get_ids(true).slice(prior)
	if not check(placed.size()==1 and game.combat.barrel_position(placed[0]).is_equal_approx(Vector3(901.5,57.001,1503.5)),"ground mode follows a raised building block"):return
	paving[3]=0
	if not check(batch.remove_instances(placed) and game.structures.blocks.set_cells(paving),"clear paving fixture"):return
	for tick in 30:await physics_frame
	game.player.global_position=ground[0]+Vector3.UP*.1
	var deck:Node3D=game.structures.model("architecture/metal_beam/v1")
	var before:int=deck.region_stats().logical_instances
	if not check(session.repeat_objects(1,Vector2i(50,40),Vector2(2,2),session.revision()).ok,"repeat ground field"):return
	await build(panel,0)
	ids=batch.get_ids(true).slice(prior)
	print("GROUND count=",ids.size()," entry=",game.player.global_position)
	if not check(ids.size()==2000 and deck.region_stats().logical_instances==before,"2000 objects follow the terrain without a platform"):return
	game.session_menu.set_open(false)
	game.session_menu.toggle_developer()
	var center:Vector3=game.combat.barrel_position(ids[25])
	var rear:Vector3=game.combat.barrel_position(ids[1975])
	var middle:Vector3=game.combat.barrel_position(ids[1025])
	print("GROUND first=",center," middle=",middle," rear=",rear)
	var start:=await heights(PackedVector3Array([center-Vector3.BACK*8,center-Vector3.RIGHT-Vector3.BACK*2,center-Vector3.BACK*65]))
	if not check(start.size()==3,"shooting approach"):return
	game.player.global_position=start[0]+Vector3.UP*.08
	face(Vector3.BACK)
	game.structures.set_model_focus(middle)
	for tick in 500:
		await physics_frame
		if batch.collision_stats().resident_bodies>=2000:break
	var stats:Dictionary=batch.collision_stats()
	print("GROUND collision=",stats)
	if not check(stats.resident_bodies>=2000 and stats.budget_deferred==0,"2000 live ground collisions"):return
	game.session_menu.developer_hud.mouse_access=true
	game.player.global_position=start[1]+Vector3.UP*.08
	face(Vector3.BACK)
	for tick in 480:
		await physics_frame
		walk_tick()
		if game.player.global_position.z>center.z+12:break
	game.controls.clear(Time.get_ticks_usec())
	game.session_menu.developer_hud.mouse_access=false
	print("GROUND walk start=",start[1]," end=",game.player.global_position)
	if not check(game.player.global_position.z>center.z+12 and game.player.is_on_floor(),"walk between solid rows on sloped terrain"):return
	await capture("aisle")
	game.player.global_position=start[0]+Vector3.UP*.08
	face(Vector3.BACK)
	var probes:=PackedVector3Array([center-Vector3.UP,middle-Vector3.UP,rear-Vector3.UP,start[0]-Vector3.UP,start[2]-Vector3.UP])
	# At the centre of each sentinel, test soil at three and four
	# metres below its original base as well as one metre down.
	for base in [center,middle,rear]:
		probes.append(base-Vector3.UP*3)
		probes.append(base-Vector3.UP*4)
	var soils:=await density(probes)
	print("GROUND density before=",soils)
	var view:=center+Vector3(7,50,-35)
	var look:=middle-Vector3.BACK*7
	await capture("before",view,look)
	game.terrain.edit_resolved.connect(track_blast)
	await shoot(center,ids[25])
	for tick in 480:
		if not game.terrain.pending_edit:break
		await physics_frame
	game.terrain.edit_resolved.disconnect(track_blast)
	print("GROUND strokes=",strokes," unique=",blast_centers.size()," publications=",publications)
	check(strokes==2000 and blast_centers.size()==2000 and publications<strokes and not game.terrain.pending_edit,"2000 distinct blast brushes finish publishing")
	var after:=await density(probes)
	print("GROUND density after=",after)
	# The near control is in a page materialized by the brushes. Its
	# lattice density rounds to the nearest 1/1024 m (core.h SDF_SCALE).
	# Also require exact equality on an untouched page 65 m away.
	if not check(soils.size()==11 and after.size()==11,"terrain density samples returned"):return
	for i in [5,7,9]:
		check(soils[i]<0 and soils[i+1]<0 and after[i]>0 and after[i+1]<0,"crater floor between three and four metres below barrel "+str(i))
	check(soils[3]<0 and after[3]<0 and absf(soils[3]-after[3])<=.5/1024.,"approach remains solid within terrain storage precision")
	check(soils[0]<0 and soils[1]<0 and soils[2]<0 and after[0]>0 and after[1]>0 and after[2]>0 and after[4]==soils[4],"terrain removed under the field and outside control unchanged")
	await capture("after",view,look)
