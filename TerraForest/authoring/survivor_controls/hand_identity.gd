# SPDX-License-Identifier: 0BSD
# Observe the real assembled poses. No copy of the weapon settings or fit.
extends "../ranged_weapons/fitted_review.gd"
const Rules=preload("motion.gd")
const Bake=preload("hand_bake.gd")
const Body=preload("../../addons/addon_character_calibration/mannequin.gd")
const Layout=preload("../hand_rig/fitted_layout.gd")
const LABELS=["Empty   /   05B","Pick   /   closed","Pick   /   feed","Cup   /   bind","VORAN","KORVEN"]
var directory:=""
var screen:=SubViewport.new()
var cam:=Camera3D.new()
var model:=MeshInstance3D.new()
var text:=Label.new()
var csv:FileAccess
var baked:MeshLibrary
var unbent:=[]
var checks:=0
var failures:=0
var views:=[]

func _initialize()->void:
	call_deferred("compare_hands")

func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		print("FAIL ",what)
		failures+=1

func compare_hands()->void:
	var sealed:="--sealed" in args
	var source:=Reader.CURRENT
	var extracted:=""
	for arg in args:
		if arg.begins_with("--hand-glb="):source=arg.trim_prefix("--hand-glb=")
		if arg.begins_with("--hand-stage="):extracted=arg.trim_prefix("--hand-stage=")
		if arg.begins_with("--check-evidence-dir="):directory=arg.trim_prefix("--check-evidence-dir=")
	if directory.is_empty() or not "--temporary" in args or (not sealed and (not "--identity" in args or source!=Reader.CURRENT or extracted!="")) or not reader.read_current(FileAccess.get_file_as_bytes(source)):
		quit(2)
		return
	if "--registered-static" in args:
		contact_static=true
		var active:=preload("static_grips.gd")
		registered=active.registered(Profiles,["VORAN","KORVEN"])
		if registered.is_empty():
			print("FAIL missing paired rigid controls")
			quit(1)
			return
		args.append_array(active.options())
		strain_reader=preload("hand_strain.gd")
		rigid_reader=preload("rigid_thumb.gd")
		print("ITEM paired registered grips VORAN_RIGID and KORVEN_RIGID")
	# Use the unbent construction only as a visual reference. The poses
	# come from the same GLB as the weapon study, even on a clean checkout.
	var library:=load(Body.CURRENT) as MeshLibrary
	for key in ["HandL","HandR"]:
		var id:=library.find_item_by_name(key)
		if id<0:
			print("FAIL missing unbent reference ",key)
			quit(1)
			return
		unbent.append(library.get_item_mesh(id).surface_get_arrays(0))
	if sealed:
		baked=ResourceLoader.load(extracted,"MeshLibrary",ResourceLoader.CACHE_MODE_IGNORE) as MeshLibrary
	else:
		baked=Bake.new().build()
	if not baked or baked.get_meta("source_sha256")!=FileAccess.get_sha256(source):
		print("FAIL stale hand extraction")
		quit(1)
		return
	print("ITEM hand source ",baked.get_meta("source_sha256"))
	csv=FileAccess.open(directory.path_join("profiles.csv"),FileAccess.WRITE)
	csv.store_csv_line(["pose","side","input","digit","length_mm","pad_mm","prox_diameter_mm","mid_diameter_mm","tip_diameter_mm","section_rms_change_mm","palm_relief_mm","wrist_fraction"])
	root.add_child(stage)
	stage.add_child(camera)
	for k in LABELS.size():
		if k>=4:
			# A failed pistol fit must not contaminate the rifle result.
			# Each failure is recorded independently by expect().
			valid=true
			if not assemble("korven_holo" if k==5 else LABELS[k].to_lower()) or hands.size()!=2:
				expect(false,"weapon assembly")
				break
			expect(valid,LABELS[k]+" contact and fit")
		for side in 2:views.append(read_hand(k,side))
		if k>=4:
			for rig in hands:rig.free()
			hands.clear()
			prop.free()
	csv.close()
	if views.size()==LABELS.size()*2:await render()
	else:
		for node in [screen,cam,model,text]:node.free()
	print("CONTROL ",checks," checks, ",failures," failures")
	if failures==0:print("CONTROL PASS")
	quit(1 if failures else 0)

func weapon(name:String,side:int)->Dictionary:
	var rig:=hands[side]
	var pose:String=Profiles.TABLE[name][side][0]
	if not registered.is_empty():
		var pair_key:="VORAN_STATIC" if name=="voran" else "KORVEN_STATIC"
		pose=registered[pair_key][side][0]
	expect(rig.layout.shaft==(pose in ["PowerGrip","Slide"]),"bound hand layout "+name)
	var source:=reader.hand(side==1,pose).surface_get_arrays(0)
	var a:=rig.skin.mesh.surface_get_arrays(0)
	for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
		expect(source[slot]==rig.original[slot],"%s side %d input %d"%[name,side,slot])
		if slot!=Mesh.ARRAY_VERTEX:expect(source[slot]==a[slot],"weapon chart")
	var w:=rig.wrist_degrees
	var fraction:=Rules.wrist_load(w.x,w.y,w.z).length()
	print("ITEM ",name," ",side," ",pose," ",w," envelope ",fraction)
	if fraction*fraction>1.00001:print("REVIEW ",name," side ",side," exceeds combined wrist limit")
	return {"arr":a,"input":pose,"fraction":fraction,"src":source[Mesh.ARRAY_VERTEX]}

func read_hand(k:int,side:int)->Array:
	var right:=side==1
	var input:="Relaxed"
	var a:Array
	var base:PackedVector3Array
	var fraction:=0.
	if k<3:
		input="Relaxed" if k==0 else "Slide"
		var label:=input+("R" if right else "L")
		var mesh:Mesh=baked.get_item_mesh(baked.get_meta("slots")[label])
		var glb:=reader.hand(right,input)
		a=mesh.surface_get_arrays(0)
		var b:=glb.surface_get_arrays(0)
		for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
			expect(a[slot]==b[slot],"%s side %d slot %d"%[input,side,slot])
		base=a[Mesh.ARRAY_VERTEX]
		if k==2:
			var blend:=mesh.surface_get_blend_shape_arrays(0)[0]
			expect(blend[Mesh.ARRAY_VERTEX]==glb.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX],"Feed vertices")
			a[Mesh.ARRAY_VERTEX]=blend[Mesh.ARRAY_VERTEX]
			a[Mesh.ARRAY_NORMAL]=blend[Mesh.ARRAY_NORMAL]
			var take:Dictionary=reader.performance.takes.FP_PickWide
			expect(take.poses[side]=="Slide","pickaxe grip")
		print("ITEM extracted ",k," side ",side," vertices ",base.size())
	elif k==3:
		input="Cup"
		a=reader.hand(right,input).surface_get_arrays(0)
		base=a[Mesh.ARRAY_VERTEX]
	else:
		var w:=weapon(LABELS[k].to_lower(),side)
		a=w.arr
		fraction=w.fraction
		input=w.input
		base=w.src
	var layout:=Layout.new()
	var closed:=input in ["PowerGrip","Slide"]
	var template:=reader.hand(right,"PowerGrip" if closed else "Relaxed")
	expect(layout.decode(reader.data.hands,template.surface_get_arrays(0),closed),"layout")
	var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var relief:=prominence(layout,points,right)
	for d in 5:
		var size:=layout.profile(points,d)
		var row:=[LABELS[k],"R" if right else "L",input,Controls.DIGITS[d],size.x,size.y]
		for u in [.25,.55,.88]:row.append(diameter(points,layout.rings[d][layout.landmark(d,u)]))
		var squared:=0.
		var count:=0
		for ids in layout.rings[d]:
			if ids.size()<3:continue
			squared+=pow(diameter(points,ids)-diameter(base,ids),2.)
			count+=1
		row.append(sqrt(squared/count))
		row.append(relief)
		row.append(fraction)
		csv.store_csv_line(PackedStringArray(row))
	return a

# Diameter of an equal-area circle on each oblique polygonal ring.
func diameter(p:PackedVector3Array,ids:PackedInt32Array)->float:
	var sum:=Vector3.ZERO
	var origin:=p[ids[0]]
	for i in range(1,ids.size()-1):sum+=(p[ids[i]]-origin).cross(p[ids[i+1]]-origin)
	return 2000.*sqrt(sum.length()/(2.*PI))

# Sample skin on the palm face, 34 mm forward of the wrist. The sign
# follows the mirrored thumb. Exclude finger triangles from both probes.
func prominence(layout:Layout,p:PackedVector3Array,right:bool)->float:
	var index:PackedInt32Array=reader.hand(right,"PowerGrip" if layout.shaft else "Relaxed").surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var zs:=[]
	for x in [0.,-21. if right else 21.]:
		var z:=INF
		for i in range(0,index.size(),3):
			var a:=index[i]
			var b:=index[i+1]
			var c:=index[i+2]
			if layout.digit[a]>=0 or layout.digit[b]>=0 or layout.digit[c]>=0:continue
			var hit=Geometry3D.segment_intersects_triangle(Vector3(x,34,-100),Vector3(x,34,100),p[a]*1000.,p[b]*1000.,p[c]*1000.)
			if hit!=null:z=minf(z,hit.z)
		if not is_finite(z):return NAN
		zs.append(z)
	return zs[0]-zs[1]

func render()->void:
	root.add_child(screen)
	screen.size=Vector2i(530,530)
	screen.own_world_3d=true
	screen.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	screen.add_child(cam)
	screen.add_child(model)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.current=true
	cam.size=.244
	cam.near=.01
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("202b35")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d9edf9")
	env.ambient_light_energy=.39
	env.ssao_enabled=true
	env.ssao_radius=.018
	env.ssao_intensity=2.1
	cam.environment=env
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("c7b59d")
	mat.roughness=.81
	model.material_override=mat
	var light:=DirectionalLight3D.new()
	cam.add_child(light)
	light.rotation_degrees=Vector3(-46,-39,0)
	light.light_energy=1.6
	screen.add_child(text)
	text.position=Vector2(12,9)
	text.add_theme_font_size_override("font_size",26)
	text.add_theme_color_override("font_color",Color("8cf0d0"))
	views=unbent+views
	var sheet:=Image.create_empty(5*256+216,views.size()*256,false,Image.FORMAT_RGB8)
	sheet.fill(Color("14212c"))
	for j in views.size():
		var side:=j%2
		var m:=ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,views[j])
		model.mesh=m
		model.hide()
		text.text=("Unbent" if j<2 else LABELS[j/2-1])+"\n"+("Right" if side else "Left")
		text.show()
		for t in 2:await RenderingServer.frame_post_draw
		var label:=screen.get_texture().get_image()
		label.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(label,Rect2i(0,0,216,100),Vector2i(0,j*256+81))
		text.hide()
		model.show()
		for i in 5:
			var s:=1. if side else -1.
			var dir:Vector3=[Vector3.BACK,Vector3.FORWARD,Vector3.LEFT*s,Vector3.RIGHT*s,Vector3(0,1,.87).normalized()][i]
			var centre:=Vector3(0,.085,-.012)
			cam.look_at_from_position(centre+dir*.39,centre,Vector3.BACK if i==4 else Vector3.UP)
			for t in 2:await RenderingServer.frame_post_draw
			var tile:=screen.get_texture().get_image()
			tile.convert(Image.FORMAT_RGB8)
			tile.resize(254,254,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(tile,Rect2i(0,0,254,254),Vector2i(216+i*256,j*256))
	var data:=sheet.save_jpg_to_buffer(.92)
	if data.size()>840*1024:data=sheet.save_jpg_to_buffer(.78)
	expect(data.size()<840*1024,"hand sheet cap")
	if data.size()<840*1024:
		var out:=FileAccess.open(directory.path_join("identity.jpg"),FileAccess.WRITE)
		expect(out!=null and out.store_buffer(data),"hand identity sheet")
