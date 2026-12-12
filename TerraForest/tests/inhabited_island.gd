# SPDX-License-Identifier: 0BSD
extends SceneTree
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
const Recipe=preload("res://addons/world_runtime/world_recipe.gd")
var failures:=0
var checks:=0
var folder:=""
var seed_value:=1703
func _initialize()->void:
 for argument:String in OS.get_cmdline_user_args():
  if argument.begins_with("--check-evidence-dir="):folder=argument.trim_prefix("--check-evidence-dir=")
  if argument.begins_with("--seed="):seed_value=int(argument.trim_prefix("--seed="))
 run.call_deferred()
func check(value:bool,label:String)->void:
 checks+=1
 if not value:failures+=1
 print("PASS " if value else "FAIL ",label)
func wet_records(snapshot:PackedByteArray)->Dictionary:
 var result:Dictionary={}
 if snapshot.size()<32 or snapshot.decode_u32(4)!=13:return result
 var start:=32+snapshot.decode_u32(8)
 for index in snapshot.decode_u32(12):
  var at:=start+index*9076;var wet:=false
  for cell in 512:
   if snapshot.decode_u64(at+20+cell*12)>0:wet=true;break
  if wet:result[snapshot.decode_u64(at)]=snapshot.slice(at,at+9076)
 return result
func legacy_samples()->Dictionary:
 var output:Dictionary={};var points:=PackedVector3Array()
 for z in range(0,2001,40):
  for x in range(0,2001,40):points.append(Vector3(x,0,z))
 var batch:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
 for generator:int in [1,19,33,35,36,37]:
  for seed_number:int in [0,1703,901]:
   var core:RefCounted=ClassDB.instantiate("TerrainCore")
   check(Codec.reply_ok(core.execute(Codec.command(6,[seed_number,generator]))),"legacy field admitted %d/%d"%[generator,seed_number])
   var heights:PackedFloat32Array=batch.heights(core,points)
   check(heights.size()==points.size(),"legacy lattice sampled completely")
   var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(heights.to_byte_array())
   output["%d/%d"%[generator,seed_number]]=hash.finish().hex_encode()
 return output
func run()->void:
 if folder.is_empty():quit(2);return
 if "--compare-plans" in OS.get_cmdline_user_args():compare_plans();finish();return
 if "--planning-native-probe" in OS.get_cmdline_user_args():planning_native_probe();finish();return
 if "--startup-native-probe" in OS.get_cmdline_user_args():startup_native_probe();finish();return
 if "--startup-pipeline-probe" in OS.get_cmdline_user_args():startup_pipeline_probe();finish();return
 if "--cold-native-probe" in OS.get_cmdline_user_args():cold_native_probe();finish();return
 if "--lake-margin-probe" in OS.get_cmdline_user_args():lake_margin_probe();finish();return
 if "--bake-lakes-only" in OS.get_cmdline_user_args():water_checks();finish();return
 if "--legacy-reference" in OS.get_cmdline_user_args():
  var file:=FileAccess.open(folder.path_join("legacy.json"),FileAccess.WRITE);file.store_string(JSON.stringify(legacy_samples()));file.close();finish();return
 var reference:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/island_legacy_terrain.json")).hashes
 for argument:String in OS.get_cmdline_user_args():
  if argument.begins_with("--legacy-reference-file="):reference=JSON.parse_string(FileAccess.get_file_as_string(argument.trim_prefix("--legacy-reference-file=")))
 check(legacy_samples()==reference,"new island leaves all eighteen legacy terrain lattices byte-identical")
 var codec:=Recipe.codec();var bytes:=Recipe.encode(Recipe.INHABITED_ISLAND)
 check(bytes.size()==44 and bytes.decode_u32(4)==9 and codec.decode(bytes)==Recipe.INHABITED_ISLAND,"native version-9 recipe round trip")
 var old:=Recipe.encode(Recipe.METROPOLIS)
 check(old.size()==44 and old.decode_u32(4)==8 and codec.decode(old)==Recipe.METROPOLIS,"metropolis version-8 recipe preserved")
 for offset in range(0,44,4):
  var bad:=bytes.duplicate();bad.encode_u32(offset,0xffffffff)
  check(not codec.validate_snapshot(bad),"corrupt island field rejected "+str(offset))
 var plan:Dictionary=codec.island_layout(seed_value)
 check(plan==codec.island_layout(seed_value) and plan!=codec.island_layout(seed_value+1),"seeded district hierarchy is reproducible and varies")
 check(plan.parts==PackedInt32Array([4,4,4,4,4,1,1,1,1]),"one city, two towns and four smaller communities")
 check(plan.hints[3].distance_to(plan.hints[4])>1200,"town preferences are geographically distant")
 var metro=load("res://addons/structures/metropolis_catalog.gd")
 var total:=0
 for district in 9:
  var assets:Array=metro.sources(district,2);total+=assets.size()
  check(assets.size()==(12 if district<3 else 16 if district<5 else 4),"reusable district building count "+str(district))
 check(total==84,"native composition retains 84 buildings")
 var core:RefCounted=ClassDB.instantiate("TerrainCore")
 check(Codec.reply_ok(core.execute(Codec.command(6,[seed_value,38]))),"new immutable island terrain admitted")
 var points:=PackedVector3Array()
 for t in range(0,2001,40):points.append(Vector3(t,0,0));points.append(Vector3(t,0,2000));points.append(Vector3(0,0,t));points.append(Vector3(2000,0,t))
 var heights:PackedFloat32Array=ClassDB.instantiate("NativeGenerationEarthworks").heights(core,points)
 var submerged:=heights.size()==points.size()
 for value in heights:submerged=submerged and value<40
 check(submerged,"all island boundaries are below the surrounding sea")
 water_checks()
 if "--preview-only" in OS.get_cmdline_user_args():
  var preview:Dictionary=load("res://addons/world_runtime/world_generation_plan.gd").preview(seed_value,38,true,true,true,folder.path_join("surface_cache"),Recipe.INHABITED_ISLAND)
  check(preview.get("ok",false) and preview.get("building_count",0)==86,"ordinary preview resolves the complete island recipe")
  if preview.get("ok",false):
   check(Image.create_from_data(256,256,false,Image.FORMAT_RGBA8,preview.pixels).save_png(folder.path_join("preview.png"))==OK,"bounded island preview image retained")
 if "--locate-only" in OS.get_cmdline_user_args():
  var progress=load("res://addons/world_runtime/world_plan_progress.gd").new()
  var start:=Time.get_ticks_usec();var result:Dictionary=metro.locate(core,3,0,progress,2,seed_value)
  check(result.get("ok",false),"all island settlement blocks fit native terrain and connect")
  var file:=FileAccess.open(folder.path_join("island_sites.json"),FileAccess.WRITE)
  var rows:Array=[]
  for site:Dictionary in result.get("sites",[]):rows.append({"title":site.title,"role":site.role,"center":site.center,"buildings":site.lots.size()})
  file.store_string(JSON.stringify({"microseconds":Time.get_ticks_usec()-start,"ok":result.get("ok",false),"reason":result.get("reason",""),"sites":rows,"phases":progress.timings()},"  "));file.close()
 finish()
func water_checks()->void:
 var water_rows:Array=[]
 for water_seed:int in [1703,901,42]:
  var water_core:RefCounted=ClassDB.instantiate("TerrainCore")
  water_core.execute(Codec.command(6,[water_seed,38]))
  var definitions:Dictionary=preload("res://addons/volumetric_terrain/generated_lakes.gd").describe(water_core,38)
  check(definitions.get("ok",false),"refined native lake catalog "+str(water_seed))
  if not definitions.get("ok",false):continue
  check(not ClassDB.instantiate("NativeLakeCatalog").encode(definitions.records).is_empty(),"physical water accepts all curved basin sections")
  var fill_bounds:=true
  for section:Dictionary in definitions.records:
   var water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
   fill_bounds=water.begin_fill(AABB(section.origin,Vector3(section.cells)*section.spacing),section.level,section.seed,-1) and fill_bounds
  check(fill_bounds,"every section fits the real half-metre water job budget")
  if water_seed==1703 and "--bake-lakes" in OS.get_cmdline_user_args():
   var catalog:PackedByteArray=ClassDB.instantiate("NativeLakeCatalog").encode(definitions.records)
   var control_catalog:PackedByteArray=ClassDB.instantiate("NativeLakeCatalog").encode([definitions.records[0]])
   var revision:int=water_core.execute(Codec.command(0)).decode_u32(12)
   var epoch:int=water_core.execute(Codec.command(13)).decode_u32(12)
   var control:Dictionary=ClassDB.instantiate("NativeGeneratedLakeBake").run(water_core,control_catalog,revision,epoch)
   var compact:Dictionary=ClassDB.instantiate("NativeGeneratedLakeBake").run(water_core,control_catalog,revision,epoch,60000,true)
   check(control.get("ok",false) and compact.get("ok",false),"matched water compaction control bakes complete")
   if control.get("ok",false) and compact.get("ok",false):
    check(control.water_ml==compact.water_ml and wet_records(control.snapshot)==wet_records(compact.snapshot),"dry-cache compaction preserves every wet region quantity and density byte")
    check(compact.snapshot.size()<control.snapshot.size() and compact.dry_regions_released>0,"dry-cache compaction measurably reduces stored data")
    var original_water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
    var compact_water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
    var same:bool=original_water.restore_snapshot(control.snapshot) and compact_water.restore_snapshot(compact.snapshot)
    var source:Vector3=definitions.records[0].seed
    for x in range(-40,41,8):
     for z in range(-40,41,8):
      var probe:=source+Vector3(x,0,z)
      same=same and absf(original_water.depth_at(probe)-compact_water.depth_at(probe))<=.000001
    check(same,"compacted contact geometry preserves sampled physical depths within one micrometre")
    FileAccess.open(folder.path_join("water_compaction.json"),FileAccess.WRITE).store_string(JSON.stringify({"before_bytes":control.snapshot.size(),"after_bytes":compact.snapshot.size(),"water_ml":compact.water_ml,"released_dry_regions":compact.dry_regions_released,"depth_samples":121,"depth_tolerance_m":.000001},"  "))
   var baked:Dictionary=ClassDB.instantiate("NativeGeneratedLakeBake").run(water_core,catalog,water_core.execute(Codec.command(0)).decode_u32(12),water_core.execute(Codec.command(13)).decode_u32(12),60000,true)
   check(baked.get("ok",false),"curved lakes complete the actual static-water bake within existing caps")
   if baked.get("ok",false):
    var restored:RefCounted=ClassDB.instantiate("NativeRegionalWater")
    check(restored.restore_snapshot(baked.snapshot) and restored.total_water_ml()==baked.water_ml,"all compacted lake volumes survive native restoration")
    baked["restored_runtime"]=restored.runtime_state()
    check(baked.restored_runtime.pending_regions==0 and baked.restored_runtime.settling_regions==0,"newly authored water restores without false over-capacity settlement")
   baked.erase("snapshot")
   FileAccess.open(folder.path_join("curved_lake_bake.json"),FileAccess.WRITE).store_string(JSON.stringify(baked,"  "))
  var audit:Dictionary=water_core.survey_generated_lake_surfaces(definitions.records)
  check(audit.get("ok",false) and int(audit.get("extensive_count",0))>=3,"three connected curved lakes exceed 330 m: "+str(water_seed))
  # Equal water elevations can belong to distant lakes. Enclosure must be
  # checked against each adjacent catalog group, never their combined box.
  var groups:Array=[];var assigned:Array=[]
  for first:Dictionary in definitions.records:
   if first.id in assigned:continue
   var bounds:=AABB(first.origin,Vector3(first.cells)*first.spacing);assigned.append(first.id)
   for pass_index in definitions.records.size():
    for section:Dictionary in definitions.records:
     if section.id in assigned or absf(section.level-first.level)>.001:continue
     var candidate:=AABB(section.origin,Vector3(section.cells)*section.spacing)
     if bounds.grow(.01).intersects(candidate):bounds=bounds.merge(candidate);assigned.append(section.id)
   groups.append({"bounds":bounds,"level":first.level})
  var closed:=true
  for point:Vector3 in audit.get("points",PackedVector3Array()):
   var contained:=false
   for group:Dictionary in groups:
    var bounds:AABB=group.bounds
    if absf(point.y-group.level)>.001 or not bounds.has_point(point):continue
    contained=true
    if point.x<=bounds.position.x+2 or point.z<=bounds.position.z+2 or point.x>=bounds.end.x-2 or point.z>=bounds.end.z-2:closed=false
   closed=closed and contained
  check(closed,"curved shores close before physical catalog limits")
  audit.erase("points");audit["seed"]=water_seed;water_rows.append(audit)
 FileAccess.open(folder.path_join("curved_lakes.json"),FileAccess.WRITE).store_string(JSON.stringify(water_rows,"  "))

func lake_margin_probe()->void:
 # Diagnostic-only sampling and image presentation, never runtime generation.
 var generator:=37
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("--shore-generator="):generator=int(arg.trim_prefix("--shore-generator="))
 var core:RefCounted=ClassDB.instantiate("TerrainCore")
 check(Codec.reply_ok(core.execute(Codec.command(6,[seed_value,generator]))),"shore probe native field admitted")
 var records:Dictionary=preload("res://addons/volumetric_terrain/generated_lakes.gd").describe(core,generator)
 var audit:Dictionary=core.survey_generated_lake_surfaces(records.records)
 var meta:Array=[]
 for index in 3:
  var center:Vector3=audit.lakes[index].center
  var origin:=center-Vector3(320,0,320);var points:=PackedVector3Array()
  for z in 321:
   for x in 321:points.append(origin+Vector3(x*2,0,z*2))
  var start:=Time.get_ticks_usec()
  var heights:PackedFloat32Array=ClassDB.instantiate("NativeGenerationEarthworks").heights(core,points)
  check(heights.size()==points.size(),"complete native lake grid "+str(index))
  var elapsed:=Time.get_ticks_usec()-start
  for arg:String in OS.get_cmdline_user_args():
   if arg.begins_with("--shore-reference="):
    var reference:PackedByteArray=FileAccess.get_file_as_bytes(arg.trim_prefix("--shore-reference=").path_join("lake_%d_heights.bin"%index))
    check(heights.to_byte_array()==reference,"indexed native shore samples remain byte-identical "+str(index))
  FileAccess.open(folder.path_join("lake_%d_heights.bin"%index),FileAccess.WRITE).store_buffer(heights.to_byte_array())
  var image:=Image.create(321,321,false,Image.FORMAT_RGB8)
  for z in 321:
   for x in 321:
    var at:=x+z*321;var h:float=heights[at]
    var dx:float=heights[mini(x+1,320)+z*321]-heights[maxi(x-1,0)+z*321]
    var dz:float=heights[x+mini(z+1,320)*321]-heights[x+maxi(z-1,0)*321]
    var light:=clampf(.8+(dx+dz)*.07,.25,1.2)
    var color:=Color(.13,.41,.55) if h<center.y else Color(.4,.55,.24)*light
    image.set_pixel(x,z,color)
  image.save_png(folder.path_join("lake_%d_native_field.png"%index))
  if index==2:
   var sections:Array=[]
   for section:Dictionary in records.records:
    if absf(section.level-center.y)<.001 and Vector2(section.seed.x-center.x,section.seed.z-center.z).length()<400:sections.append(section)
   var catalog:PackedByteArray=ClassDB.instantiate("NativeLakeCatalog").encode(sections)
   var baked:Dictionary=ClassDB.instantiate("NativeGeneratedLakeBake").run(core,catalog,core.execute(Codec.command(0)).decode_u32(12),core.execute(Codec.command(13)).decode_u32(12),30000,true)
   check(baked.get("ok",false),"diagnostic physical lake bake")
   if baked.get("ok",false):
    var water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
    check(water.restore_snapshot(baked.snapshot),"diagnostic native water restored")
    var wet_points:=0;var dry_field_water:=0;var missing:=0;var deep_missing:Array=[]
    var bounds:=AABB(sections[0].origin,Vector3(sections[0].cells)*sections[0].spacing)
    for section:Dictionary in sections:bounds=bounds.merge(AABB(section.origin,Vector3(section.cells)*section.spacing))
    for z in 321:
     for x in 321:
      var point:Vector3=points[x+z*321];point.y=center.y-.05
      var wet:bool=water.depth_at(point)>.001
      if wet:wet_points+=1
      if wet and heights[x+z*321]>center.y+.05:dry_field_water+=1
      if wet:image.set_pixel(x,z,Color(.08,.35,.8))
      elif heights[x+z*321]<center.y:image.set_pixel(x,z,Color(.8,.3,.2));missing+=1
      if not wet and bounds.has_point(point) and heights[x+z*321]<center.y-.65 and deep_missing.size()<2048:deep_missing.append([point.x,point.z,heights[x+z*321]])
    image.save_png(folder.path_join("lake_2_physical_water.png"))
    baked.erase("snapshot");baked["wet_points"]=wet_points;baked["dry_field_water"]=dry_field_water;baked["missing_field_points"]=missing
    baked["deep_missing_inside_catalog"]=deep_missing;baked["probe_below_level_m"]=.05
    if generator==38:check(deep_missing.is_empty() and int(baked.get("guide_seeds",0))>0,"all deep curved arms fill across native catalog sections")
    elif generator==37 and seed_value==1703:check(not deep_missing.is_empty(),"legacy single-source section reproduces the clipped inner arm")
    FileAccess.open(folder.path_join("lake_2_physical.json"),FileAccess.WRITE).store_string(JSON.stringify(baked,"  "))
  meta.append({"lake":index,"generator":generator,"seed":seed_value,"origin":[origin.x,origin.z],"water_level":center.y,"size":321,"spacing_m":2,"native_us":elapsed,"audit":audit.lakes[index]})
 FileAccess.open(folder.path_join("shore_field.json"),FileAccess.WRITE).store_string(JSON.stringify(meta,"  "))
 if generator==38 and seed_value==1703:
  # Fine finite differences across the observed inner-bank guide join. A broad
  # slope is intentional; a metre-scale height jump at a guide switch is not.
  var probes:=PackedVector3Array()
  for z in 81:
   for x in 81:probes.append(Vector3(1684+x*.25,0,1394+z*.25))
  var field:PackedFloat32Array=ClassDB.instantiate("NativeGenerationEarthworks").heights(core,probes)
  var bend:=0.0;var step_height:=0.0
  for z in range(1,80):
   for x in range(1,80):
    var at:=x+z*81
    for offset in [1,81]:
     bend=maxf(bend,absf(field[at-offset]-2*field[at]+field[at+offset]))
     step_height=maxf(step_height,absf(field[at+offset]-field[at]))
  check(bend<.3,"dry bank joins contain no guide-switch height steps")
  FileAccess.open(folder.path_join("shore_continuity.json"),FileAccess.WRITE).store_string(JSON.stringify({"spacing_m":.25,"samples":field.size(),"maximum_second_difference_m":bend,"maximum_adjacent_height_m":step_height,"bounds":[1684,1394,1704,1414]},"  "))

func reference_canonical(value:Variant)->Variant:
 if value is Dictionary:
  var result:Dictionary={};var keys:Array=value.keys();keys.sort_custom(func(a,b):return str(a)<str(b))
  for key in keys:result[reference_canonical(key)]=reference_canonical(value[key])
  return result
 if value is Array:
  var result:Array=[]
  for item in value:result.append(reference_canonical(item))
  return result
 return str(value) if value is StringName else value
func cold_native_probe()->void:
 var core:RefCounted=ClassDB.instantiate("TerrainCore")
 var batch:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
 var points:=PackedVector3Array()
 for z in range(1280,1345):
  for x in range(1536,1601):points.append(Vector3(x+.125,0,z+.375))
 var timings:Array=[]
 for generator:int in [19,36,37,38]:
  for seed_number:int in [1703,901,1703]:
   core.execute(Codec.command(6,[seed_number,generator]))
   core.configure_height_cache(false)
   var began:=Time.get_ticks_usec();var expected:PackedFloat32Array=batch.heights(core,points);var uncached:=Time.get_ticks_usec()-began
   core.configure_height_cache(true);began=Time.get_ticks_usec()
   var first:PackedFloat32Array=batch.heights(core,points);var second:PackedFloat32Array=batch.heights(core,points)
   var cached:=Time.get_ticks_usec()-began
   check(expected.to_byte_array()==first.to_byte_array() and expected.to_byte_array()==second.to_byte_array(),"exact native height reuse across seed/profile changes %d/%d"%[generator,seed_number])
   timings.append({"generator":generator,"seed":seed_number,"samples":points.size(),"uncached_us":uncached,"cold_and_reused_us":cached})
 for generator:int in [36,37,38]:
  core.execute(Codec.command(6,[1703,generator]))
  core.configure_height_cache(false) # Reader equivalence must not borrow authority cache hits.
  var revision:int=core.field_patch_state().revision;var epoch:int=core.execute(Codec.command(13)).decode_u32(12)
  for origin:Vector2i in [Vector2i(624,480),Vector2i(1456,640),Vector2i(1584,1328)]:
   var surface:PackedFloat32Array=batch.heights(core,PackedVector3Array([Vector3(origin.x,0,origin.y)]))
   var reader:RefCounted=core.capture_edit_field(Rect2i(origin-Vector2i(8,8),Vector2i(32,32)),revision,epoch)
   var packet:=Codec.command(43,[revision,epoch,origin.x,floori(surface[0]/4)*4,origin.y])
   var expected:PackedByteArray=core.execute(packet)
   check(reader!=null and Codec.reply_ok(expected) and reader.execute(packet)==expected,"sealed native reader preserves island ridge/lake contacts %d/%s"%[generator,origin])
 var asset:Resource=ClassDB.instantiate("NativeBlockPrefab")
 asset.configure(PackedInt32Array([0,0,0,1,1,0,0,65]));asset.set_meta("z",{&"nested":[&"name",{"b":2,"a":1}]});asset.set_meta("a",Vector3(1,2,3))
 var metadata:Array=[];var keys:=PackedStringArray(asset.get_meta_list());keys.sort()
 for key:String in keys:metadata.append([key,asset.get_meta(key)])
 var fields:Array=[asset.get_records(),asset.get_model_attachments(),metadata]
 var expected:PackedByteArray=var_to_bytes(reference_canonical(fields))
 var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(expected)
 check(var_to_bytes(batch.canonical_value(fields))==expected and batch.prefab_fingerprint(asset)==hash.finish().hex_encode(),"native planning fingerprint preserves prior canonical bytes and metadata")
 asset.set_meta("a",Vector3(1,3,3));check(batch.prefab_fingerprint(asset)!=preload("res://addons/world_runtime/survey_cache.gd").digest(expected).hex_encode(),"planning metadata changes invalidate native fingerprint")
 FileAccess.open(folder.path_join("cold_native_probe.json"),FileAccess.WRITE).store_string(JSON.stringify(timings,"  "))
func compare_plans()->void:
 var paths:PackedStringArray=[]
 for argument:String in OS.get_cmdline_user_args():
  if argument.begins_with("--plan-before="):paths.insert(0,argument.trim_prefix("--plan-before="))
  if argument.begins_with("--plan-after="):paths.append(argument.trim_prefix("--plan-after="))
 if not check_plan_paths(paths):return
 var plans:Array=[]
 for path:String in paths:
  var bytes:=FileAccess.get_file_as_bytes(path)
  var valid:bool=bytes.size()>32 and preload("res://addons/world_runtime/survey_cache.gd").digest(bytes.slice(32))==bytes.slice(0,32)
  check(valid,"compiled plan checksum verified")
  if not valid:return
  var plan:Dictionary=bytes_to_var(bytes.slice(32))
  plan.erase("recipe_key") # Native-library identity deliberately changes.
  for section:String in ["exploration","watchtowers"]:
   if plan.has(section):plan[section].erase("worker_ms")
  plans.append(plan)
 var differences:Array=[]
 for key in plans[0]:
  if not plans[1].has(key) or var_to_bytes(plans[0][key])!=var_to_bytes(plans[1][key]):differences.append(key)
 for key in plans[1]:
  if not plans[0].has(key):differences.append(key)
 check(differences.is_empty(),"complete cold-plan payload unchanged apart from native identity and observation timings")
 FileAccess.open(folder.path_join("plan_equivalence.json"),FileAccess.WRITE).store_string(JSON.stringify({"paths":paths,"differences":differences},"  "))
func check_plan_paths(paths:PackedStringArray)->bool:
 var valid:=paths.size()==2
 for path:String in paths:valid=valid and FileAccess.file_exists(path)
 check(valid,"both retained compiled plans available")
 return valid
func finish()->void:
 print("INHABITED_ISLAND checks=",checks," failures=",failures)
 quit(1 if failures else 0)

func arrival_region_probe()->void:
 # A single geometry dependency scan visits the same 64 m regions on
 # successive rows. Count actual decodes, independent of OS file caching.
 var path:=ProjectSettings.globalize_path("user://arrival_regions_%d"%OS.get_process_id())
 var writer:RefCounted=ClassDB.instantiate("NativeTerrainRegionStore")
 var source:RefCounted=ClassDB.instantiate("TerrainCore")
 source.execute(Codec.command(6,[1703,19]))
 var edited:=true
 for z in [536,552,568,584]:
  for x in [552,568,584,600]:
   var point:=Vector3(x,0,z)
   point.y=source.execute(Codec.point_command(point)).decode_float(12)-0.5
   edited=edited and Codec.reply_ok(source.execute(Codec.brush(point,point,2,0,false,1)))
 check(edited and writer.open_store(path,true),"cross-region arrival fixture opens with real edits")
 var raw:PackedByteArray=source.execute(Codec.command(4,[3])).slice(12)
 var ref_id:PackedByteArray=writer.publish_snapshot(raw)
 var info:Dictionary=writer.describe_snapshot(ref_id)
 var regions:int=info.coordinates.size()/3
 var field:RefCounted=ClassDB.instantiate("TerrainCore")
 check(regions>=4 and info.pages<=64 and field.mount_storage_checkpoint(path,ref_id,64),"sparse regions fit one decoded-region allowance")
 var previous:Dictionary=field.residency_stats()
 var started:=Time.get_ticks_usec()
 var key:Dictionary=field.geometry_cache_key(544,528,64,2)
 var elapsed:=Time.get_ticks_usec()-started
 var current:Dictionary=field.residency_stats()
 var reads:int=int(current.get("region_reads",-1))-int(previous.get("region_reads",-1))
 print("ARRIVAL_REGIONS ",JSON.stringify({"reads":reads,"regions":regions,"pages":info.pages,"us":elapsed}))
 check(key.has("key") and key.key==source.geometry_cache_key(544,528,64,2).key and current.faults==info.pages,"all paged dependencies equal the resident field")
 check(reads==regions and current.get("decoded_pages",65)<=64,"interleaved startup faults decode each sparse region once within 64 pages")
 check(field.execute(Codec.command(4,[3])).slice(12)==raw,"cross-region reads preserve every saved byte")
 field=null
 writer.close()

func arrival_mesh_probe()->void:
 arrival_region_probe()
 var worker:RefCounted=load("res://addons/volumetric_terrain/terrain_backend.gd").new()
 check(worker.has_method("_prepare_arrival_meshes"),"verified terrain can be prepared while the client scene starts")
 if not worker.has_method("_prepare_arrival_meshes"):return
 worker.native=ClassDB.instantiate("TerrainCore")
 worker.collision_recipes=ClassDB.instantiate("NativeTerrainCollision")
 worker.disk_cache.enabled=false;worker.world_generator=5
 worker.native.execute(Codec.command(6,[1703,5]))
 var center:=Vector3(8,8,8)
 check(Codec.reply_ok(worker.native.execute(Codec.brush(center,center,3,0,true,2))),"arrival fixture contains real edited terrain")
 worker.build_epoch=worker.native.execute(Codec.command(13)).decode_u32(12)
 worker.snapshot_id="a".repeat(64)
 var key:=Vector3i(0,0,16)
 var job:Dictionary={"key":key,"base":false,"build_epoch":worker.build_epoch,"stamp":0,"epoch":0,"startup":true}
 worker._execute_mesh(job)
 var reference:Dictionary=worker.poll()[0]
 check(worker.has_method("_store_geometry"),"regional startup can leave derived file publication to idle worker slices")
 if worker.has_method("_store_geometry"):
  var pending:RefCounted=load("res://addons/volumetric_terrain/terrain_backend.gd").new()
  pending.public_cache=RefCounted.new()
  pending.regional_water=true
  pending.disk_cache.byte_limit=8*1024*1024
  pending.disk_cache.configure("arrival-slices","a".repeat(64),0,"user://arrival_slices_%d"%OS.get_process_id())
  var data:PackedByteArray=worker.latest_packets[key]
  var identity:="b".repeat(64)
  pending._store_geometry(key,data,identity,true)
  check(pending.disk_cache.writes==0 and pending._arrival_write_bytes==data.size(),"cold geometry publication does not block the mesh request")
  pending.set_input_active(true)
  pending._advance_cache_when_idle()
  pending.set_input_active(false)
  pending.jobs.append({"kind":"mesh"})
  pending._advance_cache_when_idle()
  pending.jobs.clear()
  check(pending.disk_cache.writes==0,"player input and pending requests both preempt derived writes")
  pending._advance_cache_when_idle()
  check(pending.disk_cache.writes==1 and pending._arrival_write_bytes==0 and pending.disk_cache.load_packet(key,identity)==data,"idle slice publishes a reusable exact packet")
  for i in 300:pending._store_geometry(key,data,str(i).sha256_text(),true)
  check(pending._arrival_write_bytes<=pending.disk_cache.byte_limit and pending._arrival_writes.size()<=256,"regional write backlog stays within the payload and count limits")
  pending.stopping=true
  pending._advance_cache_when_idle()
  check(pending.disk_cache.writes==1,"shutdown never waits to publish optional terrain geometry")
 var prior:PackedByteArray=worker.native.execute(Codec.command(4))
 worker._prepare_arrival_meshes(center)
 check(worker._startup_meshes==null,"no speculative work after the startup message has been consumed")
 worker._push({"kind":"startup"})
 worker._prepare_arrival_meshes(center)
 var cache:RefCounted=worker._startup_meshes
 check(cache!=null and cache.rows.has(key) and cache.bytes<=16*1024*1024 and cache.rows.size()<=32,"preparation respects native focus and bounded handoff storage")
 check(worker.poll().size()==1 and worker.handoff_hits==0,"prepared work publishes no terrain before real demand")
 if cache==null:return
 worker._execute_mesh(job)
 var actual:Dictionary=worker.poll()[0]
 check(actual.get("handoff_cached",false) and var_to_bytes(actual.arrays)==var_to_bytes(reference.arrays),"first normal request consumes exact edited mesh channels")
 # Separate native builds own different recipe objects. Compare the actual
 # ordered triangles and verify the native resolver accepts the same shape.
 var exact:bool=actual.collision_pieces.size()==reference.collision_pieces.size() and not actual.collision_pieces.is_empty()
 for index in mini(actual.collision_pieces.size(),reference.collision_pieces.size()):
  var original:Dictionary=reference.collision_pieces[index].resolve({})
  var candidate:Dictionary=actual.collision_pieces[index].resolve({})
  var resolved:Dictionary=actual.collision_pieces[index].resolve({original.token:original.shape})
  exact=exact and resolved.reused and candidate.shape.get_faces().to_byte_array()==original.shape.get_faces().to_byte_array()
 check(exact,"prepared collision retains every face byte and reuses the original shapes")
 check(worker.native.execute(Codec.command(4))==prior and not cache.rows.has(key),"arrival leaves canonical terrain unchanged and consumes the tile once")
 worker.native.execute(Codec.command(12))
 job.build_epoch=worker.native.execute(Codec.command(13)).decode_u32(12)
 worker._execute_mesh(job)
 check(worker._startup_meshes==null and not worker.poll()[0].get("handoff_cached",false),"epoch changes discard every unused prepared tile")

func startup_pipeline_probe()->void:
 if "--gpu-unavailable-probe" in OS.get_cmdline_user_args():
  var reference:RefCounted=ClassDB.instantiate("TerrainCore");var candidate:RefCounted=ClassDB.instantiate("TerrainCore")
  reference.execute(Codec.command(6,[1703,38]));candidate.execute(Codec.command(6,[1703,38]))
  var epoch:int=reference.execute(Codec.command(13)).decode_u32(12)
  var origins:=PackedVector2Array([Vector2(576,448),Vector2(640,448),Vector2(704,448),Vector2(768,448)])
  var expected:Dictionary=reference.pipeline_owned_columns(origins,8,epoch)
  var actual:Dictionary=candidate.pipeline_owned_columns(origins,8,epoch,true)
  check(DisplayServer.get_name()=="headless" and RenderingServer.get_rendering_device()==null,"unavailable-device proof runs on the headless renderer without a rendering device")
  check(actual.get("packets",[]).size()==4 and actual.packets==expected.get("packets",[]),"unavailable GPU falls back to exact native geometry, lighting and collision")
  var device:Dictionary=actual.get("profile",{}).get("gpu",{})
  check(device.get("failures",0)>0 and device.get("dispatches",-1)==0,"CPU fallback is visible in GPU diagnostics with zero device dispatches")
  FileAccess.open(folder.path_join("gpu_fallback.json"),FileAccess.WRITE).store_string(JSON.stringify(actual.get("profile",{})));return
 if "--gpu-density-only" in OS.get_cmdline_user_args():
  var core:RefCounted=ClassDB.instantiate("TerrainCore")
  var result:Dictionary=core.gpu_density_probe()
  check(result.dispatched,"local RenderingDevice dispatches real density reconstruction")
  check(result.dispatched and result.topology_errors==0,"GPU preserves every connected component and exact face decisions")
  check(result.dispatched and result.max_position_error<=0.000002 and result.max_normal_error<=0.00002,"GPU reconstructed positions and normals meet explicit numerical bounds")
  check(result.oversized_rejected,"GPU refuses batches above 65536 cells")
  FileAccess.open(folder.path_join("gpu_density.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
  print("GPU_DENSITY ",JSON.stringify(result));return
 var gpu:bool="--gpu-landscape-probe" in OS.get_cmdline_user_args()
 if not gpu:arrival_mesh_probe()
 var comparisons:Array=[]
 var previous_pipeline=ProjectSettings.get_setting("terraforest/pipeline_landscape",null)
 ProjectSettings.set_setting("terraforest/pipeline_landscape",null)
 var backend:RefCounted=load("res://addons/volumetric_terrain/terrain_backend.gd").new()
 check(backend.pipeline_coverage,"normal terrain startup enables bounded native pipelining")
 backend=null
 ProjectSettings.set_setting("terraforest/pipeline_landscape",false)
 backend=load("res://addons/volumetric_terrain/terrain_backend.gd").new()
 check(not backend.pipeline_coverage,"project setting retains the batch-reference opt-out")
 backend=null
 ProjectSettings.set_setting("terraforest/pipeline_landscape",previous_pipeline)
 var timings:Array=[]
 var peak:=0;var overlap:=0
 for generator:int in [19,36,38]:
  for seed_number:int in [1703,901]:
   for step:int in [4,8]:
    var reference:RefCounted=ClassDB.instantiate("TerrainCore")
    var pipeline:RefCounted=ClassDB.instantiate("TerrainCore")
    var origin:=Vector2i(0,0) if seed_number==901 else Vector2i(1792,1792)
    for core:RefCounted in [reference,pipeline]:
     core.execute(Codec.command(6,[seed_number,generator]))
     var heights:PackedFloat32Array=ClassDB.instantiate("NativeGenerationEarthworks").heights(core,PackedVector3Array([Vector3(origin.x+64,0,origin.y+63)]))
     core.execute(Codec.brush(Vector3(origin.x+63,heights[0],origin.y+62),Vector3(origin.x+66,heights[0]+2,origin.y+65),4.0,0,false,1))
    var epoch:int=reference.execute(Codec.command(13)).decode_u32(12)
    var origins:=PackedVector2Array()
    for z in 4:
     for x in 4:origins.append(Vector2(origin.x+64*x,origin.y+64*z))
    var before:PackedByteArray=pipeline.execute(Codec.command(4))
    var began:=Time.get_ticks_usec();var expected:Array=[]
    for row in 4:expected.append_array(reference.build_owned_columns(origins.slice(row*4,row*4+4),step,epoch))
    var reference_us:=Time.get_ticks_usec()-began;began=Time.get_ticks_usec()
    var result:Dictionary=pipeline.pipeline_owned_columns(origins,step,epoch,gpu)
    var pipeline_us:=Time.get_ticks_usec()-began
    var actual:Array=result.get("packets",[])
    check(expected.size()==16 and actual.size()==16,"pipelined root completes %d/%d/%d"%[generator,seed_number,step])
    var equal:=actual.size()==expected.size()
    for i in actual.size():
     if gpu:
      var comparison:Dictionary=pipeline.compare_reconstruction_packets(expected[i],actual[i]);comparison["exact_packet"]=expected[i]==actual[i];comparisons.append(comparison)
      equal=equal and comparison.equivalent
     else:equal=equal and not expected[i].is_empty() and actual[i]==expected[i]
    check(equal,"GPU pipeline preserves topology and numerical geometry/material/light/collision bounds" if gpu else "root pipeline preserves exact geometry, shading, materials and collision bytes")
    check(pipeline.execute(Codec.command(4))==before,"pipeline leaves authored field unchanged")
    var stats:Dictionary=result.get("profile",{})
    if gpu:check(int(stats.get("gpu",{}).get("calls",0))>0 and int(stats.get("gpu",{}).get("failures",1))==0,"root uses real GPU reconstruction without CPU fallback")
    peak=maxi(peak,int(stats.get("peak_geometry",0)));overlap+=int(stats.get("shade_geometry_overlap_us",0))
    check(int(stats.get("snapshot_pages",257))<=256 and int(stats.get("snapshot_blocks",8193))<=8192 and int(stats.get("lanes",5))<=4,"snapshot and worker bounds respected")
    check(pipeline.pipeline_owned_columns(origins,step,epoch+1).is_empty(),"stale pipeline epoch rejected")
    timings.append({"generator":generator,"seed":seed_number,"step":step,"origin":str(origin),"reference_us":reference_us,"pipeline_us":pipeline_us,"profile":stats})
 check(peak>1,"multiple native geometry workers run concurrently")
 check(overlap>0,"authority lighting overlaps active geometry")
 var core:RefCounted=ClassDB.instantiate("TerrainCore")
 core.execute(Codec.command(6,[1703,38]))
 var epoch:int=core.execute(Codec.command(13)).decode_u32(12)
 var origins:=PackedVector2Array()
 for z in 4:
  for x in 4:origins.append(Vector2(576+x*64,448+z*64))
 check(core.pipeline_owned_columns(PackedVector2Array([Vector2(1,0),Vector2(64,0)]),4,epoch).is_empty(),"unaligned pipeline rejected")
 check(core.pipeline_owned_columns(PackedVector2Array([Vector2.ZERO,Vector2.ZERO]),4,epoch).is_empty(),"duplicate pipeline owner rejected")
 check(core.pipeline_owned_columns(PackedVector2Array([Vector2.ZERO,Vector2(256,0)]),4,epoch).is_empty(),"oversized pipeline footprint rejected")
 var thread:=Thread.new()
 check(thread.start(func():return core.pipeline_owned_columns(origins,4,epoch,gpu))==OK,"pipeline cancellation worker starts")
 OS.delay_msec(5)
 core.execute(Codec.command(12))
 var cancelled:Dictionary=thread.wait_to_finish()
 check(cancelled.is_empty(),"mid-flight cancellation joins lanes and discards all output")
 epoch=core.execute(Codec.command(13)).decode_u32(12)
 check(core.pipeline_owned_columns(origins.slice(0,4),8,epoch,gpu).get("packets",[]).size()==4,"authority is reusable after cancellation")
 var file:=FileAccess.open(folder.path_join("startup_pipeline.json"),FileAccess.WRITE)
 file.store_string(JSON.stringify({"timings":timings,"peak_geometry":peak,"shade_geometry_overlap_us":overlap,"gpu":gpu,"comparisons":comparisons}));file.close()

func startup_native_probe()->void:
 var timings:Array=[]
 for generator:int in [19,36,38]:
  for seed_number:int in [1703,901]:
   for step:int in [4,8]:
    for origin:Vector2i in [Vector2i(576,448),Vector2i(1792,1984)]:
     var serial:RefCounted=ClassDB.instantiate("TerrainCore");var parallel:RefCounted=ClassDB.instantiate("TerrainCore")
     for core:RefCounted in [serial,parallel]:
      core.execute(Codec.command(6,[seed_number,generator]))
      var height:PackedFloat32Array=ClassDB.instantiate("NativeGenerationEarthworks").heights(core,PackedVector3Array([Vector3(origin.x+64,0,origin.y+8)]))
      core.execute(Codec.brush(Vector3(origin.x+63,height[0],origin.y+7),Vector3(origin.x+66,height[0]+2,origin.y+10),4.0,0,false,1))
     var epoch:int=serial.execute(Codec.command(13)).decode_u32(12)
     var origins:=PackedVector2Array();var expected:Array=[]
     for i in 4:origins.append(Vector2(origin.x+64*i,origin.y))
     var began:=Time.get_ticks_usec()
     for point:Vector2 in origins:expected.append(serial.build_owned_column(point.x,point.y,64,step,epoch))
     var serial_us:=Time.get_ticks_usec()-began;began=Time.get_ticks_usec()
     var actual:Array=parallel.build_owned_columns(origins,step,epoch)
     var parallel_us:=Time.get_ticks_usec()-began
     check(actual.size()==expected.size(),"bounded native startup batch completes %d/%s"%[generator,origin])
     for i in actual.size():check(not expected[i].is_empty() and actual[i]==expected[i],"parallel landscape preserves exact vertices, lighting and collision %d/%s/%d"%[generator,origin,i])
     timings.append({"generator":generator,"seed":seed_number,"step":step,"origin":str(origin),"serial_us":serial_us,"parallel_us":parallel_us})
     if not actual.is_empty():
      var arrays:Array=Codec.decode_mesh(actual[0]).arrays
      var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL];var exact:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
      var classes:=PackedFloat32Array()
      for value:Vector2 in exact:classes.append(value.x)
      var request:=Codec.command(11,[epoch,positions.size()]);request.append_array(positions.to_byte_array());request.append_array(normals.to_byte_array());request.append_array(classes.to_byte_array())
      var reference:PackedByteArray=serial.execute(request)
      var refreshed:Dictionary=parallel.refresh_mesh_visibility(arrays,epoch)
      check(refreshed.has("arrays") and refreshed.arrays[Mesh.ARRAY_TEX_UV].to_byte_array()==reference.slice(16),"native cached lighting equals prior packet path %d/%s"%[generator,origin])
      check(parallel.refresh_mesh_visibility(arrays,epoch+1).get("cancelled",false),"stale cached lighting cancelled")
     check(parallel.build_owned_columns(origins,step,epoch+1).is_empty(),"stale startup batch rejected")
     check(parallel.build_owned_columns(PackedVector2Array([Vector2(0,0),Vector2(1,0)]),step,epoch).is_empty(),"unaligned startup batch rejected")
 FileAccess.open(folder.path_join("startup_native_probe.json"),FileAccess.WRITE).store_string(JSON.stringify(timings,"  "))

# The old exhaustive search is an independent reference for ordering, full
# grade geometry, rejection accounting and input immutability of native batches.
func reference_candidates(core:RefCounted,center:Vector3,reserved:Array,area:Rect2,envelope:Vector2,provider:Callable,distributed:bool,global_search:bool)->Dictionary:
 var planner=load("res://addons/structures/terrain_lot_planner.gd")
 var offsets:Array=[0]
 for distance in range(24,433 if distributed else 289,24):offsets.append(-distance);offsets.append(distance)
 var centers:Array=[]
 if global_search:
  for x in range(120,1881,24):
   for z in range(120,1881,24):centers.append(Vector3(x,0,z))
 else:
  for dx in offsets:
   for dz in offsets:centers.append(center+Vector3(dx,0,dz))
 var attempts:=0;var reasons:Dictionary={};var candidates:Array=[]
 for candidate:Vector3 in centers:
  if candidate.x<120 or candidate.z<120 or candidate.x>1880 or candidate.z>1880:continue
  if area.has_area() and not area.has_point(Vector2(candidate.x,candidate.z)):continue
  attempts+=1
  if not planner.footprint_clear(AABB(candidate-Vector3(envelope.x*.5,0,envelope.y*.5),Vector3(envelope.x,256,envelope.y)),reserved):
   reasons["Reserved lake, POI or neighboring site"]=int(reasons.get("Reserved lake, POI or neighboring site",0))+1;continue
  var roads:Dictionary=planner.streets(core,candidate,provider.call(candidate),3)
  if not roads.ok:reasons[roads.reason]=int(reasons.get(roads.reason,0))+1;continue
  var cost:float=roads.mean_earthwork+0.3*(roads.max_cut+roads.max_fill)+0.001*center.distance_to(candidate)
  candidates.append({"center":candidate,"roads":roads,"cost":cost,"order":attempts})
 candidates.sort_custom(func(a:Dictionary,b:Dictionary):return a.cost<b.cost if a.cost!=b.cost else a.order<b.order)
 return {"ok":true,"candidates":candidates,"attempts":attempts,"reasons":reasons}

func planning_native_probe()->void:
 var metro=load("res://addons/structures/metropolis_catalog.gd")
 var timings:Array=[]
 for generator:int in [19,36,38]:
  for seed_number:int in [1703,901]:
   var core:RefCounted=ClassDB.instantiate("TerrainCore")
   core.execute(Codec.command(6,[seed_number,generator]))
   for heading in [0,1]:
    var center:=Vector3(1080,0,960);var area:=Rect2(936,816,288,288);var envelope:=Vector2(128,150)
    var reserved:Array=[Rect2(1070,1040,120,100)]
    var provider:Callable=metro.mini_streets.bind(heading,0,0,2)
    var roads:Array=provider.call(Vector3.ZERO)
    for road:Dictionary in roads:road.planning_support_extent=7.5
    var original:=var_to_bytes(roads)
    core.configure_planning_cache(false)
    var began:=Time.get_ticks_usec()
    var expected:=reference_candidates(core,center,reserved,area,envelope,provider,true,false)
    var serial_us:=Time.get_ticks_usec()-began
    core.configure_planning_cache(true);began=Time.get_ticks_usec()
    var actual:Dictionary=core.plan_street_candidates(center,reserved,area,envelope,roads,true,false)
    var batch_us:=Time.get_ticks_usec()-began;began=Time.get_ticks_usec()
    var repeated:Dictionary=core.plan_street_candidates(center,reserved,area,envelope,roads,true,false)
    var repeated_us:=Time.get_ticks_usec()-began
    check(var_to_bytes(actual)==var_to_bytes(expected),"native candidate order, rejection counts and exact street bytes %d/%d/%d"%[generator,seed_number,heading])
    check(var_to_bytes(repeated)==var_to_bytes(expected) and core.planning_cache_stats().hits>0,"identical street surveys reused with independent returned values")
    actual.reasons["mutated"]=1
    if not actual.candidates.is_empty():actual.candidates[0].roads.segments.clear()
    check(var_to_bytes(core.plan_street_candidates(center,reserved,area,envelope,roads,true,false))==var_to_bytes(expected) and var_to_bytes(roads)==original,"caller mutation cannot poison cache or authored template")
    var epochs:Dictionary=core.planning_cache_stats()
    core.execute(Codec.command(6,[seed_number+1,generator]))
    core.plan_street_candidates(center,reserved,area,envelope,roads,true,false)
    check(core.planning_cache_stats().misses>epochs.misses,"world reset cannot reuse old street surveys")
    core.execute(Codec.command(6,[seed_number,generator]))
    timings.append({"generator":generator,"seed":seed_number,"heading":heading,"serial_us":serial_us,"native_us":batch_us,"reused_us":repeated_us})
 # Cover global candidate lattice, excluded boundary, and invalid input.
 var core:RefCounted=ClassDB.instantiate("TerrainCore");core.execute(Codec.command(6,[1703,38]))
 var provider:Callable=metro.mini_streets.bind(0,0,0,2);var roads:Array=provider.call(Vector3.ZERO)
 for road:Dictionary in roads:road.planning_support_extent=7.5
 var expected:=reference_candidates(core,Vector3(128,0,128),[],Rect2(0,0,250,250),Vector2(128,150),provider,false,true)
 check(var_to_bytes(core.plan_street_candidates(Vector3(128,0,128),[],Rect2(0,0,250,250),Vector2(128,150),roads,false,true))==var_to_bytes(expected),"global lattice and world boundary preserve exact ordering")
 var before:Dictionary=core.planning_cache_stats()
 var height:PackedFloat32Array=ClassDB.instantiate("NativeGenerationEarthworks").heights(core,PackedVector3Array([Vector3(160,0,160)]))
 core.execute(Codec.brush(Vector3(160,height[0],160),Vector3(164,height[0]+1,160),4.0,0,false,1))
 var edited:Dictionary=core.plan_street_candidates(Vector3(128,0,128),[],Rect2(0,0,250,250),Vector2(128,150),roads,false,true)
 check(core.planning_cache_stats().misses>before.misses,"terrain edits invalidate cached successful and rejected streets")
 core.configure_planning_cache(false)
 expected=reference_candidates(core,Vector3(128,0,128),[],Rect2(0,0,250,250),Vector2(128,150),provider,false,true)
 check(var_to_bytes(edited)==var_to_bytes(expected),"post-edit street batch matches an uncached terrain survey")
 check(not core.plan_street_candidates(Vector3.ZERO,[],Rect2(),Vector2.ZERO,roads,false,false).ok,"invalid candidate envelope rejected")
 check(not core.plan_street_candidates(Vector3.ZERO,[1],Rect2(),Vector2.ONE,roads,false,false).ok,"invalid reservation rejected")
 FileAccess.open(folder.path_join("planning_native_probe.json"),FileAccess.WRITE).store_string(JSON.stringify(timings,"  "))
