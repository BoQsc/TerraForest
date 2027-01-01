# SPDX-License-Identifier: 0BSD
# Fixed first-person presentation replay. No input, inventory or save files.
extends SceneTree

const Provider=preload("res://addons/addon_clyoan_weapons/selection.gd")
const Driver=preload("res://addons/addon_character_calibration/player_view.gd")
const DT:=1./60.
const TICKS:=300
const REPEATS:=20
var lab:Driver
var folder:=""
var failures:=0
var measure:=false

func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):folder=arg.trim_prefix("--check-evidence-dir=")
		if arg=="--measure":measure=true
	if folder.is_empty() or DisplayServer.get_name()=="headless":quit(2)
	else:run.call_deferred()

func check(ok:bool,label:String)->void:
	if not ok:
		failures+=1
		print("FAIL ",label)

func run()->void:
	var actor:=CharacterBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=CapsuleShape3D.new()
	actor.add_child(shape)
	root.add_child(actor)
	lab=Driver.new()
	lab.mount(actor,false,15)
	lab.reset_pose()
	lab.sample(DT)
	lab.present(1.,DT)
	lab.body.hide()
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-37,137,0)
	light.light_energy=2.
	root.add_child(light)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("72848b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.82
	lab.view.environment=env
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for id in [8,9]:await exercise(id)
	lab.unmount()
	actor.free()
	print("CLYOAN_MOTION failures=",failures)
	quit(1 if failures else 0)

# Drive the actual body pose before timing the fitted pair.
func move(tick:int)->void:
	var running:=tick>=60 and tick<120
	var walking:=tick<120 or tick>=180 and tick<238
	var speed:=9.9 if running else (5.5 if walking else 0.)
	var travel:=(Vector3.RIGHT if running else Vector3.FORWARD)*speed
	lab.body.pose(DT,0.,travel,true,true,0.,0.,lab.view.position)

func sample(pair:Node3D,tick:int)->int:
	pair.rifle_aiming=tick>=180 and tick<238
	var shot:bool=tick==144 or tick==214 or (pair.current==8 and tick in [150,156,162])
	if shot:
		if not pair.rifle_action("Fire" if pair.rifle_aiming else "HipFire"):return -1
		if pair.current==9:pair.flash_handgun()
	elif pair.flash.is_processing():pair.flash.advance(DT)
	pair._process(DT)
	return int(shot)

func sight_error(pair:Node3D)->float:
	var to_eye:Transform3D=pair.transform*pair.model.transform*pair.assembly.transform
	var result:=0.
	for point:Vector3 in pair.model.get_meta("sights"):
		var sight:=to_eye*point
		result=maxf(result,Vector2(sight.x,sight.y).length())
	return result

# A blocked trigger must leave the draw/reload alone. A successful shot must
# still read at 30 Hz, with the same displacement at the same time at 120 Hz.
func check_controls(pair:Node3D,parts:RefCounted)->void:
	var reference:=Vector3.ZERO
	for hz in [30,60,120]:
		pair.unmount()
		pair.mount(parts,false)
		pair.set_process(false)
		pair.show()
		var draw:=pair.transform
		check(not pair.rifle_action("HipFire") and pair.transform==draw and pair.flash.bursts==0,"no kick during draw")
		pair._process(.5)
		var rest:Transform3D=pair.transform*pair.model.transform*pair.assembly.transform
		check(pair.rifle_action("HipFire"),"one shot at %d Hz"%hz)
		for frame in int(hz/30.):pair._process(1./hz)
		var fired:Transform3D=pair.transform*pair.model.transform*pair.assembly.transform
		var shift:=fired.origin-rest.origin
		if hz==30:reference=shift
		check(shift.z>.020 and shift.distance_to(reference)<.0001,"consistent kick at %d Hz"%hz)
		pair._process(.9)
		var held:Transform3D=pair.transform*pair.model.transform*pair.assembly.transform
		check(held.basis.is_equal_approx(rest.basis) and absf(held.origin.z-rest.origin.z)<.0001,"return to hold")
		check(pair.rifle_action("Reload"),"reload available")
		var reload_pose:=pair.transform
		var bursts:int=pair.flash.bursts
		check(not pair.rifle_action("Fire") and pair.transform==reload_pose and pair.flash.bursts==bursts,"no kick during reload")
		pair.cancel_rifle_reload()

# Include the repeated fourth cycle and the return from a single tap.
func check_rifle(pair:Node3D,rounds:int)->void:
	pair.rifle_aiming=true
	pair._process(1.)
	pair.flash.reset_burst()
	var neutral:Transform3D=pair.transform*pair.model.transform*pair.assembly.transform
	var muzzle:Vector3=pair.model.get_meta("muzzle")
	var previous:=neutral
	var reset:=0.
	var rise:=0.
	var low:=0.
	var settled:=0.
	var trace:=[]
	var bolt:Node3D=pair.assembly.find_child("Slide",true,false)
	var closed:=bolt.position
	var last:=(rounds-1)*6
	for tick in range(last+49):
		if tick<=last and tick%6==0:
			check(pair.rifle_action("Fire"),"confirmed rifle round")
			var start:Transform3D=pair.transform*pair.model.transform*pair.assembly.transform
			reset=maxf(reset,(start*muzzle).distance_to(previous*muzzle))
		pair._process(DT)
		previous=pair.transform*pair.model.transform*pair.assembly.transform
		var climb:=rad_to_deg(atan2(-previous.basis.z.y,previous.basis.z.z)-atan2(-neutral.basis.z.y,neutral.basis.z.z))
		var push:=1000.*(previous.origin.z-neutral.origin.z)
		if tick<=last+3:
			if tick%6==1:check(bolt.position.distance_to(closed)>.03,"each round cycles the bolt")
			rise=maxf(rise,climb)
		if tick>last+5:low=minf(low,climb)
		if tick>=last+21:settled=maxf(settled,sight_error(pair))
		if tick<=12 or tick>=last-1 and tick<last+15 or tick==last+37:
			trace.append([tick+1,snappedf(push,.1),snappedf(climb,.01)])
	print("RIFLE_TRACE ",rounds," reset_mm=",reset*1000.," peak=",rise," low=",low," late_sight_mm=",settled*1000.," samples=",trace)
	check(pair.flash.bursts==rounds and bolt.position.is_equal_approx(closed),"one flash per round and bolt closed")
	check(sight_error(pair)<.0001,"returns to sight line after release")
	if not measure:
		check(reset<.0002,"no teleport at shot boundaries")
		check(rise>1.5 and rise<4. and low>-.03,"bounded sighted climb with no downward bounce")
		check(settled<.0001,"no second drift after shoulder recovery")

# Compare the slope across the confirmation itself, independent of how many
# frames the player renders per shot. A position-only carry hid abrupt reversals.
func shoulder_check(pair:Node3D,parts:RefCounted)->void:
	var eye:=lab.view.transform
	var grip:Vector3=pair.assembly.get_node("Support").position
	var reference:=Vector3.ZERO
	for hz in [30,60,120]:
		pair.unmount()
		pair.mount(parts,false)
		pair.set_process(false)
		pair.show()
		pair._process(.5)
		var rest:Transform3D=pair.model.transform*pair.assembly.transform
		pair.rifle_action("HipFire")
		for i in int(hz/30.):pair._process(1./hz)
		if hz==30:reference=pair._kick
		check(pair._kick.distance_to(reference)<.00001,"same stock motion at %d Hz"%hz)
		var drive:Vector3=pair.model.transform*pair.assembly.transform*grip-rest*grip
		check(drive.z>.026 and drive.z<.034 and drive.y>.003 and drive.y<.009 and drive.z>4.*drive.y,"rearward wrist leads lift")
		pair._process(1./30.)
		var lifted:Vector3=pair.model.transform*pair.assembly.transform*grip-rest*grip
		check(lifted.z<drive.z and lifted.y>drive.y and lifted.y<.011,"wrist rises a little later than the drive")
		pair._process(.1-2./30.-.0002)
		var left:Vector3=pair._kick
		pair._process(.0002)
		var centre:Vector3=pair._kick
		pair.rifle_action("HipFire")
		check(pair._kick.distance_to(centre)<.00001,"no position reset")
		pair._process(.0002)
		var jerk:float=((pair._kick-centre)-(centre-left)).length()/.0002
		print("KORVEN_SLOPE hz=",hz," change=",jerk)
		check(jerk<.09,"velocity carries between rounds")
		check(lab.view.transform==eye,"presentation leaves aiming and shot origin unchanged")
		pair.rifle_aiming=true
		pair._process(.65)
		var aligned:Transform3D=pair.model.transform*pair.assembly.transform
		pair.rifle_action("Fire")
		pair._process(1./30.)
		var aimed:Vector3=pair.model.transform*pair.assembly.transform*grip-aligned*grip
		check(aimed.z>.020 and aimed.z<drive.z*.75 and aimed.y>0. and aimed.y<drive.y*.75,"steadier aimed pulse")
		pair._process(.6)
		check(pair.assembly.transform.is_equal_approx(pair._sighted) and sight_error(pair)<.0001,"shoulder settles completely")
		pair.rifle_action("Fire")
		pair._process(.033)
		pair.rifle_action("Reload")
		check(pair.reloading and pair._recoil>=1. and lab.view.transform==eye,"reload stops view response")
		pair.cancel_rifle_reload()
		pair._process(.5)
		pair.rifle_action("HipFire")
		pair._process(.033)
		pair.unmount()
		check(not pair.visible and lab.view.transform==eye,"unmount leaves no residual motion")
	if failures==0:print("PASS continuous KORVEN impulse and shoulder recovery")

# Camera3D transform alone cannot detect an override on its RenderingServer RID.
# Track an unlit world target above the weapon, including the two peak frames.
func target_center(at:Vector2i)->Vector2:
	var img:=root.get_texture().get_image()
	var radius:=int(img.get_height()*.1)
	var center:=Vector2(at)
	for axis in [Vector2i.RIGHT,Vector2i.DOWN]:
		var count:=0
		var sum:=0
		for i in range(-radius,radius):
			var c:=img.get_pixelv(at+axis*i)
			if c.r>c.g*2. and c.r>.4:
				sum+=i
				count+=1
		check(count>3,"world target visible")
		center+=Vector2(axis)*float(sum)/maxi(count,1)
	return center

func fixed_eye(pair:Node3D)->void:
	var target:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(.16,.10)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color.RED
	quad.material=mat
	target.mesh=quad
	root.add_child(target)
	target.global_transform=lab.view.global_transform.translated_local(Vector3(-.85,.56,-2.))
	var pixel:=Vector2i(lab.view.unproject_position(target.global_position))
	var drift:=0.
	for aimed in [false,true]:
		pair.rifle_aiming=aimed
		pair._process(1.)
		for frame in 3:await RenderingServer.frame_post_draw
		var ref:=target_center(pixel)
		for frame in 10:
			if frame%6==0:check(pair.rifle_action("Fire" if aimed else "HipFire"),"fixed eye round")
			pair._process(DT)
			await RenderingServer.frame_post_draw
			if frame in [1,2,3,8]:drift=maxf(drift,target_center(pixel).distance_to(ref))
	target.free()
	print("KORVEN_TARGET drift_px=",drift)
	check(drift<1.,"fixed rendered world at hip and through sights")
	if failures==0:print("PASS fixed KORVEN world target")

# Forearm pivots share the grip origin. This point is the mean of the
# last 24 mm of the K20 support forearm, measured in wrist-local metres.
const SUPPORT_END:=Vector3(.090582,-.261450,.156643)

func check_arms(pair:Node3D,parts:RefCounted)->void:
	var wrist:Node3D=pair.assembly.get_node("Support")
	var primary:Node3D=pair.assembly.get_node("Primary")
	var support:Skeleton3D=wrist.get_node("SupportRig")
	var trigger:Skeleton3D=primary.get_node("PrimaryRig")
	var left:=support.find_bone("Forearm")
	var right:=trigger.find_bone("Forearm")
	var grip:=wrist.transform
	var handle:=primary.transform
	var before:=failures
	for aim in [false,true]:
		var reference:=Vector3.ZERO
		for hz in [30,60,120]:
			# Start each replay on the same lateral recoil pattern.
			pair.unmount()
			pair.mount(parts,false)
			pair.set_process(false)
			pair.show()
			pair.rifle_aiming=aim
			pair._process(1.)
			var hold:=support.get_bone_pose_rotation(left)
			var firing_hold:=trigger.get_bone_pose_rotation(right)
			var pose:Transform3D=pair.model.transform*pair.assembly.transform*grip
			var elbow:=pose*(hold*SUPPORT_END)
			for round_index in 3:
				var previous:=support.get_bone_pose_rotation(left)
				check(pair.rifle_action("Fire" if aim else "HipFire"),"arm shot accepted")
				pair._process(0.)
				check(previous.angle_to(support.get_bone_pose_rotation(left))<.002,"no elbow snap on confirmation")
				for tick in int(hz/30.):pair._process(1./hz)
				var fired:Transform3D=pair.model.transform*pair.assembly.transform*grip
				var turn:=support.get_bone_pose_rotation(left)
				var rear:float=fired.origin.z-pose.origin.z
				var movement:=fired*(turn*SUPPORT_END)-elbow
				var flex:=hold.angle_to(turn)
				var other:=firing_hold.angle_to(trigger.get_bone_pose_rotation(right))
				check(movement.z>0. and movement.z<rear*.55 and absf(movement.y)<.009,"forearm absorbs wrist movement")
				check(flex>.04 and flex<.10 and other>.013 and other<flex*.65,"two bounded wrist bends")
				check(wrist.transform==grip and primary.transform==handle,"both grip anchors remain fixed")
				if round_index==0:
					if hz==30:reference=movement
					check(reference.distance_to(movement)<.0001,"forearm path independent of frame rate")
					print("KORVEN_ARM ",aim," ",hz," wrist_mm=",rear*1000.," end_mm=",movement*1000.)
				pair._process(2./30.)
			pair._process(.4)
			check(hold.angle_to(support.get_bone_pose_rotation(left))<.002 and firing_hold.angle_to(trigger.get_bone_pose_rotation(right))<.002,"both forearms return before clip ends")
	if before==failures:print("PASS KORVEN wrist absorption and grip anchors")

func exercise(id:int)->void:
	var pair:=Provider.WeaponView.new()
	pair.current=id
	lab.view.add_child(pair)
	var kit:PackedScene=load(Provider.ASSETS[id])
	pair.prepare(kit.instantiate())
	var parts:=Provider.Parts.new(lab)
	move(290)
	pair.mount(parts,false)
	pair.set_process(false)
	# Run smoke and flash on the same fixed clock as the animation.
	pair.flash.process_mode=Node.PROCESS_MODE_DISABLED
	pair.flash.random.seed=1703
	var initial_camera:=lab.view.transform
	var initial_fov:=lab.view.fov
	var rid:=root.get_viewport_rid()
	for i in 45:pair._process(DT)
	for i in 10:await process_frame
	var cpu:=0
	var batches:=PackedInt32Array()
	batches.resize(REPEATS)
	var shots:=0
	var baseline:=OS.get_static_memory_usage()
	var objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var peak:=baseline
	var peak_objects:=objects
	for repeat in REPEATS:
		var previous:=cpu
		for tick in TICKS:
			move(tick)
			var start:=Time.get_ticks_usec()
			shots+=sample(pair,tick)
			cpu+=Time.get_ticks_usec()-start
			peak=maxi(peak,OS.get_static_memory_usage())
			peak_objects=maxi(peak_objects,int(Performance.get_monitor(Performance.OBJECT_COUNT)))
		batches[repeat]=cpu-previous
	batches.sort()
	check(shots==REPEATS*(5 if id==8 else 2),"confirmed shot count")
	pair.flash.reset_burst()
	pair.flash.random.seed=1703
	var gpu:=0.
	var submit:=0.
	var draws:=0
	var verts:=0
	var walk:=AABB()
	var run_span:=AABB()
	var origin:=Vector3.ZERO
	var rest:=Transform3D.IDENTITY
	var kick:=0.
	var pitch:=0.
	var rise_px:=0.
	var muzzle:Vector3=pair.model.get_meta("muzzle")
	var px:=225./tan(deg_to_rad(initial_fov)*.5)
	var ads:=0.
	var residual:=0.
	var samples:=[]
	for tick in TICKS:
		move(tick)
		check(sample(pair,tick)>=0,"draw, kick and reload clocks allow valid shots")
		var pose:=pair.transform*pair.model.transform*pair.assembly.transform
		if tick==20:walk=AABB(pose.origin,Vector3.ZERO)
		if tick>=20 and tick<60:walk=walk.expand(pose.origin)
		if tick==82:run_span=AABB(pose.origin,Vector3.ZERO)
		if tick>=82 and tick<120:run_span=run_span.expand(pose.origin)
		if tick==143:
			rest=pose
			origin=pose.origin
		if tick>=144 and tick<170:
			var tip:=pose*muzzle
			var idle:=rest*muzzle
			rise_px=maxf(rise_px,px*(idle.y/idle.z-tip.y/tip.z))
			var rise:=atan2(-pose.basis.z.y,pose.basis.z.z)-atan2(-rest.basis.z.y,rest.basis.z.z)
			kick=maxf(kick,pose.origin.z-origin.z)
			pitch=maxf(pitch,rad_to_deg(rise))
			if tick<=153:samples.append([snappedf(1000.*(pose.origin.z-origin.z),.1),snappedf(rad_to_deg(rise),.1)])
		if tick==200:print("MOTION_RECOVERY ",id," 39 ticks after burst mm=",sight_error(pair)*1000.)
		# The last authored rifle shot has 44 frames of kick and recovery.
		if tick>=206 and tick<214:ads=maxf(ads,sight_error(pair))
		if tick==299:residual=absf(pose.origin.x-origin.x)+absf(pose.origin.z-origin.z)
		await RenderingServer.frame_post_draw
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
		submit+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
		draws+=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		verts+=int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if tick in [32,143,145,204]:
			var image:=root.get_texture().get_image()
			image.resize(800,450)
			check(image.save_jpg(folder.path_join("%d_%d.jpg"%[id,tick]),.90)==OK,"save bounded review")
	check(pair.flash.bursts==(5 if id==8 else 2),"one muzzle event for each shot")
	print("MOTION_COST ",id," ",JSON.stringify({"cpu_us":cpu,"median_us":batches[REPEATS>>1],"updates":REPEATS*TICKS,"shots":shots,"frames":TICKS,"gpu":gpu/TICKS,"submit":submit/TICKS,"draws":draws,"primitives":verts,"peak_growth":peak-baseline,"objects":peak_objects-objects,"peak":OS.get_static_memory_peak_usage()}))
	print("MOTION_POSE ",id," walk_mm=",walk.size*1000.," run_mm=",run_span.size*1000.," kick_mm=",kick*1000.," rise_px=",rise_px," pitch_deg=",pitch," sight_mm=",ads*1000.," residual_mm=",residual*1000.," trace=",samples)
	check(ads<.0001,"steady iron sights while walking")
	check(residual<.001,"no drift after stop and recoil recovery")
	check(lab.view.transform==initial_camera and lab.view.fov==initial_fov,"camera and lens unchanged")
	if not measure:
		check(walk.size.x>.008 and walk.size.y>.006 and run_span.size.x>walk.size.x,"grounded walk and stronger run")
		if id==8:
			check(kick>.033 and kick<.04 and rise_px>6. and rise_px<12.,"rearward stroke with slight muzzle lift")
		else:check(kick>.020 and kick<.04 and rise_px>16. and rise_px<45.,"visible, bounded pistol rise and setback")
		check(pitch>1. and pitch<13.,"bounded pitch with no cumulative climb")
		check_controls(pair,parts)
	if id==8:
		check_rifle(pair,1)
		check_rifle(pair,10)
		if not measure:
			await fixed_eye(pair)
			check_arms(pair,parts)
			shoulder_check(pair,parts)
	pair.unmount()
	pair.free()
	parts.dispose()
	if not measure and failures==0:print("PASS Clyoan motion ",id)
