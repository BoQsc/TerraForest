# SPDX-License-Identifier: 0BSD
# Compare the actual registered KORVEN hands. Only the pose may change.
# Read the published hand once. Never write into a source or a weapon.
extends "../ranged_weapons/fitted_review.gd"

const Strain=preload("hand_strain.gd")
# Camera solved from the reported K13 both-hands panel, in millimetres.
const EYE=Vector3(-700.938132,-57.055219,297.604278)
const TARGET=Vector3(-19.840802,11.054514,52.409239)
const TILE=Vector2i(800,448)
const LABELS=["Reported angle","Thumb side","First person","Same view, matte","Thumb and palm, matte","Palm and fingers"]
var panel:=SubViewport.new()
var sheet:=Image.create_empty(1600,TILE.y*LABELS.size(),false,Image.FORMAT_RGB8)
var label:=Label.new()
var csv:FileAccess
var checks:=0
var failures:=0
var readings:=[]
var flags:=[]
var initial_args:=PackedStringArray()

func _initialize()->void:
	call_deferred("inspect")

func verify(success:bool,what:String)->void:
	checks+=1
	if success:return
	if failures<12:print("FAIL ",what)
	failures+=1

# Measure the blocking surface in the reported camera along the ray to
# the first thumb ring centre. A thumb skin hit is expected. A forearm
# or unrelated palm hit can conceal the attachment.
func blocked_mm(rig:Rig,p:PackedVector3Array)->Dictionary:
	var root_ring:=rig.layout.centers(p,4)[0]
	# The hand transform is in metres. Convert both to mm after inversion.
	var eye:=(rig.transform.affine_inverse()*(EYE*.001))*1000.
	var point:=root_ring*1000.
	var best:=0.
	var front:=Vector3i(-1,-1,-1)
	var index:PackedInt32Array=rig.original[Mesh.ARRAY_INDEX]
	for i in range(0,index.size(),3):
		var a:=index[i]
		var b:=index[i+1]
		var c:=index[i+2]
		var hit=Geometry3D.segment_intersects_triangle(eye,point,p[a]*1000.,p[b]*1000.,p[c]*1000.)
		if hit==null:continue
		var distance:=point.distance_to(hit)
		if distance>best:
			best=distance
			front=Vector3i(a,b,c)
	return {"depth":best,"face":front}

func profile(candidate:bool)->bool:
	valid=true
	args=initial_args.duplicate()
	contact_static=true
	args.append("--alternate")
	var profiles:Script=Profiles
	registered=profiles.get_script_constant_map().duplicate()
	# The registered caller uses this same diagnostic to select native
	# bind-relative hinges. The original K13 profile predates them.
	strain_reader=Strain if candidate else null
	if candidate:args.append_array(PackedStringArray(["--opposition","--refined"]))
	# Use the same inheritance as the static caller. No poses or contact
	# coordinates live here. The camera below stays fixed for comparison.
	for version in ["ALTERNATE","OPPOSITION","REFINED"]:
		if not candidate and version!="ALTERNATE":break
		var prefix:String="KORVEN_"+version
		if not registered.has(prefix):return false
		registered.KORVEN_STATIC=registered[prefix]
		for suffix in ["_PRIMARY_ARM","_SUPPORT_ARM","_PRIMARY_ROLL","_SUPPORT_ROLL","_PRIMARY_PALM","_SUPPORT_PALM"]:
			if registered.has(prefix+suffix):registered["KORVEN"+suffix]=registered[prefix+suffix]
			elif suffix.ends_with("_PALM") and version!="ALTERNATE":return false
	return assemble("korven_holo") and valid and hands.size()==2

func sample(rig:Rig,side:int,mode:String,title:String,start:Array,end:PackedVector3Array)->Dictionary:
	var d:=Strain.measure(rig.layout,start,end)
	verify(not d.is_empty(),"measured "+title+" "+mode)
	if d.is_empty():return {}
	for region in d.regions:
		var s:Dictionary=d.regions[region]
		csv.store_csv_line(PackedStringArray([title,side,mode,region,s.faces,s.edge_min,s.edge_max,
			str(s.shortest),str(s.longest),s.area_min,s.area_max,str(s.compressed),str(s.expanded),
			d.thumb_turn_deg,d.thumb_peak_step_deg,region in d.review]))
		if mode=="displayed" and not side:
			print("ITEM ",title," ",region," ratios ",Vector4(s.edge_min,s.edge_max,s.area_min,s.area_max)," min face ",s.compressed)
	if title=="Revised":
		verify(d.review.is_empty(),"strain on "+str(side)+" "+mode)
	if mode=="displayed" and not d.review.is_empty():
		print("REVIEW ",title," ",side," ",",".join(d.review))
	return d

# Curving the centre line changes end-to-end distance. Measure the short
# links and each cross section instead, separately from surface strain.
func section_error(rig:Rig,start:PackedVector3Array,end:PackedVector3Array)->Vector2:
	var worst:=Vector2.ZERO
	for digit in 5:
		var a:=rig.layout.centers(start,digit)
		var b:=rig.layout.centers(end,digit)
		for j in a.size():
			if j:
				var delta:=a[j].distance_to(a[j-1])-b[j].distance_to(b[j-1])
				worst.x=maxf(worst.x,absf(delta))
			var ring:PackedInt32Array=rig.layout.rings[digit][j]
			for i in ring:
				var dr:=a[j].distance_to(start[i])-b[j].distance_to(end[i])
				worst.y=maxf(worst.y,absf(dr))
	return worst*1000.

func screen_lean(rig:Rig,centres:PackedVector3Array)->float:
	var to_view:=Transform3D(Basis.looking_at(TARGET-EYE),EYE).affine_inverse()
	var a:=to_view*((rig.transform*centres[0])*1000.)
	var b:=to_view*((rig.transform*centres[-1])*1000.)
	var span:=b/(-b.z)-a/(-a.z)
	return rad_to_deg(atan2(-span.x,span.y))

func evaluate(candidate:bool)->void:
	var title:="Revised" if candidate else "K13"
	for side in 2:
		var rig:=hands[side]
		var current:Array=rig.skin.mesh.surface_get_arrays(0)
		var src:Array=rig.original
		var bind:PackedVector3Array=src[Mesh.ARRAY_VERTEX]
		var q:PackedVector3Array=current[Mesh.ARRAY_VERTEX]
		var error:=section_error(rig,bind,q)
		print("ITEM ",title," bind ",registered.KORVEN_STATIC[side][0]," side ",side," max section interval / radius change mm ",error)
		verify(error.x<.001 and error.y<.001,"rigid digit sections and lengths")
		var alias:=Strain.measure(rig.layout,src,bind)
		verify(not alias.is_empty() and alias.review.is_empty() and absf(alias.thumb_turn_deg)<.001,"neutral strain")
		var raw:=sample(rig,side,"pre_wrist",title,src,rig.displayed)
		var prior:=src.duplicate()
		prior[Mesh.ARRAY_VERTEX]=rig.displayed
		var wrist:=sample(rig,side,"wrist_only",title,prior,q)
		var d:=sample(rig,side,"displayed",title,src,q)
		if raw.is_empty() or wrist.is_empty() or d.is_empty() or side:continue
		var thumb:=rig.layout.centers(q,4)
		var direction:=rig.basis*(thumb[-1]-thumb[0])*1000.
		var lean:=rad_to_deg(atan2(-direction.z,direction.y))
		var projected:=screen_lean(rig,thumb)
		print("ITEM ",title," forward in reported view deg ",projected)
		var block:=blocked_mm(rig,q)
		var values:={"palm":d.regions.palm.area_min,"thumb":d.regions.thumb.edge_max,
			"twist":absf(d.thumb_turn_deg),"lean":lean,"depth":block.depth,"projected":projected}
		readings.append(values)
		flags.append(d.review)
		print("ITEM ",title," thumb vector mm ",direction," axial change deg ",d.thumb_turn_deg,
			" pitch toward front deg ",lean," nearest surface mm ",block.depth," triangle ",block.face)
		print("ITEM ",title," palm alone ",raw.regions.palm.area_min," wrist alone ",wrist.regions.palm.area_min)
		if not candidate:
			verify(absf(projected+10.52)<.15 and absf(lean+3.27)<.12 and absf(d.thumb_turn_deg-76.22)<.3,"reported thumb orientation")
			verify(absf(raw.regions.palm.area_min-.17966)<.001 and absf(d.regions.thumb.edge_max-1.63868)<.002,"reproduce compression and stretch")
			verify(block.depth>60.,"reported wrist overlap")

func record(row:int,candidate:bool)->void:
	var focus:=Vector3(-.038,.023,-.15)
	var target:=focus
	var eye:=focus+Vector3(-.27,-.093,-.055)
	var fov:=31.
	var roll:=0.
	var region:=Rect2i(Vector2i.ZERO,panel.size)
	match row:
		0:
			eye=EYE*.001
			target=TARGET*.001
			fov=30.
			region=Rect2i(50,169,982,550)
		2:
			var view:Array=registered.KORVEN_ALTERNATE_CAMERA
			eye=view[0]*.001
			target=view[1]*.001
			fov=view[2]
			roll=view[3]
		3:
			prop.hide()
			hands[1].hide()
			var shape:=StandardMaterial3D.new()
			shape.albedo_color=Color("858585")
			shape.roughness=1.
			shape.metallic_specular=0.
			hands[0].skin.material_override=shape
			eye=EYE*.001
			target=TARGET*.001
			fov=30.
			region=Rect2i(105,201,620,347)
		4:
			target=Vector3(-.032,.032,-.165)
			eye=target+Vector3(-.11,.145,-.179)
			fov=35.
		5:
			prop.show()
			hands[0].skin.material_override=hands[0].frozen
			eye=focus+Vector3(.284,-.206,.02)
			target=Vector3(-.025,.036,-.165)
			fov=32.
	camera.near=.04
	camera.look_at_from_position(eye,target,Vector3.UP)
	camera.fov=fov
	if roll:camera.rotate_object_local(Vector3.FORWARD,deg_to_rad(roll))
	label.scale=Vector2.ONE*float(region.size.y)/900.
	label.position=Vector2(region.position)+Vector2(24,18)*label.scale
	label.text=("Revised" if candidate else "K13")+"    /    "+LABELS[row]
	for draw in 3:await RenderingServer.frame_post_draw
	var image:=panel.get_texture().get_image().get_region(region)
	image.convert(Image.FORMAT_RGB8)
	image.resize(TILE.x,TILE.y,Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(image,Rect2i(Vector2i.ZERO,TILE),Vector2i(int(candidate),row)*TILE)

func compare()->void:
	if not reader.read_current():
		verify(false,"active GLB")
		return
	print("ITEM current GLB ",FileAccess.get_sha256(Reader.CURRENT))
	panel.own_world_3d=true
	panel.size=Vector2i(1600,900)
	panel.msaa_3d=Viewport.MSAA_4X
	panel.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(panel)
	panel.add_child(stage)
	stage.add_child(camera)
	studio()
	panel.add_child(label)
	label.add_theme_font_size_override("font_size",32)
	label.add_theme_constant_override("outline_size",7)
	label.add_theme_color_override("font_outline_color",Color("182229"))
	csv=FileAccess.open(output.path_join("wrist.csv"),FileAccess.WRITE)
	if not csv:
		verify(false,"CSV output")
		return
	csv.store_csv_line(["trial","side","stage","region","faces","min_edge","max_edge","shortest","longest",
		"min_area","max_area","compressed","expanded","thumb_turn_deg","thumb_step_deg","review"])
	for trial in 2:
		var candidate:=trial>0
		if not profile(candidate):
			verify(false,"registered static contact "+str(candidate))
			break
		evaluate(candidate)
		for row in LABELS.size():await record(row,candidate)
		for hand in hands:hand.free()
		hands.clear()
		prop.free()
	csv.close()
	if readings.size()!=2:return
	var a:Dictionary=readings[0]
	var b:Dictionary=readings[1]
	verify(b.lean>0. and b.projected>0. and b.lean>a.lean,"thumb points forward in the pose and image")
	verify(b.palm>a.palm and b.thumb<a.thumb and b.twist<a.twist,"improved whole pose strain")
	verify(b.depth<a.depth and b.depth>0.,"reduce occlusion of thumb base")
	var bytes:=sheet.save_jpg_to_buffer(.94)
	if bytes.size()>1240*1024:bytes=sheet.save_jpg_to_buffer(.82)
	verify(bytes.size()<=1240*1024,"bounded sheet")
	if bytes.size()<=1240*1024:
		var f:=FileAccess.open(output.path_join("wrist.jpg"),FileAccess.WRITE)
		verify(f!=null and f.store_buffer(bytes),"paired capture")
		if f:f.close()

func inspect()->void:
	initial_args=args.duplicate()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
	if output.is_empty() or not "--temporary" in args or not "--wrist" in args or not "--registered-static" in args:
		quit(2)
		return
	await compare()
	verify(readings.size()==2,"static profile pair")
	print("CONTROL ",checks," checks, ",failures," failures")
	if failures==0:print("CONTROL PASS")
	quit(1 if failures else 0)
