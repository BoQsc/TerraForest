# SPDX-License-Identifier: 0BSD
extends RefCounted
## Test camera and mixer observations only.
class AvatarWatch extends RefCounted:
	# Only for the two-player fixture. Observe the same actor across real
	# edits, including frames between an accepted hit and new collision.
	var source:RefCounted
	var human:Node3D
	var first_view:=0
	var frames:=0
	var missing:=0
	var waiting:=0
	var first_gap:Dictionary={}
	func begin(session:RefCounted)->void:
		for row:Dictionary in session._sources.values():
			if not row.source.has_method("presentation_views"):continue
			var views:Dictionary=row.source.presentation_views()
			if views.size()!=1:return
			var avatar:Node=views.values()[0].node.get_parent()
			human=instance_from_id(avatar.get_meta("_tf_player_visual",0))
			source=row.source;first_view=source._view
			RenderingServer.frame_pre_draw.connect(sample)
			return
	func sample()->void:
		frames+=1
		if source._awaiting_view_sample:waiting+=1
		if is_instance_valid(human) and human.is_visible_in_tree():
			for mesh:MeshInstance3D in human.meshes:
				if mesh.is_visible_in_tree() and mesh.layers&1 and not String(mesh.name).to_lower().begins_with("equipment"):return
		if missing==0:first_gap={"view":source._view,"frame":frames,"waiting":source._awaiting_view_sample}
		missing+=1
	func finish()->bool:
		if not RenderingServer.frame_pre_draw.is_connected(sample):return false
		RenderingServer.frame_pre_draw.disconnect(sample)
		print("TERRAIN_AVATAR ",JSON.stringify({"frames":frames,"missing":missing,"first_gap":first_gap,"waiting":waiting,"first_view":first_view,"last_view":source._view}))
		return frames>0 and source._view>first_view and missing==0

static func begin_shot_capture(bus_name:String="TerraForestWeapons")->AudioEffectCapture:
	var bus:=AudioServer.get_bus_index(bus_name)
	var capture:=AudioEffectCapture.new()
	capture.buffer_length=1.0
	if bus>=0:AudioServer.add_bus_effect(bus,capture)
	return capture

static func finish_shot_capture(capture:AudioEffectCapture,bus_name:String="TerraForestWeapons")->float:
	var bus:=AudioServer.get_bus_index(bus_name)
	if bus<0:return 0.0
	for index in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus,index)==capture:
			AudioServer.remove_bus_effect(bus,index)
			break
	var peak:=0.0
	for sample:Vector2 in capture.get_buffer(capture.get_frames_available()):
		peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
	return peak

static func mark_picture(game:Node,hole:MeshInstance3D,path:String)->bool:
	var capture:=await collateral_capture(game,hole.global_position)
	var camera:Camera3D=capture.camera
	var normal:=hole.global_basis.z.normalized()
	camera.global_position=hole.global_position+normal*.38
	camera.look_at(hole.global_position,Vector3.FORWARD if absf(normal.y)>.99 else Vector3.UP)
	for frame in 4:await RenderingServer.frame_post_draw
	var image:Image=game.get_viewport().get_texture().get_image()
	var crop:=image.get_region(Rect2i(image.get_size()/2-Vector2i(128,128),Vector2i(256,256)))
	var jpg:=crop.save_jpg_to_buffer(.94)
	restore_collateral_capture(capture)
	if jpg.is_empty() or jpg.size()>65536:return false
	var file:=FileAccess.open(path,FileAccess.WRITE)
	return file!=null and file.store_buffer(jpg)

static func collateral_capture(world:Node,point:Vector3)->Dictionary:
	# Observe actual rendered geometry; no substitute meshes or image edits.
	world.player_view.entry.finish()
	var prior:Camera3D=world.get_viewport().get_camera_3d();var camera:=Camera3D.new()
	camera.cull_mask=(prior.cull_mask if is_instance_valid(prior) else camera.cull_mask)&~(1<<19)
	world.add_child(camera);camera.global_position=point+Vector3(8,12,8);camera.look_at(point-Vector3.UP)
	camera.make_current()
	var hold:Callable=camera.make_current;RenderingServer.frame_pre_draw.connect(hold)
	for frame in 30:await world.get_tree().process_frame
	await RenderingServer.frame_pre_draw;camera.make_current();await RenderingServer.frame_post_draw
	return {"camera":camera,"prior":prior,"hold":hold}

static func restore_collateral_capture(capture:Dictionary)->void:
	if capture.is_empty():return
	if capture.has("hold") and RenderingServer.frame_pre_draw.is_connected(capture.hold):RenderingServer.frame_pre_draw.disconnect(capture.hold)
	if is_instance_valid(capture.prior):capture.prior.make_current()
	if is_instance_valid(capture.camera):capture.camera.queue_free()


static func target_visible(world:Node,point:Vector3)->bool:
	var camera:Camera3D=world.get_viewport().get_camera_3d()
	if camera==null or camera.is_position_behind(point):return false
	var size:Vector2=world.get_viewport().get_visible_rect().size
	return Rect2(size*.05,size*.9).has_point(camera.unproject_position(point))
