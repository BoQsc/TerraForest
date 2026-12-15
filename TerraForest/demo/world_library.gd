# SPDX-License-Identifier: 0BSD
extends Node
## Read-only browser work. Workers return values/images; UI and textures stay here.
signal update_preview(slot:String,result:Dictionary)
signal catalog_ready(slots:PackedStringArray)
signal details_ready(slot:String,details:Dictionary,picture:Texture2D)
const Launch=preload("res://demo/world_launch.gd")
const Presentation=preload("res://addons/world_runtime/world_presentation.gd")
const CACHE_LIMIT:=8
const THUMBNAIL_SIZE:=Vector2i(760,400)
var directory:="user://worlds"
var loading:=false
var worker:Thread
var revision:=0
var job_revision:=0
var job_slot:=""
var scanning:=false
var inspecting:=false
var _pending_inspection:=""
var _inspection_token:=0
var _job_token:=0
var scan_pending:=false
var include_preparation:=false
var order:="played"
var selected_slot:=""
var cache:Dictionary={}
var dates:Dictionary={}

func refresh(include_drafts:bool=false,sort_by:String="played")->void:
	cancel_inspection()
	revision+=1;cache.clear()
	include_preparation=include_drafts;order=sort_by
	loading=true;scan_pending=true
	_start_next()

func select(slot:String)->void:
	if selected_slot!=slot:cancel_inspection()
	selected_slot=slot
	if cache.has(slot):
		var entry:Dictionary=cache[slot]
		cache.erase(slot);cache[slot]=entry # Keep recently visited worlds.
		details_ready.emit(slot,entry.details,entry.picture)
	_start_next()

# The settled selection and the dialog share one cancellable read. Never
# scan the rest of the catalog for updates or wait on a worker in the UI.
func inspect_selected()->void:
	if selected_slot.is_empty() or loading or Launch.preparation_slot(selected_slot):return
	if inspecting and worker!=null and job_slot==selected_slot and _job_token==_inspection_token:return
	cancel_inspection()
	_pending_inspection=selected_slot
	_start_next()

func cancel_inspection()->void:
	_pending_inspection=""
	_inspection_token+=1

func _start_next()->void:
	if worker!=null:return
	var job:Callable
	inspecting=false
	if scan_pending:
		scan_pending=false;scanning=true
		job=Launch.saved_catalog.bind(directory,include_preparation,order)
	elif not _pending_inspection.is_empty():
		scanning=false;inspecting=true;job_slot=_pending_inspection
		_job_token=_inspection_token;_pending_inspection=""
		job=inspect_update.bind(job_slot,directory)
	elif not selected_slot.is_empty() and not cache.has(selected_slot):
		scanning=false;job_slot=selected_slot
		job=_read_details.bind(job_slot,directory)
	else:return
	job_revision=revision
	worker=Thread.new()
	if worker.start(job)==OK:return
	# A failed worker must leave usable controls and must not retry every frame.
	worker=null
	if inspecting:
		update_preview.emit(job_slot,{"message":"Could not start the save check. Try again."})
	elif scanning:
		loading=false;catalog_ready.emit(PackedStringArray())
	else:
		cache[job_slot]={"details":{},"picture":null}
		details_ready.emit(job_slot,{},null)

func _process(_delta:float)->void:
	if worker==null or worker.is_alive():return
	var result:Variant=worker.wait_to_finish();worker=null
	if job_revision==revision:
		if inspecting:
			if _job_token==_inspection_token and selected_slot==job_slot:update_preview.emit(job_slot,result)
		elif scanning:
			dates=result.dates
			loading=false;catalog_ready.emit(result.slots)
		else:
			var picture:Texture2D=null
			if result.image!=null:picture=ImageTexture.create_from_image(result.image)
			if cache.size()>=CACHE_LIMIT:cache.erase(cache.keys()[0])
			cache[job_slot]={"details":result.details,"picture":picture}
			if selected_slot==job_slot:details_ready.emit(job_slot,result.details,picture)
	_start_next()

static func _read_details(slot:String,folder:String)->Dictionary:
	if not Launch.valid_slot(slot):return {"details":{},"image":null}
	var details:=Presentation.details(slot,folder)
	var photograph:=Presentation.read_image(slot,folder,THUMBNAIL_SIZE)
	details["placeholder"]=photograph==null
	return {"details":details,"image":photograph if photograph!=null else Presentation.general_image(THUMBNAIL_SIZE)}

# Native readers pin an immutable root. No live world, write lease or save
# sidecar is created by a preview. Only small display values leave the worker.
static func inspect_update(slot:String,folder:String)->Dictionary:
	if not Launch.valid_slot(slot) or Launch.preparation_slot(slot):
		return {"message":"Only published local worlds can be updated."}
	var path:=ProjectSettings.globalize_path(folder.path_join(slot+".trw"))
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	if not archive.acquire_view(path):
		return {"message":"Could not read the selected save. Refresh My worlds and try again."}
	var root:Dictionary=archive.decode(archive.read(path))
	var checkpoint:PackedByteArray=archive.checkpoint_identity()
	archive.release()
	if not root.get("ok",false):return {"message":"This save format does not support world updates."}
	return preview_sections(root.sections,path,checkpoint)

static func preview_sections(sections:Dictionary,path:String,checkpoint:PackedByteArray)->Dictionary:
	var region:RefCounted=ClassDB.instantiate("NativeGeneratedRegion")
	if not region.restore_snapshot(sections.get("generated_region",PackedByteArray())):
		return {"message":"Could not verify the saved map."}
	var plan:Dictionary=region.get_plan()
	var result:=_mine_preview(sections,path,checkpoint,plan)
	var ledger:Script=load("res://addons/player_runtime/town_loot.gd")
	if ledger.districts(plan).is_empty():return result
	var loot:RefCounted=ledger.new()
	var supplies:={"title":"Town supplies"}
	if not loot.restore_snapshot(sections.get("town_scrap_v1",PackedByteArray())):
		supplies["message"]="The town supply record could not be verified. No changes can be made."
	elif not loot.can_enable():
		supplies["message"]="Town supplies are already enabled. Collected items won't be replaced."
	else:
		supplies["message"]="Place apples, other food, books and letters on clear counters, desks and tables in towns, including furniture you placed. Empty town chests may get supplies if they were never stocked.\n\nThis runs once. Distant rooms fill as they load. Existing items stay in place."
		supplies["request"]={"town_supplies":true,"checkpoint":checkpoint}
	result["supplies"]=supplies
	return result

static func _mine_preview(sections:Dictionary,path:String,checkpoint:PackedByteArray,plan:Dictionary)->Dictionary:
	var journal:RefCounted=ClassDB.instantiate("NativeQuestLog")
	var inventory:RefCounted=ClassDB.instantiate("NativePlayerInventory")
	var coins:int=load("res://addons/player_runtime/trader_inventory.gd").CURRENCY
	inventory.register_item(coins,1000000)
	if not journal.configure(inventory,coins) or not journal.restore_storage_snapshot(sections.get("player_quests",PackedByteArray())):
		return {"message":"The quest journal could not be verified. The mine update is unavailable."}
	var mine:Dictionary={}
	for location:Dictionary in journal.get_locations():
		if location.layout=="coal_mine":mine=location;break
	if mine.is_empty():return {"message":"This world has no Blackridge mine."}
	var blackridge:Script=load("res://addons/exploration/coal_mine.gd")
	var extended:bool=blackridge.extended(mine)
	var connected:bool=blackridge.road_stop(plan,mine).is_finite()
	if extended and connected:return {"message":"Blackridge is up to date. The lower workings and road access are already installed."}
	if not extended and (mine.residents.size()!=13 or mine.containers.size()!=5):
		return {"message":"This version of Blackridge is incompatible with the available update."}
	if journal.snapshot().phase!=0:return {"message":"Finish the current quest and collect any reward before updating Blackridge."}
	var request:={"checkpoint":checkpoint,"key":mine.key}
	var road:Dictionary={}
	var stop:Dictionary={} if connected else blackridge.survey_stop(plan,mine.marker)
	if not stop.is_empty():
		var travel:="The trader can drive to a stop about %d m from the mine. Board there again for the return."%roundi(mine.marker.distance_to(stop.position))
		road={"title":"Blackridge road stop","message":travel+" The stop at %s uses existing roads."%str(stop.position.round()),"request":request.merged({"stop_at":stop.position})}
	if extended:
		if road.is_empty():return {"message":"The lower workings are installed. No suitable return route was found. You can still reach the mine on foot."}
		return road
	var originals:RefCounted=ClassDB.instantiate("NativeLocationBaselineStore")
	var capture:Script=load("res://addons/world_runtime/location_capture.gd")
	if not originals.configure_world(path,true) or not originals.restore_storage_snapshot(sections.get("location_baselines_v1",PackedByteArray())) or not originals.has_baseline_reference(mine.key,capture.definition(mine)):
		return {"message":"This world has no matching original mine to check for changes. Blackridge cannot be safely extended."}
	var layout:Dictionary=blackridge.layout(mine)
	var entry:Dictionary={} if layout.is_empty() else blackridge.lower_entry(mine,layout)
	if entry.is_empty():return {"message":"The rock below this mine is too shallow for the lower workings."}
	var detail:="Add the weigh house, dry path, flooded sump, lower bell and three zombies. Keep the 13 original residents, five chests and rail line."
	detail+=" Area from %s to %s. Changes inside the mine can block this update."%[str(entry.bounds.position),str(entry.bounds.end)]
	request["lower_workings"]=true
	return {"title":"Blackridge · Last Shift","message":detail,"request":request,"road":road}

# Stable choice IDs are independent of labels and of the save's changing hash.
static func available(result:Dictionary)->Dictionary:
	var options:Dictionary={}
	if result.has("request"):
		options["road_stop" if result.request.has("stop_at") else "lower_workings"]=result
	if result.get("road",{}).has("request"):options["road_stop"]=result.road
	if result.get("supplies",{}).has("request"):options["town_supplies"]=result.supplies
	return options

static func selected_request(slot:String,options:Dictionary,selected:Array)->Dictionary:
	var request:Dictionary={}
	for id:String in selected:
		if not options.has(id):return {}
		var part:Dictionary=options[id].request
		if request.has("checkpoint") and request.checkpoint!=part.checkpoint:return {}
		if request.has("key") and part.has("key") and request.key!=part.key:return {}
		request.merge(part)
	if not request.is_empty():request["slot"]=slot
	return request

func _exit_tree()->void:
	if worker!=null:worker.wait_to_finish();worker=null
