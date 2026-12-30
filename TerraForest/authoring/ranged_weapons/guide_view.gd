# SPDX-License-Identifier: 0BSD
# Fixed 3D strokes in the OBJ's wrist space. Transform once per camera.
# The sculpt supplies occlusion only. It never specifies the target curves.
extends RefCounted

const SOURCE := "res://authoring/ranged_weapons/korven_guide.obj"
const INKS := {"Thumb": "ffbd64", "Palm": "61ecd1", "Fingers": "b7d8ff", "Span":"ffc16c", "Rail":"63ffe0"}
const WIDTH := 408
const MARGIN := 14
var curves := {}
var rows := {}
var rifle_path := ""
var rifle:Image
var cage:Mesh
var cage_material:Material
var narrow:Script

# Draw the unchanged K20 cage again at the actual camera. This keeps the
# before/after comparison independent of old photographs and lighting.
func control_frame(skin:MeshInstance3D, label:String) -> Image:
	if cage==null:return null
	var current:=skin.mesh
	var material:=skin.material_override
	skin.mesh=cage
	skin.material_override=cage_material
	await measure(skin.get_viewport(),label+"-control")
	var previous:=skin.get_viewport().get_texture().get_image()
	skin.mesh=current
	skin.material_override=material
	previous.convert(Image.FORMAT_RGB8)
	print("GUIDE control frame ",label)
	return previous

# These are two studio views from opposite sides. Put the key on the
# photographed side in each setup. The clay pass uses the same lights,
# exposure, depth buffer and camera as the skin pass.
func light_study(stage:Node3D, camera:Camera3D, fingers:bool) -> void:
	var env:=camera.environment
	env.ambient_light_color=Color("f0eff7")
	env.ambient_light_energy=.29
	env.ssao_radius=.061
	env.ssao_intensity=3.2
	env.ssao_power=2.3
	env.ssao_light_affect=.85
	for node in stage.get_children():
		if not node is DirectionalLight3D:
			continue
		var lamp:=node as DirectionalLight3D
		if lamp.shadow_enabled:
			lamp.rotation_degrees=Vector3(-28.,67.,0.) if fingers else Vector3(-37.,-52.,0.)
			lamp.light_energy=1.24 if fingers else 1.48
			lamp.light_color=Color("f7f8ff")
			lamp.light_angular_distance=0.
			lamp.shadow_opacity=.74
		else:
			lamp.rotation_degrees=Vector3(-24.,140.,0.) if fingers else Vector3(-49.,65.,0.)
			lamp.light_energy=.33 if fingers else .19
			lamp.light_color=Color("ecf2ff")

func measure(viewport:Viewport, label:String) -> void:
	var rid:=viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var cpu:=PackedFloat32Array()
	var gpu:=PackedFloat32Array()
	var tree:SceneTree=Engine.get_main_loop()
	for i in 22:
		await tree.process_frame
		await RenderingServer.frame_post_draw
		if i<7:continue
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	cpu.sort()
	gpu.sort()
	print("GUIDE cost ",label," frames=",cpu.size()," median_cpu_ms=",cpu[7]," median_gpu_ms=",gpu[7],
		" objects=",viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		" primitives=",viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		" draws=",viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		" buffer_bytes=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),
		" peak_bytes=",OS.get_static_memory_peak_usage())
	RenderingServer.viewport_set_measure_render_time(rid,false)

func read_curves() -> bool:
	if not rifle_path.is_empty():
		rifle=Image.load_from_file(rifle_path)
		if not rifle or rifle.get_size()!=Vector2i(1536,1024):
			return false
	if not read_paths(SOURCE):return false
	if narrow:
		if not read_paths(narrow.GUIDE):return false
		if not curves.has_all(["Span_Neck","Span_Pad","Span_Heel","Rail_Outer","Rail_Crown","Rail_Inner"]):return false
	return curves.has_all(["Thumb_Base","Thumb_Joint","Thumb_Pad","Thumb_Nail",
		"Palm_Arch","Palm_Thenar","Palm_Heel","Fingers_Index","Fingers_Middle",
		"Fingers_Ring","Fingers_Little"])

func read_paths(source:String) -> bool:
	var stream := FileAccess.open(source, FileAccess.READ)
	if not stream:
		return false
	var verts := PackedVector3Array()
	var group := ""
	while not stream.eof_reached():
		var line := stream.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#") or line.begins_with("o "):
			continue
		var fields := line.split(" ",false)
		match fields[0]:
			"g":
				if fields.size()!=2 or not INKS.has(fields[1].get_slice("_",0)):
					return false
				group=fields[1]
			"v":
				if fields.size()!=4:
					return false
				var p := Vector3.ZERO
				for axis in 3:
					if not fields[axis+1].is_valid_float():
						return false
					p[axis]=fields[axis+1].to_float()
				if not p.is_finite() or p.length()>.24:
					return false
				verts.append(p)
			"l":
				if fields.size()<3 or group.is_empty() or curves.has(group):
					return false
				var path := PackedVector3Array()
				for j in range(1,fields.size()):
					var idx := fields[j].to_int()-1
					if idx<0 or idx>=verts.size():
						return false
					path.append(verts[idx])
				curves[group]=path
			_:
				return false
	return true

func record(name:String, camera:Camera3D, wrist:Transform3D, scene:TriangleMesh, frame:Image, neutral:Image, previous:Image) -> bool:
	var thumb := name=="korven_holo-eye"
	if (not thumb and name!="korven_holo-support") or scene==null:
		return false
	# Match the original cameras in the full frames, before any resizing.
	var resolution := Vector2(1536,864) if thumb else Vector2(828,466)
	var crop := Rect2(635,270,276,330) if thumb else Rect2(211,63,408,324)
	if thumb and narrow:
		# Magnify the edited joint and its two unchanged ends, at one
		# common crop for the guide, skin, clay and original grip.
		crop=Rect2(649,280,190,258)
	var scale := Vector2(frame.get_size())/resolution
	var pixels := Rect2i(Vector2i((crop.position*scale).round()), Vector2i((crop.size*scale).round()))
	var tile := frame.get_region(pixels)
	var height := roundi(WIDTH*crop.size.y/crop.size.x)
	tile.resize(WIDTH,height,Image.INTERPOLATE_LANCZOS)
	var origin := camera.global_position*1000.
	var ratio := Vector2(frame.get_size())/camera.get_viewport().get_visible_rect().size
	var size := Vector2(WIDTH,height)
	var strokes := []
	var visible := 0
	var nail:=PackedVector2Array()
	if thumb and not narrow:
		for v in curves.Thumb_Nail:
			nail.append((camera.unproject_position(wrist*v)*ratio-Vector2(pixels.position))*size/Vector2(pixels.size))
	for key:String in curves:
		var region := key.get_slice("_",0)
		if narrow and (thumb!=(region in ["Span","Rail"])):continue
		if (thumb and region=="Fingers") or (not thumb and region=="Thumb"):
			continue
		if not thumb and region=="Palm" and key not in ["Palm_Knuckles","Palm_Cup"]:
			continue
		if thumb and key in ["Palm_Knuckles","Palm_Cup"]:
			continue
		var world := wrist * (curves[key] as PackedVector3Array)
		var prev := Vector2.ZERO
		for i in world.size():
			var point := (camera.unproject_position(world[i])*ratio-Vector2(pixels.position))*size/Vector2(pixels.size)
			if not point.is_finite() or camera.is_position_behind(world[i]):
				return false
			if i:
				# Keep the pad cross section behind the nail bed in the drawing.
				if key=="Thumb_Pad" and (Geometry2D.is_point_in_polygon(point,nail) or Geometry2D.is_point_in_polygon(prev,nail)):
					prev=point
					continue
				var mid := 500.*(world[i]+world[i-1])
				# Keep the far halves of loops faint. Allow a small
				# difference in depth between target and working skin.
				var hit := scene.intersect_segment(origin,mid.move_toward(origin,5.))
				var front := hit.is_empty()
				if front and Rect2(Vector2.ZERO,size).has_point(point):
					visible+=1
				strokes.append([prev,point,Color(INKS[region]),front])
			prev=point
	var label := "thumb" if thumb else "fingers"
	print("GUIDE ",label," paths=",curves.size()," segments=",strokes.size()," visible=",visible)
	if visible<12:
		return false
	if rifle or narrow:
		if not neutral or neutral.get_size()!=frame.get_size():
			return false
		var matte:=neutral.get_region(pixels)
		matte.resize(WIDTH,height,Image.INTERPOLATE_LANCZOS)
		var panels:=[tile,matte,tile]
		if cage:
			if not previous or previous.get_size()!=frame.get_size():return false
			var control:=previous.get_region(pixels)
			control.resize(WIDTH,height,Image.INTERPOLATE_LANCZOS)
			if narrow:panels=[control,control,tile,matte]
			else:panels.push_front(control)
		if rifle:
			var offset:=Vector2i(0,-155) if thumb else Vector2i(739,558)
			var reference:=rifle.get_region(Rect2i(Vector2i(crop.position)+offset,Vector2i(crop.size)))
			reference.resize(WIDTH,height,Image.INTERPOLATE_LANCZOS)
			panels.push_front(reference)
		rows[label]=[panels,strokes]
	else:
		rows[label]=[[tile,tile,null],strokes]
	return true

class CurveLayer extends Control:
	var strokes:Array
	var overlay:bool

	func _draw() -> void:
		for pass_id in 3:
			for seg:Array in strokes:
				if (pass_id==0)==seg[3]:
					continue
				var ink:Color=seg[2]
				var width := 1.8
				if pass_id==0:
					ink.a=.46 if overlay else .39
					width=1.5
				elif pass_id==1:
					if not overlay:
						continue
					ink=Color("122236bb")
					width=4.
				draw_line(seg[0],seg[1],ink,width,true)

func caption(view:SubViewport,x:int,y:int,s:String,col:String) -> void:
	var text:=Label.new()
	text.text=s
	text.position=Vector2(x,y)
	text.add_theme_font_size_override("font_size",19)
	text.add_theme_color_override("font_color",Color(col))
	view.add_child(text)

func write_sheet(board:RefCounted) -> bool:
	if not rows.has_all(["thumb","fingers"]):
		return false
	var view:=SubViewport.new()
	view.disable_3d=true
	var titles:=["Current mesh","3D guide on mesh","Guide only"]
	if rifle:
		titles=["Reference","KORVEN   /   K20 grip","Untextured surface","3D guide on mesh"]
		if cage:
			titles=["Reference","Previous mesh","Rebuilt palm and thumb","Untextured surface","3D guide on mesh"]
		print("GUIDE reference and clay")
	if narrow:
		titles=["Current grip","3D guide on current grip","Narrower preview","Untextured preview"]
		if rifle:titles.push_front("Reference")
		print("GUIDE thenar 3 sections and 3 rails")
	var tall:int=rows.thumb[0][0].get_height()+rows.fingers[0][0].get_height()
	view.size=Vector2i((WIDTH+MARGIN)*titles.size()+MARGIN,tall+104)
	var bg:=ColorRect.new()
	bg.size=Vector2(view.size)
	bg.color=Color("101c28")
	view.add_child(bg)
	for j in titles.size():
		caption(view,MARGIN+(WIDTH+MARGIN)*j,10,titles[j],"eff6fd")
	var top:=44
	for key in ["thumb","fingers"]:
		var tiles:Array=rows[key][0]
		var tile:Image=tiles[0]
		for j in titles.size():
			var pos:=Vector2(MARGIN+(WIDTH+MARGIN)*j,top)
			if tiles[j]:
				var image:=TextureRect.new()
				image.texture=ImageTexture.create_from_image(tiles[j])
				image.position=pos
				image.size=Vector2(tile.get_size())
				view.add_child(image)
			var show_guide:=j>=(titles.size()-1 if rifle else 1)
			if narrow:show_guide=j==(2 if rifle else 1)
			if show_guide:
				var panel:=CurveLayer.new()
				panel.position=pos
				panel.size=Vector2(tile.get_size())
				panel.clip_contents=true
				panel.strokes=rows[key][1]
				panel.overlay=tiles[j]!=null
				view.add_child(panel)
		top+=tile.get_height()+MARGIN
	caption(view,MARGIN,top-4,"KORVEN   /   LEFT HAND","ffffff")
	if narrow:
		caption(view,WIDTH+2*MARGIN,top-4,"Cross-sections",INKS.Span)
		caption(view,WIDTH+2*MARGIN+175,top-4,"Lengthwise guides",INKS.Rail)
		caption(view,2*WIDTH+3*MARGIN,top-4,"6.5% narrower at the pad   /   Same depth and grip","d2e0ec")
	else:
		caption(view,WIDTH+2*MARGIN,top-4,"Thumb",INKS.Thumb)
		caption(view,WIDTH+2*MARGIN+105,top-4,"Palm",INKS.Palm)
		caption(view,WIDTH+2*MARGIN+192,top-4,"Fingers",INKS.Fingers)
		caption(view,2*WIDTH+3*MARGIN,top-4,"Faint lines pass behind the surface","b0c1d0")
	var tree:SceneTree=Engine.get_main_loop()
	tree.root.add_child(view)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var sheet:=view.get_texture().get_image()
	view.free()
	sheet.convert(Image.FORMAT_RGB8)
	return board.put("korven-guide",sheet,245 if rifle or narrow else 116)
