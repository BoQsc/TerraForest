# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
var checks:=0
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1
	print("PASS " if value else "FAIL ",label)
func _initialize()->void:
	var recipe:RefCounted=ClassDB.instantiate("NativeWorldRecipe")
	if not recipe.has_method("compile_biome_field"):
		check(false,"native biome compilation is available from its actual binding");quit(1);return
	var old:RefCounted=ClassDB.instantiate("NativeVegetationScatter");var custom:RefCounted=ClassDB.instantiate("NativeVegetationScatter")
	var equivalent:PackedByteArray=recipe.compile_biome_field(PackedFloat64Array([230,65,.46,4]))
	check(equivalent.size()==40 and custom.configure_biome_field(equivalent),"bounded authoring values compile once into immutable per-world native field parameters")
	var parity:=true;var previous:=0
	for z in range(0,32,4):
		for x in range(0,32,4):
			var a:Dictionary=old.candidates(Vector2i(x,z),1703,.82,true,1);var b:Dictionary=custom.candidates(Vector2i(x,z),1703,.82,true,1)
			for key:String in ["points","ids","rotations","scales"]:parity=parity and a[key].to_byte_array()==b[key].to_byte_array()
			previous+=a.ids.size()
	check(parity,"equivalent compiled profile preserves every native candidate ID/point/rotation/scale byte")
	var snapshot:Dictionary=custom.candidates(Vector2i(12,20),1703,.82,true,1);var bad:=equivalent.duplicate();bad.encode_double(24,NAN)
	check(not custom.configure_biome_field(bad) and custom.candidates(Vector2i(12,20),1703,.82,true,1)==snapshot,"invalid compiled parameters refuse atomically before replacing a working native field")
	var independent:=equivalent.duplicate();custom.configure_biome_field(independent);independent.encode_double(24,1)
	check(custom.candidates(Vector2i(12,20),1703,.82,true,1)==snapshot,"later caller buffer edits cannot mutate prepared field state")
	var sparse:PackedByteArray=recipe.compile_biome_field(PackedFloat64Array([310,47,.88,5]));custom.configure_biome_field(sparse);var selected:=0
	for z in range(0,32,4):
		for x in range(0,32,4):selected+=custom.candidates(Vector2i(x,z),1703,.82,true,1).ids.size()
	check(selected<previous,"new parameters change actual native biome candidate decisions without a new numeric kind")
	for values:PackedFloat64Array in [PackedFloat64Array([0,65,.4,4]),PackedFloat64Array([230,INF,.4,4]),PackedFloat64Array([230,65,2,4]),PackedFloat64Array([230,65,.4,-1]),PackedFloat64Array([230,65,.4])]:
		check(recipe.compile_biome_field(values).is_empty(),"invalid authoring field parameters refuse before native compilation")
	check(custom.configure_biome_field(PackedByteArray()) and custom.candidates(Vector2i(12,20),1703,.82,true,1)==old.candidates(Vector2i(12,20),1703,.82,true,1),"clearing an override restores the original built-in native profile")
	var options:Dictionary=preload("res://addons/world_runtime/world_recipe.gd").INHABITED_ISLAND.duplicate();var original:PackedByteArray=recipe.encode(options)
	options.biome_id="example.sparse_content.biome.v1";options.biome_field=sparse
	var bytes:PackedByteArray=recipe.encode(options)
	check(not bytes.is_empty() and bytes.decode_u32(4)==10 and bytes.size()<=196 and recipe.decode(bytes)==options,"namespaced profile and compiled field roundtrip in one bounded versioned native recipe")
	check(recipe.restore_snapshot(bytes) and recipe.capture_snapshot()==bytes,"native recipe saves compiled biome identity/data independently of an installed addon definition")
	var invalid_options:Dictionary=options.duplicate();invalid_options.biome_id="../escape"
	check(recipe.encode(invalid_options).is_empty(),"recipe rejects invalid namespaced profile identity")
	var corrupt:=bytes.duplicate();corrupt.encode_u32(8,0xffffffff)
	check(not recipe.restore_snapshot(corrupt) and recipe.capture_snapshot()==bytes,"corrupt extension length refuses without changing the saved recipe")
	check(recipe.decode(original)==preload("res://addons/world_runtime/world_recipe.gd").INHABITED_ISLAND and recipe.encode(recipe.decode(original))==original,"ordinary original recipe bytes/version remain unchanged")
	var image:=Image.create(64,64,false,Image.FORMAT_RGBA8);image.fill(Color(.4,.7,.2,1));var pixels:PackedByteArray=image.get_data()
	check(recipe.render_biomes_field(pixels,1703,equivalent,Vector2i.ZERO,64,64)==recipe.render_biomes(pixels,1703,1,Vector2i.ZERO,64,64),"preview uses the same native compiled field and equivalent built-in color decisions")
	check(recipe.render_biomes_field(pixels,1703,sparse,Vector2i.ZERO,64,64)!=recipe.render_biomes(pixels,1703,1,Vector2i.ZERO,64,64),"new biome preview actually consumes different prepared field inputs")
	print("BIOME_EXTENSION checks=",checks," failures=",failures);quit(int(failures>0))
