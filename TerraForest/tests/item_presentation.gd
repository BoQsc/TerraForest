# SPDX-License-Identifier: 0BSD
extends SceneTree
## Inspect the production attachment and native-batch meshes in a fixed neutral stage.
const Catalog=preload("res://addons/player_runtime/item_catalog.gd")
const Pickups=preload("res://addons/world_runtime/material_pickups.gd")
const Bake=preload("res://tools/bake_item_hold_mounts.gd")
const TILE=Vector2i(320,220)
const SAMPLES=[201,205,204,206,209,210,212,211,101,102,103,104,224,225,226,227,301,302,303,306,213,229,601,9001,214,217,701,501]
var failures:=0
var output:=""
var viewport:=SubViewport.new()
var camera:=Camera3D.new()
var tools:=preload("res://addons/player_runtime/tool_view.gd").new()
var pickups:=Pickups.new()
var inventory:RefCounted

func check(ok:bool,label:String)->void:
	if not ok:
		failures+=1
		print("FAIL ",label)

func _initialize()->void:run.call_deferred()

func run()->void:
	var args:=OS.get_cmdline_user_args()
	for argument in args:
		if argument.begins_with("--check-evidence-dir=") and "--isolated-render" in args:
			output=argument.trim_prefix("--check-evidence-dir=")
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	viewport.size=Vector2i(960,540)
	viewport.msaa_3d=Viewport.MSAA_4X
	root.add_child(viewport)
	var world:=WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.background_color=Color("33444c")
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color.WHITE
	world.environment.ambient_light_energy=.75
	viewport.add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-50,-32,0)
	sun.light_energy=1.6
	viewport.add_child(sun)
	camera.fov=75
	camera.near=.035
	viewport.add_child(camera)
	camera.add_child(tools)
	tools.set_process(false)
	tools.human.set_process(false)
	viewport.add_child(pickups)
	inventory=Catalog.create_inventory()
	inventory.register_item(9001,19)
	check(pickups.prepare(preload("res://addons/world_runtime/world_persistence.gd").new(),inventory),"native pickup batches")
	# Run the independent support and pickup checks even when a held-item
	# calibration is stale. Keep both sets of failures in the final count.
	if output.is_empty() and not failures:
		await tabletops(null)
		print("TABLETOPS failures=",failures)
	audit()
	if not output.is_empty() and not failures:
		await sheet(true)
		await sheet(false)
	viewport.free()
	await process_frame
	print("ITEM_PRESENTATION failures=",failures)
	quit(1 if failures else 0)

func audit()->void:
	var samples:Array=JSON.parse_string(FileAccess.get_file_as_string("res://addons/characters/authoring/Human.item_use.json")).support_samples_hand
	var hand:MeshInstance3D=tools.human.held_item
	var held:=0
	var placed:=0
	var specialized:=0
	var packed:=0
	var tested:Dictionary={}
	var worst:=0.0
	for item:int in Catalog.names().keys()+[9001]:
		hand.configure(item,true)
		var batch:=pickups.store_item(item)
		var mesh:Mesh=pickups.renderers[batch].multimesh.mesh
		check(mesh!=null,"missing world mesh %d"%item)
		if Catalog.MATERIALS.has(item) or Catalog.Objects.supports(item) or item==501:
			check(not hand.visible,"placeable shown in hand %d"%item)
			placed+=1
			continue
		if Catalog.CATALOG.has(item) or (item>=401 and item<=411):
			check(not hand.visible,"specialized equipment duplicated %d"%item)
			specialized+=1
			continue
		check(hand.visible and hand.mesh!=null,"ordinary hand item %d"%item)
		held+=1
		if hand.mesh==hand.fallback:
			packed+=1
			check(item in [221,223,228,9001] and batch==0 and pickups.meshes[batch]==hand.fallback,"unreviewed fallback %d"%item)
		elif batch!=0 and not hand.MESHES.has(item):
			check(hand.mesh==mesh,"world and hand disagree %d"%item)
		if tested.has(hand.mesh):continue
		tested[hand.mesh]=true
		var gap:=Bake.clearance(hand,samples)
		check(is_finite(gap) and absf(gap-.001)<.0001,"item %d palm clearance %.3f mm"%[item,gap*1000])
		worst=maxf(worst,absf(gap-.001))
		if "--measure" in OS.get_cmdline_user_args():print("FIT ",item," gap_mm=",snappedf(gap*1000,.001))
	for item:int in Catalog.MATERIALS:
		var original:Mesh=load("res://addons/player_runtime/art/drops/%d.res"%item)
		check(pickups.meshes[item]==original,"preserve the original textured block %d"%item)
		var surface:StandardMaterial3D=pickups.renderers[item].multimesh.mesh.surface_get_material(0)
		check(surface!=null and surface.albedo_texture!=null,"block pickup %d has its surface texture"%item)
	for item:int in [0,224,225,226,227]:
		var mesh:Mesh=pickups.meshes[item]
		var bounds:=mesh.get_aabb()
		check(mesh.get_surface_count()==1 and mesh.get_faces().size()>36,"one shaped surface for batch %d"%item)
		check(absf(bounds.position.y+.17)<.001 and AABB(-Vector3.ONE*.171,Vector3.ONE*.342).encloses(bounds),"compact pickup floor and envelope %d %s"%[item,bounds])
	print("CATALOG count=",Catalog.names().size()," placement=",placed," specialized=",specialized," held=",held-1," packed=",packed-1," distinct=",tested.size()," worst_error_mm=",worst*1000)

func sheet(held:bool)->void:
	var sheet_image:=Image.create(TILE.x*4,TILE.y*(7 if held else 8),false,Image.FORMAT_RGB8)
	var display:MultiMeshInstance3D
	var label:=Label.new()
	label.add_theme_font_size_override("font_size",16)
	viewport.add_child(label)
	var view:Node3D=tools.human
	tools.visible=held
	if not held:
		viewport.size=TILE
		for renderer:Node3D in pickups.renderers.values():renderer.hide()
	for index in SAMPLES.size():
		var item:int=SAMPLES[index]
		var clip:=Rect2i(Vector2i.ZERO,TILE)
		if held:
			tools.equip(item)
			view._process(1)
			view._process(.15)
			if item in [101,103,701] and not view.held_item.visible:
				var skeleton:Skeleton3D=view.held_item.get_parent().get_parent()
				var wrist:=skeleton.find_bone("RightHand")
				var idle:=skeleton.get_bone_global_pose(wrist)
				check(tools.place() and view.active_clip=="FP_Place_Relaxed","point with %d"%item)
				for frame in 26:view._process(1.0/60)
				check(idle.origin.distance_to(skeleton.get_bone_global_pose(wrist).origin)>.05,"placement wrist travels %d"%item)
			await process_frame
			var hand:Node3D=view.held_item.get_parent()
			var center:=Vector2i(camera.unproject_position(hand.global_transform*Vector3(0,.055,-.075)))
			clip.position=(center-TILE/2).clamp(Vector2i.ZERO,viewport.size-TILE)
		else:
			var batch:=pickups.store_item(item)
			if display!=null:display.hide()
			display=pickups.renderers[batch]
			check(inventory.grant(item,1,inventory.snapshot().revision).ok,"grant %d"%item)
			check(pickups.drop_one(inventory,0,inventory.snapshot().revision,Vector3.ZERO).ok,"drop %d"%item)
			pickups.update_view(.2,Vector3.ZERO,true)
			check(pickups.render_status[batch].rendered==1,"native instance %d"%item)
			display.show()
			var bounds:=display.multimesh.mesh.get_aabb()
			display.position=-bounds.get_center()
			camera.projection=Camera3D.PROJECTION_ORTHOGONAL
			camera.size=bounds.get_longest_axis_size()*1.45
			camera.position=Vector3(1.3,1.1,2)
			camera.look_at(Vector3.ZERO)
		label.position=Vector2(clip.position)+Vector2(9,5)
		label.text=("%d  "%item)+Catalog.item_name(item) if item!=9001 else "Unlisted item"
		await process_frame
		await RenderingServer.frame_post_draw
		var frame:=viewport.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		sheet_image.blit_rect(frame,clip,Vector2i(index%4,index/4)*TILE)
		if not held:
			var collected:=pickups.collect_near(Vector3.ZERO,inventory,func(_point:Vector3)->bool:return true)
			check(collected.get("item",0)==item,"recover pictured item %d"%item)
			check(inventory.consume(0,1,inventory.snapshot().revision).ok,"clear sample %d"%item)
	label.free()
	if not held:await tabletops(sheet_image)
	var jpg:=sheet_image.save_jpg_to_buffer(.86)
	check(jpg.size()>0 and jpg.size()<=512*1024,"bounded review sheet")
	if failures==0:
		var file:=FileAccess.open(output.path_join("hands.jpg" if held else "drops.jpg"),FileAccess.WRITE)
		check(file!=null and file.store_buffer(jpg),"save review sheet")

class Fixture extends Node:
	var structures=preload("res://addons/structures/structures_world.gd").new()
	var pickups:Node
	var storage:Node
	var motion_driver:Node
	var terrain:={"backend":{"world_seed":1703,"readonly_snapshot":false},"changed_since_save":false,"world_ready":true,"pending_edit":false}
	var loading_active:=false
	var shutdown_requested:=false
	var generated_region:Dictionary
	func get_plan()->Dictionary:return {"places":[{"id":30,"position":Vector3.ZERO}]}

class Storage extends Node:
	var game:Node
	var town_loot:RefCounted

class SupplyUpdate extends "res://addons/world_runtime/location_reset_live.gd":
	var saved:=PackedByteArray()
	var saves:=0
	func _resume()->void:pass
	func _save()->bool:
		saves+=1
		saved=game.storage.town_loot.capture_snapshot()
		return true

func tabletops(sheet_image:Image)->void:
	const Ledger=preload("res://addons/player_runtime/town_loot.gd")
	var game:=Fixture.new()
	game.generated_region={"store":game}
	game.pickups=pickups
	viewport.add_child(game)
	game.structures.collision_only=true
	game.add_child(game.structures)
	for renderer:Node3D in pickups.renderers.values():
		renderer.position=Vector3.ZERO
		renderer.show()
	var meshes:=[load("res://addons/structures/packs/homestead_01/models/counter.tres"),
		load("res://addons/structures/packs/homestead_06/models/writing_desk.tres"),
		load(preload("res://addons/structures/props/world_art.gd").path("table"))]
	var keys:=["packs/homestead_01/counter/v1","packs/homestead_06/writing_desk/v1","furniture/table/v1"]
	var ledge:=PackedFloat32Array([.9,.8025,.8])
	for k in 3:
		var model:Node3D=game.structures.register_model(keys[k],meshes[k])
		for i in 4:
			var point:=Vector3(k*4,0,i*4)
			var pose:=Basis(Vector3.UP,PI/2*i)
			var transform:=Transform3D(pose,point)
			var raw:=PackedFloat32Array()
			for j in 3:raw.append_array(PackedFloat32Array([pose.x[j],pose.y[j],pose.z[j],point[j]]))
			check(model.insert_instance(raw)>0,"place test surface")
			if sheet_image!=null:
				var prop:=MeshInstance3D.new()
				prop.mesh=meshes[k]
				prop.transform=transform
				game.add_child(prop)
	var blocker:=BoxMesh.new()
	blocker.size=Vector3(1.7,.4,1.1)
	var cover:Node3D=game.structures.register_model("test/blocked_top",blocker)
	check(cover.insert_instance(PackedFloat32Array([1,0,0,8,0,1,0,1.01,0,0,1,12]))>0,"cover the final table")
	var ledger:=Ledger.new()
	ledger.initialized=true
	ledger.complete=true
	var old:=ledger.capture_snapshot()
	check(ledger.restore_snapshot(old),"prior chest ledger restores without loose supplies")
	var storage:=Storage.new()
	storage.game=game;storage.town_loot=ledger;game.storage=storage
	game.add_child(storage)
	storage.set_process(false)
	game.terrain.backend.readonly_snapshot=true
	check(not ledger.enable_supplies(game) and ledger.step(storage) and ledger.capture_snapshot()==old and not game.terrain.changed_since_save,"read-only saves are untouched")
	game.terrain.backend.readonly_snapshot=false
	ledger.rescan()
	check(ledger.step(storage) and not ledger.stock_surfaces(game).ok and ledger.tables==null and ledger.capture_snapshot()==old and not game.terrain.changed_since_save,"ordinary writable play leaves a legacy town unchanged")
	var update:=SupplyUpdate.new()
	game.add_child(update);update.game=game;update.busy=true;update.upgrading=true;update.stocking=true;update._checkpoint=true
	# Approve a road stop and supplies in one transaction on the memory fixture.
	var region:RefCounted=ClassDB.instantiate("NativeGeneratedRegion")
	var loop:=[Vector3(200,40,200),Vector3(300,40,200),Vector3(300,40,300),Vector3(200,40,300)]
	var roads:Array=[]
	for i in 4:roads.append({"a":loop[i],"b":loop[(i+1)%4],"width":8.0})
	var trader:={"id":250,"title":"Resident trader","detail":"Supplies","position":loop[0]}
	var town:={"id":30,"title":"Riverside","detail":"Homes","position":Vector3.ZERO}
	check(region.set_plan(1703,38,[trader,town],roads),"town near a return route")
	game.generated_region.store=region
	var site:={"marker":Vector3(282,40,210)}
	var stop:Dictionary=update.Blackridge.survey_stop(region.get_plan(),site.marker)
	await update._commit_updates({"location":site,"stop_at":stop.position})
	check(update.saves==1 and update.Blackridge.road_stop(region.get_plan(),site)==stop.position,"road stop and town supplies share one final save")
	check(update.last_result.get("ok",false) and storage.is_processing() and ledger.supplies_enabled and update.saved==ledger.capture_snapshot(),"confirmed update saves permission and starts the remaining rooms")
	var placed:=0
	for batch:RefCounted in pickups.stores.values():placed+=int(batch.statistics().active)
	check(placed==8 and ledger.tables.capture_snapshot().decode_u32(4)==4,"one bounded slice places eight items and saves the other four keys")
	var legacy_partial:=update.saved.duplicate()
	legacy_partial.encode_u32(4,legacy_partial.decode_u32(4)&~Ledger.SUPPLIES_ENABLED)
	var partial:=Ledger.new()
	check(partial.restore_snapshot(legacy_partial) and partial.can_enable() and partial.step(storage) and partial.capture_snapshot()==legacy_partial,"old partial pass waits for approval instead of continuing on load")
	var tables:Node3D=game.structures.model(keys[2])
	var packet:PackedByteArray=tables.capture_region(Vector3i.ZERO)
	check(tables.unload_region(packet),"temporarily page out the unvisited tables")
	check(not ledger.step(storage),"a completed chest ledger still waits for unloaded tables")
	var saved:=ledger.capture_snapshot()
	check(saved==update.saved,"paging does not consume any outstanding keys")
	var restored:=Ledger.new()
	check(not restored.validate_snapshot(saved.slice(0,-1)) and restored.restore_snapshot(saved),"partial table pass persists and rejects truncation")
	check(tables.restore_region(packet),"restore outstanding tables after save")
	var report:=restored.stock_surfaces(game)
	check(report.ok and report.placed==3 and report.remaining==0,"resume without duplicating and skip blocked tabletop")
	if failures:
		print("SURFACES ",report)
		game.free()
		return
	var survival:=preload("res://addons/player_runtime/consumables.gd").create()
	var progression:RefCounted=ClassDB.instantiate("NativePlayerProgression")
	progression.configure(PackedInt64Array([1,5,50]))
	var bag:=Catalog.create_inventory()
	bag.register_item(9001,19)
	var pouch:=Vector3(1.6,.17,0)
	check(pickups.spawn(9001,pouch)>0,"shared pouch next to fruit")
	pickups.update_view(.2,Vector3.ZERO,true)
	tools.hide()
	var shown:=0
	for k in 3:
		for i in 4:
			var center:=Vector3(k*4,ledge[k],i*4)
			# The pickup may sit off center on the supporting surface.
			var found:Dictionary={}
			for batch:int in pickups.stores:
				var handles:PackedInt64Array=pickups.stores[batch].query_sphere(center,1,3,32).ids
				if not handles.is_empty():
					var handle:int=handles[0]
					found={"point":pickups.stores[batch].get_position(handle),"item":pickups._carried_item(batch,handle),"batch":batch}
			if i==3 and k==2:
				check(found.is_empty(),"no supply intersects the blocker")
				continue
			check(not found.is_empty(),"reachable supply at %s"%center)
			if found.is_empty():continue
			check(absf(found.point.y+pickups.meshes[found.batch].get_aabb().position.y-center.y-.001)<.0002,"drop base sits on the supporting surface")
			if k==0:check(found.item==229,"counter has an apple")
			if k==1:check(found.item in [214,215,216],"desk has reading material")
			if sheet_image!=null and ((k==0 and i==0) or (k==1 and i<=1) or (k==2 and i==0)):
				camera.projection=Camera3D.PROJECTION_ORTHOGONAL
				camera.size=1.22
				camera.position=center+Vector3(1.05,1.25,2.1)
				camera.look_at(center-Vector3.UP*.13)
				await process_frame
				await RenderingServer.frame_post_draw
				var photo:=viewport.get_texture().get_image()
				photo.convert(Image.FORMAT_RGB8)
				sheet_image.blit_rect(photo,Rect2i(Vector2i.ZERO,TILE),Vector2i(shown*TILE.x,7*TILE.y))
				shown+=1
			var take:=pickups.collect_aimed(found.point+Vector3.UP,found.point,bag,func(_p:Vector3):return true)
			check(take.ok and take.item==found.item,"aimed collection preserves the model's identity")
			if k==0 and i==0:
				check(not survival.use(bag,progression,0,bag.snapshot().revision,survival.snapshot().revision).ok,"full player keeps apple")
				survival.advance(900000)
				var eaten:Dictionary=survival.use(bag,progression,0,bag.snapshot().revision,survival.snapshot().revision)
				check(eaten.ok and eaten.food_ms==540000 and bag.snapshot().slots[0].count==0,"one apple restores 15 percent")
			elif k==1 and i==0:
				var read:Dictionary=survival.use(bag,progression,0,bag.snapshot().revision,survival.snapshot().revision)
				check(read.ok and read.xp>0 and survival.snapshot().readings.has(found.item),"collected reading grants XP and history")
			else:bag.consume(0,1,bag.snapshot().revision)
	check(pickups.collect_near(pouch,bag,func(_p:Vector3):return true).get("item")==9001,"mixed batch still returns pouch contents")
	var emptied:=restored.capture_snapshot()
	check(ledger.restore_snapshot(emptied) and ledger.step(storage) and ledger.stock_surfaces(game).placed==0 and ledger.capture_snapshot()==emptied,"looted tables stay empty across restoration")
	emptied.encode_u32(4,emptied.decode_u32(4)&~Ledger.SUPPLIES_ENABLED)
	check(ledger.restore_snapshot(emptied) and not ledger.can_enable() and not ledger.enable_supplies(game) and ledger.step(storage) and ledger.capture_snapshot()==emptied,"worlds stocked before owner controls never refill")
	game.free()
