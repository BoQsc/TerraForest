# SPDX-License-Identifier: 0BSD
extends RefCounted
## Site-independent probes. Heights are relative to the frame, never
## injected as movement. The player still crosses real streamed collision.
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")

static func point(row:Array)->Vector3:
	return Vector3(row[0],row[1],row[2])

static func frame(site:Dictionary)->Transform3D:
	var basis:=Basis(Vector3.UP,-site.rotation*PI*.5)
	var half:=Vector3(.5,0,.5)
	return Transform3D(basis,Vector3(site.origin)+half-basis*half)

## Authoring inspection only. Decode each distinct word once with the
## mounted native reader so a change of finish or pose never counts as a
## different shape. The height distribution is local to the prefab.
static func inventory(blocks:Node3D,asset:Resource)->Dictionary:
	var cells:PackedInt32Array=asset.records
	if cells.is_empty() or cells.size()%4:return {}
	var counts:={}
	var below:=0
	for i in range(0,cells.size(),4):
		var word:=cells[i+3]
		counts[word]=int(counts.get(word,0))+1
		if cells[i+1]<0:below+=1
	var shapes:={}
	var names:Array=preload("res://addons/structures/shape_catalog.gd").NAMES
	for word:int in counts:
		var shape:int=blocks.decode_block(word).get("shape",0)
		if shape<1 or shape>names.size():return {}
		var label:String=names[shape-1]
		shapes[label]=int(shapes.get(label,0))+counts[word]
	return {"cells":cells.size()/4,"below_origin":below,"shapes":shapes,"words":counts.size(),
			"attachments":asset.model_attachments.size()}

# Read the current index only. The profile may retain several older indexes
# for recovery. Counting their union would count the same page many times.
static func terrain_inventory(slot:String)->Dictionary:
	var path:=ProjectSettings.globalize_path("user://worlds/"+slot+".trw")
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var saved:Dictionary=archive.decode(FileAccess.get_file_as_bytes(path))
	if not saved.get("ok",false) or not saved.sections.has("terrain"):return {}
	var root:PackedByteArray=saved.sections.terrain
	if root.size()!=40 or root.slice(0,4).get_string_from_ascii()!="TFTR":
		# Older saves can have inline terrain. Leave that to the game reader.
		return {"indexed":false}
	var store:RefCounted=ClassDB.instantiate("NativeTerrainRegionStore")
	if not store.open_store(path+".terrain",false):return {}
	var description:Dictionary=store.describe_snapshot(root)
	store.close()
	if not description.get("ok",false):return {}
	# TFTR v1 stores 16 x 16 x 16 samples in each page (terrain core.h).
	return {"indexed":true,"generator":description.generator,"seed":description.seed,
			"pages":description.pages,"samples":description.pages*4096,
			"regions":description.coordinates.size()/3,"edits":description.edits}

static func published_frames(blocks:Node3D,asset:Resource,gate:Vector3,gate_z:float)->Array[Transform3D]:
	# The saved marker contains only a position. A bare building needs no
	# custom post, sign or plant to recover its four possible orientations.
	# Compare the actual streamed cells, accounting for the half-cell pivot.
	var matches:Array[Transform3D]=[]
	var cells:PackedInt32Array=asset.records
	if cells.is_empty() or cells.size()%4:return matches
	var step:=4*maxi(1,ceili(float(cells.size())/256.))
	for turn in 4:
		var basis:=Basis(Vector3.UP,-turn*PI*.5)
		var frame_at:=Transform3D(basis,gate-basis*Vector3(0,0,gate_z))
		var found:=true
		for i in range(0,cells.size(),step):
			var centre:=frame_at*Vector3(cells[i]+.5,cells[i+1]+.5,cells[i+2]+.5)
			var word:int=blocks.get_cell(Vector3i(centre.floor()))
			if word==cells[i+3]:continue
			if word==0:
				found=false
				break
			var a:Dictionary=blocks.decode_block(cells[i+3])
			var b:Dictionary=blocks.decode_block(word)
			if a.shape!=b.shape or a.material!=b.material or a.appearance!=b.appearance:
				found=false
				break
		if found:matches.append(frame_at)
	return matches

static func recipe(site:Script)->Dictionary:
	var path:String=site.PATH+"review.json"
	if FileAccess.file_exists(path):
		return JSON.parse_string(FileAccess.get_file_as_string(path))
	var gate:float=site.PROFILE[7]
	var exit_z:float=site.PROFILE[8]
	var mid:float=(site.PROFILE[0]+site.PROFILE[1])*.5
	var span:float=maxf(site.PROFILE[3]*2,site.PROFILE[1]-site.PROFILE[0])
	var outside:=exit_z if site.DATA.has("no_road") else exit_z+12.
	return {"seeds":[1703,42,0],"approach":[[0,outside],[0,exit_z],[0,gate+1]],
		"interior":[],"return":[[0,exit_z],[0,outside]],
		"views":[["gate",[1.5,1.8,exit_z],[0,1.3,gate],60],
			["overhead",[0,span+16,mid],[0,0,mid],55],
			["street",[-3,1.8,exit_z+22],[0,1,exit_z+8],62]]}

static func views(site:Script,include_road:bool=true)->Array:
	var out:=[]
	for shot:Array in recipe(site).views:
		if not include_road and shot[0] in ["street","district"]:continue
		if site.DATA.has("no_road") and shot[0]=="street":continue
		out.append([shot[0],point(shot[1]),point(shot[2]),float(shot[3])])
	return out

static func aim(camera:Camera3D,local:Transform3D,shot:Array)->void:
	camera.global_position=local*shot[1]
	var vertical:bool=shot[1].x==shot[2].x and shot[1].z==shot[2].z
	camera.look_at(local*shot[2],local.basis.x if vertical else Vector3.UP)
	camera.fov=shot[3]

static func height(core:RefCounted,p:Vector3)->float:
	var epoch:int=core.execute(Codec.command(13)).decode_u32(12)
	var hit:Dictionary=Codec.decode_density_ray(core.execute(Codec.density_ray_command(p+Vector3.UP*7,p-Vector3.UP*7,96,epoch,true)))
	return hit.position.y-p.y if hit.status=="hit" else INF

static func deck(core:RefCounted,local:Transform3D,profile:Array)->Dictionary:
	# Half-metre strips sample both shoulders, all the way to natural ground.
	var half:int=ceili(2*(profile[10]+profile[13]+1))
	var lane:int=mini(4,floori(profile[10]*2))
	var start:int=ceili((profile[7]+1)*2)
	var end:int=floori((profile[8]+profile[13])*2)
	var flat:=0.0
	var rise:=0.0
	var bank:=0.0
	var last:=PackedFloat32Array()
	var probes:=0
	for iz in range(start,end+1):
		var strip:=PackedFloat32Array()
		for ix in range(-half,half+1):
			var h:=height(core,local*Vector3(ix*.5,0,iz*.5))
			if not is_finite(h):return {"ok":false,"reason":"Missing approach contact"}
			probes+=1
			if absi(ix)<=lane and iz*.5>=profile[1]+1 and iz*.5<=profile[8]:flat=maxf(flat,absf(h))
			var slope:=0.0
			if not strip.is_empty():slope=absf(h-strip[-1])
			if not last.is_empty():slope=maxf(slope,absf(h-last[ix+half]))
			bank=maxf(bank,slope)
			if absi(ix)<=lane:rise=maxf(rise,slope)
			strip.append(h)
		last=strip
	return {"ok":probes>0,"probes":probes,"flat":flat,"slope":rad_to_deg(atan(2*rise)),"bank":rad_to_deg(atan(2*bank))}

static func connection(data:Dictionary,active:bool,problem:String="")->Dictionary:
	if data.has("no_road"):
		return {"state":"intentional","reason":data.no_road}
	var land:Dictionary=data.get("landscape",{})
	var kind:="driveway" if land.get("driveway",false) else ("trail" if land.get("trail",false) else "")
	if kind.is_empty():return {"state":"missing","reason":"no surface connection declared"}
	if not active:
		return {"state":"missing","kind":kind,"reason":problem if not problem.is_empty() else "corridor unavailable"}
	return {"state":"connected","kind":kind}

static func crossing(core:RefCounted,local:Transform3D,site:Script,roads:RefCounted)->Dictionary:
	var exit_z:float=site.PROFILE[8]
	var lateral:float=minf(1.25,site.PROFILE[10]*.6)
	var off_road:bool=site.DATA.has("no_road")
	var origin:=Vector3(0,0,exit_z if off_road else exit_z+22)
	var samples:Array[Transform3D]=[]
	var profile:=[]
	var count:=1 if off_road else 47
	for i in count:
		var pos:=local*Vector3(0,0,exit_z+i*.5)
		var y:=height(core,pos)
		if not is_finite(y):return {"ok":false,"reason":"Ground missing before the road"}
		profile.append(y)
		samples.append(Transform3D(Basis(),pos+Vector3.UP*y))
	var access:={"surface":profile,"lanes":[]}
	if off_road:
		origin.y=profile[0]
		access.no_road=site.DATA.no_road
	else:
		var mask:PackedByteArray=roads.placement_mask(samples,0.0)
		if mask.size()!=samples.size() or mask[-3]!=1 or mask[0]!=0:
			return {"ok":false,"reason":"Approach does not reach a registered road"}
		origin.y=profile[-3]
		access.road=exit_z+mask.find(1)*.5
		access.lanes=[-lateral,0,lateral]
	var data:=recipe(site)
	var stops:Array[Vector3]=[]
	for p:Array in data.approach:
		var pos:=Vector3(p[0],0,p[1])
		pos.y=height(core,local*pos)
		stops.append(pos)
	for p:Array in data.interior:stops.append(point(p))
	for p:Array in data["return"]:
		var pos:=point(p) if p.size()==3 else Vector3(p[0],0,p[1])
		if p.size()==2:pos.y=height(core,local*pos)
		stops.append(pos)
	stops.append(origin)
	var shoulders:=[] if off_road else [-lateral,lateral]
	for side:float in shoulders:
		for z:float in [exit_z+22,exit_z+11,exit_z+22]:
			var lane:=Vector3(side,0,z)
			lane.y=height(core,local*lane)
			stops.append(lane)
	stops.append(origin)
	for goal:Vector3 in stops:
		if not goal.is_finite():return {"ok":false,"reason":"No terrain at waypoint"}
	return {"ok":true,"origin":origin,"stops":stops,"access":access}

static func walk(tree:SceneTree,player:CharacterBody3D,motor:RefCounted,local:Transform3D,stops:Array[Vector3],visit:Callable=Callable())->Dictionary:
	var ticks:=0
	var motion_us:=0
	var route:=[]
	for goal in stops:
		var reached:=false
		for i in 420:
			await tree.physics_frame
			ticks+=1
			var delta:Vector3=local*goal-player.position
			delta.y=0
			if delta.length()<.10 and absf(player.position.y-local.origin.y-goal.y)<.22:
				reached=true
				break
			var start:=Time.get_ticks_usec()
			motor.set_simulation_tick(ticks)
			if not motor.prepare_movement(player,delta.normalized(),1./60.,false,false) or not motor.integrate_prepared(player,1./60.):break
			motion_us+=Time.get_ticks_usec()-start
		var ending:=local.affine_inverse()*player.position
		route.append([str(goal),str(ending),ticks,player.is_on_floor()])
		if not reached:
			return {"ok":false,"route":route,"reason":"Blocked on the way to "+str(goal)+" from "+str(ending)}
		if visit.is_valid() and not await visit.call(goal):
			return {"ok":false,"route":route,"reason":"Interaction failed at "+str(goal)}
	return {"ok":true,"route":route,"motion_us":motion_us,"ticks":ticks}
