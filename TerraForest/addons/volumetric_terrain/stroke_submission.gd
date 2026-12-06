# SPDX-License-Identifier: 0BSD
extends RefCounted
## Shared submission orchestration; native terrain/water owners perform edits.
static func waiting(game:Object) -> bool:
	for work: Dictionary in game.preparing_stroke:
		if work.sample.get("shape", -1) == game.Codec.CONTACT_MINING_SHAPE:
			return true
	for sample: Dictionary in game.stroke_buffer.samples:
		if sample.get("shape", -1) == game.Codec.CONTACT_MINING_SHAPE:
			return true
	return false

static func consume(game:Object) -> void:
	game.last_stroke_rejection = ""
	if game.loading_active or game.shutdown_requested or game.terrain.pending_edit or not game.terrain.world_ready:
		return
	if not game.preparing_stroke.is_empty() and (game.terrain.epoch!=game.preparing_epoch or game.terrain.density_revision!=game.preparing_revision):
		game.preparing_stroke.clear()
		game._reject_placement("Terrain changed while preparing this brush. Aim again.")
	# A completed occupancy batch wakes the edit. Renew interest periodically
	# if the worker is busy, before the native two-second region lease expires.
	if not game.preparing_stroke.is_empty() and game.preparing_water_revision==game.terrain.water_preparation_revision and Time.get_ticks_usec()<game.renew_preparation_us:return
	var retry:bool=not game.preparing_stroke.is_empty()
	if not retry and game.stroke_buffer.samples.is_empty():return
	var group: Array[Dictionary] = game.preparing_stroke if retry else game.stroke_buffer.pop_batch()
	if retry:
		var pending:Array[Dictionary]=[]
		game.preparing_stroke=pending
	if group.is_empty():
		return
	var commands: Array[PackedByteArray] = []
	var members: Array[Dictionary] = []
	var contains_addition := false
	var lo: Vector3 = Vector3.INF
	var hi: Vector3 = -Vector3.INF
	for work: Dictionary in group:
		var sample: Dictionary = work["sample"]
		# Revalidate at submission: the player may have moved since capture.
		if bool(sample["cube"]):
			if int(sample["material"]) != 0 and game._brush_overlaps_player(Vector3(sample["cell"]) + Vector3.ONE * 0.5, 0.87):
				game._reject_placement("Queued cube cancelled: player moved into its placement")
				continue
		elif bool(sample["add"]):
			var a: Vector3 = sample["a"]
			var b: Vector3 = sample["b"]
			var span: Vector3 = b - a
			var t: float = clampf((game.player.position + Vector3.UP * 0.9 - a).dot(span) / maxf(span.length_squared(), 0.000001), 0.0, 1.0)
			var r: float = float(sample["radius"]) * (1.74 if int(sample["shape"]) == 1 else 1.0)
			if game._brush_overlaps_player(a + span * t, r):
				game._reject_placement("Queued fill cancelled: player moved into the brush")
				continue
		commands.push_back(work["command"])
		contains_addition = contains_addition or (int(sample["material"]) != 0 if bool(sample["cube"]) else bool(sample["add"]))
		members.push_back({"captured_us": int(work["sample"].get("captured_us", Time.get_ticks_usec()))})
		if sample.has("actor"):members.back()["actor"]=sample.actor
		lo = lo.min(work["lo"])
		hi = hi.max(work["hi"])
	if commands.is_empty():
		return
	game.terrain.message_changed.connect(game._record_stroke_message)
	var submitted:bool=game.terrain.edit(commands[0], lo, hi, int(members[0]["captured_us"]), commands, members)
	game.terrain.message_changed.disconnect(game._record_stroke_message)
	if not submitted:
		match game.terrain.water_edit_status:
			ERR_BUSY:
				game.preparing_stroke=group
				game.preparing_epoch=game.terrain.epoch
				game.preparing_revision=game.terrain.density_revision
				game.preparing_water_revision=game.terrain.water_preparation_revision
				game.renew_preparation_us=Time.get_ticks_usec()+1000000
				if not retry:game._message("Preparing water around the brush…")
			ERR_PARAMETER_RANGE_ERROR:game._reject_placement("This brush spans too many coastal water regions. Reduce its radius.")
			ERR_UNAVAILABLE:game._reject_placement("This edit needs water regions that are not resident.")
			ERR_OUT_OF_MEMORY:game._reject_placement("The water region store is full. This edit could not be applied.")
			ERR_CANT_CREATE:game._reject_placement("Water occupancy preparation failed. The terrain edit was not applied.")
			_:
				if not game.terrain.latest_error.is_empty():game._reject_placement("Brush not submitted: " + game.terrain.latest_error)
	elif contains_addition:
		game._terrain_placement_feedback()

static func received(game:Object,reply:Dictionary) -> void:
	if game.terrain_pick_request.is_empty() or reply.get("token",-1)!=game.terrain_pick_request.token: return
	var request:Dictionary=game.terrain_pick_request
	game.terrain_pick_request={}
	game.terrain_pick_cache={}
	if reply.get("status","")!="hit" or not reply.has("normal"): return
	var normal: Vector3=reply.normal
	if normal.length_squared()<0.5: return
	game.terrain_pick_cache={"from":request["from"],"to":request["to"],"revision":reply.revision,"epoch":reply.epoch,"position":reply.position,"normal":normal}

static func pick(game:Object,from:Vector3,to:Vector3,cell_budget:int=256) -> Dictionary:
	if game.terrain.pending_edit: return {}
	if not game.terrain_pick_cache.is_empty():
		if game.terrain_pick_cache.revision==game.terrain.native_revision and game.terrain_pick_cache.epoch==game.terrain.epoch and game.terrain_pick_cache["from"].is_equal_approx(from) and game.terrain_pick_cache["to"].is_equal_approx(to):
			# A canonical hit is not permission to edit invisible terrain. Keep
			# loading until a current visible owner can publish this operation.
			var position: Vector3=game.terrain_pick_cache.position
			game.terrain.set_interaction_target(position)
			if game.terrain.collision_only:
				return {"position":position,"normal":game.terrain_pick_cache.normal} if game.terrain.is_collision_region_ready(AABB(position-Vector3.ONE*.5,Vector3.ONE)) else {}
			for size: int in [16,32,64,128,256]:
				var key:=Vector3i(floori(position.x/size)*size,floori(position.z/size)*size,size)
				if game.terrain.tiles.has(key) and game.terrain.tiles[key].get("active",false) and not game.terrain.tiles[key].dirty:
					return {"position":position,"normal":game.terrain_pick_cache.normal}
			return {}
		game.terrain_pick_cache={}
	if game.terrain_pick_request.is_empty():
		game.terrain_pick_serial+=1
		if game.terrain.request_density_ray(from,to,game.terrain_pick_serial,cell_budget):
			game.terrain_pick_request={"token":game.terrain_pick_serial,"from":from,"to":to}
	return {}
