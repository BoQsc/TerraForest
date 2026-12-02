# SPDX-License-Identifier: 0BSD
extends SceneTree
const OUT="res://reports/px9_grip_review/support_contact03"
func _initialize()->void:run.call_deferred()
func run()->void:
	root.size=Vector2i(1280,720)
	var stage:=Node3D.new();root.add_child(stage)
	var environment:=WorldEnvironment.new();environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color("344149")
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=.8;stage.add_child(environment)
	var key:=DirectionalLight3D.new();key.rotation_degrees=Vector3(-45,-30,0);key.light_energy=1.7;stage.add_child(key)
	var fill:=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-20,140,0);fill.light_energy=.7;stage.add_child(fill)
	var camera:=Camera3D.new();camera.fov=75;camera.near=.04;camera.position=Vector3(0,1.65,0);camera.current=true;stage.add_child(camera)
	var tools:=preload("res://addons/player_runtime/tool_view.gd").new();camera.add_child(tools)
	var human:Node3D=tools.human;tools.set_process(false);human.set_process(false)
	var split=preload("res://addons/player_runtime/first_person_meshes.gd").new();split.prepare(tools);split.set_active(true);tools.equip(9)
	human.handgun_empty=false;human._process(1);human.px9.request("idle");human._process(0)
	var grip=human.handgun_grip
	for variant:String in ["current","08"]:
		human.set_new_eclipse_grip(false)
		var path:String=grip.DATA_PATH if variant=="current" else OUT.path_join("poses"+variant+".json")
		var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
		for bone_name:String in data.candidate:grip.targets[grip.skeleton.find_bone(bone_name)]=grip.matrix(data.candidate[bone_name])
		human.set_new_eclipse_grip(true);split.sync()
		for frame in 3:await process_frame
		await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image()
		frame.resize(1280,720,Image.INTERPOLATE_LANCZOS)
		var crop:=frame.get_region(Rect2i(680,430,480,290))
		var bytes:=crop.save_jpg_to_buffer(.93)
		for quality in [.85,.75,.65,.55]:
			if bytes.size()<=32*1024:break
			bytes=crop.save_jpg_to_buffer(quality)
		assert(bytes.size()<=32*1024)
		FileAccess.open(OUT.path_join(variant+"_game_mesh.jpg"),FileAccess.WRITE).store_buffer(bytes)
	grip.clear();split.dispose();stage.free();await process_frame
	print("GRIP_CONTACT_REVIEW complete");quit()
