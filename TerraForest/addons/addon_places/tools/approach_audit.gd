# SPDX-License-Identifier: 0BSD
extends RefCounted
## Compare the submitted wild cover on each approach against its clear lane.
## This inspects existing batches after placement. Never suppress renderers.
const Survey=preload("res://addons/world_runtime/survey_cache.gd")

static func installed(flow:RefCounted)->void:
	var cover:Node3D=flow.game.ground_cover
	var profile:Array=flow.entry.site.PROFILE
	var gate:float=profile[7]
	var end:float=profile[8]+22.
	var driveway:bool=flow.entry.site.DATA.landscape.get("driveway",false)
	var half:float=profile[10] if driveway else 3.
	var span:=half*2. if driveway else 3.
	var bounds:AABB=flow.site_frame*AABB(Vector3(-span,-4,gate),Vector3(2*span,8,end-gate))
	var until:=Time.get_ticks_msec()+90000
	while Time.get_ticks_msec()<until and not cover.ground_replay_ready(bounds):await flow.tree.process_frame
	if not flow.check(cover.ground_replay_ready(bounds),"resident approach"):return
	var inverse:Transform3D=flow.site_frame.affine_inverse()
	var lo:=Vector2i(floori(bounds.position.x/32),floori(bounds.position.z/32))
	var hi:=Vector2i(floori(bounds.end.x/32),floori(bounds.end.z/32))
	var centres:=[]
	var side:=[]
	var cells:=[]
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key:=Vector2i(x,z)
			if not cover.resident.has(key):continue
			cells.append(str(key))
			var rows:Array=cover.resident[key]
			for kind in range(1,rows.size()):
				var a:PackedFloat32Array=rows[kind].transforms
				for i:int in rows[kind].ids.size():
					var k:=i*12
					var p:=inverse*Vector3(a[k+3],a[k+7],a[k+11])
					if absf(p.x)>span or absf(p.y)>3.6 or p.z<gate or p.z>end:continue
					if driveway:
						if absf(p.x)<half*.96:centres.append([str(p),kind,str(rows[kind].ids[i])])
						elif absf(p.x)>half*1.6:side.append(str(rows[kind].ids[i]))
						continue
					var along:float=p.z-profile[8]+27
					var centre:=lerpf(.41*sin(along*.68)*smoothstep(gate+1,gate+7,p.z),
							.79*sin((along-34)*.27)+.13*sin(along*.91),smoothstep(25,33,along))
					if absf(p.x-centre)<.9:centres.append([str(p),kind,str(rows[kind].ids[i])])
					elif absf(p.x)>2.25:side.append(str(rows[kind].ids[i]))
	side.sort()
	flow.report.wild_cover={"cells":cells,"blocked":centres,"shoulder_count":side.size(),
			"shoulders":Survey.digest(var_to_bytes(side)).hex_encode()}
	if ClassDB.class_has_method("NativePlaceGrounds","trim_approach") or ClassDB.class_has_method(
			"NativePlaceGrounds","assemble_approach"):
		flow.check(centres.is_empty(),"wild roots in the walking lane "+str(centres.slice(0,3)))
	print("PLACES PATH ",centres.size()," wild roots inside the tread, ",side.size()," beside it")

static func probe(tree:SceneTree)->void:
	var grounds:RefCounted=ClassDB.instantiate("NativePlaceGrounds")
	if grounds.has_method("trim_approach") or grounds.has_method("assemble_approach"):
		var assembly:RefCounted=load("res://addons/addon_places/tools/scatter_cost.gd").new()
		await assembly.run(tree)
		return
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	var profile:Array=tree.entry.site.PROFILE
	var lane:=float(profile[7]-profile[8])+27.
	var report:Dictionary=tree.report
	var rng:=RandomNumberGenerator.new()
	rng.seed=18091
	report.lanes=[]
	for origin in [0.,13.,31.,52.]:
		var poses:Array[Transform3D]=[]
		var initial:=PackedByteArray()
		var base:=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(1785,50,1011))
		for i in 4096:
			var p:=Vector3(rng.randf_range(-16,16),rng.randf_range(-1.,1.),rng.randf_range(origin,origin+32.))
			poses.append(base.translated_local(p))
			initial.append(1 if i%7==0 else 0)
		var inverse:=base.affine_inverse()
		var expected:=initial.duplicate()
		var delta:=0
		for i in poses.size():
			var p:=inverse*poses[i].origin
			if expected[i] or absf(p.x)>2.25 or p.z<lane or p.z>49.5:continue
			var turn:=smoothstep(25,33,p.z)
			var track:=.41*sin(p.z*.68)
			var centre:=lerpf(track*smoothstep(lane+1,lane+7,p.z),.79*sin((p.z-34)*.27)+.13*sin(p.z*.91),turn)
			var width:=1.17-.22*turn+.78*(1.-smoothstep(lane+.8,lane+6.,p.z))
			if absf(p.x-centre)<width:expected[i]=1
		var samples:=[]
		var mask:PackedByteArray
		for repeat in 9:
			var before:=OS.get_static_memory_usage()
			var first:PackedInt64Array=meter.thread_work()
			var started:=Time.get_ticks_usec()
			for batch in 32:
				mask=grounds.trail_mask(inverse,poses,initial)
			var spent:=Time.get_ticks_usec()-started
			var last:PackedInt64Array=meter.thread_work()
			samples.append([spent,last[0]-first[0],last[1]-first[1],OS.get_static_memory_usage()-before])
		if not tree.check(mask.size()==initial.size(),"complete scatter mask"):return
		for i in mask.size():
			if mask[i]==expected[i]:continue
			var p:=inverse*poses[i].origin
			if not tree.check(expected[i]==1 and initial[i]==0 and p.z>=lane and p.z<26.,
					"unexpected trail change "+str(p)):return
			delta+=1
		report.lanes.append({"origin":origin,"missing":delta,"hash":Survey.digest(mask).hex_encode(),
				"expected":Survey.digest(expected).hex_encode(),"rows":mask.size(),"samples":samples})
		print("PLACES PATH MASK ",origin," missed ",delta)
	await tree.process_frame
