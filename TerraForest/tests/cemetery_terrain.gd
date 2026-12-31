# SPDX-License-Identifier: 0BSD
# Headless, in-memory engineering survey. No world authoring or publication.
extends "res://cemetery_review.gd"
const Codec = preload("res://addons/volumetric_terrain/mesh_codec.gd")
const GENERATOR = 19
var core: RefCounted
var row: Dictionary

func send(packet: PackedByteArray) -> PackedByteArray:
	var reply: PackedByteArray = core.execute(packet)
	verify(Codec.reply_ok(reply),"native command "+str(packet.decode_u32(0)))
	return reply

func scan(points: PackedVector3Array, op:=31) -> PackedFloat32Array:
	var revision:=send(Codec.command(0)).decode_u32(12)
	var data:=PackedFloat32Array()
	var limit:=256 if op==37 else 512
	for i in range(0,points.size(),limit):
		var batch:=points.slice(i,i+limit)
		var args: Array = [batch.size()] if op==37 else ([revision,batch.size(),8] if op==30 else [revision,batch.size()])
		var packet:=Codec.command(op,args)
		packet.append_array(batch.to_byte_array())
		var reply:=send(packet)
		for j in batch.size():
			data.append(reply.decode_float(16+8*j if op==37 else 20+4*j))
	return data

func locate() -> Vector3i:
	var points:=PackedVector3Array()
	for x in range(-15,16):
		for z in range(-25,20):
			points.append(Vector3(x,0,z))
	for i in range(-6,7):
		for j in range(36,55):
			points.append(Vector3(i*.5,0,j*.5))
	row.survey_points=points.size()
	row.attempts=[]
	for x in [736,984,1224,620,1140,890,1360,460]:
		for z in [1220,680,1060,875,1470,530,1140,760]:
			var pos:=Vector3(x,0,z)
			var heights:=scan(Transform3D(Basis.IDENTITY,pos)*points,37)
			var lo:float=heights[0]
			var hi:=lo
			for h in heights:
				lo=minf(lo,h)
				hi=maxf(hi,h)
			var y:=floori(lo+2.0)
			y=clampi(roundi((lo+hi)*.5),ceili(hi-2.875),y) if ceili(hi-2.875)<=y else y
			var grade:=y-.125
			row.attempts.append([x,z,lo,hi,y])
			if lo>32 and hi-grade<=3 and y-lo<=2:
				row.fill_m=maxf(0,(y if row.covered else grade)-lo)
				row.cut_m=maxf(0,hi-grade)
				return Vector3i(x,y,z)
	return Vector3i.ZERO

func evaluate(label:String,points:PackedVector3Array,solid:bool,op:=31) -> void:
	var vals:=scan(points,op)
	var misses:=0
	var first:={}
	for j in vals.size():
		if (vals[j]<0)!=solid or not is_finite(vals[j]):
			if not misses:
				first={"at":str(points[j]),"density":vals[j]}
			misses+=1
	row.probes[label]={"count":points.size(),"misses":misses,"first":first}
	if misses or points.is_empty():
		row.failed.append(label)

func strip(p:Vector3,start:float,finish:float,y:float,width:float,height:float,cut:bool) -> Dictionary:
	return {"start":p+Vector3(0,y,start),"finish":p+Vector3(0,y,finish),"half_width":width,
	"depth":1.0 if cut else 4.0,"clearance":height,"material":1,"shoulder":0.0 if cut else 2.0,
	"rectangular":true,"level_caps":true,"cut_only":cut,"phase":"excavation" if cut else ""}

func survey(prefab:Resource,value:int,covered:bool) -> void:
	var begin:=Time.get_ticks_usec()
	core=ClassDB.instantiate("TerrainCore")
	send(Codec.command(6,[value,GENERATOR]))
	row={"seed":value,"generator":GENERATOR,"covered":covered,"failed":[],"probes":{}}
	report.sites.append(row)
	var origin:=locate()
	if not verify(origin!=Vector3i.ZERO,"site within budget "+str(value)):
		return
	row.origin=[origin.x,origin.y,origin.z]
	var p:=Vector3(origin)
	var surface:=PackedVector3Array()
	var rooms:=PackedVector3Array()
	for i in range(0,prefab.terrain_surface_sample_count(0),512):
		surface.append_array(prefab.terrain_surface_samples(origin,0,i,512,0))
	for i in range(0,prefab.clearance_sample_count(),512):
		rooms.append_array(prefab.clearance_samples(origin,0,i,512,0))
	var roof:=PackedVector3Array()
	var path:=PackedVector3Array()
	var footing:=PackedVector3Array()
	var air:=PackedVector3Array()
	var grave:=PackedVector3Array()
	var stone:=PackedVector3Array()
	var posts:=PackedVector3Array()
	var galleries:=PackedVector3Array()
	for item in prefab.get_model_attachments():
		if item.model.get_slice("/",1) in ["round","stele","cross"]:
			for x in [-.42,0,.42]:
				for z in [-.2,.77,1.74]:
					grave.append(p+item.transform*Vector3(x,-.02,z))
			for i in range(-4,5):
				for j in range(-8,9):
					stone.append(p+item.transform*Vector3(i*.115,0,.77+j*.13))
		elif item.model.get_slice("/",1)=="beacon":
			for j in 8:
				posts.append(p+item.transform*Vector3(.23*cos(j*PI/4),-.02,.23*sin(j*PI/4)))
	for side in [-1,1]:
		for z in [-12.0,-16.0,-19.405]:
			for j in range(5,25):
				for w in [-.29,0,.29]:
					for h in [-.02,.08,.92,1.83]:
						galleries.append(p+Vector3(j*.25*side,-6+h,z+w))
	for x in range(-9,9):
		for z in range(-21,-10):
			roof.append(p+Vector3(x+.5,-.5,z+.5))
			for y in [-5.98,-5.5,-4.2,-3.0,-2.05]:
				air.append(p+Vector3(x+.5,y,z+.5))
	for x in [-.92,-.45,0,.45,.92]:
		# Stop at the turn in front of the central tomb. The rear wall is solid.
		for j in range(0,150):
			var z:=17.9375-j*.25
			var y:=clampf(ceilf((z+1)*4)*.25,-6,0)
			for h in [-.02,.08,.92,1.83]:
				path.append(p+Vector3(x,y+h,z))
	for x in range(-4,5):
		for z in range(37,53):
			footing.append(p+Vector3(x*.5,-.225,z*.5))
	var mask:Dictionary=prefab.terrain_surface_clearance(origin,0,0,true)
	if not verify(mask.get("ok",false) and not mask.segments.is_empty(),"native surface mask"):
		return
	var bed:=[strip(p,-25,19,-.125,15,8,false),strip(p,18,26,-.125,2.25,8,false)]
	var visible:=PackedVector3Array()
	var buried:=PackedVector3Array()
	for q in surface:
		if is_equal_approx(q.y,p.y-1.02) and q.z<p.z-7.0:
			buried.append(q)
		else:
			visible.append(q)
	row.buried_top_samples=buried.size()
	var clearance: Array=[]
	for segment in mask.segments:
		if covered and is_equal_approx(segment.start.y,p.y-1.125) and segment.start.z<p.z-7.0:
			continue
		clearance.append(segment)
	if covered:
		# The grave field is unpaved. Native clearance masks recess the soil
		# under the paved path and steps. Keep the same 125 mm paving reveal.
		bed[0]=strip(p,-25,19,0,15,8,false)
		bed[0].shoulder=0.0
		bed[1]=strip(p,17,27,-.125,3,8,false)
		bed[1].shoulder=0.0
		clearance.append(strip(p,17,26,-.125,2.25,4,true))
	var excavation:=[strip(p,-23.125,-7.875,-6.125,3.125,4.35,true),strip(p,-21.125,-10.875,-6.125,9.125,4.35,true)]
	for j in range(1,7):
		excavation.append(strip(p,-j-1.125,-j+.125,-j+.125,1.125,j+1.0,true))
	var ops:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
	var initial:Array=ops.compile(bed,[])
	var cuts:Array=ops.compile(excavation+clearance,[])
	verify(initial.size()==bed.size() and cuts.size()==excavation.size()+clearance.size(),"packet count")
	row.packets=[initial.size(),excavation.size(),clearance.size()]
	row.changes=0
	for packet in initial:
		row.changes+=send(packet).decode_u32(16)
	row.before_air_in_soil=0
	for d in scan(air):
		row.before_air_in_soil+=int(d<0)
	verify(row.before_air_in_soil>0,"excavation has work")
	for packet in cuts:
		row.changes+=send(packet).decode_u32(16)
	var supports:PackedVector3Array=prefab.foundation_samples(origin,0,0)
	evaluate("foundation",supports,true,29)
	evaluate("deep",supports,true,30)
	evaluate("standard_air",rooms,false)
	evaluate("standard_surfaces",surface,false)
	evaluate("non_roof_surfaces",visible,false)
	evaluate("soil_over_crypt",roof,true)
	evaluate("gallery_clearance",air,false)
	evaluate("approach_support",footing,true)
	evaluate("approach_air",Transform3D(Basis.IDENTITY,Vector3(0,.3,0))*footing,false)
	evaluate("grave_support",grave,true)
	evaluate("base_full_20mm",Transform3D(Basis.IDENTITY,Vector3(0,-.02,0))*stone,true)
	evaluate("base_full_50mm",Transform3D(Basis.IDENTITY,Vector3(0,-.05,0))*stone,true)
	evaluate("lamp_posts",posts,true)
	evaluate("lamp_footing_150mm",Transform3D(Basis.IDENTITY,Vector3(0,-.13,0))*posts,true)
	evaluate("six_gallery_routes",galleries,false)
	evaluate("grave_clearance",Transform3D(Basis.IDENTITY,Vector3(0,.05,0))*grave,false)
	evaluate("gate_stair_nave",path,false)
	var saved:=send(Codec.command(4)).slice(12)
	var repeat_points:=surface+rooms+roof+path+grave+air+footing+supports+galleries+posts+stone
	for drop in [.02,.05]:
		repeat_points.append_array(Transform3D(Basis.IDENTITY,Vector3(0,-drop,0))*stone)
	repeat_points.append_array(Transform3D(Basis.IDENTITY,Vector3(0,-.13,0))*posts)
	var before:=scan(repeat_points)
	var reload:=Codec.command(5)
	reload.append_array(saved)
	core=ClassDB.instantiate("TerrainCore")
	send(reload)
	var after:=scan(repeat_points)
	verify(before==after,"fresh terrain core density replay")
	row.density_sha256=digest(before.to_byte_array())
	row.replay_count=after.size()
	row.elapsed_us=Time.get_ticks_usec()-begin

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):
			out=arg.get_slice("=",1)
	if out.is_empty() or not args.has("--temporary") or not ProjectSettings.globalize_path("res://").replace("\\","/").contains("/.build/block_capacity/terrain/"):
		quit(2)
		return
	var path:String=get_script().resource_path
	base=path.get_base_dir().get_base_dir()
	if not FileAccess.file_exists(path+".uid"):
		FileAccess.open(path+".uid",FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	var prefab:Resource=load(base.path_join(PREFAB))
	report.sites=[]
	if verify(prefab!=null,"review asset") and prepare(prefab):
		for value in [1703,42,0]:
			survey(prefab,value,false)
			survey(prefab,value,true)
	report.final=memory()
	FileAccess.open(out.path_join("results.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	if report.failures.is_empty() and report.sites.size()==6:
		print("SURVEY COMPLETE ",report.checks," execution checks, see per-site fit exceptions")
		quit()
	else:
		quit(1)
