# SPDX-License-Identifier: 0BSD
# Bundle a static, editable VORAN study with the reference camera and hidden
# construction lines. Keep every authoring script out of the PackedScene.
extends RefCounted

const HOME:="res://authoring/ranged_weapons/"
const FILE:="VORAN_Fitted.scn"
const SIDE:=["Support","Primary"]
var textures:={}
var materials:={}

func portable(texture:Texture2D) -> Texture2D:
	if textures.has(texture):return textures[texture]
	var data:=texture.get_image()
	if data.is_compressed():data.decompress()
	if data.has_mipmaps():data.clear_mipmaps()
	# Match the portable rifle study's 1K prop maps. Leave both skin
	# atlases and the pistol source GLB at their original resolutions.
	var prop_map:=data.get_size()==Vector2i(2048,2048)
	if prop_map:
		data.resize(1024,1024,Image.INTERPOLATE_LANCZOS)
	var packed:=PortableCompressedTexture2D.new()
	packed.keep_compressed_buffer=true
	if prop_map:
		packed.create_from_image(data,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,.91)
	else:
		packed.create_from_image(data,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	textures[texture]=packed
	return packed

func prepare(material:Material) -> void:
	if not material or materials.has(material):return
	materials[material]=true
	if material is ShaderMaterial:
		var skin:=material as ShaderMaterial
		var shader:=Shader.new()
		shader.code=skin.shader.code
		var parameters:={}
		for key in ["cloth_or_skin","palm","primary","web_finish","knuckle_finish","fitted_frame"]:
			var value:Variant=skin.get_shader_parameter(key)
			parameters[key]=portable(value) if value is Texture2D else value
		skin.shader=shader
		for key in parameters:skin.set_shader_parameter(key,parameters[key])
	elif material is BaseMaterial3D:
		for item in material.get_property_list():
			var prop:String=item.name
			if prop.ends_with("_texture") and item.type==TYPE_OBJECT and material.get(prop) is Texture2D:
				material.set(prop,portable(material.get(prop)))

func own(node:Node,top:Node3D) -> bool:
	for child in node.get_children():
		if child.get_script():return fail("unexpected script "+str(child.name))
		child.owner=top
		if not own(child,top):return false
	return true

func overlay(scene,assembly:Node3D) -> void:
	var all:=Node3D.new()
	all.name="Guides"
	all.visible=false
	assembly.add_child(all)
	for i in 2:
		var group:=Node3D.new()
		group.name=SIDE[i]
		all.add_child(group)
		var ink:=StandardMaterial3D.new()
		ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.no_depth_test=true
		ink.albedo_color=Color(scene.RIGHT if i else scene.LEFT)
		var surface_ink:=ink.duplicate() as StandardMaterial3D
		surface_ink.albedo_color=Color("70f6e5")
		for key:String in scene.tracks:
			if not key.begins_with("R_" if i else "L_"):continue
			var track:=MeshInstance3D.new()
			track.name=key
			track.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var arrays:=[]
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX]=scene.tracks[key]
			var lines:=ArrayMesh.new()
			lines.add_surface_from_arrays(Mesh.PRIMITIVE_LINE_STRIP,arrays)
			lines.surface_set_material(0,surface_ink if key.begins_with("R_Web_") else ink)
			track.mesh=lines
			group.add_child(track)

func build(scene) -> Node3D:
	var top:=Node3D.new()
	top.name="VORAN_Fitted"
	top.set_meta("license","CC0-1.0, Clyoan Public Edition 01. Embedded shader 0BSD. See authoring/ranged_weapons/NOTICE.md")
	top.set_meta("survivor_sha256",FileAccess.get_sha256("res://authoring/lab_survivor/survivor.glb"))
	top.set_meta("weapon_sha256",FileAccess.get_sha256(HOME+"clyoan/voran.glb"))
	top.set_meta("guide_sha256",FileAccess.get_sha256(HOME+"voran_guide.obj"))
	top.set_meta("web_guide_sha256",FileAccess.get_sha256(HOME+"voran_web_guide.obj"))
	var assembly:=Node3D.new()
	assembly.name="VORAN_Assembly"
	top.add_child(assembly)
	var prop:Node3D=scene.prop.duplicate()
	prop.name="Pistol"
	assembly.add_child(prop)
	for i in 2:
		var wrist:=Node3D.new()
		wrist.name=SIDE[i]
		wrist.transform=scene.hands[i].transform
		wrist.set_meta("fit_sha256",FileAccess.get_sha256(HOME+("voran_right_fit.obj" if i else "voran_left_fit.obj")))
		assembly.add_child(wrist)
		var obj:=MeshInstance3D.new()
		obj.name="Skin"
		var old:MeshInstance3D=scene.hands[i].skin
		obj.transform=old.transform
		obj.mesh=old.mesh
		obj.mesh.surface_set_material(0,old.material_override)
		wrist.add_child(obj)
	for obj:MeshInstance3D in assembly.find_children("*","MeshInstance3D",true,false):
		prepare(obj.material_override)
		for j in obj.mesh.get_surface_count():
			prepare(obj.mesh.surface_get_material(j))
			prepare(obj.get_surface_override_material(j))
	overlay(scene,assembly)
	var eye:Camera3D=scene.camera.duplicate()
	eye.name="FirstPerson"
	top.add_child(eye)
	eye.current=true
	for n in scene.stage.get_children():
		if n is DirectionalLight3D:
			var light:DirectionalLight3D=n.duplicate()
			light.name="Key" if n.shadow_enabled else "Fill"
			top.add_child(light)
	return top

func fail(message:String) -> bool:
	print("VORAN scene check ",message)
	return false

func matches(scene,instance:Node3D) -> bool:
	var a:Node3D=instance.get_node("VORAN_Assembly")
	var eye:Camera3D=instance.get_node("FirstPerson")
	if not eye.transform.is_equal_approx(scene.camera.transform) or abs(eye.fov-scene.camera.fov)>.0001:return fail("camera")
	if a.get_node("Pistol").find_children("*","MeshInstance3D",true,false).size()!=29:return fail("pistol count")
	if a.get_node("Guides").visible:return fail("visible curves")
	for i in 2:
		var group:=a.get_node("Guides/"+SIDE[i])
		if group.get_child_count()!=(44 if i else 33):return fail("group count")
		for line:MeshInstance3D in group.get_children():
			if line.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]!=scene.tracks[str(line.name)]:return fail("curve "+str(line.name))
		var wrist:Node3D=a.get_node(SIDE[i])
		if not wrist.transform.is_equal_approx(scene.hands[i].transform):return fail("wrist")
		var skin:MeshInstance3D=wrist.get_node("Skin")
		var before:Array=scene.hands[i].skin.mesh.surface_get_arrays(0)
		var after:=skin.mesh.surface_get_arrays(0)
		for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,
				Mesh.ARRAY_COLOR,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1]:
			if before[k]!=after[k]:return fail("chart "+str(k))
		var mat:ShaderMaterial=skin.mesh.surface_get_material(0)
		if not mat.get_shader_parameter("palm") or not mat.get_shader_parameter("cloth_or_skin"):return fail("textures")
		if mat.get_shader_parameter("primary")!=(i==1):return fail("primary "+str(mat.get_shader_parameter("primary")))
		if mat.get_shader_parameter("web_finish")!=(i==1):return fail("web finish")
		if mat.get_shader_parameter("knuckle_finish")!=(i==1):return fail("knuckle finish")
		var parameter:Variant=mat.get_shader_parameter("fitted_frame")
		if not (parameter is Projection or parameter is Transform3D):return fail("missing shader coordinates")
		var frame:Transform3D=Transform3D(parameter) if parameter is Projection else parameter
		if not frame.is_equal_approx(wrist.transform):
			var drift:=0.
			for p:Vector3 in after[Mesh.ARRAY_VERTEX]:
				drift=maxf(drift,(frame*p).distance_to(wrist.transform*p)*1000.)
			print("VORAN shader coordinates ",frame," wrist ",wrist.transform," worst_mm=",drift)
			if drift>.00005:return fail("frame")
	return true

func reopen(scene) -> Node3D:
	for arg:String in scene.args:
		if arg.begins_with("--scene="):return verify(scene,arg.trim_prefix("--scene="))
	var top:=build(scene)
	var baked:=PackedScene.new()
	var ok:=own(top,top) and matches(scene,top) and baked.pack(top)==OK
	top.free()
	if not ok:
		print("VORAN scene check failed before packing")
		return null
	var trial:=baked.instantiate() as Node3D
	ok=matches(scene,trial)
	trial.free()
	if not ok:return null
	var path:String=scene.output.path_join(FILE)
	if ResourceSaver.save(baked,path,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)!=OK:return null
	return verify(scene,path)

func verify(scene,path:String) -> Node3D:
	var dependencies:=ResourceLoader.get_dependencies(path)
	if not dependencies.is_empty():
		print("VORAN external resources ",dependencies)
		return null
	var data:=ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if not data:return null
	var restored:=data.instantiate() as Node3D
	if not matches(scene,restored):
		print("VORAN serialized scene mismatch")
		restored.free()
		return null
	print("VORAN reopened ",FILE," geometry, materials, 77 curves and lens verified, no external dependencies")
	return restored
