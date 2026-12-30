# SPDX-License-Identifier: 0BSD
# Isolated grip and motion review. No world playback, world, player input or runtime writes.
extends SceneTree
const WeaponHand=preload("weapon_hand.gd")
const Rig=WeaponHand
const Controls=preload("res://authoring/hand_rig/hand_controls.gd")
const Reader=preload("res://authoring/lab_survivor/fitted.gd")
const Profiles=preload("weapon_poses.gd")
const Surface=preload("fit_surface.gd")
const Motion=preload("fitted_motion.gd")
const DIR:="res://authoring/ranged_weapons/clyoan/"
var reader:=Reader.new()
var stage:=Node3D.new()
var camera:=Camera3D.new()
var args:=OS.get_cmdline_user_args()
var output:=""
var board:=preload("review_pair.gd").new()
var paired:=false
var contact_static:=false
var registered:={}
var palm_readings:={}
var strain_reader:Script
var rigid_reader:Script
var rigid_profile:="RIGID"
var rifle_only:=false
var visibility_mesh:TriangleMesh
var valid:=true
var hands:Array[Rig]=[]
var prop:Node3D
var movie:FileAccess
var compact:=false
var encoder:={}
var moving:=false
var motion:Motion
var guide:RefCounted

func _initialize()->void:
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
	if output.is_empty() or not "--temporary" in args:
		quit(2)
		return
	run.call_deferred()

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
	env.ambient_light_energy=.48
	env.ssao_enabled=true
	env.ssao_radius=.039
	env.ssao_intensity=2.45
	env.ssao_light_affect=.68
	camera.environment=env
	for v in [Vector3(-46.,-41.,1.54),Vector3(-33.,133.,.54)]:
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


func run()->void:
	root.add_child(stage)
	stage.add_child(camera)
	if not reader.read_current():
		print("FIT missing fitted GLB")
		quit(1)
		return
	print("FIT source=",Reader.CURRENT," sha256=",FileAccess.get_sha256(Reader.CURRENT))
	paired="--comparison" in args or "--pairs" in args
	compact="--compact" in args or "--replay" in args
	moving="--alignment_check" in args or compact or "--motion_review" in args or "--motion_check" in args
	contact_static="--contact-static" in args
	if "--registered-static" in args:
		if not contact_static:
			quit(2)
			return
		var profile_script:Script=Profiles
		registered=profile_script.get_script_constant_map().duplicate()
	if "--candidate" in args:rigid_profile="CANDIDATE"
	rifle_only="--seated" in args or "--wrap" in args or "--firm" in args or "--sculpt" in args
	if rifle_only:
		if "--rigid" not in args or "--candidate" in args or not contact_static or moving:
			quit(2)
			return
		rigid_profile="FIRM" if "--firm" in args else "WRAP" if "--wrap" in args or "--sculpt" in args else "SEATED"
	if ("--candidate" in args and "--rigid" not in args) \
			or ("--rigid" in args and ("--refined" not in args or "--contact-pose" in args)) \
			or ("--contact-pose" in args and "--refined" not in args) or ("--refined" in args and "--opposition" not in args) \
			or ("--opposition" in args and "--alternate" not in args):
		quit(2)
		return
	# Each version supplies both poses and, in the experimental versions,
	# all four hand controls. Only camera and arm settings may be inherited.
	for version in ["ALTERNATE","OPPOSITION","REFINED",rigid_profile if "--rigid" in args else "CONTACT"]:
		var selector:String="--contact-pose" if version=="CONTACT" else "--"+version.to_lower()
		if version=="WRAP" and "--sculpt" in args:selector="--sculpt"
		if selector not in args:break
		if registered.is_empty() or moving or "--shaft-preview" not in args:
			quit(2)
			return
		for weapon in ["VORAN","KORVEN"]:
			if rifle_only and weapon!="KORVEN":continue
			var prefix:String=weapon+"_"+version
			# Contact changes only the pistol unless a separate rifle fit is supplied.
			if version=="CONTACT" and weapon=="KORVEN" and not registered.has(prefix):continue
			if not registered.has(prefix):
				print("FIT missing profile ",prefix)
				quit(2)
				return
			registered[weapon+"_STATIC"]=registered[prefix]
			for suffix in ["_CAMERA","_PRIMARY_CAMERA","_SUPPORT_CAMERA","_PRIMARY_ARM","_SUPPORT_ARM",
					"_PRIMARY_ROLL","_SUPPORT_ROLL","_PRIMARY_PALM","_SUPPORT_PALM"]:
				if registered.has(prefix+suffix):
					registered[weapon+suffix]=registered[prefix+suffix]
				elif (suffix.ends_with("_PALM") and version!="ALTERNATE") or (version==rigid_profile and not suffix.ends_with("_CAMERA")):
					print("FIT missing static controls ",prefix+suffix)
					quit(2)
					return
		print("FIT registered static profile=",version)
	if "--refined" in args:
		strain_reader=load("res://authoring/survivor_controls/hand_strain.gd")
		if strain_reader==null or not strain_reader.can_instantiate():
			print("FIT missing bind-to-pose diagnostic")
			quit(2)
			return
	if "--rigid" in args:
		rigid_reader=load("res://authoring/survivor_controls/rigid_thumb.gd")
		if rigid_reader==null or not rigid_reader.can_instantiate():
			print("FIT missing rigid thumb helper")
			quit(2)
			return
	if "--shaft-preview" in args and not contact_static:
		quit(2)
		return
	if contact_static and (moving or ("--grip_check" not in args and "--pairs" not in args)):
		quit(2)
		return
	var render:="--alignment_check" not in args and "--grip_check" not in args and "--motion_check" not in args
	if render and moving:
		if compact:
			var script:=ProjectSettings.globalize_path("res://authoring/ranged_weapons/fitted_movie.py")
			encoder=OS.execute_with_pipe("py.exe",PackedStringArray(["-3","-B",script,output,"replay" if "--replay" in args else "compact"]))
			movie=encoder.get("stdio")
		else:movie=FileAccess.open(output.path_join("frames.mjpg"),FileAccess.WRITE)
		if not movie:
			quit(1)
			return
	if "--guide" in args:
		if not paired or "--sculpt" not in args or not render or moving:
			quit(2)
			return
		var script:Script=load("res://authoring/ranged_weapons/guide_view.gd")
		if script==null or not script.can_instantiate():
			quit(1)
			return
		guide=script.new()
		if "--narrow" in args:
			if "--cage" in args:
				quit(2)
				return
			guide.narrow=load("res://authoring/ranged_weapons/thenar_width.gd")
			if guide.narrow==null or not guide.narrow.can_instantiate():
				quit(2)
				return
		for arg in args:
			if arg.begins_with("--reference="):
				# The launcher checks both hashes in order. The rifle is last.
				guide.rifle_path=arg.trim_prefix("--reference=")
		if not guide.read_curves():
			print("GUIDE invalid wrist-space curves")
			quit(1)
			return
	elif contact_static and not board.check_warning():
		print("WARNING   HAND OUTLINE CHECK FAILED")
		quit(2)
		return
	if render:studio()
	var names:=["voran"] if "--rifle_fit" not in args else ["korven","korven_holo"]
	if moving or not render or "--match" in args or "--align" in args or paired:names=Profiles.TABLE.keys()
	if "--longarm" in args:names=["korven","korven_holo"]
	if rifle_only:names=["korven","korven_holo"]
	for name in names:
		print("FIT ",name)
		if not Profiles.TABLE.has(name) or not assemble(name):
			quit(1)
			return
		if moving:await sequence(name)
		elif render:await review(name)
		for hand in hands:hand.free()
		hands.clear()
		prop.free()
	if strain_reader!=null:print("FIT reviewed both strain stages")
	if movie:
		if compact:
			var size:=movie.get_32()
			if size<32 or size>(280 if "--replay" in args else 525)*1024:valid=false
			print("MOVE encoded_bytes=",size)
		movie.close()
	if guide!=null:
		board.output=output
		if valid:valid=await guide.write_sheet(board)
	elif paired:
		if valid:valid=await board.build(args,output)
		else:print("PAIR invalid assembly, no comparison written")
	if valid:print("RANGED PASS")
	quit(0 if valid else 1)

# A valid opposition step can still inherit a pinched palm or thumb.
# Compare both stages directly with the approved GLB, including its web.
func strain(key:String,rig:Rig,points:PackedVector3Array,phase:String)->bool:
	var measured:Dictionary=strain_reader.call("measure",rig.layout,rig.original,points)
	if measured.is_empty():
		print("FIT missing strain measurement ",key,phase)
		return false
	var review:PackedStringArray=measured.review
	if not review.is_empty():print("WARNING GLB strain ",key,phase," ",",".join(review))
	if paired:return true
	print("STRAIN ",key,phase," thumb_turn/peak_deg=",Vector2(measured.thumb_turn_deg,measured.thumb_peak_step_deg))
	for region in measured.regions:
		var s:Dictionary=measured.regions[region]
		print(" ",region," edge %.4f..%.4f %s %s area %.4f..%.4f %s %s" %
			[s.edge_min,s.edge_max,s.shortest,s.longest,s.area_min,s.area_max,s.compressed,s.expanded])
	return true

# Build the previous local hand through the same reader for a direct
# vertex check. Only the thumb channels can differ on the new record.
func palm_control(rig:Rig,record:Array)->Array:
	var prior:Array=Profiles.KORVEN_WRAP[0]
	if record.slice(0,3)!=prior.slice(0,3) or record[3].slice(0,20)!=prior[3].slice(0,20):
		return []
	var turn:=rig.proximal_turn
	rig.proximal_turn=Profiles.KORVEN_WRAP_SUPPORT_PROXIMAL_TURN
	var control:=rig.build(prior[3])
	var error:=rig.apply_opposition(control,Profiles.KORVEN_WRAP_SUPPORT_PALM)
	rig.proximal_turn=turn
	rig.opposition=null
	if error:return []
	return control.arrays

func assemble(name:String)->bool:
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	state.create_animations=false
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(DIR+name+".glb"),DIR,state)!=OK:return false
	prop=doc.generate_scene(state,30.,false,false)
	stage.add_child(prop)
	if name!="voran":prop.rotate_y(PI*.5)
	var before:=OS.get_static_memory_usage()
	var start:=Time.get_ticks_usec()
	var start_arm:=Vector3.ZERO
	var samples:Array[PackedVector3Array]=[]
	var shaft_preview:=contact_static and name=="voran" and "--shaft-preview" in args
	for side in 2:
		var record:Array=Profiles.VORAN_SHAFT[side] if shaft_preview else Profiles.TABLE[name][side]
		if shaft_preview and registered.has("VORAN_STATIC"):record=registered.VORAN_STATIC[side]
		if name!="voran" and registered.has("KORVEN_STATIC"):record=registered.KORVEN_STATIC[side]
		var shaft:bool=record[0]=="PowerGrip"
		if shaft and not (shaft_preview and side==1):return false
		var rig:=WeaponHand.new()
		rig.fore_end=side==0 and name!="voran"
		rig.voran_primary=name=="voran" and side==1 and not shaft
		rig.measured_primary=name!="voran" and side==1 and (record[0]=="Cup" or strain_reader!=null) and "--opposition" in args \
			and registered.get("KORVEN_PRIMARY_PALM",Vector3.ZERO)!=Vector3.ZERO
		if rig.measured_primary:print("FIT primary thumb hinges=measured ",record[0])
		rig.thumb_roll=104. if rig.fore_end else ([70.,80.][side] if name=="voran" else 0.)
		if shaft:rig.thumb_roll=0.
		if "--contact-pose" in args and name=="voran":
			var control:="VORAN_CONTACT_SUPPORT_THUMB_ROLL" if side==0 else "VORAN_CONTACT_PRIMARY_THUMB_ROLL"
			var limit:=rig.thumb_roll
			rig.thumb_roll=registered.get(control,NAN)
			if not is_finite(rig.thumb_roll) or absf(rig.thumb_roll)>limit:
				print("FIT missing or invalid thumb control ",control)
				rig.free()
				return false
		if rigid_reader!=null:
			var prefix:=("VORAN_" if name=="voran" else "KORVEN_")+rigid_profile+("_SUPPORT_" if side==0 else "_PRIMARY_")
			rig.rigid_thumb=rigid_reader
			rig.thumb_roll=registered.get(prefix+"THUMB_ROLL",NAN)
			if rig.thumb_roll!=0. or shaft:
				print("FIT rigid thumb requires open chart and zero roll ",prefix)
				rig.free()
				return false
			if rig.fore_end:
				if rifle_only:
					rig.proximal_turn=registered.get(prefix+"PROXIMAL_TURN",NAN)
					rig.saddle_swing=registered.get(prefix+"SWING",Vector2.INF)
					if not rig.saddle_swing.is_finite() \
							or maxf(absf(rig.saddle_swing.x),absf(rig.saddle_swing.y))>20.:
						rig.free()
						return false
					print("FIT proximal_turn_deg=",rig.proximal_turn," swing_deg=",rig.saddle_swing)
				rig.saddle_degrees=registered.get(prefix+"SADDLE",NAN)
				if not is_finite(rig.saddle_degrees) or rig.saddle_degrees<0. or rig.saddle_degrees>31.:
					print("FIT missing or invalid rigid support saddle")
					rig.free()
					return false
				print("FIT fore-end rigid saddle_deg=",-rig.saddle_degrees)
		elif "--refined" in args and rig.fore_end:
			rig.thumb_roll=registered.get("KORVEN_REFINED_SUPPORT_THUMB_ROLL",NAN)
			rig.saddle_degrees=registered.get("KORVEN_REFINED_SUPPORT_SADDLE",NAN)
			if not is_finite(rig.thumb_roll) or absf(rig.thumb_roll)>104. or \
					not is_finite(rig.saddle_degrees) or rig.saddle_degrees<0. or rig.saddle_degrees>31.:
				print("FIT missing or invalid support thumb controls")
				rig.free()
				return false
			print("FIT fore-end thumb_roll_deg=",rig.thumb_roll," saddle_deg=",-rig.saddle_degrees)
		stage.add_child(rig)
		hands.append(rig)
		if not rig.bind_survivor(reader.data.hands,reader.hand(side==1,record[0]),side==0,shaft):return false
		if record[0]=="Cup":rig.rest_angles=Profiles.CUP
		if strain_reader!=null and not shaft:
			# The native preset and rotations must agree at the unmodified
			# bind, including on an authored left-hand pose after reflection.
			rig.native_static=true
			if not rig.cup_hinges.is_empty():
				rig.rest_angles=rig.rest_angles.duplicate()
				for i in 2:
					rig.rest_angles[22+i]=rad_to_deg(rig.cup_hinges[i].w)
				if Controls.reject(rig.rest_angles):return false
				if not paired and name!="korven_holo":print("FIT hinge axes/rest_rad=",rig.cup_hinges)
		var why:=Controls.reject(record[3])
		if why:
			print("FIT invalid ",why)
			return false
		var reference_hand:Array=[]
		if rifle_only and rigid_profile=="FIRM" and side==0:
			reference_hand=palm_control(rig,record)
			if reference_hand.is_empty():return false
		var candidate:=rig.build(record[3])
		var key:=("VORAN_" if name=="voran" else "KORVEN_")+("SUPPORT_" if side==0 else "PRIMARY_")
		if "--opposition" in args and registered.has(key+"PALM"):
			var correction:Vector3=registered[key+"PALM"]
			var reason:=rig.apply_opposition(candidate,correction)
			if reason:
				print("FIT ",key,reason)
				return false
			if rig.opposition!=null:
				var metrics:Dictionary=rig.opposition.metrics
				var values:=[correction,metrics]
				if palm_readings.has(key) and palm_readings[key]==values:
					print("FIT ",key," opposition values identical to base rifle")
				else:
					palm_readings[key]=values
					var report:=metrics.duplicate()
					for metric in report:report[metric]=snappedf(report[metric],.00001)
					print("FIT opposition_deg=",correction," metrics=",report)
		if not reference_hand.is_empty():
			var study:Script=load("res://authoring/ranged_weapons/palm_trial.gd")
			if study==null or not study.can_instantiate():return false
			rig.palm_trial=study.new()
			if not rig.palm_trial.bind(rig.layout,rig.original,true):return false
			if not rig.palm_trial.pose_thumb(reference_hand,candidate,registered.KORVEN_FIRM_BASE,registered.KORVEN_FIRM_LOCAL):
				print("FIT palm and thumb rejected ",rig.palm_trial.reason," ",rig.palm_trial.metrics)
				return false
			print("FIT thumb base and palm ",rig.palm_trial.metrics)
		why=rig.guard.reject(candidate,false)
		if why:valid=false
		rig.transform=Motion.hand_frame(record,side==0)
		var arm:=(Vector3(-.070,-.064,.265) if side==0 else Vector3(.001,-.003,.30)).normalized()
		if shaft:arm=Vector3(.010,-.010,.300).normalized()
		if name!="voran":arm=(Vector3(-.305,-.120,.229) if side==0 else Vector3(-.052,-.002,.296)).normalized()
		var twist:=-3. if side==1 and name=="voran" else 0.
		if registered.has(key+"ARM"):
			var elbow:Vector3=registered[key+"ARM"]
			if not elbow.is_finite() or elbow.is_zero_approx():return false
			arm=elbow.normalized()
		if registered.has(key+"ROLL"):twist=registered[key+"ROLL"]
		if not registered.is_empty() and name!="korven_holo":
			print("BIND ",key,record," arm=",arm," twist=",twist," thumb=",rig.thumb_roll)
		if side==0:start_arm=arm
		rig.accept(candidate)
		var p:=rig.wrist_arc(candidate,arm,twist)
		if rigid_reader!=null and not rig.rigid_check(key,candidate,p):return false
		if "--sculpt" in args and side==0:
			if not rifle_only or moving or rigid_profile!="WRAP":return false
			var sculpt:Script=load("res://authoring/ranged_weapons/left_sculpt.gd")
			if sculpt==null or not sculpt.can_instantiate():return false
			p=sculpt.call("build",rig,p)
			if p.is_empty():
				print("SCULPT failed to load complete left mesh")
				return false
		if strain_reader!=null and name!="korven_holo":
			var phase:="K20 cage" if guide!=null and "--cage" not in args and side==0 else "displayed"
			if not strain(key,rig,rig.displayed,"pre_wrist") or not strain(key,rig,p,phase):return false
		var src:=rig.original
		var arrays:=rig.skin.mesh.surface_get_arrays(0)
		if arrays[Mesh.ARRAY_VERTEX]!=p:
			print("FIT displayed wrist differs from contact sample")
			valid=false
		# The arc owns all three wrist axes. A second wrist transform in
		# the hand profile would invalidate the angles measured here.
		print("FIT bind=",record[0]," side=",side," vertices=",p.size()," flex_deviation_roll_deg=",rig.wrist_degrees)
		var load_squared:=Motion.wrist_load_squared(rig.wrist_degrees)
		print("FIT wrist_fraction=",sqrt(load_squared))
		if not is_finite(load_squared) or load_squared>1.00001:
			print("FIT exceeds combined wrist limit")
			valid=false
		for channel in 3:
			var bounds:=Controls.limits(channel)
			var actual:=rig.wrist_degrees[channel]
			if record[3][channel]!=0 or not is_finite(actual) or actual<bounds.x-.0001 or actual>bounds.y+.0001:
				print("FIT invalid wrist ",Controls.label(channel))
				valid=false
		for slot in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_INDEX,Mesh.ARRAY_COLOR]:
			if arrays[slot]!=src[slot]:
				print("FIT source channel changed ",name," side=",side," slot=",slot)
				valid=false
		# grip.gdshader reads the nail roughness flag from negative V,
		# independently of negative U on the thumb's atlas seam.
		var chart:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
		var nail_count:=0
		var thumb_nails:=0
		var thumb_seam:=0
		for i in chart.size():
			if chart[i].y<0:nail_count+=1
			if rig.layout.digit[i]!=4:continue
			if chart[i].y<0:thumb_nails+=1
			if chart[i].x<0:thumb_seam+=1
		print("FIT nail_flags=",nail_count," thumb_nail_flags=",thumb_nails," thumb_seam_flags=",thumb_seam)
		if not rig.layout.sealed(arrays):
			print("FIT split seam ",name," side=",side)
			valid=false
		var palm_drift:=0.
		for id in rig.layout.palm:palm_drift=maxf(palm_drift,rig.displayed[id].distance_to(rig.expected_palm(id)))
		if palm_drift>.000001:valid=false
		var bend_check:=rig.wrist_check(p)
		if bend_check:valid=false
		var ratio:=0.
		var edge:=Vector2i(-1,-1)
		var lengths:=Vector2.ZERO
		var thumb_ratio:=0.
		for j in rig.guard.index.size():
			var a:=rig.guard.index[j]
			var other:=j+1 if j%3!=2 else j-2
			var z:=rig.guard.index[other]
			if rig.layout.digit[a]==4 and rig.layout.digit[z]==4 and rig.layout.row[a]!=rig.layout.row[z]:
				var rest:=rig.guard.bind[a].distance_to(rig.guard.bind[z])
				if rest>.0001:thumb_ratio=maxf(thumb_ratio,p[a].distance_to(p[z])/rest)
			if p[a].y<-.10 or p[a].y>.025:continue
			var bind_edge:=rig.displayed[a].distance_to(rig.displayed[z])
			if bind_edge>.0001:
				var final_edge:=p[a].distance_to(p[z])
				var change:=absf(1.-final_edge/bind_edge)
				if change>ratio:
					ratio=change
					edge=Vector2i(a,z)
					lengths=Vector2(bind_edge,final_edge)*1000.
		print("FIT side=",side," guard=",why," wrist=",bend_check," palm_drift_mm=",palm_drift*1000.," wrist_edge_change=",ratio," seams=",rig.layout.seams.size())
		print("FIT wrist_peak_edge=",edge," before_after_mm=",lengths)
		print("FIT web_stretch_mm=",rig.guard.stretch(p)," thumb_peak_edge_ratio=",thumb_ratio)
		samples.append(Surface.MM*rig.transform*p)
	var built:=Time.get_ticks_usec()-start
	var gun:=Surface.new()
	gun.capture(prop)
	if gun.boxes.is_empty():return false
	# Preserve all K20 bind, cage and wrist tests above. From this point
	# on, sample the actual displayed mesh for contact and visibility.
	var support=hands[0]
	if guide!=null and "--cage" not in args:
		var script:Script=load("res://authoring/ranged_weapons/palm_surface.gd")
		if script==null or not script.can_instantiate():return false
		support=script.new()
		if name=="korven_holo" and not guide.rifle_path.is_empty() and not guide.narrow:
			guide.cage=hands[0].skin.mesh
			guide.cage_material=hands[0].skin.material_override
		if not support.install(hands[0]):
			print("PALM invalid surface")
			return false
		if guide.narrow:
			if name=="korven_holo":
				guide.cage=hands[0].skin.mesh
				guide.cage_material=hands[0].skin.material_override
			if not guide.narrow.call("apply",hands[0]):
				print("THENAR invalid preview")
				return false
		var active:PackedVector3Array=hands[0].skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		samples[0]=Surface.MM*hands[0].transform*active
	if paired and strain_reader!=null and name!="korven":
		var assembly:=gun.vertices.duplicate()
		for side in 2:
			var rig=support if side==0 else hands[1]
			for i in rig.guard.index:assembly.append(samples[side][i])
		visibility_mesh=TriangleMesh.new()
		if not visibility_mesh.create_from_faces(assembly):return false
	var contacts:=[]
	for side in 2:
		var result:=gun.inspect(samples[side],support if side==0 else hands[1],"model "+str(side))
		if result.hits:valid=false
		contacts.append(result.gaps)
	if not gun.primary_wrap(samples[1],hands[1],name!="voran"):valid=false
	if name!="voran" and not gun.support_wrap(samples[0],hands[0]):valid=false
	if rifle_only:
		# A fingertip touching a rib does not establish palm or web contact.
		var gaps:=gun.section_report(samples[0],hands[0],4,range(16))
		print("GAP support thumb mm=",gaps)
		if gaps[0]>4. or gaps.slice(6,12).min()>2.:
			print("WARNING   KORVEN support thumb base or pad lifted")
			valid=false
		if "--sculpt" in args:
			var pads:=[]
			for digit in 4:
				var tip:int=hands[0].layout.rings[digit].size()-1
				var pad:=gun.section_report(samples[0],hands[0],digit,range(tip-(4 if digit==0 else 3),tip))
				pads.append(pad.min())
				if pad.min()>4.:valid=false
			print("SCULPT pads_mm=",pads)
	if rigid_reader!=null and not gun.resting_index(samples[1],hands[1],name!="voran"):
		print("FIT missing index inspection")
		valid=false
	var main:=Surface.new()
	var faces:=PackedVector3Array()
	for id in hands[1].guard.index:faces.append(samples[1][id])
	main.add_faces(faces,"right hand")
	var pair:=main.inspect(samples[0],support,"left / right")
	if pair.hits:valid=false
	# Each region should approach the prop or, for the supporting
	# hand, the primary hand. A clear but floating pose fails.
	for i in 6:
		if contacts[1][i]>4. or minf(contacts[0][i],pair.gaps[i])>4.:
			print("FIT missing contact in region ",i)
			valid=false
	print("FIT build_us=",built," checked_us=",Time.get_ticks_usec()-start," retained=",OS.get_static_memory_usage()-before," peak=",OS.get_static_memory_peak_usage()," triangles=",gun.boxes.size()," candidates=",main.comparisons+gun.comparisons," narrow=",main.tests+gun.tests)
	if contact_static and name!="korven_holo":
		for d in [0,4]:
			var rows:=range(hands[1].layout.rings[d].size())
			print("GAP primary ",Controls.DIGITS[d]," section_mm=",gun.section_report(samples[1],hands[1],d,rows))
		if name=="voran":
			for d in 5:
				var joint_rows:=[hands[0].layout.landmark(d,.409),hands[0].layout.landmark(d,.704)]
				print("GAP support ",Controls.DIGITS[d]," joints_to_primary_mm=",main.section_report(samples[0],hands[0],d,joint_rows))
	if moving:
		motion=Motion.new()
		motion.bind(prop,name,hands,samples,start_arm)
	return true

func sequence(name:String)->void:
	var clock:=Time.get_ticks_usec()
	for frame in Motion.FRAMES:
		motion.pose(frame)
		motion.view(camera,frame)
		if movie and name!="korven":
			await process_frame
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(800,450,Image.INTERPOLATE_LANCZOS)
			var quality:=.88
			var bytes:=img.save_jpg_to_buffer(quality)
			while bytes.size()>18*1024 and quality>.25:
				quality-=.05
				bytes=img.save_jpg_to_buffer(quality)
			if compact:movie.store_32(bytes.size())
			if bytes.size()>18*1024 or not movie.store_buffer(bytes):
				valid=false
				movie.close()
				movie=null
	if motion.failures or motion.keys.size()!=Motion.REACH+Motion.DRAW+1:valid=false
	print("MOVE peak_support_wrist_fraction=",sqrt(motion.peak_wrist_squared)," step=",motion.peak_wrist_step," angles=",motion.peak_wrist_angles)
	print("MOVE ",name," frames=",Motion.FRAMES," unique=",motion.keys.size()," mesh_builds=",motion.builds," tests=",motion.other.tests+motion.fixed.tests+motion.load_part.tests," failures=",motion.failures," us=",Time.get_ticks_usec()-clock," peak=",OS.get_static_memory_peak_usage())
	for item:Node3D in [prop,hands[0],hands[1]]:item.reparent(stage)
	motion.mount.free()
	motion=null

# Check the actual surface in the same frame and lighting without the
# skin atlas, nail gloss or normal map. Restore before ID measurements.
func clay_pass(name:String)->void:
	var skin:=hands[0].skin
	var source:=skin.material_override
	var clay:=StandardMaterial3D.new()
	clay.albedo_color=Color("bebebe")
	if guide!=null:clay.albedo_color=Color("969696")
	clay.roughness=1.
	clay.metallic_specular=0.
	skin.material_override=clay
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	skin.material_override=source
	img.convert(Image.FORMAT_RGB8)
	board.clay[name]=img
	print("FIT neutral left surface ",name)

# Second pass only. Same visible meshes, camera and depth buffer rules
# as the studio frame, with a temporary unlit identifier on both hands.
func hand_ids(name:String)->void:
	var green:=StandardMaterial3D.new()
	green.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	green.albedo_color=Color.GREEN
	green.cull_mode=BaseMaterial3D.CULL_DISABLED
	var original:Array[Material]=[]
	for hand in hands:
		original.append(hand.skin.material_override)
		hand.skin.material_override=green
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	for i in hands.size():hands[i].skin.material_override=original[i]
	img.convert(Image.FORMAT_RGB8)
	board.ids[name]=img

# Diagnostic pass with the hands removed. Identify target rays over
# visible hardware independently of the depth-tested hand silhouette.
# This image stays in memory. It never replaces pixels on the board.
func prop_ids(name:String)->void:
	var materials:Array[StandardMaterial3D]=[]
	for color:Color in [Color.RED,Color.BLUE,Color.MAGENTA]:
		var material:=StandardMaterial3D.new()
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color=color
		materials.append(material)
	var previous:={}
	for piece:MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
		var part:=String(piece.name)
		var kind:=0
		if "Slide" in part or "Sight" in part or part.begins_with("Holo") or part in ["RearPlate","FrontPost"]:kind=1
		elif part=="Magazine":kind=2
		previous[piece]=piece.material_override
		piece.material_override=materials[kind]
	var visible:=[hands[0].visible,hands[1].visible]
	for hand in hands:hand.hide()
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	for piece:MeshInstance3D in previous:piece.material_override=previous[piece]
	for i in hands.size():hands[i].visible=visible[i]
	img.convert(Image.FORMAT_RGB8)
	board.hardware[name]=img

# Probe matching points on both the earlier painted nail and the later
# signed UV2 chart. This nine-ray diagnostic samples the dorsal surface.
func thumb_visibility(name:String)->void:
	var visible:=Vector2i.ZERO
	var eye:=camera.position*1000.
	for side in 2:
		var hand:=hands[side]
		var points:PackedVector3Array=hand.skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for row in [10,11,12]:
			var ring:PackedInt32Array=hand.layout.rings[4][row]
			for spoke in [11,12,13]:
				var p:Vector3=hand.skin.global_transform*points[ring[spoke]]
				if not camera.is_position_in_frustum(p):continue
				var uv:=camera.unproject_position(p)/camera.get_viewport().get_visible_rect().size
				if name=="korven_holo-eye" and (uv.y<155./864. or uv.y>=709./864.):continue
				var target:=p*1000.
				var hit:=visibility_mesh.intersect_segment(eye,target.move_toward(eye,.01))
				if hit.is_empty():visible[side]+=1
	print("FIT ",name," visible dorsal thumb samples L/R of 9=",visible)
	if rigid_reader!=null and name.ends_with("-eye"):
		for side in 2:nail_visibility(name,side)

# Report facing and unobstructed depth separately in NAIL_POINTS order,
# followed by the six triangle centres in right-chart NAIL_FACES order.
# A clipped point does not count. Test the actual visible depth range.
func nail_visibility(name:String,side:int)->void:
	var hand:=hands[side]
	var arrays:=hand.skin.mesh.surface_get_arrays(0)
	var model:=hand.skin.global_transform
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	for id in Rig.NAIL_POINTS:
		points.append(model*arrays[Mesh.ARRAY_VERTEX][id])
		normals.append(model.basis*arrays[Mesh.ARRAY_NORMAL][id])
	for tri in Rig.NAIL_LOCAL:
		var a:=points[tri[0]]
		var b:=points[tri[1]]
		var c:=points[tri[2]]
		points.append((a+b+c)/3.)
		normals.append((c-a).cross(b-a).normalized()*(-1. if side==0 else 1.))
	var facing:=""
	var visible:=""
	var eye:=camera.global_position
	for i in points.size():
		if i==8:
			facing+="/"
			visible+="/"
		var p:=points[i]
		var front:=normals[i].dot(eye-p)>0.
		facing+="1" if front else "0"
		if not camera.is_position_in_frustum(p):
			visible+="-"
			continue
		var uv:=camera.unproject_position(p)/camera.get_viewport().get_visible_rect().size
		if name=="korven_holo-eye" and (uv.y<155./864. or uv.y>=709./864.):
			visible+="-"
			continue
		var depth:=(p-eye).dot(-camera.global_basis.z)
		var start:=eye.lerp(p,camera.near/depth)*1000.
		var hit:=visibility_mesh.intersect_segment(start,(p*1000.).move_toward(start,.01))
		visible+="1" if front and hit.is_empty() else "0"
	print("FIT nail ",name," side=",side," points8/faces6 facing=",facing," visible=",visible)

func shot(name:String,position:Vector3,target:Vector3,fov:float)->void:
	var view_key:String={"voran-eye":"VORAN_CAMERA","korven_holo-eye":"KORVEN_CAMERA",
		"korven_holo-index":"KORVEN_PRIMARY_CAMERA","korven_holo-support":"KORVEN_SUPPORT_CAMERA"}.get(name,"")
	var roll:=0.
	if registered.has(view_key):
		var setting:Array=registered[view_key]
		position=setting[0]*.001
		target=setting[1]*.001
		fov=setting[2]
		roll=setting[3]
	camera.position=position
	camera.fov=fov
	camera.look_at(target)
	if roll:camera.rotate_object_local(Vector3.FORWARD,deg_to_rad(roll))
	if guide!=null and (not guide.rifle_path.is_empty() or guide.narrow):
		guide.light_study(stage,camera,name.ends_with("-support"))
	if guide!=null:await guide.measure(root,name)
	var matched:=paired and name in board.MATCHED
	if matched or (strain_reader!=null and name.begins_with("korven_holo-both-hands-") and name.ends_with("detail")):
		print("VIEW ",name," eye_mm=",position*1000.," aim_mm=",target*1000.," fov=",fov," roll=",roll)
	var alert:Label
	if not matched:
		alert=Label.new()
		alert.text="WARNING   NO MATCHING REFERENCE OUTLINE"
		# The canvas uses the project's logical size. Anchor within the
		# retained central crop for rifle player views at every resolution.
		var cropped:=name.begins_with("korven") and name.ends_with("-eye")
		alert.anchor_top=.25 if cropped else .94
		if name.ends_with("-segment"):alert.anchor_top=.69
		alert.anchor_bottom=alert.anchor_top
		alert.offset_left=12
		alert.add_theme_font_size_override("font_size",23)
		alert.add_theme_constant_override("outline_size",6)
		alert.add_theme_color_override("font_outline_color",Color("15161a"))
		alert.add_theme_color_override("font_color",Color("ffce66"))
		root.add_child(alert)
		print("PAIR ",name," WARNING no matching reference")
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if alert:alert.free()
	if guide!=null:
		var neutral:Image
		var previous:Image
		if name=="korven_holo-eye":
			thumb_visibility(name)
			if not guide.rifle_path.is_empty() or guide.narrow:
				board.output=output
				if not board.put("korven-eye",img,135):valid=false
		if not guide.rifle_path.is_empty() or guide.narrow:
			await clay_pass(name)
			neutral=board.clay[name]
			previous=await guide.control_frame(hands[0].skin,name)
		if not guide.record(name,camera,hands[0].skin.global_transform,visibility_mesh,img,neutral,previous):
			valid=false
		return
	# Save the actual framebuffer now, before ID passes, alignment, image
	# resizing or reference checks. Its size may differ from --resolution.
	if matched and contact_static and rigid_reader!=null and (rigid_profile=="RIGID" or rifle_only) and name=="korven_holo-eye":
		print("FIT native KORVEN framebuffer=",img.get_size()," viewport=",root.size)
		board.output=output
		var budget:=116 if rigid_profile=="SEATED" else 188 if rifle_only else 410
		if rigid_profile=="FIRM":budget=121
		if "--sculpt" in args:budget=105
		if not board.put("korven-eye",img,budget):valid=false
	if visibility_mesh!=null and (name.ends_with("-eye") or name.ends_with("-detail")):
		thumb_visibility(name)
	if paired:board.record(name,img)
	if matched:
		if "--sculpt" in args and name in ["korven_holo-eye","korven_holo-support"]:
			await clay_pass(name)
		await hand_ids(name)
		await prop_ids(name)
	if paired and name=="voran-eye":
		for side in 2:board.wrist_bounds(camera,hands[side].skin,side)
	if "--pairs" in args:return
	img.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	if name.ends_with("-eye") and name.begins_with("korven"):img=img.get_region(Rect2i(0,129,1280,462))
	var quality:=.94
	var limit:=(148 if name.begins_with("voran") else 118)*1024
	var bytes:=img.save_jpg_to_buffer(quality)
	while bytes.size()>limit and quality>.4:
		quality-=.05
		bytes=img.save_jpg_to_buffer(quality)
	var f:=FileAccess.open(output.path_join(name+".jpg"),FileAccess.WRITE)
	if bytes.size()>limit or not f or not f.store_buffer(bytes):valid=false

# Fit every finger and both wrist transitions in the inspection shots.
# This camera never changes the reference framing or either hand pose.
func contact_view(name:String,side:int,primary_only:bool,segment:=false,detail:="")->void:
	var sign_x:=-1. if side==0 else 1.
	var offset:=Vector3(sign_x,.015,.025)
	if not primary_only:
		offset=Vector3(sign_x,.06,.72) if name=="voran" else Vector3(sign_x,-.10,.36)
	if detail=="oblique":offset=Vector3(-1.,.50,-.40)
	var axes:=Basis.looking_at(-offset.normalized(),Vector3.UP)
	var visible:=PackedVector3Array()
	for hand in hands:
		if not hand.is_visible_in_tree():continue
		var bind:PackedVector3Array=hand.original[Mesh.ARRAY_VERTEX]
		var points:PackedVector3Array=hand.skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in points.size():
			if segment or hand.layout.digit[i]>=0 or bind[i].y>=-.088:
				visible.append(hand.skin.global_transform*points[i])
	if visible.is_empty():
		valid=false
		return
	var frame:=Transform3D(axes.inverse(),Vector3.ZERO)*visible
	var bounds:=AABB(frame[0],Vector3.ZERO)
	for v in frame:bounds=bounds.expand(v)
	var centre:=bounds.get_center()
	var half_height:=tan(deg_to_rad(15.))*.90
	var distance:=.18
	for v in frame:
		var delta:=v-centre
		var height:=absf(delta.y)*(2.6 if segment else 1.)
		distance=maxf(distance,delta.z+maxf(height,absf(delta.x)*9./16.)/half_height)
	var tag:="primary-only" if primary_only else "both-hands"
	var target:=axes*centre
	var eye:=target+axes.z*distance
	var suffix:="-segment" if segment else ""
	if not detail.is_empty():suffix="-"+detail+"-detail"
	# Reproduce the left K13 view in the reported wrist crop. This fixed
	# comparison is additional to both fully framed, adaptive side views.
	if detail=="fixed":
		eye=Vector3(-700.938132,-57.055219,297.604278)*.001
		target=Vector3(-19.840802,11.054514,52.409239)*.001
	var caption:=Label.new()
	caption.text="%s   /   %s   /   %s" % [name.replace("_"," ").to_upper(),
		"LEFT" if side==0 else "RIGHT","PRIMARY ONLY" if primary_only else "BOTH HANDS"]
	caption.position=Vector2(12,5)
	if detail=="fixed":caption.text+="   /   K13 CAMERA"
	if detail=="oblique":caption.text+="   /   FRONT OBLIQUE"
	if segment:
		caption.text+="   /   PARTIAL FIRST-PERSON ARMS FROM GLB"
		caption.anchor_top=.25
		caption.anchor_bottom=.25
		caption.offset_top=5
	caption.add_theme_font_size_override("font_size",19)
	caption.add_theme_constant_override("outline_size",3)
	caption.add_theme_color_override("font_outline_color",Color("24343e"))
	root.add_child(caption)
	await shot(name+"-"+tag+"-"+str(side)+suffix,eye,target,30.)
	caption.free()
	var extent:=camera.get_viewport().get_visible_rect().size
	for p in visible:
		var pixel:=camera.unproject_position(p)/extent
		var margin:=.30 if segment else .02
		if camera.is_position_behind(p) or pixel.x<.02 or pixel.x>.98 or pixel.y<margin or pixel.y>1.-margin:
			print("FIT cropped inspection ",name," ",tag," side=",side)
			valid=false
			return
	if not segment:print("FIT inspection ",name," ",tag," side=",side," vertices_in_frame=",visible.size())

func review(name:String)->void:
	if contact_static and not rifle_only:
		if name=="korven":return
		for side in 2:
			await contact_view(name,side,false)
			if "--opposition" in args:await contact_view(name,side,false,true)
		if strain_reader!=null and name=="korven_holo":
			await contact_view(name,0,false,false,"fixed")
			await contact_view(name,0,false,false,"oblique")
		# Separate diagnostic only. Restore the complete assembly before
		# capturing the player and reference views.
		hands[0].hide()
		for side in 2:
			await contact_view(name,side,true)
			if "--opposition" in args:await contact_view(name,side,true,true)
		hands[0].show()
	if "--align" in args:
		if name!="korven":await eye(name,name!="voran")
		return
	if "--match" in args or paired:
		if name=="korven":return
	if name!="voran":
		var rear:=Vector3(.020,-.023,.184)
		var front:=Vector3(0,.038,-.16)
		if guide!=null:
			await shot(name+"-support",front+Vector3(.314,-.007,-.045),front,27.)
			await eye(name,true)
			return
		if not rifle_only:await shot(name+"-thumb",rear+Vector3(-.408,.026,.060),rear,31.)
		# This single-hand detail excludes the cut end of the other forearm.
		hands[0].hide()
		await shot(name+"-index",rear+Vector3(.326,-.015,.002),rear,28.)
		hands[0].show()
		await shot(name+"-support",front+Vector3(.314,-.007,-.045),front,27.)
		await eye(name,true)
		if rifle_only:return
		await shot(name+"-external",Vector3(.79,.135,-.49),Vector3(0,.031,-.052),34.)
		return
	var aim:=Vector3(0,-.035,-.006)
	await shot(name+"-thumb",aim+Vector3(-.38,.025,.052),aim,29.)
	await shot(name+"-index",aim+Vector3(.38,.022,.06),aim,29.)
	await eye(name,false)
	await shot(name+"-external",Vector3(.284,.132,-.30),Vector3(0,-.034,-.012),31.)

func eye(name:String,rifle:bool)->void:
	var t:=Motion.eye(rifle)
	await shot(name+"-eye",t.origin,t.origin-t.basis.z,Motion.fov(rifle))
