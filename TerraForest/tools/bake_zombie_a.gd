# SPDX-License-Identifier: 0BSD
# Package Zombie A's original Humanoid57 and yard movement for world use.
extends SceneTree

const Zombie=preload("res://addons/characters/runtime/zombie.gd")
const Source=preload("res://addons/addon_character_calibration/infected/infected_a.gd")
const PATH:="res://addons/characters/runtime/assets/ZombieA.res"
const Moves=preload("res://tools/zombie_a_motion.gd")
var meshes:={}
var materials:={}
var textures:={}
var head:int
var total:=0
var triangles:=0

var fingerprint:=""

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var output:=""
	for arg in args:
		if arg.begins_with("--zombie-a-input="):fingerprint=arg.trim_prefix("--zombie-a-input=")
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
	if not "--temporary" in args or not "--bake" in args or output.is_empty() or fingerprint.length()!=64:
		quit(2)
		return
	run.call_deferred()

func run()->void:
	if FileAccess.file_exists(PATH):
		var existing:=load(PATH) as MeshLibrary
		if existing and existing.get_meta("inputs_sha256","")==fingerprint:
			print("ZOMBIE_A PASS current ",fingerprint)
			quit()
			return
	if not bake():
		quit(1)
		return
	print("ZOMBIE_A PASS built ",fingerprint)
	quit()

# Save independent textures and shaders. The optional player addon may be removed.
func texture(tex:Texture2D)->Texture2D:
	if tex==null:return null
	if not textures.has(tex):
		var img:=tex.get_image()
		if img.is_compressed():img.decompress()
		if img.get_width()>1024 or img.get_height()>1024:img.resize(mini(1024,img.get_width()),mini(1024,img.get_height()),Image.INTERPOLATE_LANCZOS)
		img.generate_mipmaps()
		textures[tex]=ImageTexture.create_from_image(img)
	return textures[tex]

func material(src:Material,eye:bool)->Material:
	if materials.has(src):return materials[src]
	var copy:Material=src.duplicate()
	if copy is StandardMaterial3D:
		copy.albedo_texture=texture(src.albedo_texture)
	elif copy is ShaderMaterial:
		var sh:=Shader.new()
		sh.code=src.shader.code
		if eye:
			sh.code=sh.code.replace("globe = VERTEX * 1000.;","globe = CUSTOM0.xyz * 1000.;").replace("NORMAL = normalize(VERTEX);","")
		copy.shader=sh
		for u:Dictionary in src.shader.get_shader_uniform_list():
			var value:Variant=src.get_shader_parameter(u.name)
			if value is Texture2D:value=texture(value)
			if value!=null:copy.set_shader_parameter(u.name,value)
	materials[src]=copy
	return copy

func region(name:String,p:Vector3)->String:
	var side:="_l" if p.x<0 else "_r"
	if name.begins_with("Head"):return "head" if p.y>1.55 else "torso"
	if name in ["EyeL","EyeR","Cap"]:return "head"
	if name.begins_with("Boot"):return "foot"+side if p.y<.14 else "shin"+side
	if name.begins_with("Pelvis") and p.y<.85:return ("thigh" if p.y>.511 else "shin")+side
	if name.begins_with("Hand") or name.begins_with("UpperArm"):
		var x:=absf(p.x)
		if x>.746:return "hand"+side
		if x>.495:return "forearm"+side
		if x>.232:return "upper_arm"+side
	return "torso"

func surface(name:String,src:Array,mat:Material,attached:Transform3D=Transform3D.IDENTITY)->void:
	var rigid:=name in ["Cap","EyeL","EyeR"]
	var eyes:=name.begins_with("Eye")
	var p:PackedVector3Array=src[Mesh.ARRAY_VERTEX]
	var norms:PackedVector3Array=src[Mesh.ARRAY_NORMAL]
	var idx:PackedInt32Array=src[Mesh.ARRAY_INDEX]
	if rigid:
		var bones:=PackedInt32Array()
		var weights:=PackedFloat32Array()
		var custom:=PackedFloat32Array()
		bones.resize(4*p.size())
		weights.resize(bones.size())
		if eyes:custom.resize(bones.size())
		for i in p.size():
			bones[4*i]=head
			weights[4*i]=1.
			if eyes:
				for j in 3:custom[4*i+j]=p[i][j]
			p[i]=attached*p[i]
			norms[i]=(attached.basis*norms[i]).normalized()
		src[Mesh.ARRAY_VERTEX]=p
		src[Mesh.ARRAY_NORMAL]=norms
		src[Mesh.ARRAY_BONES]=bones
		src[Mesh.ARRAY_WEIGHTS]=weights
		src[Mesh.ARRAY_TANGENT]=null
		if eyes:src[Mesh.ARRAY_CUSTOM0]=custom
	var groups:={}
	for j in range(0,idx.size(),3):
		var key:=region(name,(p[idx[j]]+p[idx[j+1]]+p[idx[j+2]])/3.)
		if not groups.has(key):groups[key]=[]
		groups[key].append_array([idx[j],idx[j+1],idx[j+2]])
	for key:String in groups:
		var mesh:ArrayMesh=meshes[key]
		var out:=src.duplicate()
		var remap:={}
		var stream:=PackedInt32Array()
		for id:int in groups[key]:
			if not remap.has(id):remap[id]=remap.size()
			stream.append(remap[id])
		for channel in Mesh.ARRAY_INDEX:
			if src[channel]==null:continue
			var stride:int=src[channel].size()/p.size()
			var data:Variant=src[channel].duplicate()
			data.resize(stride*remap.size())
			var offset:=0
			for i:int in remap:
				for axis in stride:
					data[offset]=src[channel][stride*i+axis]
					offset+=1
			out[channel]=data
		out[Mesh.ARRAY_INDEX]=stream
		var flags:=(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) if src[Mesh.ARRAY_CUSTOM0]!=null else 0
		var count:=mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out,[],{},flags)
		mesh.surface_set_name(count,name)
		mesh.surface_set_material(count,material(mat,eyes))
		total+=remap.size()
		triangles+=stream.size()/3

func bake()->bool:
	var author:=Source.new()
	if not author.build():return false
	var actor:=author.instantiate_actor()
	author.free()
	if not actor:return false
	head=actor.find_bone("Head")
	for part:String in Zombie.PARTS:meshes[part]=ArrayMesh.new()
	var body:MeshInstance3D=actor.get_node("Skin")
	for i in body.mesh.get_surface_count():
		surface(body.mesh.surface_get_name(i),body.mesh.surface_get_arrays(i),body.get_active_material(i))
	for child:MeshInstance3D in actor.get_node("Eyes").get_children():
		var placement:=actor.get_bone_global_rest(head)*child.transform
		surface(child.name,child.mesh.surface_get_arrays(0),child.get_active_material(0),placement)
	var library:=MeshLibrary.new()
	# IK reads global bone poses after each local edit. Godot only updates
	# these caches reliably on an attached skeleton, just like the yard.
	root.add_child(actor)
	var sampled:=Moves.new().build(actor,library,meshes)
	actor.free()
	if not sampled:return false
	for part:String in meshes:
		var mesh:ArrayMesh=meshes[part]
		if mesh.get_surface_count()==0:
			push_error("Empty Zombie A part "+part)
			return false
		var id:=library.get_last_unused_item_id()
		library.create_item(id)
		library.set_item_name(id,part)
		library.set_item_mesh(id,mesh)
		print("REGION ",part," ",mesh.get_surface_count()," ",mesh.get_aabb())
	library.set_meta("rig",String(Moves.Rig.Profile.PROFILE))
	library.set_meta("inputs_sha256",fingerprint)
	library.set_meta("triangles",triangles)
	library.set_meta("vertices",total)
	print("ZOMBIE_A bake ",total," vertices ",triangles," triangles")
	return ResourceSaver.save(library,PATH,ResourceSaver.FLAG_COMPRESS)==OK
