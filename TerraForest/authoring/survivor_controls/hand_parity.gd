# SPDX-License-Identifier: 0BSD
# Compare the lab and the extracted resource after an on-disk round trip.
extends SceneTree
const Bake=preload("hand_bake.gd")
const LAB="../../addons/addon_character_calibration/anatomy/"
const Body=preload("../../addons/addon_character_calibration/mannequin.gd")
const Hands=preload(LAB+"survivor_hands.gd")
const Standard=preload(LAB+"hand_standard.gd")
const Item=preload(LAB+"palm_item.gd")
const Straight=preload(LAB+"right_straight.gd")
var body:=Body.new()
var checks:=0
var failures:=0
var stage:=""
var source:=Bake.Reader.CURRENT
const REFERENCE:="res://.build/survivor_hand_release/hands.res"
const LIBRARY:="res://.build/survivor_hand_release/hands-4f8097f2.res"
const STAGED:="res://.build/survivor_hand_release/survivor.glb"
var results:FileAccess
var live:Hands
var loaded:MeshLibrary
var count:=0
var morphs:=0
var largest_normal:=0.

func _initialize()->void:
	call_deferred("run")

func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		if failures<18:print("FAIL ",what)
		failures+=1

func from_runtime()->Dictionary:
	live=Hands.new(body)
	var result:={"RelaxedL":live.rest.left,"RelaxedR":live.rest.right,
		"PowerGripL":live.shaft_guide(),"PowerGripR":live.hatchet.grip_mesh(live.current,null),
		"SlideL":live.sliding_grip().left,"SlideR":live.sliding_grip().right}
	for label in ["Fist","Point","Support","Pinch","Cradle","LeftPoint"]:
		var left:bool=label not in ["Fist","Point"]
		var kind:int=Straight.Shape.SUPPORT if label=="Cradle" else Straight.Shape.POINT if label=="LeftPoint" else Straight.Shape[label.to_upper()]
		result[label]=Straight.make_gesture(live.rest.left if left else live.rest.right,live._layout.vertex_count,kind,label=="Cradle")
	# Changing the order of previewed items must not mutate a finished grip.
	# The old builder uses a shallow copy of the reflected colour channel.
	var repeated:=Straight.make_gesture(live.rest.left,live._layout.vertex_count,Straight.Shape.PINCH)
	if result.Pinch.surface_get_arrays(0)[Mesh.ARRAY_COLOR]!=repeated.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		print("REVIEW legacy pinch weights changed after cradle")
	var standard:=live.right_hand()
	for form in Standard.Form:
		var id:int=Standard.Form[form]
		if id in [Standard.Form.EMPTY,Standard.Form.AXE]:continue
		var item:int=218 if id==Standard.Form.WIDE else Standard.FAMILY_CONTACT[id]
		result[form.capitalize().replace(" ","")]=standard.posed(id,item)
	# Ten contact IDs are already represented by the named forms above.
	# Treating them as extra supplies invents fallback bag poses for the
	# manual and other non-stock items, and times unequal work.
	for item in Standard.CONTACT:
		if item in Standard.FAMILY_CONTACT:continue
		var form:int=Standard.Form.STEM if item in Item.STEMS else Item.STOCK.get(item,Item.BAG)[0]
		result["Supply"+str(item)]=standard.posed(form,item)
	return result

func reference_library()->MeshLibrary:
	var ref:=ResourceLoader.load(REFERENCE,"MeshLibrary",ResourceLoader.CACHE_MODE_IGNORE) as MeshLibrary
	if not ref or ref.get_meta("source_sha256")!=FileAccess.get_sha256(Bake.Reader.CURRENT):
		print("FAIL reference extraction is stale")
		return null
	return ref

func from_disk()->Dictionary:
	loaded=ResourceLoader.load(stage,"MeshLibrary",ResourceLoader.CACHE_MODE_IGNORE) as MeshLibrary
	if not loaded:return {}
	return surfaces(loaded)

func surfaces(lib:MeshLibrary)->Dictionary:
	var result:={}
	var texture:Texture2D=body.open_right_hand().surface_get_material(0).get_shader_parameter("cloth_or_skin")
	for i in lib.get_item_list():
		var mesh:=lib.get_item_mesh(i)
		var mat:=mesh.surface_get_material(0) as ShaderMaterial
		if not mat:return {}
		if mat.get_shader_parameter("cloth_or_skin")==null:mat.set_shader_parameter("cloth_or_skin",texture)
		result[lib.get_item_name(i)]=mesh
	return result

func compare(a:Array,b:Array,label:String)->void:
	var worst:=0.
	var before:=failures
	for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_INDEX,Mesh.ARRAY_COLOR]:
		expect(a[slot]==b[slot],"%s slot %d"%[label,slot])
	var p:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var q:PackedVector3Array=b[Mesh.ARRAY_NORMAL]
	expect(p.size()==q.size(),label+" normals")
	for i in mini(p.size(),q.size()):worst=maxf(worst,p[i].distance_to(q[i]))
	# Godot packs normals into two 16-bit components on mesh creation.
	expect(worst<=.00025,label+" normal "+str(worst))
	largest_normal=maxf(largest_normal,worst)
	count+=p.size()
	results.store_csv_line(PackedStringArray([label,p.size(),worst,failures-before]))

func verify_mesh(label:String,old:Mesh,candidate:Mesh)->void:
	compare(old.surface_get_arrays(0),candidate.surface_get_arrays(0),label)
	expect(old.get_blend_shape_count()==candidate.get_blend_shape_count(),label+" morph count")
	for i in mini(old.get_blend_shape_count(),candidate.get_blend_shape_count()):
		morphs+=1
		expect(old.get_blend_shape_name(i)==candidate.get_blend_shape_name(i),label+" morph name")
		expect(old.blend_shape_mode==candidate.blend_shape_mode,label+" morph mode")
		compare(old.surface_get_blend_shape_arrays(0)[i],candidate.surface_get_blend_shape_arrays(0)[i],label+" morph")
	var a:=old.surface_get_material(0) as ShaderMaterial
	var b:=candidate.surface_get_material(0) as ShaderMaterial
	expect(a.shader.code==b.shader.code,label+" shader")
	expect(a.get_shader_parameter("free_fingers")==b.get_shader_parameter("free_fingers"),label+" finger weights")
	expect(a.get_shader_parameter("cloth_or_skin")==b.get_shader_parameter("cloth_or_skin"),label+" skin")
	expect(b.get_shader_parameter("palm")!=null,label+" palm")

func pixels(mesh:Mesh)->Image:
	var tex:Texture2D=mesh.surface_get_material(0).get_shader_parameter("palm")
	var img:=tex.get_image()
	if img.is_compressed():img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	return img

func run()->void:
	var args:=OS.get_cmdline_user_args()
	var directory:=""
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):directory=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--hand-stage="):stage=arg.trim_prefix("--hand-stage=")
		if arg.begins_with("--hand-glb="):source=arg.trim_prefix("--hand-glb=")
	var candidate:="--cache" in args and source==STAGED and stage==LIBRARY
	var baseline_only:="--bake" in args and source==Bake.Reader.CURRENT and stage.begins_with("res://.build/survivor_hands/")
	if directory.is_empty() or not "--temporary" in args or not (candidate or baseline_only) or stage.contains(".."):
		quit(2)
		return
	var library:=load(Body.CURRENT) as MeshLibrary
	for i in library.get_item_list():
		if library.get_item_name(i)=="HandR":body._survivor.HandR=library.get_item_mesh(i)
	var now:=Time.get_ticks_usec()
	if not FileAccess.file_exists(stage):
		var baked:=Bake.new().build(source)
		if not baked or ResourceSaver.save(baked,stage,ResourceSaver.FLAG_COMPRESS)!=OK:
			print("FAIL saving hand resource")
			quit(1)
			return
	print("ITEM offline us ",Time.get_ticks_usec()-now)
	results=FileAccess.open(directory.path_join("surface.csv"),FileAccess.WRITE)
	results.store_csv_line(["surface","vertices","max_normal_difference","mismatches"])
	var baseline:={}
	var ready:={}
	for run_id in 4:
		if run_id<2:
			baseline.clear()
			live=null
		else:
			ready.clear()
			loaded=null
		var start:=Time.get_ticks_usec()
		var memory:=OS.get_static_memory_usage()
		if run_id<2:baseline=from_runtime()
		else:ready=from_disk()
		print("COST ",run_id," us ",Time.get_ticks_usec()-start," retained ",OS.get_static_memory_usage()-memory," peak ",OS.get_static_memory_peak_usage())
	if not loaded or ready.is_empty():
		print("FAIL resource reload")
		quit(1)
		return
	expect(loaded.get_meta("source_sha256")==FileAccess.get_sha256(source),"current GLB")
	# Compare the two direct extractions with their corresponding GLBs.
	# The live lab keeps its own unmodified baseline below. Both saved
	# surfaces must retain its topology, poses and inventory bindings.
	var authored:=baseline
	if candidate:
		var library_before:=reference_library()
		if not library_before:
			quit(1)
			return
		var previous:=surfaces(library_before)
		var saved:=surfaces(Bake.new().build(Bake.Reader.CURRENT))
		expect(saved.size()==baseline.size() and baseline.has_all(saved.keys()),"previous source coverage")
		expect(previous.size()==saved.size() and previous.has_all(saved.keys()),"previous extraction coverage")
		for label in saved:
			if previous.has(label):verify_mesh(label,previous[label],saved[label])
		var clean:=Bake.new().build(source)
		authored=surfaces(clean)
		expect(ready.size()==authored.size() and ready.size()==38,"extraction coverage")
		for key in ["items","slots"]:
			expect(loaded.get_meta(key)==clean.get_meta(key) and loaded.get_meta(key)==library_before.get_meta(key),key)
		for label in baseline:
			if not ready.has(label):
				expect(false,"missing live binding "+label)
				continue
			var a:Array=baseline[label].surface_get_arrays(0)
			var b:Array=ready[label].surface_get_arrays(0)
			expect(a[Mesh.ARRAY_VERTEX].size()==b[Mesh.ARRAY_VERTEX].size(),label+" live vertex count")
			expect(a[Mesh.ARRAY_INDEX]==b[Mesh.ARRAY_INDEX],label+" live triangles")
			expect(a[Mesh.ARRAY_COLOR]==b[Mesh.ARRAY_COLOR],label+" live weights")
			expect(baseline[label].get_blend_shape_count()==ready[label].get_blend_shape_count(),label+" live endpoints")
	var slots:Dictionary=loaded.get_meta("slots")
	var items:Dictionary=loaded.get_meta("items")
	var pinch:PackedColorArray=ready.Pinch.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	for label in ["Cradle","LeftPoint","Support","Pinch"]:
		expect(loaded.get_item_mesh(slots[label])==ready[label],"same gesture resource")
	expect(ready.Pinch.surface_get_arrays(0)[Mesh.ARRAY_COLOR]==pinch,"stable pinch weights")
	for name in ready:
		expect(authored.has(name) and loaded.get_item_mesh(slots[name])==ready[name],"missing "+name)
		if authored.has(name):verify_mesh(name,authored[name],ready[name])
	var known:=Standard.CONTACT.keys()+Standard.SAME_CONTACT.keys()+[218]
	expect(items.size()==known.size() and items.has_all(known),"complete inventory and aliases")
	for id in items:
		var n:int=Standard.SAME_CONTACT.get(id,id)
		var form:int=Standard.FAMILY_CONTACT.find(n)
		if n==218:form=Standard.Form.WIDE
		if form<0:form=Standard.Form.STEM if n in Item.STEMS else Item.STOCK.get(n,Item.BAG)[0]
		var mesh:=live.right_hand().posed(form,n)
		var name:=loaded.get_item_name(items[id])
		var target:=loaded.get_item_mesh(items[id])
		expect(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==baseline[name].surface_get_arrays(0)[Mesh.ARRAY_VERTEX],"live item %d %s"%[id,name])
		expect(target.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==authored[name].surface_get_arrays(0)[Mesh.ARRAY_VERTEX],"item %d %s"%[id,name])
	expect(pixels(baseline.SlideR).get_data()==pixels(ready.SlideR).get_data(),"palm pixels")
	results.close()
	print("ITEM surfaces ",ready.size()," endpoints ",morphs," vertices ",count," supplies ",items.size()," worst normal ",largest_normal)
	print("CONTROL ",checks," checks, ",failures," failures")
	body.free()
	if failures==0:print("CONTROL PASS")
	quit(1 if failures else 0)
