# SPDX-License-Identifier: 0BSD
# Compare the registered KORVEN support hand with and without skin and light.
# No weapon transform, material or character asset is changed on disk.
extends "wrist_review.gd"

const CLIPS:=["First person","Skin only","Matte surface","Thumb side","Wrist and palm","Grip"]
const BASE=Vector2i(800,448)
var board_image:=Image.create_empty(1600,1344,false,Image.FORMAT_RGB8)
var bare:StandardMaterial3D
var unlit:ShaderMaterial

func _initialize()->void:
	call_deferred("skin_check")

func setup_stage()->void:
	panel.own_world_3d=true
	panel.size=Vector2i(1600,900)
	panel.msaa_3d=Viewport.MSAA_4X
	panel.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(panel)
	panel.add_child(stage)
	stage.add_child(camera)
	studio()
	panel.add_child(label)
	label.add_theme_font_size_override("font_size",32)
	label.add_theme_constant_override("outline_size",7)
	label.add_theme_color_override("font_outline_color",Color("182229"))
	bare=StandardMaterial3D.new()
	bare.albedo_color=Color("858585")
	bare.roughness=1.
	bare.metallic_specular=0.

func separate()->void:
	var hand:=hands[0]
	unlit=hand.frozen.duplicate() as ShaderMaterial
	var shader:=Shader.new()
	shader.code=hand.frozen.shader.code.replace("shader_type spatial;","shader_type spatial;\nrender_mode unshaded;")
	unlit.shader=shader
	for key in ["palm","cloth_or_skin","free_fingers"]:
		unlit.set_shader_parameter(key,hand.frozen.get_shader_parameter(key))
	verify(unlit.get_shader_parameter("free_fingers")==false,"no passive curl")

func details(h:Rig)->void:
	var arr:Array=h.skin.mesh.surface_get_arrays(0)
	var xyz:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
	var ref:PackedVector3Array=h.original[Mesh.ARRAY_VERTEX]
	var stats:=Strain.measure(h.layout,h.original,xyz)
	verify(not stats.is_empty() and stats.review.is_empty(),"whole hand shape")
	verify(h.layout.sealed(arr),"nail and web seams")
	var delta:=section_error(h,ref,xyz)
	verify(delta.x<.001 and delta.y<.001,"hand links")
	var f:=FileAccess.open(output.path_join("surface.bin"),FileAccess.WRITE)
	if not f:
		verify(false,"geometry output")
		return
	for p:PackedVector3Array in [ref,h.displayed,xyz,n]:
		verify(p.size()==3087 and f.store_buffer(p.to_byte_array()),"surface")
	f.close()
	print("ITEM bind ",registered.KORVEN_STATIC[0][0]," pose ",h.transform," angles ",h.wrist_degrees," mm ",delta)

func select_camera(j:int)->Rect2i:
	var view:Array=registered.KORVEN_ALTERNATE_CAMERA
	var eye:Vector3=view[0]*.001
	var target:Vector3=view[1]*.001
	var fov:float=view[2]
	var roll:float=view[3]
	var rect:=Rect2i(Vector2i.ZERO,panel.size)
	if j in [1,2]:rect=Rect2i(360,226,568,318)
	if j>=3:
		roll=0.
		fov=32.
		target=Vector3(-.032,.042,-.16)
		eye=target+Vector3(-.204,-.042,-.045)
		if j==4:
			target=Vector3(-.05,.026,-.135)
			eye=target+Vector3(-.15,.158,-.158)
			fov=36.
		if j==5:
			target=Vector3(-.028,.028,-.163)
			eye=target+Vector3(.269,-.184,.02)
			fov=35.
	camera.near=.04
	camera.look_at_from_position(eye,target,Vector3.UP)
	camera.fov=fov
	if roll:camera.rotate_object_local(Vector3.FORWARD,deg_to_rad(roll))
	return rect

func draw_view(j:int,rect:Rect2i,caption:String,where:Vector2i)->void:
	label.scale=Vector2.ONE*rect.size.y/900.
	label.position=Vector2(rect.position)+Vector2(24,18)*label.scale
	label.text=caption
	for draw in 3:await RenderingServer.frame_post_draw
	var image:=panel.get_texture().get_image().get_region(rect)
	image.convert(Image.FORMAT_RGB8)
	image.resize(BASE.x,BASE.y,Image.INTERPOLATE_LANCZOS)
	board_image.blit_rect(image,Rect2i(Vector2i.ZERO,BASE),where*BASE)
	if j==0:
		print("ITEM first-person uncompressed ",pixel_digest(image.get_data()))

func pixel_digest(bytes:PackedByteArray)->String:
	var context:=HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()

func evidence(file:String,limit:int)->void:
	var bytes:=board_image.save_jpg_to_buffer(.955)
	for quality in [.92,.88,.83,.76]:
		if bytes.size()<limit:break
		bytes=board_image.save_jpg_to_buffer(quality)
	if bytes.size()>limit:
		verify(false,"image budget")
		return
	var f:=FileAccess.open(output.path_join(file),FileAccess.WRITE)
	verify(f!=null and f.store_buffer(bytes),"paired capture")
	if f:f.close()

func skin_check()->void:
	initial_args=args.duplicate()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
	if output.is_empty() or not "--temporary" in args or not "--skin" in args or not "--registered-static" in args:
		quit(2)
		return
	setup_stage()
	if not reader.read_current() or not profile(true):
		verify(false,"registered source and geometry")
	else:
		print("ITEM GLB ",FileAccess.get_sha256(Reader.CURRENT))
		separate()
		details(hands[0])
		# Compare the surface colour and lighting under the exact camera.
		# An unlit hand still uses both signed charts from the source.
		for tile in 6:
			var j:int=[0,3,1,2,4,5][tile]
			var mat:Material=hands[0].frozen
			if j==1:mat=unlit
			if j in [2,4]:mat=bare
			hands[0].skin.material_override=mat
			hands[1].visible=j!=4
			prop.visible=j!=4
			var rect:=select_camera(j)
			await draw_view(j,rect,CLIPS[j],Vector2i(tile%2,tile/2))
		evidence("skin.jpg",860*1024)
	print("CONTROL ",checks," checks, ",failures," failures")
	if failures==0:print("CONTROL PASS")
	quit(1 if failures else 0)
