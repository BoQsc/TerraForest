extends RefCounted
const DEFAULTS:={"biome":0,"settlements":3,"districts":2,"network":2,"trails":2,"road_grid":3,"material_veins":1,"introduction":1}
const METROPOLIS:={"biome":1,"settlements":7,"districts":1,"network":2,"trails":1,"road_grid":3,"material_veins":1,"introduction":0,"profile":1}
const INHABITED_ISLAND:={"biome":1,"settlements":7,"districts":1,"network":2,"trails":1,"road_grid":3,"material_veins":1,"introduction":0,"profile":2}
var store:RefCounted
var ecosystem:Node
static func codec()->RefCounted:
 if not ClassDB.class_exists("NativeWorldRecipe"):
  GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
 return ClassDB.instantiate("NativeWorldRecipe")
static func encode(options:Dictionary)->PackedByteArray:
 # First entry is a one-shot placement request. Only the terrain recipe
 # belongs to RCP1. The native pose and shelter records own the result.
 if options.has("start_id"):
  options=options.duplicate()
  options.erase("start_id")
 return codec().encode(options)

static func planning(options:Dictionary,start_id:String)->Dictionary:
 if start_id.is_empty():return options
 var copy:=options.duplicate()
 copy["start_id"]=start_id
 return copy
static func from_arguments(arguments:PackedStringArray)->Dictionary:
 var start_id:=""
 for arg:String in arguments:
  if arg.begins_with("--world-start="):
   if not start_id.is_empty():return {"ok":false}
   start_id=arg.trim_prefix("--world-start=")
   if start_id.is_empty() or start_id.length()>81:return {"ok":false}
 for argument:String in arguments:
  if argument.begins_with("--world-recipe="):
   var bytes:=Marshalls.base64_to_raw(argument.trim_prefix("--world-recipe="))
   var result:Dictionary=codec().decode(bytes)
   return {"ok":not result.is_empty(),"options":result,"start_id":start_id}
 return {"ok":start_id.is_empty(),"options":{},"start_id":""}
func prepare(persistence:RefCounted,trees:Node)->bool:
 ecosystem=trees;store=codec()
 return store!=null and persistence.register_component("world_recipe_v1",store.capture_snapshot,restore_snapshot,store,PackedByteArray(),true)
func restore_snapshot(bytes:PackedByteArray)->bool:
 if not store.restore_snapshot(bytes):return false
 var decoded:Dictionary=store.decode(bytes)
 ecosystem.biome_profile=int(decoded.get("biome",0))
 if not ecosystem._scatter().configure_biome_field(decoded.get("biome_field",PackedByteArray())):return false
 return true
func configure(options:Dictionary)->bool:
 var bytes:=encode(options)
 return not bytes.is_empty() and restore_snapshot(bytes)
