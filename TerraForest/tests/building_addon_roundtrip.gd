# SPDX-License-Identifier: 0BSD
extends SceneTree
const Definition=preload("res://addons/tf_content/prefab_definition.gd")
const Inventory=preload("res://addons/player_runtime/construction_inventory.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func run()->void:
	var furnished:Resource=preload("res://addons/structures/furniture_catalog.gd").furnished_cottage(true,true)
	var recipes:Dictionary=preload("res://addons/structures/construction_catalog.gd").recipes()
	var coordinator:=Inventory.new();coordinator.gameplay=true
	var costs:Dictionary=coordinator._prefab_costs(furnished,recipes)
	if "--expect-unaggregated" in OS.get_cmdline_user_args():
		check(costs.ok and costs.costs.size()>64,"original furnished paid recipe reproduces excessive duplicate rows before repair")
		print("BUILDING_ADDON_BEFORE checks=",checks," failures=",failures);quit(int(failures>0));return
	var native:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	check(native.has_method("compile_costs"),"native recipe compiler is automatically reflected")
	if not native.has_method("compile_costs"):quit(1);return
	var compiled:Dictionary=native.compile_costs(furnished,recipes)
	check(costs.ok and compiled.ok and costs.costs==compiled.costs and costs.costs.size()<=64,"original furnished building uses bounded aggregated gameplay costs")
	var expected:Dictionary={};var material:PackedInt64Array=furnished.get_material_counts()
	for i in 4:
		if material[i]>0:expected[101+i]=material[i]
	for item:Dictionary in furnished.get_model_attachments():
		var recipe:PackedInt64Array=recipes[item.model]
		for i in range(0,recipe.size(),2):expected[recipe[i]]=int(expected.get(recipe[i],0))+recipe[i+1]
	var actual:Dictionary={}
	for i in range(0,compiled.costs.size(),2):actual[compiled.costs[i]]=compiled.costs[i+1]
	check(actual==expected,"aggregated rows match independently counted original materials and furniture recipes")
	var source:Resource=ClassDB.instantiate("NativeBlockPrefab");source.configure(PackedInt32Array([-2,0,3,33]));source.resource_name="Original post shelter"
	source.set_meta("tf_variant_id","0123456789abcdef0123456789abcdef");source.set_meta("tf_variant_schema",1);source.set_meta("tf_variant_source",{"kind":"blank"});source.set_meta("unknown",{"value":Vector3(-1,4,9)})
	source.configure_model_attachments([{"model":"example.post","transform":Transform3D.IDENTITY}]);source.configure_attachment_envelope(AABB(Vector3(-3,-1,-1),Vector3(5,4,6)))
	var available:Dictionary={"example.post":{"bounds":AABB(Vector3(-.2,-1,-.2),Vector3(.4,2,.4)),"package":"example.props","version":"1.0.0"}}
	var admitted:Dictionary=Definition.inspect(source,available)
	check(admitted.ok and admitted.requires.has("example.props") and not admitted.requires.has("ancestor"),"actual model owner creates a hard dependency; lineage does not")
	check(not Definition.inspect(source,{}).ok,"missing model definition refuses complete admission")
	if admitted.ok:
		check(Definition.inspect(admitted.asset,available).fingerprint==admitted.fingerprint,"native full-definition fingerprint survives detached copy")
		check(Definition.compatible(admitted,[{"value":source}],available),"identical UUID and content are an alias")
		var conflicting:Resource=source.duplicate(true);conflicting.set_meta("unknown",{"changed":true})
		check(not Definition.compatible(admitted,[{"value":conflicting}],available),"same UUID with changed metadata refuses atomically")
	for count in [30,31,32]:
		var recipe:=PackedInt64Array()
		for i in count:recipe.append_array(PackedInt64Array([200+i,1]))
		var result:Dictionary=native.compile_costs(source,{"example.post":recipe})
		check(result.ok==(count<32),"unique gameplay material boundary "+str(count+1))
	for recipe:PackedInt64Array in [PackedInt64Array(),PackedInt64Array([102]),PackedInt64Array([102,0]),PackedInt64Array([102,-1]),PackedInt64Array([0,1]),PackedInt64Array([102,32000001]),PackedInt64Array([102,9223372036854775807]),PackedInt64Array([102,32000000])]:
		check(not native.compile_costs(source,{"example.post":recipe}).ok,"invalid/count-overflow recipe refuses before inventory mutation")
	var repeated:Dictionary=native.compile_costs(source,{"example.post":PackedInt64Array([102,2,102,3])})
	check(repeated.ok and repeated.costs==PackedInt64Array([102,6]),"block and repeated model rows sum into one sorted native row")
	var times:Array[int]=[]
	for i in 101:
		var start:=Time.get_ticks_usec();native.compile_costs(furnished,recipes);times.append(Time.get_ticks_usec()-start)
	times.sort();print("BUILDING_RECIPE_COST ",JSON.stringify({"p50_us":times[50],"p95_us":times[95],"max_us":times[100]}))
	check(times[95]<=1000,"representative native recipe compilation meets 1 ms p95 budget")
	print("BUILDING_ADDON_ROUNDTRIP checks=",checks," failures=",failures);quit(int(failures>0))
