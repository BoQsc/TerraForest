# SPDX-License-Identifier: 0BSD
# Static review only. No animation players, playback or gesture sampling.
extends SceneTree

const DIR:="res://authoring/ranged_weapons/"
const Pose=preload("res://authoring/ranged_weapons/still_pose.gd")
const Pair=preload("res://addons/addon_character_calibration/anatomy/survivor_hands.gd")
const Contact=preload("res://authoring/ranged_weapons/contact.gd")
const Separate=preload("res://authoring/hand_rig/finger_clearance.gd")
const Source=preload("res://authoring/hand_rig/hand_detail.gd")

class Reference extends Node3D:
	var grip_skin:RefCounted
	var empty_pose:RefCounted
	var source:MeshLibrary=load("res://addons/addon_character_calibration/anatomy/survivor.res")
	func open_right_hand()->Mesh:
		return source.get_item_mesh(source.find_item_by_name("HandR"))

var camera:=Camera3D.new()
var stage:=Node3D.new()
var prop:Node3D
var output:=""
var args:=OS.get_cmdline_user_args()
var failed:=false
var hands:=[MeshInstance3D.new(),MeshInstance3D.new()]
var valid:=true
var full:="--portrait" in args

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

func studio() -> void:
	camera.fov=52.
	camera.near=.055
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
	env.ambient_light_energy=.58
	env.ssao_enabled=true
	env.ssao_radius=.035
	env.ssao_intensity=2.15
	env.ssao_light_affect=.52
	camera.environment=env
	for v in [Vector3(-46.,-41.,1.15),Vector3(-33.,133.,1.10)]:
		var light:=DirectionalLight3D.new()
		stage.add_child(light)
		if v.y<0.:
			light.shadow_enabled=true
			light.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
			light.directional_shadow_max_distance=.93
			light.shadow_bias=.013
			light.shadow_normal_bias=.55
			light.shadow_opacity=.74
		light.rotation_degrees=Vector3(v.x,v.y,0.)
		light.light_energy=v.z
		light.light_color=Color("fff1e6") if v.y<0 else Color("acdfff")
	camera.current=true

func picture() -> Image:
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image

func save_sheet(sheet:Image,name:String,cap:int) -> void:
	var bytes:=sheet.save_jpg_to_buffer(.85 if name=="grips" else (.92 if full else .83))
	for quality in [.81,.76,.67,.55,.44]:
		if bytes.size()<=cap*1024:break
		bytes=sheet.save_jpg_to_buffer(quality)
	check(bytes.size()<=cap*1024,"Sheet exceeds allocation")
	if failed:return
	var file:=FileAccess.open(output.path_join(name+".jpg"),FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func diagnostics(layout:RefCounted)->void:
	for i in 2:
		var a:Array=hands[i].mesh.surface_get_arrays(0)
		var b:Array=hands[1-i].mesh.surface_get_arrays(0)
		var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var mm:=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*1000.),Vector3.ZERO)
		var self_check:=Separate.new(a[Mesh.ARRAY_INDEX],layout).pairs(points)
		var mutual:=Contact.crossed(mm*points,mm*b[Mesh.ARRAY_VERTEX],b[Mesh.ARRAY_INDEX])
		var hits:=PackedByteArray()
		hits.resize(2126)
		for part:MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
			if part.visible:Contact.count_inside(points,part,hits)
		var tally:=[0,0,0,0,0,0]
		for k in 2126:
			if hits[k]==1:
				var group:=0 if k<921 else 1+(k-921)/241
				if tally[group]<3:print("PROP ",i," ",k," ",Vector3i(points[k]*1000.))
				tally[group]+=1
		valid=valid and self_check.is_empty() and mutual.max()==0 and tally.max()==0
		print("STATIC ",i," hands=",mutual," model=",tally," fingers=",str(self_check).left(175))

func dimensions(rest:Mesh)->void:
	var raw:PackedVector3Array=rest.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for hand:MeshInstance3D in hands:
		var posed:PackedVector3Array=hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var measurements:=[]
		for d in 5:
			var first:=921+d*241
			var lengths:=Vector2.ZERO
			var width:=INF
			var dir:=Vector3.ZERO
			for i in 2:
				var p:PackedVector3Array=raw if i==0 else posed
				var previous:=Vector3.ZERO
				for k in 16:
					var v:=Vector3.ZERO
					var n:=1 if k==15 else 16
					for j in n:v+=p[first+16*k+j]*1000./n
					if k:lengths[i]+=v.distance_to(previous)
					if i and k==10:dir=-v
					if i and k==12:dir=(dir+v).normalized()
					previous=v
			for j in 8:
				var chord:=posed[first+176+j]-posed[first+184+j]
				width=minf(width,chord.slide(dir).length()*1000.)
			valid=valid and absf(lengths.y-lengths.x)<.3 and absf(width-Source.PADS[d])<.3
			measurements.append(Vector2(lengths.y-lengths.x,width-Source.PADS[d]).snapped(Vector2(.01,.01)))
		print("STATIC length/pad delta mm ",measurements)

func paired(original:Reference)->void:
	var sheet:=Image.create_empty(1440,432,false,Image.FORMAT_RGB8)
	var neutral:=StandardMaterial3D.new()
	neutral.albedo_color=Color("ad9485")
	var views:=[Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT,Vector3.UP]
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.224
	for side in 2:
		var hand:MeshInstance3D=hands[side]
		var sculpt:=hand.mesh
		hand.show()
		hands[1-side].hide()
		hand.material_override=neutral
		var placement:=Transform3D(Pose.frame(side!=0),Pose.WRIST[side]*.001)
		for row in 3:
			prop.visible=row==2
			hand.mesh=original.source.get_item_mesh(original.source.find_item_by_name("HandL" if side else "HandR")) if row==0 else sculpt
			hand.transform=placement if row==0 else Transform3D.IDENTITY
			var center:=placement*Vector3(0.,.068,-.015)
			for j in 5:
				var axis:Vector3=views[j]
				if side:axis.x*=-1.
				camera.position=center+placement.basis*axis*.6
				camera.look_at(center,placement.basis*(Vector3.FORWARD if j==4 else Vector3.UP))
				var photo:=await picture()
				var w:=photo.get_height()
				photo=photo.get_region(Rect2i((photo.get_width()-w)/2,0,w,w))
				photo.resize(144,144,Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(photo,Rect2i(0,0,144,144),Vector2i((2*j+1-side)*144,row*144))
		hand.material_override=null
	save_sheet(sheet,"grips",84)

func capture()->void:
	camera.fov=27.
	for side in 2:
		var aim:=Vector3(0.,-.025,-.018)
		var dir:=Vector3(-1.,.06,-.17) if not side else Vector3(1.,.06,-.22)
		camera.position=aim+dir.normalized()*.378
		camera.look_at(aim)
		var img:=await picture()
		img.resize(1280 if full else 640,720 if full else 360,Image.INTERPOLATE_LANCZOS)
		save_sheet(img,["thumb-side","trigger-side"][side],116 if full else 36)
	if not full:
		camera.position=Vector3(-.092,.133,.46)
		camera.look_at(Vector3(0,-.029,0))
		var one:=await picture()
		one.resize(480,270,Image.INTERPOLATE_LANCZOS)
		save_sheet(one,"rear",26)
	else:
		camera.position=Vector3(-.092,.133,.46)
		camera.fov=43.
		camera.look_at(Vector3(-.033,.001,-.125))
		var eye:=await picture()
		eye.resize(736,414,Image.INTERPOLATE_LANCZOS)
		save_sheet(eye,"eye",34)

func run()->void:
	root.add_child(stage)
	stage.add_child(camera)
	studio()
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	state.create_animations=false
	check(doc.append_from_buffer(FileAccess.get_file_as_bytes(DIR+"clyoan/voran.glb"),DIR,state)==OK,"VORAN")
	prop=doc.generate_scene(state,30.,false,false)
	stage.add_child(prop)
	var original:=Reference.new()
	var pair:=Pair.new(original).sliding_grip()
	var skin:=Source.material(pair.right.surface_get_material(0))
	# Independently vary sidewall taper, bed depth and free margin. The
	# cuticle follows the distal section, independent of atlas UV seams.
	var shader:=skin.shader
	var code:=shader.code
	code=code.substr(0,code.find("float length_axis"))+"""
	// The compressible side folds overlap the rigid nail. Define each
	// contour by its own proximal arc, side taper, tilt and trimmed edge.
	float id = clamp((section_uv.w-1.)*8.,0.,3.);
	float little = smoothstep(2.,3.,id);
	float arm = (1.-smoothstep(.0,.02,t))*max(0.,x);
	ALBEDO = mix(ALBEDO,vec3(.445,.218,.14),.19*arm);
	float distal = smoothstep(.60,.823,t);
	float red = exp(-pow(abs(t-.788)*10.,2.));
	vec3 pad = vec3(.43,.19,.118)*mix(.985,1.083,smoothstep(.71,.95,t));
	pad *= vec3(1.+.066*red,1.-.058*red,1.);
	ALBEDO = mix(ALBEDO,vec3(.48,.235,.142),.13*digit);
	ALBEDO = mix(ALBEDO,pad,distal*(.77+.22*dorsal));
	// Root, end, half-width and lateral lean in surface coordinates.
	vec4 fit = vec4(.802,.946,.567,-.022);
	if(id>.5) fit=vec4(.790,.951,.616,.012);
	if(id>1.5) fit=vec4(.802,.949,.582,.042);
	if(id>2.5) fit=vec4(.814,.936,.531,.078);
	if(thumb>.5) fit=vec4(.771,.952,.644,-.055);
	float v = clamp((t-fit.x)/(fit.y-fit.x),-1.,2.);
	float s = (x+fit.w*(v-.42))/(fit.z*(.955+.064*v-.067*v*v));
	float xx = s*s;
	float root_arc = .22*xx+.082*xx*xx+fit.w*s;
	float tip_arc = 1.-(.076+.056*little)*xx-.038*xx*xx+fit.w*s;
	float side_limit = abs(s)-1.;
	float cap = 2.*max(root_arc-v,v-tip_arc);
	// Smooth intersection of the free edge and both nail folds.
	float corner = mix(.48,.62,smoothstep(.35,.8,v));
	float blend = max(0.,corner-abs(side_limit-cap));
	float distance_to_rim = max(side_limit,cap) + .25*blend*blend/corner;
	float aa = clamp(fwidth(distance_to_rim)*.58,.027,.175);
	float face = smoothstep(.34,.79,back);
	float plate_mask = face*(1.-smoothstep(-aa,aa,distance_to_rim));
	float sulcus = exp(-pow(abs(distance_to_rim-.055)/(.084+aa*.72),2.))*face;
	float rim = exp(-pow(abs(distance_to_rim-.158)/.087,2.))*face;
	float blanch = smoothstep(.68,.91,v)*(1.-smoothstep(.97,1.3,abs(s)));
	ALBEDO *= 1.-.205*sulcus+.070*rim+.045*blanch;
	float moon = (1.-smoothstep(.045,.17,v+.27*xx))*(.32+.51*thumb);
	float margin = smoothstep(tip_arc-.091,tip_arc-.032,v);
	vec3 bed = mix(vec3(.485,.181,.126),vec3(.585,.286,.232),clamp(.57+.36*v-.52*xx+.19*s,0.,1.));
	bed += vec3(.047,.054,.041)*moon;
	bed = mix(bed,vec3(.645,.405,.292),margin*.65);
	ALBEDO = mix(ALBEDO,bed,plate_mask);
	float bend = abs(t-.694-.015*x*x-.007*x);
	ALBEDO *= 1.-dorsal*(.17*exp(-bend*157.)+.096*exp(-abs(bend-.021)*170.));
	ROUGHNESS=mix(.66,.445+.078*xx,plate_mask);
	SPECULAR=mix(.33,.365,plate_mask);
}
"""
	shader.code=code
	for sampler in ["cloth_or_skin","palm"]:
		skin.set_shader_parameter(sampler,pair.right.surface_get_material(0).get_shader_parameter(sampler))
	var layout:=original.grip_skin
	var before:=OS.get_static_memory_usage()
	var tick:=Time.get_ticks_usec()
	var both:=[]
	for i in 2:
		var template:Mesh=pair.left if i else pair.right
		both.append(Pose.build(template,original.open_right_hand(),layout,i!=0))
	Pose.contact(both,prop)
	for i in 2:
		hands[i].mesh=Pose.publish(both[i],layout,skin,i!=0)
		stage.add_child(hands[i])
	print("STATIC built_us=",Time.get_ticks_usec()-tick," retained=",OS.get_static_memory_usage()-before," peak=",OS.get_static_memory_peak_usage())
	diagnostics(layout)
	dimensions(original.open_right_hand())
	await capture()
	if full:
		await paired(original)
		check(valid,"Inspect static hand surfaces and digit dimensions")
	original.free()
	stage.free()
	if not failed:print("RANGED PASS")
	quit(1 if failed else 0)
