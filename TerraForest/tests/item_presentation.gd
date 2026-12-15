# SPDX-License-Identifier: 0BSD
extends SceneTree
## Inspect the production attachment and native-batch meshes in a fixed neutral stage.
const Catalog=preload("res://addons/player_runtime/item_catalog.gd")
const Pickups=preload("res://addons/world_runtime/material_pickups.gd")
const Bake=preload("res://tools/bake_item_hold_mounts.gd")
const TILE=Vector2i(320,220)
const SAMPLES=[201,205,204,206,209,210,212,211,101,102,103,104,224,225,226,227,301,302,303,306,213,220,601,9001,214,217,701,501]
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
			check(item in [221,223,228,9001] and mesh==hand.fallback,"unreviewed fallback %d"%item)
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
	var sheet_image:=Image.create(TILE.x*4,TILE.y*7,false,Image.FORMAT_RGB8)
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
	var jpg:=sheet_image.save_jpg_to_buffer(.86)
	check(jpg.size()>0 and jpg.size()<=512*1024,"bounded review sheet")
	if failures==0:
		var file:=FileAccess.open(output.path_join("hands.jpg" if held else "drops.jpg"),FileAccess.WRITE)
		check(file!=null and file.store_buffer(jpg),"save review sheet")
