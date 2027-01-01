extends RefCounted
const VERSION:=61
const Places=preload("res://addons/addon_places/runtime/registry.gd")
const Watchtowers=preload("res://addons/exploration/watchtower_sites.gd")
const Exploration=preload("res://addons/exploration/cave_layouts.gd")
const Civic=preload("res://addons/structures/civic_catalog.gd")
const LIMIT:=32*1024*1024
const Recipe=preload("res://addons/world_runtime/world_recipe.gd")
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
const Planner=preload("res://addons/structures/terrain_lot_planner.gd")
const Lots=preload("res://addons/structures/northern_lots.gd")
const Market=preload("res://addons/structures/central_market.gd")
const Survey=preload("res://addons/world_runtime/survey_cache.gd")
const Routes=preload("res://addons/structures/regional_route_planner.gd")
const City=preload("res://addons/structures/city_catalog.gd")
const Crossings=preload("res://addons/structures/lake_crossings.gd")
const Metropolis=preload("res://addons/structures/metropolis_catalog.gd")
# Hash loaded content: exported .tres paths are remapped to binary resources.
# Include planning metadata (entrances, surface offsets, trader anchor), not just cells.
static func prefab_fingerprint(asset:Resource)->String:
 return ClassDB.instantiate("NativeGenerationEarthworks").prefab_fingerprint(asset)
static func canonical_value(value:Variant)->Variant:
 return ClassDB.instantiate("NativeGenerationEarthworks").canonical_value(value)
static func read_plan(path:String,key:String,profile:Dictionary={})->Dictionary:
 var began:=Time.get_ticks_usec()
 var file:=FileAccess.open(path,FileAccess.READ)
 if file==null or file.get_length()<40 or file.get_length()>LIMIT:return {}
 var checksum:=file.get_buffer(32);var bytes:=file.get_buffer(file.get_length()-32)
 if Survey.digest(bytes)!=checksum:return {}
 var value=bytes_to_var(bytes)
 if not value is Dictionary or value.get("recipe_key")!=key or value.get("recipe_version")!=VERSION or not value.get("ok",false):return {}
 if not value.get("sites") is Array or value.sites.is_empty() or value.sites.size()>9:return {}
 profile["decode_ms"]=(Time.get_ticks_usec()-began)/1000.0
 began=Time.get_ticks_usec()
 var recipes:Dictionary={}
 for site:Dictionary in value.sites:
  if site.recipe_kind not in ["market","neighborhood","city","civic","metropolis"]:return {}
  var legacy:bool=value.get("legacy_civic_review",false)
  var recipe_id:String="%s:%d:%d:%d"%[site.recipe_kind,int(legacy),int(site.get("introduction_home",false)),int(site.get("metro_block",-1))]
  var reused:bool=recipes.has(recipe_id)
  if not reused:
   # Only the asset definitions are reused. Origins, grades, roads and variants
   # remain those of the validated cache; these factories use center for placement.
   recipes[recipe_id]=Metropolis.recipe(site.center,int(site.metro_block),int(site.get("region_profile",1))) if site.recipe_kind=="metropolis" else Civic.recipe(site.center,legacy,site.get("introduction_home",false)) if site.recipe_kind=="civic" else City.recipe(site.center) if site.recipe_kind=="city" else (Market.recipe(site.center,legacy) if site.recipe_kind=="market" else Lots.recipe(site.center,true,legacy))
   profile["recipe_builds"]=int(profile.get("recipe_builds",0))+1
  else:profile["recipe_reuses"]=int(profile.get("recipe_reuses",0))+1
  var source:Array=recipes[recipe_id]
  if site.lots.size()!=source.size():return {}
  var copies:Dictionary={}
  for index in site.lots.size():
   var asset:Resource=source[(index+int(site.get("variant",0)))%source.size()].asset
   if reused:
    # Preserve within-recipe aliases but isolate mutable Resources across sites.
    var identity:int=asset.get_instance_id()
    if not copies.has(identity):copies[identity]=asset.duplicate(true)
    asset=copies[identity]
   site.lots[index].asset=asset
 value.plan=value.sites[0];value.market=value.sites[1] if value.options.settlements>1 else {}
 value["plan_digest"]=checksum.hex_encode();value["cache_hit"]=true
 value["mineral_plan_ms"]=0.0
 profile["hydrate_ms"]=(Time.get_ticks_usec()-began)/1000.0
 return value
static func build(seed_value:int,generator:int,options:Dictionary,folder:String,layout_variant:int=0,progress:RefCounted=null,civic_review:bool=false,rejected_intro_sites:Array=[],context:Dictionary={},covered_places:bool=Places.ENABLED,review_marker:int=0)->Dictionary:
 var started:=Time.get_ticks_usec()
 var cache_profile:Dictionary={}
 var encoded:=Recipe.encode(options)
 const Starts=preload("res://addons/world_runtime/introduction_spawn.gd")
 var start_id:String=options.get("start_id","")
 if not start_id.is_empty():
  var reason:=Starts.unavailable(start_id,generator,int(options.get("profile",0)))
  if not reason.is_empty():return {"ok":false,"reason":reason}
 if int(options.get("profile",0)) ==1 and int(options.get("introduction",0))!=0:return {"ok":false,"reason":"Metropolis uses its city start; the trader introduction belongs to the expedition recipe"}
 if encoded.is_empty() or seed_value<0 or seed_value>2147483647 or generator not in [17,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38]:return {"ok":false,"reason":"Unsupported world recipe"}
 if progress!=null:progress.record("Checking the binary placement-plan cache",0,0,"Seed %d / terrain %d / recipe v%d"%[seed_value,generator,VERSION])
 if int(options.get("profile",0))==2 and generator not in [36,37,38]:return {"ok":false,"reason":"Inhabited island requires its island terrain profile"}
 var core:RefCounted
 var key:String
 var path:String
 var lake_audit:Dictionary
 var place_entries:Array=context.get("place_entries",[])
 if context.is_empty() and covered_places and not civic_review and generator>=29:
  place_entries=Places.select_sites(generator,review_marker,start_id)
 if context.is_empty():
  core=ClassDB.instantiate("TerrainCore")
  var suffix:="template_release" if core.build_variant()=="template_release" else "template_debug"
  var terrain_library:="res://addons/volumetric_terrain/bin/terrain_core.windows.template_release.x86_64.dll" if suffix=="template_release" else "res://addons/volumetric_terrain/bin/terrain_core.windows.x86_64.dll"
  key="%d|%d|%d|%s|%s|%s"%[VERSION,seed_value,generator,encoded.hex_encode(),FileAccess.get_sha256(terrain_library),FileAccess.get_sha256("res://addons/structures/bin/structures.windows.%s.x86_64.dll"%suffix)]
  key+="|civic-r1" if civic_review else "|approved-e2-civic"
  if int(options.get("introduction",0))==1:key+="|"+FileAccess.get_sha256("res://addons/tf_vehicles/bin/vehicle_runtime.windows.%s.x86_64.dll"%suffix)
  key+="|"+FileAccess.get_sha256(Exploration.PATH)
  for mine_layout:Dictionary in Exploration.load_catalog():
   if mine_layout.id=="coal_mine":key+="|last_shift_stop_v3|"+prefab_fingerprint(Exploration.prefab(mine_layout))
  key+="|"+prefab_fingerprint(Watchtowers.asset())
  if not place_entries.is_empty():key+=Places.cache_key(place_entries)
  if not start_id.is_empty():key+="|first-entry-v1|"+start_id
  if not civic_review:
   for id:String in preload("res://addons/structures/expansion_catalog.gd").IDS:key+="|"+prefab_fingerprint(preload("res://addons/structures/expansion_catalog.gd").asset(id))
  if int(options.get("profile",0)) in [1,2]:
   for block in 3:
    for asset:Resource in Metropolis.sources(block):key+="|"+prefab_fingerprint(asset)
  if civic_review:
   for id:String in Civic.IDS:key+="|"+prefab_fingerprint(load("res://addons/structures/prefabs/civic_review_"+id+".tres"))
  path=folder.path_join("recipe_%d_%s.bin"%[VERSION,Survey.digest(key.to_utf8_buffer()).hex_encode()])
  cache_profile["identity_ms"]=(Time.get_ticks_usec()-started)/1000.0
  var cached:=read_plan(path,key,cache_profile) if not folder.is_empty() else {}
  if not cached.is_empty():cached["worker_ms"]=(Time.get_ticks_usec()-started)/1000.0;cached["cache_profile"]=cache_profile;return cached
  if not Codec.reply_ok(core.execute(Codec.command(6,[seed_value,generator]))):return {"ok":false,"reason":"Native terrain initialization failed"}
  lake_audit={}
  if generator>=32:
   var lakes:Dictionary=preload("res://addons/volumetric_terrain/generated_lakes.gd").describe(core,generator)
   lake_audit=core.survey_generated_lake_surfaces(lakes.records)
   lake_audit.erase("points")
   if not lake_audit.get("ok",false) or int(lake_audit.get("extensive_count",0))<3:return {"ok":false,"reason":"The landscape could not fit three connected long lakes","lake_audit":lake_audit}
  context.merge({"core":core,"key":key,"path":path,"lake_audit":lake_audit,"cache_profile":cache_profile})
  if not place_entries.is_empty():context["place_entries"]=place_entries
 else:
  core=context.core;key=context.key;path=context.path;lake_audit=context.lake_audit;cache_profile=context.cache_profile
  cache_profile["input_reuses"]=int(cache_profile.get("input_reuses",0))+1
 if not context.has("layout"):context["layout"]=preload("res://addons/volumetric_terrain/generated_layout.gd").describe(seed_value,16)
 var layout:Dictionary=context.layout
 var sites:Array=[];var occupied:Array=[];var works:Dictionary={"ok":true,"segments":[],"bounds":AABB()}
 var distributed:=generator>=24
 var introduction_home:bool=(start_id==Starts.FRONTIER or int(options.get("introduction",0))==1) and not civic_review and int(options.get("profile",0))!=2
 var road_grid:int=int(options.get("road_grid",0))
 var primary_civic:bool=civic_review or int(options.districts)==1
 var hints:Array=[3,4,2 if seed_value%2 else 1] if distributed else [3,0,1]
 if distributed and layout_variant%2==1:hints[2]=3-hints[2]
 for town in (0 if int(options.get("profile",0)) in [1,2] else options.settlements):
  if progress!=null:progress.record("Fitting settlement %d of %d"%[town+1,options.settlements],sites.size(),options.settlements*options.districts,"Native streets, foundation samples and entrances / layout pass %d / maximum fill 2 m, cut 3 m"%[layout_variant+1])
  var hint:Vector3=layout.sites[hints[town]].position
  var shift:=144 if distributed else 96
  if distributed or town==2:hint+=[Vector3.ZERO,Vector3(shift,0,0),Vector3(-shift,0,0),Vector3(0,0,-shift)][layout_variant]
  var search_area:=Rect2()
  if distributed and town==2:search_area=Rect2(Vector2(120 if hints[town]==1 else 1450,600),Vector2(430,800))
  var civic_occupied:=occupied+rejected_intro_sites
  var site:Dictionary=Planner.locate(core,hint,civic_occupied,search_area,Civic.recipe.bind(civic_review,introduction_home),Civic.streets,Vector2(180,224),road_grid) if town==0 and primary_civic else (Market.locate(core,hint,occupied[0],civic_review,road_grid) if town==1 else Planner.locate(core,hint,occupied,search_area,Callable(),Callable(),Vector2(150,200),road_grid))
  if distributed and not site.get("ok",false):
   if progress!=null:progress.record("Finding a terrain-fitting settlement across the region",town,options.settlements,"Bounded whole-region survey / same buildings, streets and cut/fill limits")
   site=Planner.locate(core,hint,civic_occupied,Rect2(),Civic.recipe.bind(civic_review,introduction_home),Civic.streets,Vector2(180,224),road_grid,true) if town==0 and primary_civic else (Market.locate(core,hint,occupied[0],civic_review,road_grid,true) if town==1 else Planner.locate(core,hint,occupied,Rect2(),Callable(),Callable(),Vector2(150,200),road_grid,true))
  if not site.get("ok",false):
   site["reason"]="Settlement %d: %s"%[town+1,site.get("reason","Site fitting failed")]
   return retry(seed_value,generator,options,folder,layout_variant,started,site,progress,civic_review,rejected_intro_sites,context) if distributed or town==2 else site
  site["recipe_kind"]="civic" if town==0 and primary_civic else ("market" if town==1 else "neighborhood");site["town"]=town;site["district"]=0;site["introduction_home"]=introduction_home and site.recipe_kind=="civic"
  var earthworks:=Planner.earthworks(site)
  if not earthworks.get("ok",false):return earthworks
  occupied.append(earthworks.bounds);sites.append(site)
  works.bounds=earthworks.bounds if sites.size()==1 else works.bounds.merge(earthworks.bounds)
  works.segments.append_array(earthworks.segments)
 for expansion in (0 if int(options.get("profile",0)) in [1,2] else options.settlements*(options.districts-1)):
  var town:int=expansion%options.settlements
  var district:int=1+expansion/options.settlements
  if progress!=null:progress.record("Expanding settlement %d of %d"%[town+1,options.settlements],sites.size(),options.settlements*options.districts,"Relocating independent districts around terrain, occupied lots, water and protected sites")
  var offset:Vector3=[Vector3(192,0,0),Vector3(0,0,192),Vector3(-192,0,0),Vector3(0,0,-192)][(layout_variant+district-1)%4]
  var hint:Vector3=sites[town].center+offset*(1 if town%2==0 else -1)
  if distributed:
   var spread:Vector3=Vector3(360 if district==1 else -360,0,0) if town<2 else Vector3(0,0,360 if district==1 else -360)
   hint=sites[town].center+spread
  var search_area:=Rect2()
  if distributed and options.settlements>1 and town<2 and district==1:search_area=Rect2(Vector2(1250,120 if town==0 else 1000),Vector2(630,880))
  var civic_district:bool=not primary_civic and town==0 and district==1
  var district_occupied:Array=occupied+rejected_intro_sites if civic_district else occupied
  var site:=locate_expansion(core,hint,district_occupied,search_area,district,civic_district,road_grid,introduction_home)
  if (options.districts==3 or distributed) and not site.get("ok",false):
   for direction in 4:
    var reach:=600 if distributed else 384
    var alternate:Vector3=[Vector3(reach,0,0),Vector3(0,0,reach),Vector3(-reach,0,0),Vector3(0,0,-reach)][(direction+layout_variant)%4]
    if search_area.has_area():alternate=Vector3(1680,0,440+direction*192 if town==0 else 1560-direction*192)-sites[town].center
    if progress!=null:progress.record("Finding space for district %d"%[district+1],direction,4,"Bounded alternate site search / unchanged 2 m fill and 3 m cut limits")
    site=locate_expansion(core,sites[town].center+alternate,district_occupied,search_area,district,civic_district,road_grid,introduction_home)
    if site.get("ok",false):break
  if distributed and search_area.has_area() and not site.get("ok",false):
   search_area=Rect2(Vector2(1000,120 if town==0 else 1000),Vector2(880,880))
   site=locate_expansion(core,Vector3(1440,0,560 if town==0 else 1440),district_occupied,search_area,district,civic_district,road_grid,introduction_home)
  if distributed and not site.get("ok",false):
   if progress!=null:progress.record("Relocating a district to suitable terrain",sites.size(),options.settlements*options.districts,"Bounded whole-region survey / preserve every requested district")
   site=locate_expansion(core,hint,district_occupied,Rect2(),district,civic_district,road_grid,introduction_home,true)
  if not site.get("ok",false):
   site["reason"]="Settlement %d district %d: %s"%[town+1,district+1,site.get("reason","Site fitting failed")]
   site["hint"]=hint;site["search_area"]=search_area
   return retry(seed_value,generator,options,folder,layout_variant,started,site,progress,civic_review,rejected_intro_sites,context)
  site["recipe_kind"]="civic" if civic_district else ("city" if district==1 else "neighborhood");site["town"]=town;site["district"]=district;site["introduction_home"]=introduction_home and civic_district
  var earthworks:=Planner.earthworks(site)
  if not earthworks.get("ok",false):return earthworks
  occupied.append(earthworks.bounds);sites.append(site);works.bounds=works.bounds.merge(earthworks.bounds);works.segments.append_array(earthworks.segments)
 if int(options.get("profile",0)) in [1,2]:
  var metropolitan:=Metropolis.locate(core,road_grid,layout_variant,progress,int(options.get("profile",1)),seed_value)
  if not metropolitan.get("ok",false):return retry(seed_value,generator,options,folder,layout_variant,started,metropolitan,progress,civic_review,rejected_intro_sites,context)
  sites=metropolitan.sites;occupied=metropolitan.occupied;works=metropolitan.works
 if introduction_home:
  var spawn:=preload("res://addons/world_runtime/introduction_spawn.gd").select(sites)
  if not spawn.ok:return retry(seed_value,generator,options,folder,layout_variant,started,spawn,progress,civic_review,rejected_intro_sites,context)
 var protected:=Planner.reservations(core,layout.sites[hints[0]].position)
 if not protected.get("ok",false):return {"ok":false,"reason":"Native route reservations unavailable"}
 var reserved:Array=protected.areas.duplicate()
 for town in mini(int(options.settlements),hints.size()):
  var hint:Dictionary=layout.sites[hints[town]]
  reserved.erase(Rect2(Vector2(hint.position.x,hint.position.z)-Vector2.ONE*(hint.radius+32),Vector2.ONE*(hint.radius+32)*2))
 if options.districts==3 or distributed:
  for site:Dictionary in sites:
   if not site.has("reservation_owner"):continue
   var claimed:Dictionary=layout.sites[int(site.reservation_owner)]
   reserved.erase(Rect2(Vector2(claimed.position.x,claimed.position.z)-Vector2.ONE*(claimed.radius+32),Vector2.ONE*(claimed.radius+32)*2))
 var building_count:=0
 for site:Dictionary in sites:
  for lot:Dictionary in site.lots:
   var bounds:AABB=lot.bounds
   reserved.append(Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z)).grow(2));building_count+=1
 if progress!=null:progress.record("Selecting regional road exits")
 var exits:Array=[];var streets:Array=[]
 for site:Dictionary in sites:
  var points:=PackedVector3Array(Routes.arrival_points(site,reserved,true))
  for point:Vector3 in Routes.arrival_points(site,reserved,false):
   if not points.has(point):points.append(point)
  exits.append(points);streets.append_array(site.roads)
 if progress!=null:progress.record("Connecting %d districts and planning offroads"%sites.size(),0,0,"Native A* / shared crossing grades / up to %d wilderness trails"%[options.trails*sites.size()])
 var network:Dictionary=core.plan_region_network(exits,reserved,options.network,options.trails,seed_value,streets,7.5 if int(options.get("profile",0)) in [1,2] else 5.0)
 if not network.get("ok",false):return retry(seed_value,generator,options,folder,layout_variant,started,network,progress,civic_review,rejected_intro_sites,context)
 var normalization:Dictionary={"enabled":false}
 if int(options.get("road_grid",0))>0:
  if progress!=null:progress.record("Planning build-friendly road grades",0,0,("Native footprint rules" if int(options.road_grid)==3 else "Native connected grades" if int(options.road_grid)==2 else "Native road normalization")+" / protected entrances / full-width cut and fill survey")
  var connected:bool=int(options.road_grid)>=2
  var exclusions:=reserved.duplicate()
  var network_mode:int=options.network
  for attempt in range(9):
   normalization=preload("res://addons/world_runtime/road_normalization.gd").apply(core,sites,network,connected,int(options.road_grid)==3)
   if normalization.get("ok",false):break
   if "--plan-diagnostics" in OS.get_cmdline_user_args():
    var failed_road:Dictionary=normalization.get("failed_road",{})
    print("REGION_GRADE_REJECTION ",JSON.stringify({"reason":normalization.get("reason",""),"position":str(normalization.get("position","")),"owner":failed_road.get("normalization_owner",0),"start":str(failed_road.get("start","")),"finish":str(failed_road.get("finish","")),"reroute":normalization.has("reroute_position")}))
   if not connected:return normalization
   if not normalization.has("reroute_position") or attempt%3==2:
    if network_mode==0:return retry(seed_value,generator,options,folder,layout_variant,started,normalization,progress,civic_review,rejected_intro_sites,context)
    network_mode-=1;exclusions=reserved.duplicate()
    if progress!=null:progress.record("Rejecting optional road loops that exceed terrain limits",options.network-network_mode,options.network,"All districts still required / no relaxation of earthworks or crossing rules")
   else:
    var failed:Vector3=normalization.reroute_position
    exclusions.append(Rect2(Vector2(failed.x-4,failed.z-4),Vector2(8,8)))
    if progress!=null:progress.record("Replanning a road that failed its terrain limits",attempt+1,9,"Connected grades / alternate native corridor / no silent fallback")
   network=core.plan_region_network(exits,exclusions,network_mode,options.trails,seed_value,streets,7.5 if int(options.get("profile",0)) in [1,2] else 5.0)
   if not network.get("ok",false):return retry(seed_value,generator,options,folder,layout_variant,started,network,progress,civic_review,rejected_intro_sites,context)
  if not normalization.get("ok",false):return retry(seed_value,generator,options,folder,layout_variant,started,normalization,progress,civic_review,rejected_intro_sites,context)
  network["accepted_network_mode"]=network_mode
  network["optional_loops_reduced"]=network_mode<int(options.network)
  normalization["reroute_exclusions"]=exclusions.size()-reserved.size()
  normalization["enabled"]=true
  works={"ok":true,"segments":[],"bounds":AABB()}
  for site:Dictionary in sites:
   var normalized_works:=Planner.earthworks(site)
   if not normalized_works.get("ok",false):return normalized_works
   works.bounds=normalized_works.bounds if works.segments.is_empty() else works.bounds.merge(normalized_works.bounds)
   works.segments.append_array(normalized_works.segments)
 if not network.links.is_empty():works.segments=network.segments+works.segments;works.bounds=works.bounds.merge(network.bounds)
 var result:Dictionary={"ok":true,"version":3,"recipe_version":VERSION,"legacy_civic_review":civic_review,"recipe_key":key,"seed":seed_value,"generator":generator,"options":options.duplicate(),"sites":sites,"connection":network if not network.links.is_empty() else {},"works":works,"building_count":building_count,"network":network}
 result["lake_audit"]=lake_audit
 if generator>=32:
  var paving_inputs:Array=[]
  for site:Dictionary in sites:paving_inputs.append(site.block_paving.records)
  var paving:Dictionary=Recipe.codec().coalesce_paving(paving_inputs)
  if not paving.get("ok",false):return {"ok":false,"reason":paving.get("reason","Invalid shared sidewalks")}
  for index in sites.size():
   sites[index].block_paving.records=paving.regions[index]
   sites[index].block_paving.tiles=int(paving.regions[index].size()/4)
  paving.erase("regions");result["paving_audit"]=paving
 result["layout_variant"]=layout_variant
 result["road_normalization"]=normalization
 var bridge_navigation:=[]
 if generator>=28:
  if progress!=null:progress.record("Surveying bridges and bank paths",0,0,"Two large crossings and one small footbridge required" if int(options.get("profile",0)) in [1,2] else "Native dry-bank and slope checks / at most two destructible timber crossings")
  var bridge_roads:Array=network.segments.duplicate()
  for site:Dictionary in sites:bridge_roads.append_array(site.roads)
  var bridge_plan:=Crossings.build(core,bridge_roads,reserved,int(options.get("profile",0)) in [1,2])
  if not bridge_plan.get("ok",false):return bridge_plan
  result["bridges"]=bridge_plan.bridges;result["bridge_rejections"]=bridge_plan.rejected
  bridge_navigation=bridge_plan.navigation
  for path_segment:Dictionary in bridge_plan.segments:works.segments.append(path_segment);works.bounds=works.bounds.merge(path_segment.bounds)
 if int(options.get("profile",0)) in [1,2]:
  result["metropolis_audit"]=Recipe.codec().audit_island(sites,result.get("bridges",[])) if int(options.get("profile",0))==2 else Metropolis.audit(sites,result.get("bridges",[]))
  if not result.metropolis_audit.ok:
   if "--plan-diagnostics" in OS.get_cmdline_user_args():print("METROPOLIS_AUDIT_REJECTION ",JSON.stringify(result.metropolis_audit))
   return retry(seed_value,generator,options,folder,layout_variant,started,{"ok":false,"reason":"Metropolis content, bridge or regional coverage requirements were not met","metropolis_audit":result.metropolis_audit},progress,civic_review,rejected_intro_sites,context)
 if generator>=29:
  if progress!=null:progress.record("Fitting small mines and caves",0,0,"Native bounded hillside search / authored rooms / roof cover and dry approaches")
  var layouts:=Exploration.load_catalog()
  if layouts.is_empty():return {"ok":false,"reason":"Invalid exploration layout catalog"}
  var road_stops:=PackedVector3Array()
  var journey:RefCounted
  var trader:=Vector3.INF
  var roads:Dictionary={}
  if int(options.get("introduction",0))==1:
   journey=ClassDB.instantiate("NativeRoadJourney")
   roads=navigation_metadata(sites,network,seed_value)
   roads.roads.append_array(bridge_navigation)
   if not journey.configure(roads.roads,12).get("ok",false):return {"ok":false,"reason":"Expedition road graph unavailable"}
   for place:Dictionary in roads.places:
    if place.id==250:trader=place.position;break
   var stop_survey:Dictionary=journey.round_trip_stops(trader,80)
   if not stop_survey.get("ok",false):return retry(seed_value,generator,options,folder,layout_variant,started,{"ok":false,"reason":"Trader route survey failed: "+str(stop_survey.get("reason","unavailable"))},progress,civic_review,rejected_intro_sites,context)
   road_stops=stop_survey.stops
   if "--plan-diagnostics" in OS.get_cmdline_user_args():
    var physical_component:PackedVector3Array=journey.connected_stops(trader,80)
    var component_bounds:=AABB(physical_component[0],Vector3.ZERO) if not physical_component.is_empty() else AABB()
    for stop:Vector3 in physical_component:component_bounds=component_bounds.expand(stop)
    print("ROAD_COMPONENT_DIAGNOSTIC ",{"stops":physical_component.size(),"bounds":component_bounds,"frontiers":stop_survey.get("frontiers",[])})
    var stop_bounds:=AABB(road_stops[0],Vector3.ZERO) if not road_stops.is_empty() else AABB()
    for stop:Vector3 in road_stops:stop_bounds=stop_bounds.expand(stop)
    print("MINE_STOP_DIAGNOSTIC ",{"seed":seed_value,"terrain":generator,"variant":layout_variant,"legal_stops":road_stops.size(),"physical_stops":journey.get_stops().size(),"bounds":stop_bounds,"trader":trader,"states":stop_survey.states})
   if progress!=null:progress.record("Finding mine access with a return route",road_stops.size(),journey.get_stops().size(),"Surveying only stops the trader can drive to and return from")
   if road_stops.is_empty() and int(options.get("profile",0))!=2:return retry(seed_value,generator,options,folder,layout_variant,started,{"ok":false,"reason":"The trader needs road stops with a legal forward route out and back"},progress,civic_review,rejected_intro_sites,context)
  var exploration:Dictionary={}
  var connected:bool=journey==null
  var route_reason:="No terrain-fitted coal mine near a connected road"
  # A connected road component can contain dead-end stops. Reject the stop,
  # then resurvey other approaches before discarding the whole settlement plan.
  var island:bool=int(options.get("profile",0))==2
  for access_attempt in (2 if island else 8):
   if island and (access_attempt==1 or road_stops.is_empty()):
    # Remote island mines can be well beyond the road network. Keep the
    # expedition and its supplies without advertising a nonexistent ride.
    exploration=core.plan_exploration_sites(layouts,reserved,works.segments)
    connected=exploration.get("ok",false) and exploration.sites.any(func(s:Dictionary):return s.id=="coal_mine")
    if connected:break
    route_reason="Island has no suitable Blackridge hillside."
    break
   exploration=core.plan_exploration_sites(layouts,reserved,works.segments,road_stops)
   if not exploration.get("ok",false):return {"ok":false,"reason":"Exploration site survey failed"}
   if journey==null:break
   var rejected_stop:=Vector3.INF
   for location:Dictionary in exploration.sites:
    if location.id!="coal_mine" or not location.has("road_access"):continue
    rejected_stop=location.road_access.start
    var outward:Dictionary=journey.route(trader,rejected_stop,80)
    if not outward.get("ok",false):route_reason="Mine outward route: "+str(outward.get("reason","unavailable"));continue
    var back:Dictionary=journey.route(outward.points[-1],outward.points[0],1,outward.points[-1]-outward.points[-2])
    connected=back.get("ok",false) and outward.points.size()+back.points.size()<=8192
    route_reason="Mine return route: "+str(back.get("reason","route point budget exceeded"))
   if connected:break
   if not rejected_stop.is_finite():
    # Change the deterministic spatial sampling order, without changing seed,
    # geometry limits or the requested mine. Avoid repeating the same survey.
    var offset:int=maxi(1,road_stops.size()/8)
    var shifted:=road_stops.slice(offset);shifted.append_array(road_stops.slice(0,offset));road_stops=shifted
    continue
   var alternatives:=PackedVector3Array()
   for stop:Vector3 in road_stops:
    if stop.distance_squared_to(rejected_stop)>32*32:alternatives.append(stop)
   road_stops=alternatives
   if road_stops.is_empty():break
  if not connected:
   if "--plan-diagnostics" in OS.get_cmdline_user_args():print("MINE_FIT_DIAGNOSTIC ",{"variant":layout_variant,"remaining_stops":road_stops.size(),"skipped":exploration.get("skipped"),"candidates":exploration.get("candidates"),"roof_rejections":exploration.get("roof_rejections"),"approach_rejections":exploration.get("approach_rejections"),"occupied_rejections":exploration.get("occupied_rejections")})
   # A failed coupled mine/trader requirement must change the relevant district,
   # not merely shift unrelated town hints and select the same global fallback.
   rejected_intro_sites=rejected_intro_sites.duplicate()
   for site:Dictionary in sites:
    if site.recipe_kind=="civic":rejected_intro_sites.append(Planner.earthworks(site).bounds.grow(32))
   return retry(seed_value,generator,options,folder,layout_variant,started,{"ok":false,"reason":"No terrain-fitted coal mine with a connected trader round trip. "+route_reason},progress,civic_review,rejected_intro_sites,context)
  if island and journey!=null and journey.configure_service(roads.roads).get("ok",false):
   # Try other native hillside fits only for NEW plans. Never relocate a
   # saved mine. Preserve the walking fallback if none has a useful stop.
   var omitted:Array=reserved.duplicate()
   var sample:=exploration
   for trial in 6:
    var mines:Array=sample.get("sites",[]).filter(func(location:Dictionary):return location.id=="coal_mine")
    if mines.is_empty() or mines[0].has("road_access"):break
    var mine:Dictionary=mines[0]
    var marker:Vector3=Vector3(mine.origin)+Exploration.turn(Vector3(.5,0,-5.5),mine.rotation)
    var stop:=preload("res://addons/exploration/coal_mine.gd").select_stop(journey,trader,marker)
    if "--plan-diagnostics" in OS.get_cmdline_user_args():print("ISLAND_TRIP_SURVEY ",[seed_value,trial,marker,stop.get("position"),journey.service_stops(trader,marker,800).slice(0,1)])
    if not stop.is_empty():
     mine["service_stop"]=stop
     exploration=sample
     break
    if trial==5:break
    omitted.append(Rect2(Vector2(mine.origin.x-1,mine.origin.z-1),Vector2(2,2)))
    sample=core.plan_exploration_sites(layouts,omitted,works.segments)
    if not sample.get("ok",false):break
  result["exploration"]=exploration
  for location:Dictionary in exploration.sites:
   var layout_entry:Dictionary=layouts.filter(func(value:Dictionary):return value.id==location.id)[0]
   location["title"]=layout_entry.title
   var segments:=Exploration.segments(layout_entry,location.origin,location.rotation)
   if location.id=="coal_mine":
    var lower:Dictionary=ClassDB.instantiate("NativeBlackridge").layout(location.origin,location.rotation)
    if lower.is_empty():return {"ok":false,"reason":"Blackridge survey is outside the safe excavation depth."}
    segments.append_array(lower.segments)
    location["last_shift"]=true
   segments.push_front(location.approach)
   if location.has("road_access"):segments.push_front(location.road_access)
   for segment:Dictionary in segments:works.segments.append(segment);works.bounds=works.bounds.merge(segment.bounds)
 if generator>=29:
  if progress!=null:progress.record("Fitting wilderness lookouts",0,2,"Bounded native lot survey / existing roads / separate stair decks and supplies")
  var tower_roads:Array=network.segments.duplicate();var tower_reserved:Array=reserved.duplicate()
  for district:Dictionary in sites:tower_roads.append_array(district.roads)
  for location:Dictionary in result.get("exploration",{}).get("sites",[]):
   var protected_bounds:AABB=location.bounds.grow(12)
   if location.has("road_access"):protected_bounds=protected_bounds.merge(location.road_access.bounds.grow(2))
   tower_reserved.append(Rect2(Vector2(protected_bounds.position.x,protected_bounds.position.z),Vector2(protected_bounds.size.x,protected_bounds.size.z)))
  var towers:=Watchtowers.build(core,tower_roads,tower_reserved,seed_value)
  if not towers.get("ok",false):return towers
  result["watchtowers"]=towers;building_count+=towers.sites.size();result.building_count=building_count
  for segment:Dictionary in towers.segments:works.segments.append(segment);works.bounds=works.bounds.merge(segment.bounds)
  if not place_entries.is_empty():
   var fitted:=Places.fit(place_entries,core,tower_reserved+protected.areas,works,seed_value,result,progress)
   if not fitted.ok:return fitted
   if not start_id.is_empty() and start_id not in [Starts.FRONTIER,Starts.ROAD]:
    var start:=Starts.resolve(start_id,result,sites,Vector3.ZERO)
    if not start.ok:return start
   building_count+=fitted.count
   result.building_count=building_count
 if int(options.get("material_veins",0))==1:
  if progress!=null:progress.record("Locating material veins and surface stones",0,0,"Native geology / dry gentle ground / outside roads and construction")
  var minerals:Dictionary=core.plan_material_deposits(works.segments)
  if not minerals.get("ok",false):return {"ok":false,"reason":"Material deposit planning failed"}
  result["material_deposits"]=minerals.deposits
  result["mineral_plan_ms"]=minerals.worker_ms
 var navigation:=navigation_metadata(sites,network,seed_value)
 navigation.roads.append_array(bridge_navigation)
 for location:Dictionary in result.get("watchtowers",{}).get("sites",[]):
  navigation.places.append({"id":6000+navigation.places.size(),"title":location.title,"detail":"Destructible wilderness lookout with connected stairs, supplies and a sleeping inhabitant.","position":location.entrance.segment.start})
  navigation.roads.append({"a":location.entrance.segment.start,"b":location.entrance.road_join,"width":1.5})
 for location:Dictionary in result.get("exploration",{}).get("sites",[]):
   navigation.places.append({"id":400+navigation.places.size(),"title":location.title,"detail":"Blackridge. Follow the rails to the weigh house and the lower shift bell." if location.id=="coal_mine" else "Small underground exploration site with supplies and sleeping inhabitants.","position":location.approach.start})
   if location.has("road_access"):navigation.roads.append({"a":location.road_access.start,"b":location.road_access.finish,"width":4.0})
   elif location.has("service_stop"):navigation.places.append(location.service_stop)
 for bridge_index in result.get("bridges",[]).size():
  var bridge:Dictionary=result.bridges[bridge_index]
  navigation.places.append({"id":201+bridge_index,"title":"Seasonal gully footbridge" if bridge.get("crossing_type","")=="seasonal_gully" else ("Small" if bridge.get("kind","")=="small" else "Large")+" timber crossing","detail":"%d m of destructible grid-block bridge with connected bank paths."%bridge.span,"position":(bridge.banks[0]+bridge.banks[1])*.5})
 if not place_entries.is_empty():Places.markers(place_entries,result,navigation.places)
 if not ClassDB.instantiate("NativeGeneratedRegion").set_plan(seed_value,generator,navigation.places,navigation.roads):
  return {"ok":false,"reason":"Regional navigation rejected for seed %d, generator %d (%d markers, %d road segments)" % [seed_value,generator,navigation.places.size(),navigation.roads.size()]}
 result["navigation"]=navigation
 var packed:Dictionary=result.duplicate(true)
 packed.erase("mineral_plan_ms")
 if packed.has("watchtowers"):packed.watchtowers.erase("worker_ms")
 if packed.has("exploration"):packed.exploration.erase("worker_ms")
 if progress!=null:progress.record("Validating and caching the placement plan",sites.size(),sites.size(),"%d buildings / %d districts / native binary navigation validation"%[building_count,sites.size()])
 for site:Dictionary in packed.sites:
  for lot:Dictionary in site.lots:lot.erase("asset")
 var bytes:=var_to_bytes(packed);var checksum:=Survey.digest(bytes)
 result["plan"]=sites[0];result["market"]=sites[1] if options.settlements>1 else {}
 result["plan_digest"]=checksum.hex_encode();result["cache_hit"]=false;result["cache_persisted"]=false
 if not folder.is_empty() and bytes.size()+32<=LIMIT:
  DirAccess.make_dir_recursive_absolute(folder)
  var temporary:=path+".tmp_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
  var file:=FileAccess.open(temporary,FileAccess.WRITE)
  if file!=null:
   file.store_buffer(checksum);file.store_buffer(bytes);file.close()
   if FileAccess.get_file_as_bytes(temporary)==checksum+bytes:result.cache_persisted=DirAccess.rename_absolute(temporary,path)==OK
   if FileAccess.file_exists(temporary):DirAccess.remove_absolute(temporary)
 result["worker_ms"]=(Time.get_ticks_usec()-started)/1000.0
 cache_profile["street_surveys"]=core.planning_cache_stats()
 result["cache_profile"]=cache_profile
 result["cache_path"]=path
 return result
static func retry(seed_value:int,generator:int,options:Dictionary,folder:String,layout_variant:int,started:int,failure:Dictionary,progress:RefCounted,civic_review:bool=false,rejected_intro_sites:Array=[],context:Dictionary={})->Dictionary:
 if "--plan-diagnostics" in OS.get_cmdline_user_args():print("LAYOUT_RETRY_DIAGNOSTIC ",{"variant":layout_variant,"reason":failure.get("reason"),"isolated_district":failure.get("isolated_district"),"route_attempts":failure.get("route_attempts"),"crossing_rejections":failure.get("crossing_rejections")})
 var elapsed:float=(Time.get_ticks_usec()-started)/1000.0
 if layout_variant>=3:failure["worker_ms"]=elapsed;return failure
 var result:=build(seed_value,generator,options,folder,layout_variant+1,progress,civic_review,rejected_intro_sites,context)
 result["worker_ms"]=float(result.get("worker_ms",0))+elapsed
 return result
static func locate_expansion(core:RefCounted,hint:Vector3,occupied:Array,area:Rect2,district:int,civic:bool=false,road_grid:int=0,introduction_home:bool=false,global_search:bool=false)->Dictionary:
 if civic:return Planner.locate(core,hint,occupied,area,Civic.recipe.bind(false,introduction_home),Civic.streets,Vector2(180,224),road_grid,global_search)
 if district==1:return Planner.locate(core,hint,occupied,area,City.recipe,City.streets,Vector2(180,224),road_grid,global_search)
 return Planner.locate(core,hint,occupied,area,Callable(),Callable(),Vector2(150,200),road_grid,global_search)
static func navigation_metadata(sites:Array,network:Dictionary,seed_value:int=0)->Dictionary:
 var metadata:Dictionary={"places":[],"roads":[]}
 for index in sites.size():
  var site:Dictionary=sites[index]
  var district:=preload("res://addons/world_runtime/generated_region.gd").neighborhood_metadata(site,30+index,site.get("title","%s / District %d"%[preload("res://addons/world_runtime/town_sign_plan.gd").town_name(seed_value,site.town),site.district+1]),"Terrain-fitted buildings and individually destructible sidewalk plates.")
  metadata.places.append_array(district.places);metadata.roads.append_array(district.roads)
  if site.recipe_kind=="civic" or (site.recipe_kind=="metropolis" and int(site.get("metro_block",-1))==0):metadata.places.append_array(Civic.metadata(site))
  if site.recipe_kind=="metropolis":
   for lot:Dictionary in site.lots:
    var landmark:int=Metropolis.Grand.IDS.find(lot.asset.get_meta("grand_building_id",""))
    if landmark>=0:metadata.places.append({"id":3000+landmark,"title":["Foundry Court - 60 flats","Saint Brigid Cathedral","Needle Street Tower"][landmark],"detail":"City landmark / "+site.title,"position":lot.entrance.segment.finish})
 if network.has("grid_navigation"):metadata.roads.append_array(network.grid_navigation)
 else:
  for link:Dictionary in network.links:
   for index in range(1,link.points.size()):metadata.roads.append({"a":link.points[index-1],"b":link.points[index],"width":5.0 if link.trail else 8.0})
 return metadata
