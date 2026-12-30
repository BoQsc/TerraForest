# SPDX-License-Identifier: 0BSD
# Standalone camera-space authoring. Performance and effect data CC0-1.0.
extends SceneTree

const DIR := "res://authoring/ranged_weapons/"
const MODELS := ["voran","korven","korven_holo"]
const STEP := 1./24.
var output := ""
var args := OS.get_cmdline_user_args()
var stage := Node3D.new()
var prop := Node3D.new()
var camera := Camera3D.new()
var model:Node3D
var player:AnimationPlayer
var rifle := false
var holo := false
var failed := false

func _initialize() -> void:
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):output=arg.get_slice("=",1)
	if output.is_empty() or not "--temporary" in args:
		quit(2)
		return
	run.call_deferred()

func check(ok:bool,message:String) -> void:
	if not ok:
		failed=true
		push_error(message)

func mount(label:String) -> void:
	if model:model.free()
	rifle=label!="voran"
	holo=label=="korven_holo"
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	var file:=DIR+"clyoan/"+label+".glb"
	var result:=doc.append_from_buffer(FileAccess.get_file_as_bytes(file),DIR,state)
	check(result==OK,"Decode "+label)
	if result!=OK:return
	model=doc.generate_scene(state,30.,false,false)
	prop.add_child(model)
	model.rotation.y=PI/2. if rifle else 0.
	player=model.find_children("*","AnimationPlayer",true,false)[0]
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	print("RANGED ",label," clips=",player.get_animation_list()," parts=",model.find_children("*","MeshInstance3D",true,false).size())
	check(player.has_animation("Magazine"),"Missing magazine")
	check(player.has_animation("Reload" if rifle else "Slide"),"Missing action")
	check(model.find_child("Magazine",true,false)!=null,"Missing contact")

func sample(clip:String,t:float) -> void:
	if player.current_animation!=clip:player.play(clip)
	player.seek(t,true)

func reference() -> void:
	var clip:="Reload" if rifle else "Magazine"
	for trial in 2:
		var before:=OS.get_static_memory_usage()
		var start:=Time.get_ticks_usec()
		var total:=Vector3.ZERO
		var mag:Node3D=model.find_child("Magazine",true,false)
		for frame in 240:
			sample(clip,player.get_animation(clip).length*(frame%120)/119.)
			total+=mag.position
		print("RANGED source ",trial," samples=240 us=",Time.get_ticks_usec()-start," retained=",OS.get_static_memory_usage()-before," mag_sum=",total)


const Motion = preload("res://authoring/ranged_weapons/motion.gd")
var motion:=Motion.new()

func studio() -> void:
	camera.fov=52.
	camera.near=.023
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var sky:=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color("182434")
	sky.sky_horizon_color=Color("677d80")
	sky.ground_horizon_color=Color("677d80")
	sky.ground_bottom_color=Color("192836")
	sky.ground_curve=.52
	sky.sky_curve=.59
	sky.sun_angle_max=0.
	env.sky.sky_material=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e6f3ff")
	env.ambient_light_energy=.41
	camera.environment=env
	for v in [Vector3(-46.,-41.,1.58),Vector3(-33.,133.,1.44)]:
		var light:=DirectionalLight3D.new()
		stage.add_child(light)
		if v.y<0.:
			light.shadow_enabled=true
			light.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
			light.directional_shadow_max_distance=1.35
			light.shadow_bias=.013
			light.shadow_normal_bias=.55
			light.shadow_opacity=.74
		light.rotation_degrees=Vector3(v.x,v.y,0.)
		light.light_energy=v.z
		light.light_color=Color("fff1e6") if v.y<0 else Color("acdfff")
	camera.current=true
	motion.prepare(stage,prop)

func exercise() -> void:
	var total:=Vector3.ZERO
	var flashes:=0
	var peak:=OS.get_static_memory_peak_usage()
	var retained:=OS.get_static_memory_usage()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var start:=Time.get_ticks_usec()
	for frame in 330:
		motion.update(frame/60.)
		if motion.effects.flash.visible:flashes+=1
		total+=motion.left.position
		check(motion.left.transform.is_finite() and motion.right.transform.is_finite(),"Invalid wrist")
		check(motion.right.position.z<-.035,"Wrist behind camera")
	var us:=Time.get_ticks_usec()-start
	print("RANGED pair samples=330 us=",us," retained=",OS.get_static_memory_usage()-retained," peak=",OS.get_static_memory_peak_usage()," prior_peak=",peak," objects_delta=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," flashes=",flashes," left_sum=",total)
	check(flashes==(24 if rifle else 6),"Flash lifetime")
	check(not motion.effects.flash.visible,"Flash leaked")
	motion.update(1.3)
	var before:=motion.left.transform
	motion.update(3.43)
	motion.update(1.3)
	check(motion.left.transform.is_equal_approx(before),"Scrub state leaked")

func picture() -> Image:
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image

func save_sheet(sheet:Image,name:String,cap:int) -> void:
	var bytes:=sheet.save_jpg_to_buffer(.85 if name=="grips" else .91)
	for quality in [.86,.81,.76,.67]:
		if bytes.size()<=cap*1024:break
		bytes=sheet.save_jpg_to_buffer(quality)
	check(bytes.size()<=cap*1024,"Sheet exceeds allocation")
	if failed:return
	var file:=FileAccess.open(output.path_join(name+".jpg"),FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()

func review(sheet:Image,row:int) -> void:
	var moments:=[.33,.5,1.34,1.65,3.44,3.88,5.25]
	for i in moments.size():
		motion.update(moments[i])
		var shot:=await picture()
		shot.resize(400,225,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shot,Rect2i(0,0,400,225),Vector2i(i%4*400,(row*2+i/4)*225))
	camera.position=Vector3(-.69,.13,-.41) if rifle else Vector3(-.32,.03,-.39)
	camera.look_at(Vector3(.095,-.15,-.38),Vector3.UP)
	motion.update(.4)
	var side:=await picture()
	side.resize(400,225,Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(side,Rect2i(0,0,400,225),Vector2i(1200,(row*2+1)*225))
	camera.transform=Transform3D.IDENTITY

func hand_views(sheet:Image,index:int) -> void:
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.224
	var original:MeshLibrary=motion.reference.source
	var views:=[Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT,Vector3.UP]
	var neutral:=StandardMaterial3D.new()
	neutral.albedo_color=Color("af9280")
	var pair:=[motion.left,motion.right]
	for row in range(0 if not index else 2,10):
		motion.update([.26,.26,.26,.26,.5,.5,2.52,3.49,3.97,4.52][row])
		prop.visible=row>=3 and row!=4
		motion.effects.flash.hide()
		for casing in motion.effects.cases:casing.hide()
		for i in 2:
			var hand:MeshInstance3D=pair[i]
			var held:=hand.mesh
			var weight:=hand.get_blend_shape_value(0)
			var other:=hand.get_blend_shape_value(1)
			hand.material_override=neutral
			hand.visible=true
			pair[1-i].visible=false
			if row==0:hand.mesh=original.get_item_mesh(original.find_item_by_name("HandR" if i else "HandL"))
			if row==1:hand.mesh=motion.rig.rest.right if i else motion.rig.rest.left
			var center:=hand.transform*Vector3(0.,.068,-.015)
			for j in 5:
				var axis:Vector3=views[j]
				if not i:axis.x*=-1.
				camera.position=center+hand.basis*axis*.6
				camera.look_at(center,hand.basis*(Vector3.FORWARD if j==4 else Vector3.UP))
				var photo:=await picture()
				var size:=photo.get_height()
				photo=photo.get_region(Rect2i((photo.get_width()-size)/2,0,size,size))
				photo.resize(152,152,Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(photo,Rect2i(0,0,152,152),Vector2i((2*j+i)*152,(row+index*8)*152))
			hand.material_override=null
			if hand.mesh!=held:
				hand.mesh=held
				hand.set_blend_shape_value(0,weight)
				hand.set_blend_shape_value(1,other)
	motion.left.show()
	motion.right.show()
	prop.show()
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.transform=Transform3D.IDENTITY

func title(text:String,x:int,y:int,size:int,color:Color) -> Label:
	var label:=Label.new()
	label.position=Vector2(x,y)
	label.text=text
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	root.add_child(label)
	return label

func reel(file:FileAccess) -> void:
	var size:=root.get_visible_rect().size
	var scale:=size.y/450.
	var caption:=title("KORVEN   /   KSR-7     +     HOLO" if rifle else "VORAN   /   R5",roundi(26*scale),roundi(22*scale),roundi(18*scale),Color("fff1d2"))
	var action:=title("",roundi(26*scale),roundi(49*scale),roundi(13*scale),Color("c4d6db"))
	for frame in 132:
		var t:=frame*STEP
		motion.update(t)
		if t<.5:action.text="Low ready" if rifle else "Ready"
		elif t<.87:action.text="Burst    /    600 RPM" if rifle else "Fire"
		elif t<1.5:action.text="Aim"
		elif t<1.92:action.text="Burst    /    600 RPM" if rifle else "Fire"
		elif t<2.25:action.text="Recover"
		elif t<(4.85 if rifle else 4.2):action.text="Reload"
		else:action.text="Ready"
		var photo:=await picture()
		if photo.get_size()!=Vector2i(800,450):photo.resize(800,450,Image.INTERPOLATE_LANCZOS)
		var data:=photo.save_jpg_to_buffer(.9)
		# Reserve space for every remaining frame, including the rifle.
		var remaining:=264-(132 if rifle else 0)-frame
		var allowance:=(6100*1024-file.get_position())/remaining
		for quality in [.85,.79,.69,.56,.45]:
			if data.size()<=allowance:break
			data=photo.save_jpg_to_buffer(quality)
		if data.size()>allowance:
			check(false,"Review frame budget exceeded")
			break
		file.store_buffer(data)
	caption.free()
	action.free()

# In addition to the player's eye view, show the reverse grip and the
# thumb side at the same magnification. Keep the two hands together.
func close_view(target:Image,row:int) -> void:
	for shot in 6:
		var t:float=[.29,.49,.25,3.31 if not rifle else 3.61,3.48,4.35 if rifle else 3.99][shot]
		motion.update(t)
		camera.transform=Transform3D.IDENTITY
		if shot in [1,2,3,4]:
			var aim:=Vector3(.0,-.038,.0)
			if rifle:aim=Vector3(0.,-.032,.175) if shot==2 else Vector3(0.,.041,-.131)
			var dir:=Vector3(.94,.16,-.30) if shot==2 else Vector3(-.84,.17,.46)
			if rifle and shot==1:dir=Vector3(.74,-.39,.38)
			if shot==3 or shot==4:
				var mag:Node3D=motion.spare if rifle else motion.magazine
				aim=prop.to_local(mag.global_position)+Vector3(-.01,-.05,-.015)
				dir=Vector3(.65,-.27,-.68) if shot==4 else Vector3(-.82,.15,-.61)
			var local:=Transform3D(Basis.IDENTITY,aim+dir.normalized()*(.258 if rifle else .205))
			camera.transform=prop.transform*local.looking_at(aim,Vector3.UP)
		var photo:=await picture()
		photo.resize(560,315,Image.INTERPOLATE_LANCZOS)
		target.blit_rect(photo,Rect2i(0,0,560,315),Vector2i((shot%3)*560,(2*row+shot/3)*315))
	camera.transform=Transform3D.IDENTITY

# Keep swept obstacles out of the load measurement. Only the currently
# visible surfaces qualify, measured on the finished skin, in millimetres.
func seated_contacts()->bool:
	var valid:=true
	motion.update(.26)
	var support:=Motion.Surface.new()
	support.add_model(motion.left.global_transform,model)
	support.add_model(motion.left.global_transform,motion.right)
	var rear:=Motion.Surface.new()
	rear.add_model(motion.right.global_transform,model)
	# Distance to the grip alone missed a rolled little finger. Check
	# the hand-facing and nail-facing points at the first two sections.
	if not rifle:
		var hand:PackedVector3Array=(prop.global_transform.affine_inverse()*motion.right.global_transform)*motion.right.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var first:=Motion.IndexPose.Pistol.FIRST+3*Motion.IndexPose.Pistol.SIZE
		var root:=hand[first+10]-hand[first+2]
		var following:=hand[first+26]-hand[first+18]
		var bend:=rad_to_deg(root.angle_to(following))
		print("VORAN base_mm=",root.x*1000.," roll_deg=",bend," web_height_mm=",hand[789].y*1000.)
		if root.x<.012 or bend>58. or hand[789].y>.006:valid=false
	var transfer:=Motion.Surface.new()
	var grips:=[rear.pad_gaps(motion.right.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]),
		support.pad_gaps(motion.left.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])]
	motion.update(3.49)
	transfer.add_model(motion.left.global_transform,motion.spare if rifle else motion.magazine)
	var keys:=motion.left.mesh.surface_get_blend_shape_arrays(0)
	grips.append(transfer.pad_gaps(keys.back()[Mesh.ARRAY_VERTEX]))
	for i in 3:
		var count:=0
		for d in range(1 if i==0 else 0,5):
			var distance:float=grips[i][d]
			if distance>=0. and distance<=2.:count+=1
		var required:int=[3,4,3][i] if rifle else [4,5,3][i]
		print("CONTACT PAD ",["hold","brace","load"][i]," mm=",grips[i]," near=",count," required=",required)
		if count<required:valid=false
	return valid

# Change only the target dimensions. This catches accidental use of the
# weapon name or the authored curl as the entire solution. Also feed an
# intentionally interpenetrating hand through the independent triangle test.
func adaptation_check()->void:
	motion.update(.26)
	var layout:=motion.reference.grip_skin
	var open:Mesh=motion.reference.open_right_hand()
	var pair:=motion.rig.sliding_grip()
	var skin:=Motion.IndexPose.pose(pair.right,layout,open.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],
		Motion.IndexPose.Form.INDEXED,rifle)
	var seed:PackedVector3Array=skin[Mesh.ARRAY_VERTEX]
	var tester:=preload("res://authoring/hand_rig/finger_clearance.gd").new(skin[Mesh.ARRAY_INDEX],layout)
	var bad:=seed.duplicate()
	for i in 241:bad[1162+i]=seed[921+i]+Vector3(.002,0.,0.)
	check(tester.pairs(bad).has("index/middle"),"Missed intersecting fingers")
	var actual:=Motion.Surface.new()
	actual.add_model(motion.right.global_transform,model)
	var narrow:=Motion.Surface.new()
	var smaller:=.88
	var change:=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*smaller*.001),Motion.Seat.SOCKET*(1.-smaller))
	narrow.add_triangles(change,actual.faces)
	var first:=seed.duplicate()
	var second:=seed.duplicate()
	Motion.IndexPose.Rig.new().fit(first,actual,1)
	Motion.IndexPose.Rig.new().fit(second,narrow,1)
	var shift:=0.
	for i in range(921,1162):check(first[i]==seed[i] and second[i]==seed[i],"Locked finger shifted")
	for i in range(1162,2126):shift=maxf(shift,first[i].distance_to(second[i])*1000.)
	print("ADAPT relative_width=",smaller," maximum_change_mm=",shift," overlaps=",tester.pairs(second))
	check(shift>.25,"Changing the held surface did not change the wrap")
	check(tester.pairs(first).is_empty() and tester.pairs(second).is_empty(),"Overlapping fingers on resized grasp")

# Record finger centre lines and palm landmarks in prop-local millimetres.
func palm_profile()->void:
	motion.update(.26)
	for hand in [motion.right,motion.left]:
		var data:Array=hand.mesh.surface_get_arrays(0)
		var t:Transform3D=prop.global_transform.affine_inverse()*hand.global_transform
		var p:PackedVector3Array=t*data[Mesh.ARRAY_VERTEX]
		var side:String="left" if hand==motion.left else "right"
		for d in 5:
			var c:=Motion.IndexPose.Limits.centers(p,921+241*d)
			var line:=[]
			for k in [0,2,4,6,8,11,15]:line.append((c[k]*1000.).round())
			print("GUIDE ",side," ",d," ",line)
		var root:=1885
		var seam:=[]
		for j in 16:seam.append((p[root+j]*1000.).round())
		print("WEB ",side," ",seam)
		for row in range(14,22):
			var line:=[]
			for j in [0,2,6,32,36]:
				var id:int=row*40+j-3*clampi(row-17,0,3)
				line.append((p[id]*1000.).round())
			print("PALM ",side," ",row," ",line)

# Keep both hands in the same ready pose for the two profiles. Hide the
# support mesh in the fourth view to expose the thumb web and grip.
func pistol_angles(full:bool)->void:
	motion.update(.26)
	var original:=camera.fov
	camera.fov=33.
	var aim:=Vector3(0.,-.030,-.016)
	var directions:=[Vector3(-1.,.15,.39),Vector3(1.,-.045,-.32),Vector3(-.72,-.34,-.88),Vector3(-.80,.29,.61)]
	var names:=["thumb-side","trigger-side","underside","web"]
	for i in directions.size():
		motion.left.visible=i!=3
		var distance:=.332 if i<2 else .262
		var view:=Transform3D(Basis.IDENTITY,aim+directions[i].normalized()*distance)
		camera.transform=prop.transform*view.looking_at(aim,Vector3.UP)
		var pic:=await picture()
		if full:pic.resize(1280,720,Image.INTERPOLATE_LANCZOS)
		else:pic.resize(704,396,Image.INTERPOLATE_LANCZOS)
		save_sheet(pic,names[i],158 if full else 108)
	motion.left.show()
	camera.transform=Transform3D.IDENTITY
	camera.fov=original
	if full:
		var pair:=Image.create_empty(1520,1520,false,Image.FORMAT_RGB8)
		await hand_views(pair,0)
		save_sheet(pair,"grips",325)
		var frames:=Image.create_empty(1600,450,false,Image.FORMAT_RGB8)
		await review(frames,0)
		save_sheet(frames,"pistol",106)

func run() -> void:
	root.add_child(stage)
	stage.add_child(prop)
	stage.add_child(camera)
	studio()
	var sheet:=Image.create_empty(1600,1350,false,Image.FORMAT_RGB8)
	var fitting:="--fit" in args or "--final" in args
	var proof:Image
	var closeups:Image
	if "--hands" in args or "--final" in args:proof=Image.create_empty(1520,2736,false,Image.FORMAT_RGB8)
	if fitting:closeups=Image.create_empty(1680,1260,false,Image.FORMAT_RGB8)
	var file:FileAccess
	if "--film" in args or "--final" in args:file=FileAccess.open(output.path_join("frames.mjpg"),FileAccess.WRITE)
	var pistol_only:="--measure" in args or "--angles" in args or "--voran" in args
	for label in MODELS:
		if pistol_only and label!="voran":break
		mount(label)
		if failed:break
		reference()
		motion.equip(model,player,rifle,holo)
		exercise()
		if pistol_only:
			exercise()
			if not "--voran" in args:
				seated_contacts()
				palm_profile()
				for moment in [.26,.439,.459,.5,2.265,2.28,2.29,2.30,2.32,2.37,2.647,2.685,2.70,2.738,4.19,4.21,4.23,4.24,4.25,4.255]:
					preload("res://authoring/ranged_weapons/contact.gd").inspect(motion,model,moment,false)
				if "--angles" in args:await pistol_angles(false)
		if "--rig" in args and not holo:
			for hand in [motion.left,motion.right]:
				check(Motion.IndexPose.Limits.inspect(hand.mesh,motion.reference.grip_skin),"Invalid hand")
			adaptation_check()
		if ("--probe" in args or "--voran" in args or fitting or file!=null) and not holo:
			var valid:=seated_contacts()
			var violations:=0
			for hand in [motion.left,motion.right]:
				if not Motion.IndexPose.Limits.inspect(hand.mesh,motion.reference.grip_skin):valid=false
			for mark in [.33,.5,1.3,1.5,2.39,2.52,2.7,3.19,3.25,3.28,3.30,3.31,3.32,3.34,3.49,3.97,4.10,4.15,4.18,4.21,4.25,4.30,4.36,4.52,4.74]:
				violations+=preload("res://authoring/ranged_weapons/contact.gd").inspect(motion,model,mark)
			# A normal film frame can skip the tightest part of the guard.
			for n in 25:
				var entry:=.31+.158*float(n)/24.
				violations+=preload("res://authoring/ranged_weapons/contact.gd").inspect(motion,model,entry,false)
			# Densely sample the hand peeling away from the magazine
			# and the final wrap as the palm returns under the fore-end.
			for n in 31:
				for start in ([4.07,4.52] if rifle else [2.26,3.83]):
					violations+=preload("res://authoring/ranged_weapons/contact.gd").inspect(motion,model,start+.01*n,false)
			for picture_index in 132:
				violations+=preload("res://authoring/ranged_weapons/contact.gd").inspect(motion,model,picture_index*STEP,false)
			print("CHECK GRIP ",label," frames=132 landmarks=25 guard=25 transfer=62"," valid=",valid," overlaps=",violations)
			if file or "--probe" in args or "--voran" in args:check(valid and violations==0,"Grip constraints failed")
		if failed:break
		if "--voran" in args:await pistol_angles(true)
		if file and (not rifle or holo):await reel(file)
		if fitting and not holo:await close_view(closeups,MODELS.find(label))
		if proof and not holo:await hand_views(proof,MODELS.find(label))
		if "--sheet" in args or fitting:await review(sheet,MODELS.find(label))
	if file:file.close()
	if proof:save_sheet(proof,"grips",760)
	if fitting:save_sheet(closeups,"closeups",640)
	if "--sheet" in args or fitting:save_sheet(sheet,"study",540)
	motion.reference.free()
	stage.free()
	if not failed:print("RANGED PASS")
	quit(1 if failed else 0)
