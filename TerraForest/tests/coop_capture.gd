# SPDX-License-Identifier: 0BSD
extends RefCounted
## Test camera lifecycle only; no packed world or SceneTree dependencies.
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
