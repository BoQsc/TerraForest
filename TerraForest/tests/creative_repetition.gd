# SPDX-License-Identifier: 0BSD
extends SceneTree
## Deterministic, in-memory fixture. No player world, inventory, terrain or profile.
const Barrel=preload("res://addons/player_runtime/combat_barrel.gd")
const Structures=preload("res://addons/structures/structures_world.gd")
const SHAPE:=Vector2i(50,40)
const COUNT:=2000
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _initialize()->void:run.call_deferred()

func source()->Resource:
	var asset:Resource=ClassDB.instantiate("NativeBlockPrefab")
	asset.configure_model_attachments([{"model":Barrel.KEY,"transform":Transform3D.IDENTITY}])
	asset.configure_attachment_envelope(Barrel.BOUNDS)
	return asset

func start_document()->RefCounted:
	var doc:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
	var opened:Dictionary=doc.open_source(source(),{"package":"test.repeat","asset":"fixture","revision":"1","document_to_source":Transform3D.IDENTITY,"model_bounds":{Barrel.KEY:Barrel.BOUNDS}})
	check(opened.ok,"open one barrel")
	check(doc.select(AABB(),PackedInt32Array([0])).ok,"select one barrel")
	return doc

# Efficient use of the existing Copy operation. Double complete rows or runs
# and use only power-of-two prefixes. Copy appends indices in reverse, so
# a partial prefix of any other length does not describe a continuous run.
func control(doc:RefCounted)->bool:
	for axis in 2:
		var copies:=1
		var stride:=1 if axis==0 else SHAPE.x
		while copies<SHAPE[axis]:
			var amount:=1
			while amount*2<=mini(copies,SHAPE[axis]-copies):amount*=2
			var delta:Vector3i=(Vector3i.RIGHT if axis==0 else Vector3i.BACK)*2*copies
			if not doc.select(AABB(),PackedInt32Array(range(stride*amount))).ok:return false
			if not doc.transform_selection(delta,0,true,false,doc.revision()).ok:return false
			copies+=amount
	return true

func validate(asset:Resource,ordered:bool)->bool:
	var items:Array=asset.get_model_attachments()
	if items.size()!=COUNT:return false
	var seen:Dictionary={}
	for i in COUNT:
		var item:Dictionary=items[i]
		var p:Vector3=item.transform.origin
		if item.model!=Barrel.KEY or item.transform.basis!=Basis.IDENTITY or p.y!=0 or seen.has(p):return false
		seen[p]=true
	for i in COUNT:
		var expected:=Vector3(2*(i%SHAPE.x),0,2*floori(float(i)/SHAPE.x))
		if not seen.has(expected) or (ordered and items[i].transform.origin!=expected):return false
	return true

func chain(world:Node3D,batch:Node3D,expected:int)->void:
	# Real damage, ID removal, range test and propagation. Reuse the remote
	# blast fixture's accepting terrain boundary instead of editing a save.
	var host:=preload("res://tests/combat_remote_blast.gd").Host.new()
	root.add_child(host);host.add_child(host.player)
	host.player.position=Vector3(-100,0,-100)
	host.structures=world
	host.world_attack.durability=ClassDB.instantiate("NativeWorldDurability")
	var combat:=preload("res://addons/player_runtime/combat_world.gd").new()
	host.add_child(combat);combat.set_physics_process(false)
	combat.game=host;combat.state=ClassDB.instantiate("NativeCombatState")
	combat.barrels=batch;combat.add_child(combat.effects)
	var ids:PackedInt64Array=batch.get_ids()
	var start:=Time.get_ticks_usec()
	check(combat.damage_barrel(ids[0],50),"ignite upper left barrel")
	var high:=0
	for tick in ids.size()+1:
		if combat.detonations.is_empty():break
		high=maxi(high,combat.detonations.size())
		combat.step_detonations(.2)
		combat.effects.step(.2,true)
	var remaining:PackedInt64Array=batch.get_ids()
	var elapsed:=Time.get_ticks_usec()-start
	var unique:Dictionary={}
	for point in host.mining_rewards.accepted_points:unique[point]=true
	check(combat.explosions==expected and remaining.size()==ids.size()-expected and combat.detonations.is_empty(),"exact chain reaches only the connected component")
	check(unique.size()==expected and host.mining_rewards.accepted_points.size()==expected,"one terrain request per consumed instance")
	for id in remaining:
		if batch.get_instance(id)[3]<52:check(false,"wrong side of gap survived");break
	print("CHAIN detonated=",combat.explosions," remaining=",remaining.size()," peak_queue=",high," requests=",unique.size()," us=",elapsed)
	host.free()

func place(asset:Resource,expected_chain:int=0)->void:
	var world:=Structures.new()
	root.add_child(world)
	var batch:Node3D=Barrel.register(world)
	var native:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	var begin:=Time.get_ticks_usec()
	var result:Dictionary=native.begin(world.blocks,asset,Vector3i.ZERO,0,world.model_collections(),[])
	var slices:=0
	while result.ok and result.status=="preparing" and slices<COUNT+2:
		result=native.advance(256,64,1000)
		slices+=1
	var prepared:=Time.get_ticks_usec()
	check(batch.get_ids().is_empty(),"no early publication")
	if result.ok and result.status=="ready":result=native.commit([])
	var end:=Time.get_ticks_usec()
	var count:int=asset.get_model_attachments().size()
	check(result.ok and batch.get_ids().size()==count,"native field commit "+str(result.get("reason","")))
	if result.ok:
		var ids:PackedInt64Array=batch.get_ids()
		var items:Array=asset.get_model_attachments()
		var exact:=ids.size()==count
		for i in ids.size():
			var p:PackedFloat32Array=batch.get_instance(ids[i])
			if p.size()!=12 or Vector3(p[3],p[7],p[11])!=items[i].transform.origin:exact=false
		check(exact,"all native poses")
		var saved:PackedByteArray=batch.capture_snapshot()
		check(not saved.is_empty() and batch.clear_instances() and batch.restore_snapshot(saved) and batch.capture_snapshot()==saved and batch.get_ids()==ids,"world model snapshot round trip")
		print("FIELD slices=",slices," prepare_us=",prepared-begin," commit_us=",end-prepared," models=",ids.size()," bytes=",saved.size()," checksum=",hash(saved))
		if expected_chain>0:
			batch.set_collision_focus(Vector3(49,0,39))
			for tick in 40:await physics_frame
			var bodies:Dictionary=batch.collision_stats()
			check(bodies.candidate_bodies==count and bodies.resident_bodies==mini(count,bodies.instance_limit) and bodies.budget_deferred==count-bodies.resident_bodies,"account for active and deferred collision")
			print("COLLISION candidates=",bodies.candidate_bodies," resident=",bodies.resident_bodies," deferred=",bodies.budget_deferred)
			chain(world,batch,expected_chain)
	world.free()

func sample(candidate:bool,downstream:bool)->void:
	var doc:=start_document()
	var before:PackedByteArray=doc.capture_state()
	var memory:=OS.get_static_memory_usage()
	var start:=Time.get_ticks_usec()
	var ok:bool=ClassDB.class_call_static("NativeAuthoringDocument",&"repeat_models",doc,SHAPE,Vector2(2,2),doc.revision()).ok if candidate else control(doc)
	var elapsed:=Time.get_ticks_usec()-start
	var allocated:=OS.get_static_memory_usage()-memory
	var stats:Dictionary=doc.stats()
	var asset:Resource=doc.capture_asset()
	check(ok and validate(asset,candidate),"all 2000 barrels exactly once at the expected positions")
	var saved:PackedByteArray=doc.capture_state()
	var clone:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
	check(clone.restore_state(saved) and clone.capture_state()==saved,"draft save and reload")
	print("REPEAT candidate=",candidate," us=",elapsed," live_delta=",allocated," peak=",OS.get_static_memory_peak_usage()," undo=",stats.undo_steps," history=",stats.history_bytes," bytes=",saved.size()," checksum=",hash(saved))
	if downstream and ok:await place(asset)
	if candidate:check(doc.undo(doc.revision()).ok and doc.capture_state()==before and doc.redo(doc.revision()).ok and doc.capture_state()==saved,"one-step undo/redo")

class WorkshopHost extends Node:
	var object_placement=preload("res://addons/player_runtime/object_placement.gd").new()
	var combat:Dictionary={}
	var catalog:Array[Dictionary]=[]
	func model_entries()->Array[Dictionary]:return catalog

func pick(panel:Control,point:Vector3,extend:bool)->void:
	# Deliver an event to the isolated canvas only. Construct the exact
	# letterboxed position from the same camera used for the rendered field.
	var event:=InputEventMouseButton.new()
	event.pressed=true
	event.button_index=MOUSE_BUTTON_LEFT
	event.shift_pressed=extend
	var view_size:=Vector2(panel.view.size)
	var ratio:=minf(panel.canvas.size.x/view_size.x,panel.canvas.size.y/view_size.y)
	event.position=panel.camera.unproject_position(point)*ratio+(panel.canvas.size-view_size*ratio)*.5
	panel._input_canvas(event)

func render_check(panel:Control,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	var view:RID=panel.view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view,true)
	var gpu:Array[float]=[]
	for frame in 14:
		panel._draw()
		await RenderingServer.frame_post_draw
		if frame>=6:gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
	RenderingServer.viewport_set_measure_render_time(view,false)
	gpu.sort()
	print("RENDER ",name," viewport_gpu_median_ms=",gpu[4]," viewport_gpu_max_ms=",gpu[-1])
	if not OS.get_cmdline_user_args().has("--capture"):return
	var directory:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):directory=arg.trim_prefix("--check-evidence-dir=")
	if directory.is_empty():check(false,"missing capture directory");return
	var picture:=root.get_texture().get_image()
	picture.resize(1440,810,Image.INTERPOLATE_LANCZOS)
	var bytes:=picture.save_jpg_to_buffer(.92)
	if bytes.is_empty() or bytes.size()>1048576:check(false,"capture size");return
	var file:=FileAccess.open(directory.path_join(name+".jpg"),FileAccess.WRITE)
	check(file!=null and file.store_buffer(bytes),"bounded workshop capture")
	if file!=null:file.close()

func pack_coverage(session:RefCounted,scene:WorkshopHost,world:Node3D)->void:
	# Enumerate definitions, including later additions. The native operation
	# owns every placement within each 3 x 4 layout.
	var packs=preload("res://addons/structures/pack_registry.gd")
	var entries:Array[Dictionary]=packs.register(world)
	check(not entries.is_empty() and entries.size()==packs.objects.size(),"register all installed object packs")
	scene.catalog.append_array(entries)
	var covered:=0
	for entry:Dictionary in entries:
		var added:Dictionary={"index":-1,"value":{"model":entry.id,"transform":Transform3D.IDENTITY}}
		if not session.new_scene(1,true).ok or not session.apply_compound(1,PackedInt32Array(),[added]).ok:break
		if not session.select_parts(1,AABB(),PackedInt32Array([0])).ok:break
		if not session.repeat_objects(1,Vector2i(3,4),Vector2(10,10),session.revision()).ok:break
		var buffer:PackedFloat32Array=session.model_buffers().get(entry.id,PackedFloat32Array())
		if buffer.size()!=144 or buffer[135]!=20 or buffer[143]!=30:break
		covered+=1
	check(covered==entries.size(),"every catalog definition repeats under its own key")
	print("PACK_COVERAGE registered=",entries.size()," repeated=",covered)

func compound_coverage()->void:
	# A future addon, with the same small shape budget as a model provider.
	# First exceed its shape cap alone, then exercise a complete dense layout.
	var world:=Structures.new()
	root.add_child(world)
	var batch:Node3D=ClassDB.instantiate("NativeStaticBatch")
	var key:="test.compound"
	var boxes:Array[AABB]=[AABB(Vector3(-.5,0,-.5),Vector3(.4,1,1)),AABB(Vector3(.1,0,-.5),Vector3(.4,1,1))]
	check(batch.configure_asset(key,BoxMesh.new()) and batch.lock_asset_identity() and batch.configure_compound_collision(boxes,96,128,8,64,16) and world.register_external_model(key,batch),"register unfamiliar compound collision")
	var doc:=start_document()
	check(ClassDB.class_call_static("NativeAuthoringDocument",&"repeat_models",doc,SHAPE,Vector2(2,2),doc.revision()).ok,"repeat source transforms for unrelated asset")
	var transforms:PackedFloat32Array=doc.model_buffers()[Barrel.KEY]
	batch.set_collision_focus(Vector3(49,0,39))
	check(batch.upsert_instances(PackedInt64Array(range(1,41)),transforms.slice(0,480)),"load forty two-part placements")
	for tick in 8:await physics_frame
	var first:Dictionary=batch.collision_stats()
	check(first.resident_bodies==40 and first.resident_shapes==80,"shape-only overflow gets complete local coverage")
	check(batch.upsert_instances(PackedInt64Array(range(41,COUNT+1)),transforms.slice(480)),"populate remainder under registered key")
	var prior:int=first.resident_bodies
	var bounded:=true
	for tick in 260:
		await physics_frame
		var active:int=batch.collision_stats().resident_bodies
		if active-prior>8:bounded=false
		prior=active
		if active==COUNT:break
	var full:Dictionary=batch.collision_stats()
	check(bounded and full.resident_bodies==COUNT and full.resident_shapes==4000 and full.budget_deferred==0,"2000 two-part models honour both construction budgets")
	var bodies:PackedInt64Array=batch.collision_identities()
	var nearby:PackedInt64Array=ClassDB.class_call_static("NativeStaticBatch",&"origins_in_radius",batch,Vector3(32,0,32),6.)
	check(nearby.size()==25 and nearby[0]==715 and nearby[-1]==919,"strict radius spans four pages with stable order")
	batch.set_collision_focus(Vector3(56,0,39))
	await physics_frame;await physics_frame
	check(bodies==batch.collision_identities() and batch.collision_stats().body_evictions==0,"moving focus inside the layout preserves all bodies")
	check(batch.remove_instances(PackedInt64Array([1])),"remove one placed object")
	await physics_frame
	var remaining:Dictionary=batch.collision_stats()
	check(remaining.resident_bodies==1999 and remaining.candidate_bodies==1999 and remaining.body_evictions==1,"only the destroyed collider retires")
	var saved:PackedByteArray=batch.capture_snapshot()
	check(batch.clear_instances() and batch.restore_snapshot(saved),"restore compound placements")
	for tick in 260:await physics_frame
	check(batch.collision_stats().resident_bodies==1999 and batch.capture_snapshot()==saved,"restore regenerates complete collision from stable data")
	print("COMPOUND bodies=",full.resident_bodies," shapes=",full.resident_shapes," builds=",full.shape_builds," reused=",full.shape_reuses)
	world.free()

func exercise_workshop()->void:
	var context:=preload("res://addons/tf_runtime/engine/world_context.gd").new("client")
	var scene:=WorkshopHost.new()
	root.add_child(scene)
	var world:=Structures.new()
	scene.add_child(world)
	var barrels:=Barrel.register(world)
	scene.combat.barrels=barrels
	scene.add_child(scene.object_placement)
	scene.object_placement.set_process(false)
	scene.object_placement.prepare(scene)
	var packages:RefCounted=context.packages
	for path:String in ["res://addons/tf_runtime/module.json","res://addons/tf_authoring/module.json","res://addons/addon_scene_workshop/module.json"]:
		check(packages.stage(path,true).ok,"stage "+path)
	check(context.bind_scene(scene) and packages.activate("example.scene_workshop").ok and context.saves.begin_restore({},1) and context.saves.advance_restore(0),"local workshop")
	var tools:Array=packages.entries("editor.tool")
	if tools.size()!=1:
		check(false,"workshop missing");context.close();scene.free();return
	var session:RefCounted=tools[0].value
	var panel:Control=session.create_panel()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,30)
	check(session.new_scene(1).ok,"new draft")
	if panel.objects.item_count!=1 or panel.objects.get_item_metadata(0)!=Barrel.KEY:
		check(false,"discover carried barrel through its registered model");panel.free();context.close();scene.free();return
	panel.objects.select(0)
	panel.add_object()
	check(session.selected_parts().models==PackedInt32Array([0]),"new attachment is selected")
	var rev:int=session.revision()
	var before:PackedByteArray=session.capture_state()
	var rejected:bool=not session.repeat_objects(2,SHAPE,Vector2(2,2),rev).ok and not session.repeat_objects(1,SHAPE,Vector2(2,2),rev-1).ok
	for size:Vector2i in [Vector2i.ZERO,Vector2i.ONE,Vector2i(0,40),Vector2i(4096,2),Vector2i(2147483647,2147483647)]:
		rejected=rejected and not session.repeat_objects(1,size,Vector2.ONE,rev).ok
	for step:Vector2 in [Vector2.ZERO,Vector2.INF,Vector2(NAN,1),Vector2(-1,1),Vector2(200,2)]:
		rejected=rejected and not session.repeat_objects(1,SHAPE,step,rev).ok
	check(rejected and session.capture_state()==before and session.revision()==rev,"authority, staleness, bounds and budgets refuse atomically")
	var events:Array=[]
	session.changed.connect(func():events.append(true))
	panel.open_repeat()
	panel._repeat_size[0].value=SHAPE.x
	panel._repeat_size[1].value=SHAPE.y
	await render_check(panel,"repeat")
	panel._repeat_dialog.hide()
	var start:=Time.get_ticks_usec()
	panel._repeat_dialog.confirmed.emit()
	print("WORKSHOP apply_and_refresh_us=",Time.get_ticks_usec()-start," list=",panel.parts.item_count," batches=",panel.model_root.get_child_count()," peak=",OS.get_static_memory_peak_usage())
	check(validate(session.capture_asset(),true) and session.revision()==rev+1 and events.size()==1,"one workshop change publishes exact field")
	check(panel.parts.item_count==COUNT and panel.model_root.get_child_count()==1 and session.model_buffers()[Barrel.KEY].size()==12*COUNT,"all 2000 objects in a single native preview batch")
	await render_check(panel,"field")
	var after:PackedByteArray=session.capture_state()
	await process_frame
	await process_frame
	pick(panel,Vector3(0,.5,0),false)
	pick(panel,Vector3(98,.5,78),true)
	check(session.selected_parts().models==PackedInt32Array([0,1999]),"Shift-click adds the opposite corner through the preview")
	panel.open_repeat()
	panel._repeat_dialog.hide()
	pick(panel,Vector3(0,.5,0),true)
	check(session.selected_parts().models==PackedInt32Array([1999]),"Shift-click removes a selected object")
	panel._repeat_dialog.confirmed.emit()
	check(session.capture_state()==after and panel.feedback.text.contains("Selection changed"),"stale selection cannot apply a pending repeat")
	check(session.undo(1).ok and session.capture_state()==before and session.redo(1).ok and session.capture_state()==after,"workshop one-step undo and redo")
	check(not session.save_variant(1,"No live bypass").ok and barrels.get_ids().is_empty(),"draft cannot bypass world placement")
	if OS.get_cmdline_user_args().has("--chain"):await place(session.capture_asset(),COUNT)
	panel.coordinates[0].value=48
	panel.size_fields[0].value=4
	panel.size_fields[1].value=2
	panel.size_fields[2].value=80
	panel.select_box()
	check(session.selected_parts().models.size()==80,"two centre columns via half-open selection box")
	check(session.transform_parts(1,Vector3i.ZERO,0,false,true).ok and session.document_stats().models==1920,"remove both columns")
	if OS.get_cmdline_user_args().has("--chain"):await place(session.capture_asset(),960)
	check(session.undo(1).ok and session.capture_state()==after,"undo firebreak")
	check(session.undo(1).ok and session.capture_state()==before,"return to a single barrel")
	var new_mesh:=BoxMesh.new()
	var new_key:="test/future_prop/v1"
	var new_model:Node3D=world.register_model(new_key,new_mesh)
	scene.catalog.append({"mesh":new_mesh,"collection":new_model,"title":"Future prop"})
	session.catalog_changed.emit()
	check(panel.objects.item_count==2 and panel.objects.get_item_metadata(0)==new_key,"new definition discovered in open draft")
	var basis:=Basis(Vector3.UP,.7).scaled(Vector3(1.2,1.5,1.2))
	var pose:=Transform3D(basis,Vector3(-1,.2,-1))
	check(session.apply_compound(1,PackedInt32Array(),[{"index":-1,"value":{"model":new_key,"transform":pose}}]).ok,"new model without a code path")
	check(session.select_parts(1,AABB(),PackedInt32Array([0,1])).ok,"mixed selection")
	var original:PackedByteArray=session.capture_state()
	var replaced:Dictionary=scene.object_placement.entries[Barrel.ITEM]
	scene.object_placement.entries[Barrel.ITEM]={"mesh":new_mesh,"collection":new_model}
	check(not session.sources.model_catalog().has(Barrel.KEY) and not session.repeat_objects(1,Vector2i(2,1),Vector2.ONE,session.revision()).ok and session.capture_state()==original,"same-size carrier swap withdraws the stale definition")
	scene.object_placement.entries[Barrel.ITEM]=replaced
	scene.catalog.clear()
	check(not session.repeat_objects(1,Vector2i(3,4),Vector2(4,5),session.revision()).ok and session.capture_state()==original,"removed provider refuses without losing draft")
	scene.catalog.append({"mesh":new_mesh,"collection":new_model})
	check(session.repeat_objects(1,Vector2i(3,4),Vector2(4,5),session.revision()).ok,"repeat mixed group")
	var models:Array=session.capture_asset().get_model_attachments()
	check(models.size()==24 and models[-1].model==new_key and models[-1].transform==pose.translated(Vector3(8,0,15)) and models[-2].model==Barrel.KEY,"mixed order, offsets, rotation and scale")
	check(session.undo(1).ok and session.capture_state()==original,"mixed undo")
	check(session.select_objects_in_box(1,AABB(Vector3(-2,0,-2),Vector3(2,2,2))).ok and session.selected_parts().models==PackedInt32Array([1]),"box excludes upper boundary and finds newly registered type")
	check(session.repeat_objects(1,Vector2i(1,3),Vector2(.5,2.25),session.revision()).ok and session.capture_asset().get_model_attachments()[-1].transform==pose.translated(Vector3(0,0,4.5)),"one column and fractional spacing")
	check(session.undo(1).ok and session.capture_state()==original,"undo column")
	# Several construction entries can share a model, like the existing
	# beam and floor panel. Exercise the picker so both presets survive.
	var dimensions:=[Vector3(4,.2,.2),Vector3(4,.25,4)]
	scene.catalog.clear()
	for i in 2:
		scene.catalog.append({"mesh":new_mesh,"collection":new_model,"title":"Shape %d"%i,"scale":dimensions[i]})
	session.catalog_changed.emit()
	check(panel.objects.item_count==3 and panel.objects.get_item_text(0)=="Shape 0" and panel.objects.get_item_text(1)=="Shape 1","one mesh exposes both construction presets")
	for i in 2:
		check(session.new_scene(1,true).ok,"empty preset draft")
		panel.objects.select(i)
		panel.add_object()
		check(session.repeat_objects(1,Vector2i(2,1),Vector2(6,1),session.revision()).ok,"repeat a selected preset")
		var repeated:Array=session.capture_asset().get_model_attachments()
		check(repeated.size()==2 and repeated[0].model==new_key and repeated[0].transform.basis==Basis.from_scale(dimensions[i]) and repeated[1].transform==repeated[0].transform.translated(Vector3(6,0,0)),"preset and repeat keep the authored dimensions")
	panel.free()
	check(session.restore_state(after,2) and session.keep_draft(1).ok,"retain the full draft before switching")
	check(packages.disable("example.scene_workshop").ok and packages.entries("editor.tool").is_empty(),"turning off the workshop removes the tool")
	check(packages.activate("example.scene_workshop").ok,"re-enable the local workshop")
	tools=packages.entries("editor.tool")
	if tools.size()==1:
		session=tools[0].value
		check(session.capture_state()==after and session.select_objects_in_box(1,AABB(Vector3.ZERO,Vector3(99,2,79))).ok and session.selected_parts().models.size()==COUNT,"all 2000 objects remain selectable after a live switch")
		if DisplayServer.get_name()=="headless":pack_coverage(session,scene,world)
	else:check(false,"missing workshop after live switch")
	print("WORKSHOP_COVERAGE objects=2000 columns=50 rows=40 mixed=true denied=true failures=",failures)
	context.close()
	scene.free()

func run()->void:
	if OS.get_cmdline_user_args().has("--repeat-control"):
		for i in 2:await sample(false,true)
	elif ClassDB.class_has_method("NativeAuthoringDocument",&"repeat_models"):
		for pair in 6:
			await sample(pair%2==1,pair<2)
			await sample(pair%2==0,pair<2)
		await exercise_workshop()
		if DisplayServer.get_name()=="headless":await compound_coverage()
	else:check(false,"select --repeat-control or build structures")
	print("CREATIVE_REPETITION checks=",checks," failures=",failures)
	quit(int(failures>0))
