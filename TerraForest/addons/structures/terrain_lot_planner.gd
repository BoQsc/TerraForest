# SPDX-License-Identifier: 0BSD
extends RefCounted
# Offline planning only. Never query or search this in a frame/streaming hot path.
# Survey undeveloped terrain, including every occupied foundation cell. A failed
# candidate is relocated, never made valid by increasing the earthworks budget.
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
const Quality=preload("res://addons/world_runtime/world_building_quality.gd")
const Lots=preload("res://addons/structures/northern_lots.gd")
const Contact=preload("res://addons/structures/terrain_contact.gd")

static func streets(core,center:Vector3,source:Array=[],road_grid:int=0)->Dictionary:
 var roads:Array=Lots.street_segments(center) if source.is_empty() else source
 var junctions:=PackedVector3Array()
 if source.is_empty():
  for x in [-42,42]:
   for z in [-52,0,52]:junctions.append(center+Vector3(x,0,z))
 else:
  for road:Dictionary in source:
   for p:Vector3 in [road.start,road.finish]:
    if not junctions.has(p):junctions.append(p)
 if road_grid>=2:
  for road:Dictionary in roads:road["planning_support_extent"]=7.5 if road_grid==3 else 6.5
 return core.plan_streets(roads,junctions)

static func heights(core,points:PackedVector3Array)->PackedFloat32Array:
 return ClassDB.instantiate("NativeGenerationEarthworks").heights(core,points)

static func translated_recipe(source:Array,from:Vector3,to:Vector3)->Array:
 # Catalog recipes place immutable prefab resources on an integer translated
 # lattice. Share those resources within one search, not across editor sessions.
 var delta:=Vector3i(to)-Vector3i(from)
 var result:Array=[]
 for original:Dictionary in source:
  var lot:Dictionary=original.duplicate()
  lot.origin=Vector3i(original.origin)+delta
  if lot.has("street_z"):lot.street_z=float(original.street_z)+to.z-from.z
  result.append(lot)
 return result

static func plan(core,center:Vector3,roads:Array=[],variant:int=0,recipe:Array=[],default_layout:bool=false)->Dictionary:
 var source:Array=Lots.recipe(center,true) if recipe.is_empty() else recipe
 var descriptors:Array=[]
 for index in source.size():
  var lot:Dictionary=source[index].duplicate()
  lot.asset=source[(index+variant)%source.size()].asset
  var contract:=Contact.describe(lot.asset)
  if not contract.ok:return {"ok":false,"reason":contract.reason,"lots":[],"rejected":[lot.label]}
  lot.bounds=lot.asset.placement_bounds(lot.origin,lot.rotation)
  lot.samples=lot.asset.foundation_samples(lot.origin,lot.rotation,int(lot.asset.get_meta("site_sample_band",0)))
  lot.surface_offset=int(lot.asset.get_meta("site_surface_offset",0))
  var local_bounds:AABB=lot.asset.placement_bounds(Vector3i.ZERO,0)
  var entrance:Vector3=lot.asset.get_meta("site_entrance",Vector3(0.5,lot.surface_offset,local_bounds.end.z+0.5))
  for turn in lot.rotation:entrance=Vector3(1-entrance.z,entrance.y,entrance.x)
  lot.entrance_local=entrance
  lot.access_points=PackedVector3Array()
  lot.separate_access=lot.asset.has_meta("vehicle_entrances")
  lot.garage_access_planned=lot.get("general_access",false) and lot.asset.has_meta("garage_entrance")
  for access:Vector3 in lot.asset.get_meta("vehicle_entrances",PackedVector3Array()):
   for turn in lot.rotation:access=Vector3(1-access.z,access.y,access.x)
   lot.access_points.append(access)
  if lot.asset.has_meta("garage_entrance"):
   var access:Vector3=lot.asset.get_meta("garage_entrance")
   for turn in lot.rotation:access=Vector3(1-access.z,access.y,access.x)
   lot.access_points.append(access)
  descriptors.append(lot)
 var result:Dictionary=core.plan_lots(center,descriptors,roads,recipe.is_empty() or default_layout)
 for lot:Dictionary in result.get("lots",[]):
  var earthwork_survey:Dictionary=lot.survey.duplicate()
  earthwork_survey.grade-=Contact.inset(lot.asset)
  lot.quality=Quality.site(earthwork_survey,lot.label)
  if lot.quality.status!="pass":
   result.ok=false;result.rejected.append({"label":lot.label,"reason":"Inset foundation exceeds terrain budget"})
  lot["access_quality"]=_access_quality(core,lot) if not roads.is_empty() else {"status":"unreviewed","reason":"No road network supplied"}
  if not roads.is_empty() and lot.access_quality.status!="pass":
   result.ok=false;result.rejected.append({"label":lot.label,"reason":"Prepared approach exceeds terrain budget"})
 return result

static func _access_quality(core,lot:Dictionary)->Dictionary:
 return ClassDB.instantiate("NativeGenerationEarthworks").access_quality(core,access_segments(lot))

static func access_segments(lot:Dictionary)->Array:
 var paths:Array=[lot.entrance.segment]+lot.get("vehicle_paths",[])
 if lot.asset.has_meta("garage_entrance") and not lot.get("garage_access_planned",false):
  var start:Vector3=lot.asset.get_meta("garage_entrance")
  for turn in lot.rotation:start=Vector3(1-start.z,start.y,start.x)
  paths.append({"start":start+Vector3(lot.origin),"finish":lot.entrance.segment.finish,"half_width":2.5})
 var segments:Array=[]
 for index in paths.size():
  var path:Dictionary=paths[index]
  var start:Vector3=path.start-Vector3.UP*Contact.inset(lot.asset)
  var finish:Vector3=path.finish
  var direction:=Vector3(finish.x-start.x,0,finish.z-start.z)
  var landing_distance:=clampf(direction.length()*.2,1.0,1.5) if index==0 and lot.asset.has_meta("trader_anchor") and direction.length()>=2.0 else 0.0
  if landing_distance>0:start.y=path.start.y
  var landing:Vector3=start+direction.normalized()*landing_distance
  var material:=1 if index==0 else 4
  if start.distance_to(landing)>.05:segments.append(_approach(start,landing,path.half_width,material))
  segments.append(_approach(landing,finish,path.half_width,material))
 return segments

# Planning reservations come from the same native world instance being surveyed.
# They are exclusions, never public map markers or evidence of baked construction.
static func reservations(core,origin:Vector3)->Dictionary:
 var result:Array[Rect2]=[]
 var lakes:PackedByteArray=core.execute(Codec.command(27))
 if not Codec.reply_ok(lakes) or lakes.size()<16:return {"ok":false}
 var count:int=lakes.decode_u32(12)
 if count>64 or lakes.size()!=16+count*44:return {"ok":false}
 for i in count:
  var at:int=16+i*44;var spacing:float=lakes.decode_float(at+24)
  var low:=Vector2(lakes.decode_float(at),lakes.decode_float(at+8))
  var size:=Vector2(lakes.decode_u32(at+12),lakes.decode_u32(at+20))*spacing
  # Preserve the catalog volume and a 12 m shore/access margin.
  result.append(Rect2(low,size).grow(12))
 var sites:PackedByteArray=core.execute(Codec.command(34))
 if not Codec.reply_ok(sites) or sites.size()!=168:return {"ok":false}
 var owner:=-1;var closest:=INF
 var description:PackedByteArray=core.execute(Codec.command(25))
 var distributed:bool=Codec.reply_ok(description) and description.size()>=20 and description.decode_u32(12)>=24
 for i in 5:
  var at:int=16+i*20
  var point:=Vector2(sites.decode_float(at),sites.decode_float(at+8))
  var distance:float=point.distance_squared_to(Vector2(origin.x,origin.z))
  if distance<closest:closest=distance;owner=i
 for i in 5:
  if i==owner or distributed:continue
  var at:int=16+i*20
  var point:=Vector2(sites.decode_float(at),sites.decode_float(at+8))
  var radius:float=sites.decode_float(at+12)+32
  result.append(Rect2(point-Vector2.ONE*radius,Vector2.ONE*radius*2))
 var mine:PackedByteArray=core.execute(Codec.command(35))
 if not Codec.reply_ok(mine) or mine.size()!=76:return {"ok":false}
 var low:=Vector2(mine.decode_float(44),mine.decode_float(52))
 var high:=Vector2(mine.decode_float(56),mine.decode_float(64))
 result.append(Rect2(low,high-low).grow(12))
 var entrance:=Vector2(mine.decode_float(32),mine.decode_float(40))
 result.append(Rect2(entrance-Vector2(16,16),Vector2(32,32)))
 return {"ok":true,"areas":result,"owner":owner,"distributed":distributed}

static func footprint_clear(bounds:AABB,reserved:Array)->bool:
 var footprint:=Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))
 for area:Rect2 in reserved:
  if footprint.intersects(area):return false
 return true

static func locate(core,center:Vector3,occupied:Array=[],search_area:Rect2=Rect2(),recipe_provider:Callable=Callable(),street_provider:Callable=Callable(),envelope:Vector2=Vector2(150,200),road_grid:int=0,global_search:bool=false,site_gate:Callable=Callable(),translated_streets:bool=false)->Dictionary:
 var protected:Dictionary=reservations(core,center)
 if not protected.ok:return {"ok":false,"reason":"Native region reservations unavailable","attempts":0}
 for bounds:AABB in occupied:
  protected.areas.append(Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z)).grow(12))
 var attempts:=0;var reasons:Dictionary={};var best_missing:=12;var grid_rejections:=0
 var timing:Dictionary={"streets":0,"lots":0,"grid":0,"earthworks":0,"connection":0};var trials:=0
 var measured:=Time.get_ticks_usec()
 var lot_rejections:Dictionary={}
 var candidates:Array=[]
 if translated_streets:
  var source_roads:Array=street_provider.call(Vector3.ZERO)
  if road_grid>=2:
   for road:Dictionary in source_roads:road["planning_support_extent"]=7.5 if road_grid==3 else 6.5
  var ranked:Dictionary=core.plan_street_candidates(center,protected.areas,search_area,envelope,source_roads,protected.distributed,global_search)
  if not ranked.get("ok",false):return {"ok":false,"reason":"Native street candidate batch rejected","attempts":0}
  candidates=ranked.candidates;attempts=ranked.attempts;reasons=ranked.reasons
  timing.streets=Time.get_ticks_usec()-measured
 else:
  var offsets:Array=[0,-24,24,-48,48,-72,72,-96,96,-120,120,-144,144,-168,168,-192,192,-216,216,-240,240,-264,264,-288,288]
  if protected.distributed:
   for distance in range(312,433,24):offsets.append(-distance);offsets.append(distance)
  var centers:Array=[]
  if global_search:
   for x in range(120,1881,24):
    for z in range(120,1881,24):centers.append(Vector3(x,0,z))
  else:
   for dx in offsets:
    for dz in offsets:centers.append(center+Vector3(dx,0,dz))
  for candidate:Vector3 in centers:
   if candidate.x<120 or candidate.z<120 or candidate.x>1880 or candidate.z>1880:continue
   if search_area.has_area() and not search_area.has_point(Vector2(candidate.x,candidate.z)):continue
   attempts+=1
   # Conservative recipe envelope includes shifted plots, paths and shoulders.
   if not footprint_clear(AABB(candidate-Vector3(envelope.x*.5,0,envelope.y*.5),Vector3(envelope.x,256,envelope.y)),protected.areas):
    reasons["Reserved lake, POI or neighboring site"]=int(reasons.get("Reserved lake, POI or neighboring site",0))+1;continue
   measured=Time.get_ticks_usec()
   var roads:Dictionary=streets(core,candidate,street_provider.call(candidate) if street_provider.is_valid() else [],road_grid)
   timing.streets+=Time.get_ticks_usec()-measured
   if not roads.ok:
    reasons[roads.reason]=int(reasons.get(roads.reason,0))+1;continue
   # A permitted excavation is not necessarily a desirable location. Rank all
   # bounded candidates before trying buildings; prefer little ground disturbance.
   var cost:float=roads.mean_earthwork+0.3*(roads.max_cut+roads.max_fill)+0.001*center.distance_to(candidate)
   candidates.append({"center":candidate,"roads":roads,"cost":cost,"order":attempts})
  candidates.sort_custom(func(a:Dictionary,b:Dictionary):return a.cost<b.cost if a.cost!=b.cost else a.order<b.order)
 var source_center:Vector3=candidates[0].center if not candidates.is_empty() else center
 var recipe_started:=Time.get_ticks_usec()
 var source:Array=recipe_provider.call(source_center) if recipe_provider.is_valid() else Lots.recipe(source_center,true)
 var recipe_usec:=Time.get_ticks_usec()-recipe_started
 if "--plan-diagnostics" in OS.get_cmdline_user_args():print("LOT_SEARCH_CANDIDATES count=",candidates.size()," recipe_builds=1 recipe_ms=",recipe_usec/1000.0)
 for candidate:Dictionary in candidates:
  var recipe:Array=translated_recipe(source,source_center,candidate.center)
  for variant in range(1 if recipe_provider.is_valid() else (12 if protected.distributed else 4)):
   trials+=1;measured=Time.get_ticks_usec()
   var lots:Dictionary=plan(core,candidate.center,candidate.roads.segments,variant,recipe,not recipe_provider.is_valid())
   timing.lots+=Time.get_ticks_usec()-measured
   best_missing=mini(best_missing,lots.rejected.size())
   for rejected:Variant in lots.rejected:
    var label:String=str(rejected.get("label",rejected)) if rejected is Dictionary else str(rejected)
    lot_rejections[label]=int(lot_rejections.get(label,0))+1
   for label:Variant in lots.get("rejection_reasons",{}):
    for reason:Variant in lots.rejection_reasons[label]:
     var key:=str(label)+" / "+str(reason)
     lot_rejections[key]=int(lot_rejections.get(key,0))+int(lots.rejection_reasons[label][reason])
   if lots.ok:
    var checked:Dictionary={"ok":true,"lots":lots.lots,"roads":candidate.roads.segments}
    measured=Time.get_ticks_usec()
    var fits:=grid_roads_fit(core,checked,road_grid)
    timing.grid+=Time.get_ticks_usec()-measured
    if not fits:grid_rejections+=1;continue
    measured=Time.get_ticks_usec()
    var works:Dictionary=earthworks(checked)
    timing.earthworks+=Time.get_ticks_usec()-measured
    if not works.ok or not footprint_clear(works.bounds,protected.areas):continue
    var accepted:Dictionary={"ok":true,"center":candidate.center,"lots":lots.lots,"roads":candidate.roads.segments,"attempts":attempts,"variant":variant,"reservation_owner":protected.owner,
    "site_cost":candidate.cost,"mean_earthwork":candidate.roads.mean_earthwork,"max_cut":candidate.roads.max_cut,"max_fill":candidate.roads.max_fill,"ranked_candidates":candidates.size()}
    if site_gate.is_valid():
     measured=Time.get_ticks_usec()
     var connection:Dictionary=site_gate.call(accepted)
     timing.connection+=Time.get_ticks_usec()-measured
     if not connection.get("ok",false):
      reasons["No safe connection to accepted city streets"]=int(reasons.get("No safe connection to accepted city streets",0))+1;continue
     accepted["site_connection"]=connection
    if "--plan-diagnostics" in OS.get_cmdline_user_args():print("LOT_SEARCH_PROFILE ",JSON.stringify({"center":center,"trials":trials,"microseconds":timing}))
    return accepted
 return {"ok":false,"reason":"No complete terrain-fitting layout in bounded search","attempts":attempts,"road_rejections":reasons,"lot_rejections":lot_rejections,"best_missing":best_missing,"grid_rejections":grid_rejections,"street_candidates":candidates.size()}

# Validate the same support envelope used by final regional normalization while
# alternative site candidates are still available. Never weaken cut/fill limits.
static func grid_roads_fit(core:RefCounted,site:Dictionary,road_grid:int)->bool:
 if road_grid<2:return true
 var roads:Array=[]
 for road:Dictionary in site.roads:
  var record:=road.duplicate()
  if road_grid==3:
   var support:=road_support(road)
   record["support_half_width"]=support.half_width;record["support_shoulder"]=support.shoulder
  roads.append(record)
 var protected:Array=load("res://addons/world_runtime/road_normalization.gd").protected_areas([site])
 return core.fit_road_network(roads,protected,road_grid==3).get("ok",false)

static func road_support(road:Dictionary)->Dictionary:
 var support:Dictionary=Lots._segment(road.start,road.finish,5.5,3,4,2,1)
 support["coefficients"]=road.coefficients;support["curve_index"]=road.curve_index
 return support

static func earthworks(plan:Dictionary,merge_rows:bool=true)->Dictionary:
 if not plan.get("ok",false):return {"ok":false,"reason":"Incomplete layout"}
 var segments:Array=[];var bounds:=AABB();var first:=true
 for lot:Dictionary in plan.lots:
  var foundation:Dictionary=preload("res://addons/structures/site_plan.gd").foundation(lot.asset,lot.origin,lot.rotation,int(lot.survey.grade),24.0)
  if not foundation.ok:return foundation
  for strip:Dictionary in foundation.segments:
   # Only the surveyed 2m fill / 3m cut is needed. Keep transition shoulders
   # local so one building's foundation cannot flatten adjacent streets.
   var bed:Dictionary=Lots._segment(strip.start,strip.finish,strip.half_width,3,4,4,1)
   bed["rectangular"]=true
   segments.append(bed)
 for lot:Dictionary in plan.lots:
  segments.append_array(access_segments(lot))
 for road:Dictionary in plan.roads:
  segments.append(road_support(road))
 for road:Dictionary in plan.roads:
  var segment:Dictionary=Lots._segment(road.start,road.finish,road.half_width,3,4,0,4)
  segment["coefficients"]=road.coefficients;segment["curve_index"]=road.curve_index
  segments.append(segment)
 var access:Array=[]
 for lot:Dictionary in plan.lots:
  var paths:Array=[lot.entrance.segment]+lot.get("vehicle_paths",[])
  if lot.asset.has_meta("garage_entrance") and not lot.get("garage_access_planned",false):
   var start:Vector3=lot.asset.get_meta("garage_entrance")
   for turn in lot.rotation:start=Vector3(1-start.z,start.y,start.x)
   paths.append({"start":start+Vector3(lot.origin),"finish":lot.entrance.segment.finish,"half_width":2.5})
  for path:Dictionary in paths:
   var low:Vector3=path.start.min(path.finish)
   var high:Vector3=path.start.max(path.finish)
   access.append(Rect2(Vector2(low.x,low.z),Vector2(high.x-low.x,high.z-low.z)).grow(float(path.half_width)))
 var pavement:Dictionary={"ok":true,"records":PackedInt32Array(),"beds":[]}
 if not plan.roads.is_empty():pavement=ClassDB.instantiate("NativeBlockPrefab").plan_paving(plan.roads,access)
 if not pavement.get("ok",false):return pavement
 plan["block_paving"]=pavement
 segments.append_array(pavement.beds)
 # Underground clearance is part of the master plan, after all surface grading
 # and before any building is published. Later road support must not refill it.
 for lot:Dictionary in plan.lots:
  if not lot.asset.get_meta("cellar_clearance",false) and lot.asset.get_meta("cellar_volumes",[]).is_empty():continue
  var site=preload("res://addons/structures/site_plan.gd")
  var foundation:Dictionary=site.foundation(lot.asset,lot.origin,lot.rotation,int(lot.survey.grade))
  var complete:Dictionary=site.prepare(lot.asset,lot.origin,lot.rotation,int(lot.survey.grade))
  if not foundation.ok or not complete.ok:return {"ok":false,"reason":"Cellar preparation failed"}
  segments.append_array(complete.segments.slice(foundation.segments.size()))
 # Authoritative block shapes compile their own final soil exclusion volumes.
 # These native cuts run after every bed, road and cellar edit, before placement.
 for lot:Dictionary in plan.lots:
  var contact:Dictionary=lot.asset.terrain_surface_clearance(lot.origin,lot.rotation,int(lot.asset.get_meta("site_sample_band",0)),merge_rows)
  if not contact.ok:return contact
  segments.append_array(contact.segments)
 var paving_asset:Resource=ClassDB.instantiate("NativeBlockPrefab")
 if not paving_asset.configure(pavement.records):return {"ok":false,"reason":"Invalid paving geometry"}
 var paving_contact:Dictionary=paving_asset.terrain_surface_clearance(Vector3i.ZERO,0,4095,merge_rows)
 if not paving_contact.ok:return paving_contact
 segments.append_array(paving_contact.segments)
 for segment:Dictionary in segments:
  bounds=segment.bounds if first else bounds.merge(segment.bounds);first=false
 return {"ok":true,"segments":segments,"bounds":bounds}

static func _approach(start:Vector3,finish:Vector3,width:float,material:int)->Dictionary:
 var bed:=Lots._segment(start,finish,width,3,4,1,material)
 bed["level_caps"]=true
 return bed
