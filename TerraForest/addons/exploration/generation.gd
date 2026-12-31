# SPDX-License-Identifier: 0BSD
extends RefCounted
const Layouts=preload("res://addons/exploration/cave_layouts.gd")
const Blackridge=preload("res://addons/exploration/coal_mine.gd")
const Watchtowers=preload("res://addons/exploration/watchtower_sites.gd")

static func location_bounds(asset:Resource,layout:Dictionary,origin:Vector3i,rotation:int,tower:bool)->AABB:
	var bounds:AABB=asset.placement_bounds(origin,rotation)
	if not tower:
		for segment:Dictionary in Layouts.segments(layout,origin,rotation):bounds=bounds.merge(segment.bounds)
	var lower:Vector3=bounds.grow(.25).position.floor()
	var upper:Vector3=bounds.grow(.25).end.ceil()
	return AABB(lower,upper-lower)

static func fit_models(game:Node,asset:Resource,site:Dictionary,allow_alternative:bool=true)->Resource:
	var probe:RefCounted=game.foundation_check
	var terrain:Node=game.terrain
	if not probe.begin_ground_models(terrain,asset,site.origin,site.rotation,game.structures.model_collections()):return null
	while probe.status=="checking" and not game.shutdown_requested:
		probe.tick(terrain);await game.get_tree().process_frame
	# The final reply can arrive a frame before the coroutine resumes.
	if game.shutdown_requested or terrain.stopping:return null
	if terrain.pending_edit or not terrain.world_ready or probe.epoch!=terrain.epoch or probe.revision!=terrain.density_revision:
		probe.status="Terrain changed during model survey"
		return null
	if probe.status=="supported":return asset
	# Only a measured support conflict can select an authored alternative.
	# Check the entire substitute before any blocks or models are committed.
	if not allow_alternative or site.id!=Blackridge.ID or not site.get("last_shift",false):return null
	if not probe.failure_point.is_finite() or probe.clearance or probe.surfaces:return null
	var failed:Vector3=probe.failure_point
	var replacement:=Blackridge.station_alternative(asset,site,game.structures.model_collections(),failed)
	if replacement==null:return null
	var selected:=await fit_models(game,replacement,site,false)
	print("BLACKRIDGE_STATION_RETRY ",[site.origin,site.rotation,failed,Blackridge.STATION_RESERVE,probe.status])
	return selected

static func contact_error(probe:RefCounted,site:Dictionary,layer:String)->Dictionary:
	# Leave the valid generation path untouched. Associate a failed sample
	# with the authored site and transform that can reproduce it.
	var point:Vector3=probe.failure_point
	var at:=" at "+str(point) if point.is_finite() else ""
	return {"ok":false,"reason":"%s %s, origin %s, turn %d%s. %s" % [
			site.id,layer,site.origin,site.rotation,at,probe.status]}

static func publish(game:Node,sites:Array)->Dictionary:
	var layouts:=Layouts.load_catalog();var anchors:Array=[];var published:Array=[];var locations:Array=[]
	if layouts.is_empty():return {"ok":false,"reason":"Exploration catalog unavailable"}
	for site:Dictionary in sites:
		var tower:bool=site.id=="watchtower_w1"
		var matching:=layouts.filter(func(value:Dictionary):return value.id==site.id)
		if not tower and matching.size()!=1:return {"ok":false,"reason":"Unknown exploration layout"}
		var layout:Dictionary={"id":site.id,"crates":[Vector3(1.8,7,6.3)]} if tower else matching[0]
		var asset:Resource=Watchtowers.asset() if tower else Layouts.prefab(layout)
		if asset==null:return {"ok":false,"reason":"Invalid exploration prefab"}
		if asset.get_cell_count()>0:
			if not game.foundation_check.begin(game.terrain,asset,site.origin,site.rotation):return {"ok":false,"reason":game.foundation_check.status}
			while game.foundation_check.status=="checking" and not game.shutdown_requested:
				game.foundation_check.tick(game.terrain);await game.get_tree().process_frame
			if game.foundation_check.status!="supported":return contact_error(game.foundation_check,site,"blocks")
		if not tower:
			asset=await fit_models(game,asset,site)
			if asset==null:return contact_error(game.foundation_check,site,"props")
		var placer:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
		var result:Dictionary=placer.place(game.structures.blocks,asset,site.origin,site.rotation,game.structures.model_collections(),[])
		if not result.get("ok",false):return result
		if tower:
			var support:Dictionary=preload("res://addons/structures/foundation_check.gd").block_model_support(game.structures.blocks,asset,site.origin,site.rotation,game.structures.model_collections())
			if not support.get("ok",false):return support
		var ids:PackedInt64Array=result.placements.get("storage/wooden_chest/v1",PackedInt64Array())
		if ids.size()!=layout.crates.size():return {"ok":false,"reason":"Supply publication mismatch"}
		var residents:=Watchtowers.sleepers(site) if tower else Layouts.sleepers(layout,site.origin,site.rotation)
		var random:=RandomNumberGenerator.new();random.seed=site.origin.x^(site.origin.z<<11)^(site.origin.y<<22)^layout.id.hash()^game.terrain.backend.world_seed
		for identity in ids:
			var stock:=PackedInt64Array([102,random.randi_range(3,7),104 if layout.id=="coal_mine" else 202 if layout.id=="survey_mine" else 203,random.randi_range(2,5),6,1])
			stock.append_array(PackedInt64Array([217,2,218,2,216 if layout.id in ["survey_mine","coal_mine"] else 215 if tower else 214,1]))
			stock.append_array(PackedInt64Array([229,2 if tower else 1]))
			if layout.id=="coal_mine":stock.append_array(PackedInt64Array([220,random.randi_range(4,9)]))
			if not game.storage.store.seed_contents(identity,stock) or not game.storage.collection.set_removal_protected(identity,true):return {"ok":false,"reason":"Supply storage rejected"}
		anchors.append_array(residents)
		published.append({"id":site.id,"origin":site.origin,"rotation":site.rotation,"chests":ids,"sleepers":residents})
		var bounds:=location_bounds(asset,layout,site.origin,site.rotation,tower)
		var keys:=PackedInt64Array()
		for resident:Dictionary in residents:keys.append(resident.key)
		locations.append({"key":keys[0],"layout":site.id,"title":"Wilderness lookout" if tower else layout.title,"origin":Vector3i(site.origin),"rotation":int(site.rotation),"marker":Vector3(site.origin)+Layouts.turn(Vector3(3.5,0,-2.5) if tower else Vector3(.5,0,-5.5),site.rotation),"bounds":bounds,"residents":keys,"containers":ids,"coins":20 if tower else 40,"xp":80 if tower else 160})
		if site.id=="coal_mine" and site.get("last_shift",false):
			var lower:=Blackridge.layout(site)
			if lower.is_empty():return {"ok":false,"reason":"Invalid lower mine."}
			var added:=Blackridge.install(game,site,lower)
			if not added.ok:return added
			var deadline:=Time.get_ticks_msec()+60000
			while game.lakes._lakes[added.lake].dirty:
				if game.shutdown_requested or Time.get_ticks_msec()>deadline:return {"ok":false,"reason":"Blackridge sump timed out."}
				await game.get_tree().process_frame
			if Blackridge.water_volume(game,lower)<=0:return {"ok":false,"reason":"Blackridge sump is empty."}
			locations[-1]=Blackridge.lower_entry(locations[-1],lower)
			if locations[-1].is_empty():return {"ok":false,"reason":"Invalid lower mine bounds."}
			anchors.append_array(lower.sleepers)
			residents.append_array(lower.sleepers)
	var store:RefCounted=game.zombies.population.store
	if not store.initialize(game.terrain.backend.world_seed,game._initial_generation_spawn):return {"ok":false,"reason":"Exploration population mismatch"}
	var registered:Dictionary=store.register_sleepers(anchors)
	if not registered.get("ok",false):return registered
	if not locations.is_empty():
		var ownership:Dictionary=game.quests.store.register_locations(game.terrain.backend.world_seed,locations)
		if not ownership.get("ok",false):return ownership
	game.terrain.changed_since_save=true;game.zombies.population.reset_stream()
	return {"ok":true,"sites":published,"population":registered}
