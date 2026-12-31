# SPDX-License-Identifier: 0BSD
extends SceneTree
# Cold process A/B probe. No calls to the world browser, slot store or autosave.
const Structures=preload("res://addons/structures/structures_world.gd")
var out:=""
var failures:=0
func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->bool:
	if not ok:
		failures+=1
		print("FAIL ",label)
	return ok

func storage()->Node3D:
	var store:=Structures.new()
	store.collision_only=true
	root.add_child(store)
	check(store.prepare(),"prepare")
	check(store.register_model("architecture/wooden_door/v1",BoxMesh.new())!=null,"legacy door")
	return store

func generate(store:Node3D)->PackedInt32Array:
	var records:=PackedInt32Array()
	for shape in range(1,37):
		for turn in (4 if shape<=8 else 24):
			for material in 4:
				for style in range(-1,15):
					var word:int=store.blocks.encode_block(shape,turn,material,style)
					var read:Dictionary=store.blocks.decode_block(word)
					if not check(word>0 and read.get("shape")==shape and read.rotation==turn and read.material==material and read.appearance==style,"decode"):
						return PackedInt32Array()
					var index:=records.size()>>2
					records.append(index%64)
					records.append(index>>12)
					records.append((index>>6)%64)
					records.append(word)
	return records

func run()->void:
	var prior:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):out=arg.get_slice("=",1)
		if arg.begins_with("--legacy="):prior=arg.get_slice("=",1)
	if out.is_empty() or not OS.get_cmdline_user_args().has("--temporary"):
		quit(2)
		return
	var current_path:=get_script().resource_path as String
	if not current_path.begins_with("res://") and not FileAccess.file_exists(current_path+".uid"):
		FileAccess.open(current_path+".uid",FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	var store:=storage()
	check(store.seal(),"seal")
	var t:=Time.get_ticks_usec()
	var records:=generate(store)
	var result:={"codec_us":Time.get_ticks_usec()-t,"count":records.size()/4,"commit_us":[],"encode_us":[],"restore_us":[]}
	if not check(records.size()==45056*4,"word count"):
		quit(1)
		return
	var other:=storage()
	check(other.seal(),"reader")
	var blocks:PackedByteArray
	var empty:PackedByteArray=store.blocks.capture_snapshot()
	for i in 12:
		check(store.blocks.restore_snapshot(empty),"reset")
		t=Time.get_ticks_usec()
		var accepted:bool=store.blocks.set_cells(records)
		result.commit_us.append(Time.get_ticks_usec()-t)
		check(accepted,"write 45056")
		t=Time.get_ticks_usec()
		blocks=store.blocks.capture_snapshot()
		result.encode_us.append(Time.get_ticks_usec()-t)
		t=Time.get_ticks_usec()
		var restored:bool=other.blocks.restore_snapshot(blocks)
		result.restore_us.append(Time.get_ticks_usec()-t)
		check(restored and other.blocks.capture_snapshot()==blocks,"exact replay")
	verify_legacy(store,blocks,prior,result)
	if current_path.begins_with("res://"):
		for path in ["world_runtime/generate_world_task.gd","world_runtime/world_services.gd",
				"world_runtime/world_generation_plan.gd","house_lights/catalog.gd","structures/shape_catalog.gd"]:
			var source:Script=load("res://addons/"+path)
			check(source!=null and source.can_instantiate(),"ordinary project loads "+path)
		var catalog:Script=load("res://addons/structures/shape_catalog.gd")
		check(catalog.NAMES.size()==36,"no trial palette in normal play")
	print("LEGACY ",JSON.stringify(result))
	other.free()
	store.free()
	result["peak"]=OS.get_static_memory_peak_usage()
	result["objects"]=Performance.get_monitor(Performance.OBJECT_COUNT)
	FileAccess.open(out.path_join("results.json"),FileAccess.WRITE).store_string(JSON.stringify(result))
	if not failures:print("HOLLOW YEW PASS legacy")
	quit(int(failures!=0))

func verify_legacy(store:Node3D,blocks:PackedByteArray,prior:String,result:Dictionary)->void:
	var packed:PackedByteArray=store.capture_snapshot()
	if not check(packed.size()>0 and packed.size()<360*1024 and blocks.decode_u32(4)==4,"ordinary archive format"):
		return
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(packed)
	result["sha256"]=hash.finish().hex_encode()
	if prior.is_empty():
		FileAccess.open(out.path_join("legacy.bin"),FileAccess.WRITE).store_buffer(packed)
		return
	var data:=FileAccess.get_file_as_bytes(out.get_base_dir().path_join(prior).path_join("legacy.bin"))
	check(packed==data,"byte match against installed writer")
	var site:Script=load("res://addons/addon_places/next/hollow_yew/site.gd")
	var reader:=storage()
	check(site.register(reader,site.read_models(site.PATH+"props.res")) and reader.seal(),"expanded registry")
	check(reader.restore_snapshot(data) and reader.capture_snapshot()==data and reader.blocks.capture_snapshot()==blocks,"existing archive with new reader")
	for key in site.KEYS:
		check(reader.model("hollow_yew/"+key+"/v1").get_ids().is_empty(),"no new instances in legacy world")
	var invalid:=blocks.duplicate()
	invalid.encode_u32(4,5)
	check(not reader.blocks.restore_snapshot(invalid) and reader.blocks.capture_snapshot()==blocks,"no experimental version admitted")
	reader.free()
