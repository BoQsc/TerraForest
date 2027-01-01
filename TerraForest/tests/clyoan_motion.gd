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
	var reference:=Vector3.ZERO
	for hz in [30,60,120]:
		pair.unmount()
		pair.mount(parts,false)
		pair.set_process(false)
		pair.show()
		pair._process(.5)
		pair.rifle_action("HipFire")
		for i in int(hz/30.):pair._process(1./hz)
		if hz==30:reference=pair._kick
		check(pair._kick.distance_to(reference)<.00001,"same stock motion at %d Hz"%hz)
		var hip:float=pair._shoulder.get_euler().x
		check(hip>.008 and hip<.019,"small delayed shoulder pulse")
		pair._process(.1-1./30.-.0002)
		var left:Vector3=pair._kick
		pair._process(.0002)
		var centre:Vector3=pair._kick
		pair.rifle_action("HipFire")
		check(pair._kick.distance_to(centre)<.00001,"no position reset")
		pair._process(.0002)
		var jerk:float=((pair._kick-centre)-(centre-left)).length()/.0002
		print("KORVEN_SLOPE hz=",hz," change=",jerk)
		check(jerk<.09,"velocity carries between rounds")
		pair._present_shoulder()
		check(lab.view.transform==eye,"presentation leaves aiming and shot origin unchanged")
		pair.rifle_aiming=true
		pair._process(.65)
		pair.rifle_action("Fire")
		pair._process(1./30.)
		check(pair._shoulder.get_euler().x>0. and pair._shoulder.get_euler().x<hip*.75,"steadier aimed pulse")
		pair._process(.6)
		check(pair._shoulder==Basis.IDENTITY and sight_error(pair)<.0001,"shoulder settles completely")
		pair.rifle_action("Fire")
		pair._process(.033)
		pair.rifle_action("Reload")
		check(pair._shoulder==Basis.IDENTITY,"reload stops view response")
		pair.cancel_rifle_reload()
		pair._process(.5)
		pair.rifle_action("HipFire")
		pair._process(.033)
		pair.unmount()
		check(pair._shoulder==Basis.IDENTITY and lab.view.transform==eye,"unmount leaves no residual motion")
	if failures==0:print("PASS continuous KORVEN impulse and shoulder recovery")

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
		check(kick>.020 and kick<.04 and rise_px>(23. if id==8 else 16.) and rise_px<45.,"visible, bounded muzzle rise and setback")
		check(pitch>1. and pitch<13.,"bounded pitch with no cumulative climb")
		check_controls(pair,parts)
	if id==8:
		check_rifle(pair,1)
		check_rifle(pair,10)
		if not measure:shoulder_check(pair,parts)
	pair.unmount()
	pair.free()
	parts.dispose()
	if not measure and failures==0:print("PASS Clyoan motion ",id)
