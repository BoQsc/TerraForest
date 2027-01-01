# SPDX-License-Identifier: 0BSD
@tool
extends RefCounted
const Bake=preload("res://addons/structures/render_bake.gd")
const Renderer=preload("res://addons/structures/pack_render_mesh.gd")
var sources:Array[Mesh]=[]
var state:Dictionary={}
var data:Dictionary={}
var cursor:=0
var error:=""
var reused:=false
var revision:=0
var locked:=false
var pending_path:=""
const LOCK=Bake.ROOT+"/.compiler_lock"
func _notification(what:int)->void:
	# RefCounted is already at zero here; avoid dispatching another instance
	# method while its script binding is being destroyed.
	if what==NOTIFICATION_PREDELETE and locked:
		if pending_path==Bake.ROOT+"/pending_%d.res"%OS.get_process_id() and FileAccess.file_exists(pending_path) and not FileAccess.file_exists(pending_path+".retain"):DirAccess.remove_absolute(pending_path)
		DirAccess.remove_absolute(LOCK+"/pid");DirAccess.remove_absolute(LOCK);locked=false
func release()->void:
	if locked:
		DirAccess.remove_absolute(LOCK+"/pid");DirAccess.remove_absolute(LOCK);locked=false
func acquire()->bool:
	DirAccess.make_dir_recursive_absolute(Bake.ROOT)
	if DirAccess.dir_exists_absolute(LOCK):
		var pid:=FileAccess.get_file_as_string(LOCK+"/pid") if FileAccess.file_exists(LOCK+"/pid") else ""
		if pid.is_valid_int() and not OS.is_process_running(int(pid)):
			DirAccess.remove_absolute(LOCK+"/pid");DirAccess.remove_absolute(LOCK)
	if DirAccess.make_dir_absolute(LOCK)!=OK:error="Another render bake owns the compiler lock";return false
	locked=true
	var file:=FileAccess.open(LOCK+"/pid",FileAccess.WRITE)
	if file==null:release();error="Could not record render compiler ownership";return false
	file.store_string(str(OS.get_process_id()));file.close();return true

func begin()->bool:
	var packs=load("res://addons/structures/pack_registry.gd")
	if not packs.discover():error="Invalid object pack catalog";return false
	var paths:PackedStringArray=[]
	for row:Dictionary in packs.objects.values():paths.append(row.directory+"/models/"+row.id+".tres")
	state=Bake.snapshot(paths)
	if Bake.current(state,Bake.receipt()):reused=true;return true
	if not acquire():return false
	if "missing" in state.inputs.values():error="Missing render-bake input";return false
	for path:String in paths:
		# Load each mesh privately. The dedicated compiler process can reuse
		# external dependencies so one atlas stays one texture in the saved graph.
		var mesh:Mesh=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
		if mesh==null:error="Invalid mesh: "+path;return false
		sources.append(mesh)
	data={"schema":Bake.SCHEMA,"paths":paths,"input_key":Bake.key_for(state),"meshes":[],"image_sets":[],"bindings":[]}
	Renderer.capture_images=true
	Renderer.configure(sources,false)
	revision=Renderer.revision
	return true

func advance()->bool:
	var deadline:=Time.get_ticks_usec()+8000
	while cursor<sources.size():
		data.meshes.append(Renderer.prepare(sources[cursor]));cursor+=1
		if Time.get_ticks_usec()>=deadline:break
	return cursor==sources.size()

func publish()->bool:
	if reused:return true
	if not error.is_empty() or cursor!=sources.size() or revision!=Renderer.revision or state!=Bake.snapshot(data.paths):error="Inputs changed during render bake; retry";return false
	# Persist CPU images, never GPU readback of a Texture2DArray. Headless baking
	# and source-free runtime loading use the same bytes and material bindings.
	var materials:Dictionary={};var textures:Dictionary={}
	for mesh:Mesh in data.meshes:
		for i in mesh.get_surface_count():
			var material:=mesh.surface_get_material(i)
			if not material is ShaderMaterial or not Renderer.shaders.values().has(material.shader) or materials.has(material):continue
			var texture:Texture2DArray=material.get_shader_parameter("surfaces")
			if not Renderer.texture_images.has(texture):error="Missing CPU texture images";return false
			if not textures.has(texture):textures[texture]=data.image_sets.size();data.image_sets.append(Renderer.texture_images[texture])
			materials[material]=textures[texture]
	for material:ShaderMaterial in materials:
		data.bindings.append({"material":material,"images":materials[material]})
		material.set_shader_parameter("surfaces",null)
	Renderer.capture_images=false
	DirAccess.make_dir_recursive_absolute(Bake.ROOT)
	var temporary:=Bake.ROOT+"/pending_%d.res"%OS.get_process_id()
	pending_path=temporary
	var container:=Resource.new();container.set_meta("render_bake",data)
	# Duplicate the complete resource graph before ordinary serialization. This
	# gives unchanged source meshes internal identities without the engine's
	# FLAG_BUNDLE_RESOURCES external-index remapping path.
	container=container.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	if ResourceSaver.save(container,temporary,ResourceSaver.FLAG_COMPRESS)!=OK:error="Could not serialize render bake";return false
	var file:=FileAccess.open(temporary,FileAccess.READ)
	if file==null or file.get_length()>Bake.MAX_BYTES:error="Render bake exceeded 32 MiB";DirAccess.remove_absolute(temporary);return false
	file.close()
	var resource:Resource=ResourceLoader.load(temporary,"",ResourceLoader.CACHE_MODE_IGNORE)
	var verified:Dictionary=resource.get_meta("render_bake",{}) if resource!=null else {}
	if verified.get("input_key")!=data.input_key or verified.get("meshes",[]).size()!=data.paths.size() or not Bake.restore_textures(verified):error="Render bake roundtrip failed";DirAccess.remove_absolute(temporary);return false
	for index in data.meshes.size():
		if verified.meshes[index]==null or verified.meshes[index].get_surface_count()!=data.meshes[index].get_surface_count():error="Render bake lost mesh surfaces";DirAccess.remove_absolute(temporary);return false
	var digest:=FileAccess.get_sha256(temporary)
	var target:=Bake.ROOT+"/objects_"+digest+".res"
	if FileAccess.file_exists(target) and FileAccess.get_sha256(target)==digest:DirAccess.remove_absolute(temporary)
	elif DirAccess.rename_absolute(temporary,target)!=OK:error="Render bake publication failed";return false
	var previous:=Bake.receipt()
	var libraries:Dictionary={}
	for path:String in Bake.LIBRARIES:libraries[path]=FileAccess.get_sha256(path)
	var row:Dictionary={"schema":Bake.SCHEMA,"key":data.input_key,"engine":state.engine,"paths":data.paths,"inputs":state.inputs,"libraries":libraries,"artifact":target,"sha256":digest,"previous":{"artifact":previous.get("artifact",""),"sha256":previous.get("sha256","")},"provenance":"Derived from the listed CC0-1.0 TerraForest pack sources using the existing native merge and Godot LOD compiler. Original source notices remain authoritative; editable sources are retained."}
	var output:=FileAccess.open(Bake.RECEIPT+".pending",FileAccess.WRITE)
	if output==null:error="Could not write render bake receipt";return false
	output.store_string(JSON.stringify(row,"  ",true)+"\n");output.close()
	if DirAccess.rename_absolute(Bake.RECEIPT+".pending",Bake.RECEIPT)!=OK:error="Could not publish render bake receipt";return false
	# Keep current and previous artifacts; retire only a receipt-owned, verified
	# older regenerable artifact under this dedicated directory, never world data.
	var old:Dictionary=previous.get("previous",{})
	if old.get("artifact","") not in [target,previous.get("artifact","")] and Bake.artifact_valid(old) and not FileAccess.file_exists(str(old.artifact)+".retain"):DirAccess.remove_absolute(old.artifact)
	for source:Mesh in sources:Renderer.dirty_sources.erase(source.get_instance_id())
	release()
	return true
