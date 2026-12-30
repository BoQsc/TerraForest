# SPDX-License-Identifier: 0BSD
extends RefCounted
## Run only under a protected fixture. Every field and publication is
## in memory. Inputs are ordinary compiled Place entries in marker order.
const Registry=preload("../runtime/registry.gd")
const Review=preload("site_review.gd")
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")

static func check_planting(site:Script,frame:Transform3D)->int:
	if not site.DATA.has("landscape"):return 0
	var file:String=site.PATH+"planting.gd"
	var sheet:Resource=load(site.PATH+"planting.res")
	if sheet==null:return -1
	if FileAccess.file_exists(file):
		var script:Script=load(file)
		if script==null:return -1
		var baker:RefCounted=script.new()
		for attempt in 2:
			var copy:Resource=baker.bake(site.DATA.landscape.trail)
			for key:StringName in copy.get_meta_list():
				if not sheet.has_meta(key) or sheet.get_meta(key)!=copy.get_meta(key):return -1
	var layout:RefCounted=ClassDB.instantiate("NativePlaceGrounds")
	var roots:PackedVector3Array=layout.configure(frame,sheet)
	return roots.size() if not roots.is_empty() else -1

# Recreate the grade change that a test starting on the meadow can miss.
# This road only exists in a disposable field. The populated recipe still
# needs its own real road-mask, walking, collision and paging checks.
static func road_case(script:Script,asset:Resource,core:RefCounted,ops:RefCounted,
		seed_value:int,generator:int,sites:Array)->Dictionary:
	var profile:=PackedFloat32Array(script.PROFILE)
	var width:=minf(2.0,profile[10])
	for anchor:Dictionary in sites:
		var frame:=Review.frame(anchor)
		var axis:=frame.basis.x.round()
		var forward:=frame.basis.z.round()
		var station:=Vector3(anchor.origin)+forward*(profile[8]+22)
		var road_centre:=station
		var ground:=Review.height(core,road_centre-forward*4)
		if not is_finite(ground):continue
		road_centre.y+=clampf(snappedf(ground-1,.25),-2.5,2.5)
		var surface:={"start":road_centre-axis*16,"finish":road_centre+axis*16,
			"half_width":3.0,"shoulder":0.0,"depth":1.0,"clearance":5.0,"material":4}
		var bed:=surface.duplicate()
		bed.merge({"half_width":4.0,"shoulder":2.0,"depth":4.0,"material":1},true)
		var road:=[bed,surface]
		# The survey considers both sides. Exclude the opposite bank so that
		# this trial cannot pass by publishing an unrelated interior site.
		var opposite:=station+forward*(profile[8]+22)
		var keep:=[Rect2(opposite.x-1,opposite.z-1,2,2)]
		var fit:Dictionary=ops.plan_covered_region(core,asset,keep,road,profile,seed_value)
		if not fit.ok or not fit.roadside or fit.origin!=anchor.origin or fit.rotation!=anchor.rotation:continue
		if not fit.has("verge_bounds"):continue
		var lip:Dictionary=fit.segments[-1]
		if not lip.get("stop_at_road",false) or not lip.get("blend_shoulder",false):
			return {"ok":false,"reason":"Untagged street landing"}
		var end:Vector3=lip.finish
		var stand_off:float=(road_centre-end).dot(forward)-3.0
		if absf(stand_off-.4)>.001:return {"ok":false,"reason":"Landing overlaps street or stops short"}
		# A reservation at the crossing must suppress this extra grade alone.
		keep.append(Rect2(end.x-.2,end.z-.2,.4,.4))
		var guarded:Dictionary=ops.plan_covered_region(core,asset,keep,road,profile,seed_value)
		if not guarded.ok or guarded.origin!=fit.origin or guarded.rotation!=fit.rotation or guarded.has("verge_bounds"):
			return {"ok":false,"reason":"Reserved verge was used or moved the building"}
		var protected_packets:Array=ops.compile(road+guarded.segments,[])
		if guarded.segments.size()+1!=fit.segments.size() or protected_packets!=ops.compile(road+fit.segments.slice(0,-1),[]):
			return {"ok":false,"reason":"Unrelated edits changed near protected crossing"}
		var paved:=PackedFloat32Array()
		var rises:=[]
		var count:=0
		var samples:=0
		for landing:bool in [false,true]:
			var field:RefCounted=ClassDB.instantiate("TerrainCore")
			if not Codec.reply_ok(field.execute(Codec.command(6,[seed_value,generator]))):
				return {"ok":false,"reason":"Road fixture terrain"}
			var packets:Array=ops.compile(road+fit.segments,[]) if landing else protected_packets
			var baked:Dictionary=field.bake_generated_earthworks(packets)
			if not baked.ok or packets.is_empty() or baked.completed!=packets.size():
				return {"ok":false,"reason":"Road fixture bake"}
			var max_step:=0.0
			count=0
			samples=0
			for lateral:float in [-width,-width*.5,0.0,width*.5,width]:
				var last_y:=INF
				for iz in range(-16,7):
					var sample:=end+forward*(iz*.5+.4)+axis*lateral
					var h:=Review.height(field,sample)
					samples+=1
					if not is_finite(h):return {"ok":false,"reason":"Missing road contact"}
					if is_finite(last_y):max_step=maxf(max_step,absf(last_y-h))
					last_y=h
					if iz>=0:
						if not landing:paved.append(h)
						elif absf(h-paved[count])>.001:return {"ok":false,"reason":"Changed pavement height"}
						count+=1
			rises.append(max_step)
		return {"ok":true,"turn":fit.rotation,"origin":str(fit.origin),"protected":true,
			"paving":count,"probes_per_version":samples,"lip_gap":stand_off,"max_rise_before_after":rises}
	return {"ok":true,"skipped":"No safe roadside sample among the surveyed orientations"}

static func probe(entries:Array,seed_value:int,generator:int,tree:SceneTree,host:Node)->Dictionary:
	var core:RefCounted=ClassDB.instantiate("TerrainCore")
	var ops:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
	if not Codec.reply_ok(core.execute(Codec.command(6,[seed_value,generator]))):
		return {"ok":false,"reason":"Terrain initialization"}
	var works:={"segments":[],"bounds":AABB()}
	var plan:={}
	var fit:=Registry.fit(entries,core,[],works,seed_value,plan,null)
	if not fit.ok:return fit
	if fit.count!=entries.size():return {"ok":false,"reason":"Incomplete fit "+str(plan.get("skipped_sites",{}))}
	var lots:=Registry.lots(plan,entries)
	var marks:=[]
	Registry.markers(entries,plan,marks)
	if lots.size()!=entries.size() or marks.size()!=entries.size():return {"ok":false,"reason":"Incomplete publication list"}
	var reservations:=[]
	var report:={"ok":true,"sites":{},"edits":works.segments.size()}
	for i in entries.size():
		var entry:Dictionary=entries[i]
		var script:Script=entry.site
		var placement:Dictionary=plan.placed_sites[entry.id]
		var frame:=Review.frame(placement)
		var asset:Resource=lots[i].asset
		var pivot:=frame*Vector3(0,0,script.PROFILE[7])
		if marks[i].id!=entry.marker or not marks[i].position.is_equal_approx(pivot):return {"ok":false,"reason":"Marker rotation "+entry.id}
		for bounds:AABB in reservations:
			if placement.bounds.intersects(bounds):return {"ok":false,"reason":"Overlap "+entry.id}
		reservations.append(placement.bounds)
		var turns:=[]
		var headings:=[]
		for turn in 4:
			var candidates:=PackedVector3Array()
			for x in [736,984,1224,620,1140,890,1360,460]:
				for z in [1220,680,1060,875,1470,530,1140,760]:
					candidates.append(Vector3(x,turn,z))
			var test:Dictionary=script.plan(core,asset,candidates,[])
			if not test.ok or test.rotation!=turn:return {"ok":false,"reason":"Rotation "+entry.id+str(turn)}
			var single:=PackedVector3Array([Vector3(test.origin.x,turn,test.origin.z)])
			if script.plan(core,asset,single,[test.reservation]).ok:return {"ok":false,"reason":"Reservation bypass "+entry.id}
			var probe:Dictionary=script.plan(core,asset,single,[])
			if not probe.ok or probe.origin!=test.origin:return {"ok":false,"reason":"Unstable placement "+entry.id}
			turns.append(str(test.origin))
			headings.append(test)
		var street:=road_case(script,asset,core,ops,seed_value,generator,headings)
		if not street.ok:return {"ok":false,"reason":entry.id+" "+str(street.reason)}
		if script.PROFILE.size()>14:
			var missing:=asset.duplicate(true)
			missing.covered_cells=PackedInt32Array()
			if script.plan(core,missing,PackedVector3Array([Vector3(736,0,1220)]),[]).ok:
				return {"ok":false,"reason":"Unowned roof accepted"}
		var roots:=check_planting(script,frame)
		if roots<0:return {"ok":false,"reason":"Invalid or stale planting sheet "+entry.id}
		report.sites[entry.id]={"turns":turns,"street":street,"plants":roots,"marker":marks[i].id,"views":Review.views(script).size(),
			"origin":str(placement.origin),"cover":asset.terrain_cover_sample_count(0)}
	# An impossible reservation must not leave a partial edit or marker.
	var blocked:={"segments":[],"bounds":AABB()}
	var omitted:={}
	var skipped:=Registry.fit(entries,core,[Rect2(0,0,2048,2048)],blocked,seed_value,omitted,null)
	if not skipped.ok or skipped.count or not blocked.segments.is_empty() or not Registry.lots(omitted,entries).is_empty():
		return {"ok":false,"reason":"Partial placement after no-fit"}
	var packets:Array=ops.compile(works.segments,[])
	if packets.size()!=works.segments.size():return {"ok":false,"reason":"Incomplete grading commands"}
	var baked:Dictionary=core.bake_generated_earthworks(packets)
	if not baked.ok or baked.completed!=packets.size():return {"ok":false,"reason":"Native terrain bake"}
	for entry:Dictionary in entries:
		var frame:=Review.frame(plan.placed_sites[entry.id])
		var sample:=Review.deck(core,frame,entry.site.PROFILE)
		if not sample.ok or sample.flat>.02:return {"ok":false,"reason":"Entrance deck "+entry.id+" "+str(sample)}
		report.sites[entry.id].deck=sample
	host.terrain.backend.native=core
	host.terrain.density_revision=core.execute(Codec.command(0)).decode_u32(12)
	var publisher:RefCounted=ClassDB.instantiate("NativeGenerationBuildings")
	if not publisher.start(host,lots):return {"ok":false,"reason":"Building admission"}
	while not publisher.advance():await tree.process_frame
	var result:Dictionary=publisher.get_result()
	if not result.ok or result.buildings!=entries.size():return {"ok":false,"reason":"Building publication "+str(result.reason)}
	report.cells=result.cells
	report.published=result.buildings
	report.skipped=omitted.skipped_sites.size()
	return report
