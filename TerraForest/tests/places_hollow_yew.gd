# SPDX-License-Identifier: 0BSD
# Local, isolated Hollow Yew contact study. No runtime or asset changes.
extends "cemetery_terrain.gd"

var trial:Dictionary
var depth:float

func grave(kind: String) -> void:
	super.grave(kind)
	box("ash",0,-depth*.5,.77,.94,depth,2.1)

func is_cover(at:Vector3) -> bool:
	if is_equal_approx(at.y,-1.02):
		for span in trial.buried_roof_xz:
			if at.x>=span[0] and at.x<=span[2] and at.z>=span[1] and at.z<=span[3]:
				return true
	return false

func choose_site(turn: Transform3D) -> Vector3i:
	var points:=PackedVector3Array()
	for x in range(-15,16):
		for z in range(-25,20):
			points.append(Vector3(x,0,z))
	for i in range(-6,7):
		for j in range(36,55):
			points.append(Vector3(i*.5,0,j*.5))
	points=turn*points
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

func survey_turn(prefab:Resource,value:int,turns:int) -> void:
	var covered:=true
	var turn:=Transform3D.IDENTITY
	var quarter:=Transform3D(Basis(Vector3.BACK,Vector3.UP,Vector3.LEFT),Vector3.RIGHT)
	for j in turns:
		turn=quarter*turn
	var begin:=Time.get_ticks_usec()
	core=ClassDB.instantiate("TerrainCore")
	send(Codec.command(6,[value,GENERATOR]))
	row={"rotation":turns,"seed":value,"generator":GENERATOR,"covered":covered,"failed":[],"probes":{}}
	report.sites.append(row)
	var origin:=choose_site(turn)
	if not verify(origin!=Vector3i.ZERO,"site within budget "+str(value)):
		return
	row.origin=[origin.x,origin.y,origin.z]
	var p:=Vector3(origin)
	var surface:=PackedVector3Array()
	var rooms:=PackedVector3Array()
	for i in range(0,prefab.terrain_surface_sample_count(0),512):
		surface.append_array(prefab.terrain_surface_samples(origin,turns,i,512,0))
	for i in range(0,prefab.clearance_sample_count(),512):
		rooms.append_array(prefab.clearance_samples(origin,turns,i,512,0))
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
					stone.append(p+item.transform*Vector3(i*.115,-depth,.77+j*.13))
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
	var transform:=Transform3D(Basis.IDENTITY,p)*turn*Transform3D(Basis.IDENTITY,-p)
	var inv:=transform.affine_inverse()
	var local_posts:=Transform3D(Basis.IDENTITY,-p)*posts
	var supports_posts:PackedByteArray=world.sample_solid(local_posts)
	verify(supports_posts.count(1)==32,"four block-supported lamp bases")
	grave=transform*grave
	air=transform*air
	path=transform*path
	roof=transform*roof
	stone=transform*stone
	posts=transform*posts
	footing=transform*footing
	galleries=transform*galleries
	var mask:Dictionary=prefab.terrain_surface_clearance(origin,turns,0,true)
	if not verify(mask.get("ok",false) and not mask.segments.is_empty(),"native surface mask"):
		return
	var bed:=[strip(p,-25,19,-.125,15,8,false),strip(p,18,26,-.125,2.25,8,false)]
	var visible:=PackedVector3Array()
	var buried:=PackedVector3Array()
	for q in surface:
		if is_cover(inv*q-p):
			buried.append(q)
		else:
			visible.append(q)
	row.buried_top_samples=buried.size()
	var clearance: Array=[]
	for segment in mask.segments:
		if covered and is_equal_approx(segment.start.y,p.y-1.125):
			var valid:=true
			for end in [segment.start,segment.finish]:
				for side in [-1,1]:
					var corner:Vector3=end+Vector3(0,0,side*(segment.half_width-.126))
					corner.x+=.126 if end==segment.start else -.126
					corner.y+=.105
					valid=valid and is_cover(inv*corner-p)
			if not verify(valid,"roof run inside authored cover"):
				return
			continue
		clearance.append(segment)
	if covered:
		# The grave field is unpaved. Native clearance masks recess the soil
		# under the paved path and steps. Keep the same 125 mm paving reveal.
		bed[0]=strip(p,-25,19,0,15,8,false)
		bed[0].shoulder=0.0
		bed[1]=strip(p,17,27,-.125,3,8,false)
		bed[1].shoulder=0.0
		var entry:=strip(p,17,26,-.125,2.25,4,true)
		entry.start=transform*entry.start
		entry.finish=transform*entry.finish
		clearance.append(entry)
	var excavation:=[strip(p,-23.125,-7.875,-6.125,3.125,4.35,true),strip(p,-21.125,-10.875,-6.125,9.125,4.35,true)]
	for j in range(1,7):
		excavation.append(strip(p,-j-1.125,-j+.125,-j+.125,1.125,j+1.0,true))
	for piece in bed+excavation:
		piece.start=transform*piece.start
		piece.finish=transform*piece.finish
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
	var supports:PackedVector3Array=prefab.foundation_samples(origin,turns,0)
	evaluate("foundation",supports,true,29)
	evaluate("deep",supports,true,30)
	evaluate("standard_air",rooms,false)
	evaluate("standard_surfaces",surface,false)
	evaluate("non_roof_surfaces",visible,false)
	evaluate("soil_over_crypt",roof,true)
	evaluate("gallery_clearance",air,false)
	evaluate("approach_support",footing,true)
	evaluate("approach_air",Transform3D(Basis.IDENTITY,Vector3(0,.3,0))*footing,false)
	evaluate("roof_contact",buried,true)
	evaluate("grave_footing",stone,true)
	evaluate("lamp_air",posts,false)
	evaluate("six_gallery_routes",galleries,false)
	evaluate("grave_clearance",Transform3D(Basis.IDENTITY,Vector3(0,.05,0))*grave,false)
	evaluate("gate_stair_nave",path,false)
	verify(row.probes.standard_surfaces.misses==buried.size() and buried.size()==2376,"covered diagnostics")
	var saved:=send(Codec.command(4)).slice(12)
	var repeat_points:=surface+rooms+roof+path+grave+air+footing+supports+galleries+posts+stone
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
	if out.is_empty() or not args.has("--temporary") or not ProjectSettings.globalize_path("res://").replace("\\","/").contains("/.build/block_capacity/terrain/80067e135769fbfe1859/"):
		quit(2)
		return
	var path:String=get_script().resource_path
	base=path.get_base_dir().get_base_dir()
	if not FileAccess.file_exists(path+".uid"):
		FileAccess.open(path+".uid",FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	var record:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(base.path_join("addons/addon_places/next/hollow_yew/place.json")))
	var original:Resource=load(base.path_join(record.design))
	trial=record.terrain.contact_trial
	depth=trial.grave_base_depth_m
	var prefab:Resource=original.duplicate()
	var cells:PackedInt32Array=prefab.get_records()
	var paving:=0
	var old_world:Node=ClassDB.instantiate("NativeBlockWorld")
	var placer:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	var shell:Resource=ClassDB.instantiate("NativeBlockPrefab")
	verify(shell.configure(cells) and placer.place(old_world,shell,Vector3i.ZERO,0,{},[]).ok,"original shell")
	for j in range(0,cells.size(),4):
		if cells[j]==0 and cells[j+1]==-1 and cells[j+2]==13:
			paving=cells[j+3]
	var anchors:=PackedVector3Array()
	for item in prefab.get_model_attachments():
		if item.model.get_slice("/",1)=="beacon":
			anchors.append(item.transform.origin-Vector3.UP*.02)
	report.original_block_anchors=old_world.sample_solid(anchors).count(1)
	verify(report.original_block_anchors==2,"two original anchors on paving")
	old_world.free()
	for pad in trial.lamp_pad_cells:
		cells.append_array(PackedInt32Array([int(pad[0]),int(pad[1]),int(pad[2]),paving]))
	verify(paving!=0 and prefab.configure(cells) and prefab.configure_model_attachments(original.get_model_attachments()) and prefab.get_model_attachments().size()==103 and original.get_cell_count()==1956,"detached paving pads")
	report.sites=[]
	if report.failures.is_empty() and prepare(prefab):
		var doc:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
		var opened:Dictionary=doc.open_source(prefab,{"id":record.id,"kind":"structural_poi","model_bounds":bounds})
		report.document_ok=opened.ok
		report.document_reason=opened.get("reason","")
		if opened.ok:
			var restored:Resource=doc.capture_asset()
			verify(restored.get_records()==prefab.get_records() and restored.get_model_attachments()==prefab.get_model_attachments(),"authoring copy")
		for value in record.terrain.test_seeds:
			for turns in 4:
				survey_turn(prefab,int(value),turns)
	report.final=memory()
	FileAccess.open(out.path_join("results.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	if report.failures.is_empty() and report.sites.size()==12:
		print("PLACES SURVEY COMPLETE ",report.checks)
		quit()
	else:
		quit(1)
