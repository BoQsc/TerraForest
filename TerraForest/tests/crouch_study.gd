# SPDX-License-Identifier: 0BSD
# Third-person human study. Real lab motor, camera, tool and dressed rig.
extends RefCounted

const DT:=1./60.
const LAB:="res://addons/addon_character_calibration/"
const TILE:=Vector2i(444,464)
const MOVIE:=Vector2i(960,336)
const ANGLES:=[-28.,88.,147.]
const MARKS:=[48,93,124,245]
const PHASES:=[25,76,85,96,103,114,124,225]
const BEGIN:=18
const WALK:=66
const STOP:=216
const RISE:=264
const END:=300
var suite:SceneTree
var yard:Node
var stage:SubViewport
var views:Array[SubViewport]=[]
var cams:Array[Camera3D]=[]
var cost:RefCounted
var control:bool
var proof:bool
var measure:bool
var movie:PackedByteArray
var media:={}
var poses:Image
var phases:Image
var chase:Image
var index:=0
var trace:=PackedFloat32Array()

func run(tree:SceneTree)->void:
	suite=tree
	var args:=OS.get_cmdline_user_args()
	var receipt:=""
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):receipt=arg.get_slice("=",1)
	if receipt.is_empty() or "--isolated-render" not in args or "--yard-review" not in args:
		tree.check(false,"isolated third-person study required")
		return
	control="--original-crouch" in args
	proof="--proof" in args
	measure="--no-captures" in args
	stage=SubViewport.new()
	yard=suite.hand_stage(stage)
	if control:yard.body.crouch_pose=null
	else:tree.check(yard.body.crouch_pose!=null,"crouch pose installed")
	stage.size=Vector2i(960,540)
	suite.check(not yard.interactive and yard.body.human and yard.body.plant_boots and yard.body.study_gait,"yard gait and human mesh")
	yard.character.eye_target=1.65
	yard.character.vertical_fov=77.
	yard.view.fov=77.
	yard.character.third=true
	yard.character.hands=true
	yard.character.interpolate_motion=false
	print("CROUCH control=",control," rig=",FileAccess.get_sha256(yard.body.STUDY))
	if "--cuff-review" in args:
		await cuff_review(receipt)
		stage.free()
		return
	# Time the full play view separately from the additional inspection cameras.
	cost=load("res://tests/study_tool_actions.gd").new()
	cost.suite=suite
	cost.measure=measure
	cost.viewport=stage.get_viewport_rid()
	cost.meter=ClassDB.instantiate("NativeResourceUsage")
	RenderingServer.viewport_set_measure_render_time(cost.viewport,measure)
	if not measure:setup_cameras()
	for slot in [0,2]:
		await review(slot)
	if not measure and not suite.failures:save(receipt)
	if measure:
		pose_cost()
		cuff_cost()
	if "--gait-regression" in args:await check_stance()
	for view in views:view.free()
	stage.free()
	if "--gait-regression" in args:
		await suite.plant_clips(false,1.,true,true)

func setup_cameras()->void:
	chase=Image.create_empty(1440,810,false,Image.FORMAT_RGBA8)
	poses=Image.create_empty(TILE.x*3,TILE.y*4,false,Image.FORMAT_RGBA8)
	phases=Image.create_empty(4*310,4*324,false,Image.FORMAT_RGBA8)
	for angle in ANGLES:
		var v:=SubViewport.new()
		v.size=TILE
		v.world_3d=stage.find_world_3d()
		v.msaa_3d=Viewport.MSAA_4X
		v.render_target_update_mode=SubViewport.UPDATE_DISABLED
		suite.root.add_child(v)
		var cam:=Camera3D.new()
		cam.fov=31.
		v.add_child(cam)
		cam.make_current()
		views.append(v)
		cams.append(cam)
	movie=suite.walk_header(MOVIE)

func aim()->void:
	# Keep the entire figure and floor visible. Follow the motor, never a bobbing joint.
	var centre:Vector3=yard.player.position+Vector3.UP*.90
	for i in views.size():
		var radial:=Vector3.FORWARD.rotated(Vector3.DOWN,deg_to_rad(ANGLES[i]))
		cams[i].look_at_from_position(centre+radial*3.86+Vector3.UP*.21,centre)
		views[i].render_target_update_mode=SubViewport.UPDATE_ONCE

func grab(t:int,armed:bool)->void:
	var strip:=Image.create_empty(TILE.x*3,TILE.y,false,Image.FORMAT_RGBA8)
	for i in views.size():
		var frame:=views[i].get_texture().get_image()
		if t==48:suite.check(frame.get_pixel(4,4)!=frame.get_pixel(TILE.x/2,TILE.y*2/3),"lit crouch subject in view %d"%i)
		frame.convert(Image.FORMAT_RGBA8)
		strip.blit_rect(frame,Rect2i(Vector2i.ZERO,TILE),Vector2i(TILE.x*i,0))
	if t in PHASES:
		var panel:=strip.get_region(Rect2i(TILE.x if not armed else 0,0,TILE.x,TILE.y))
		panel.resize(310,324,Image.INTERPOLATE_LANCZOS)
		var n:=PHASES.find(t)
		phases.blit_rect(panel,Rect2i(0,0,310,324),Vector2i(n%4*310,(int(armed)*2+(n>>2))*324))
	if t in MARKS:
		var row:=MARKS.find(t)
		var sheet:=poses if row<2 else chase
		if row<2:
			sheet.blit_rect(strip,Rect2i(Vector2i.ZERO,strip.get_size()),Vector2i(0,TILE.y*(row+2*int(armed))))
		else:
			var view:=stage.get_texture().get_image()
			view.convert(Image.FORMAT_RGBA8)
			view.resize(720,405,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(view,Rect2i(Vector2i.ZERO,view.get_size()),Vector2i(int(armed)*720,(row-2)*405))
	if not proof and t%2==0:
		strip.resize(MOVIE.x,MOVIE.y,Image.INTERPOLATE_LANCZOS)
		suite.walk_frame(movie,strip.save_webp_to_buffer(true,.72),MOVIE,index,2.*DT)
		index+=1

func review(slot:int)->void:
	await suite.physics_frame
	yard.warp(2)
	yard.character.look_yaw=0.
	yard.character.look_pitch=0.
	yard.player.reset_at(Vector3(9,0,8),0.)
	yard.character.reset_pose()
	yard._select_sample(slot)
	var p:Dictionary=yard.body.parts
	var old:=[Vector3.ZERO,Vector3.ZERO]
	var planted:=[false,false]
	var slip:=0.
	var slide:=0.
	var ground:=0
	var air:=0
	var bends:=0.
	var clearance:=INF
	var pelvis:=Vector2(INF,-INF)
	var lateral:=Vector2(INF,-INF)
	var turning:=Vector2(INF,-INF)
	var travel:=0.
	var peak:=0.
	var reused:=0
	var step_count:=0
	var eye:=0.
	var elbow_gap:=INF
	var shaft_gap:=INF
	var gap_ticks:=Vector2i.ZERO
	var slip_tick:=0
	var start:=Vector3.ZERO
	var previous:=Vector3.ZERO
	var previous_y:=0.
	var name:="hatchet" if slot else "empty"
	var intervals:=PackedInt32Array()
	var begin_ms:=0
	var last_draw:=0
	if measure:intervals.resize(END)
	trace.resize(END*4)
	for t in range(-30,END):
		await suite.physics_frame
		var moving:=t>=WALK and t<STOP
		var dir:=Vector3.FORWARD if moving else Vector3.ZERO
		if t==0:
			start=yard.player.position
			begin_ms=roundi(Time.get_unix_time_from_system()*1000.)
			cost.start_cost()
		cost.begin_tick()
		yard.advance(DT,dir,false,false,t>=BEGIN and t<RISE)
		yard.character.present(1.,DT)
		yard.animate_hands(DT)
		cost.end_tick()
		var capture:=not measure and t>=0 and (t in MARKS or t in PHASES or (not proof and t%2==0))
		if capture:aim()
		await RenderingServer.frame_post_draw
		if measure:
			var draw:=Time.get_ticks_usec()
			if t>=0:intervals[t]=draw-last_draw
			last_draw=draw
		if t<0:continue
		if measure:cost.sample_draw()
		if capture:grab(t,slot!=0)
		if yard.body.pose_reused:reused+=1
		var at:Vector3=yard.player.position
		trace[t*4]=at.x
		trace[t*4+1]=at.y
		trace[t*4+2]=at.z
		trace[t*4+3]=yard.character.eye_actual
		if not yard.player.supported or yard.body.local_view:air+=1
		if t>0:peak=maxf(peak,absf(p.Pelvis.position.y-previous_y))
		previous_y=p.Pelvis.position.y
		if t==48:eye=p.Head.position.y
		if moving:
			travel+=at.distance_to(previous)
			var hip:Vector3=p.Pelvis.position
			pelvis=Vector2(minf(pelvis.x,hip.y),maxf(pelvis.y,hip.y))
			lateral=Vector2(minf(lateral.x,hip.x),maxf(lateral.y,hip.x))
			var yaw:float=rad_to_deg(atan2(p.Torso.basis.x.z,p.Torso.basis.x.x))
			turning=Vector2(minf(turning.x,yaw),maxf(turning.y,yaw))
			bends=maxf(bends,maxf(p.ThighR.basis.y.angle_to(p.ShinR.basis.y),p.ThighL.basis.y.angle_to(p.ShinL.basis.y)))
			clearance=minf(clearance,hip.y-maxf(p.ShinL.position.y,p.ShinR.position.y))
		previous=at
		for i in 2:
			if t>=BEGIN and t<RISE and not measure:
				var knee:Vector3=p.ShinL.position if i==0 else p.ShinR.position
				var root:Vector3=p.ThighL.position if i==0 else p.ThighR.position
				var wrist:Vector3=p.HandL.position if i==0 else p.HandR.position
				var elbow:Vector3=p.ForearmL.position if i==0 else p.ForearmR.position
				var pair:=Geometry3D.get_closest_points_between_segments(root,knee,elbow,wrist)
				var gap:=pair[0].distance_to(pair[1])
				if gap<elbow_gap:
					elbow_gap=gap
					gap_ticks.x=t
				if slot and i==1:
					var shaft:Transform3D=p.HandR.transform*yard.character.held_visual.transform
					var bounds:AABB=yard.character.held_visual.mesh.get_aabb()
					var base:=shaft*Vector3(-.035,bounds.position.y,0)
					var tip:=shaft*Vector3(-.04,bounds.end.y,0)
					pair=Geometry3D.get_closest_points_between_segments(root,knee,base,tip)
					gap=pair[0].distance_to(pair[1])
					if gap<shaft_gap:
						shaft_gap=gap
						gap_ticks.y=t
			var ankle:Vector3=p.BootL.position if i==0 else p.BootR.position
			var here:=at+ankle
			var contact:bool=ankle.y-yard.body.foot_y[i]<.0905
			if moving and not planted[i] and contact:step_count+=1
			if t>=WALK and t<RISE and planted[i] and contact:
				var drift:=here.distance_to(old[i])
				if drift>slip:slip_tick=t
				slip=maxf(slip,drift)
				slide+=drift
				ground+=1
			old[i]=here
			planted[i]=contact
	cost.log_cost("CROUCH "+name)
	if measure:
		print("CROUCH window ",name," ",begin_ms," ",roundi(Time.get_unix_time_from_system()*1000.))
		print("CROUCH draw_us ",name," ",intervals)
	if not measure:print("CROUCH ",name," elbow_thigh_mm=",elbow_gap*1000.," shaft_thigh_mm=",shaft_gap*1000.," ticks=",gap_ticks," slip_tick=",slip_tick)
	print("CROUCH ",name," trace=",hash(trace)," m=",travel," air_or_local=",air," reused=",reused,
		" eye=",eye," hip_mm=",pelvis*1000.," sway_mm=",(lateral.y-lateral.x)*1000.," yaw_deg=",turning,
		" drop_mm=",peak*1000.," max_knee_deg=",rad_to_deg(bends)," above_mm=",clearance*1000.)
	print("CROUCH ",name," plants=",step_count," grounded=",ground," drift_max_mm=",slip*1000.,
		" drift_total_mm=",slide*1000.," end=",yard.player.position-start)
	suite.check(air==0 and absf(travel-2.)<.005,"supported third-person 0.80 m/s walk "+name)
	if not control:
		suite.check(absf(eye-1.)<.012 and peak<.055,"continuous crouch height change")
		suite.check(clearance>=0. and rad_to_deg(bends)<121.,"knee stays below hip")
		suite.check(ground>=230 and slip<.001 and step_count in [5,6],"short steps with a planted foot")
		suite.check(lateral.y-lateral.x>.04 and turning.y-turning.x>7.,"visible weight shift and torso rotation")
		if not measure:
			suite.check(elbow_gap>.12 and (not slot or shaft_gap>.094),"arm and handle clear the leading thigh")
	if not measure and not proof:
		var data:="RIFF".to_ascii_buffer()
		data.resize(8)
		data.encode_u32(4,movie.size())
		data.append_array(movie)
		media[name+".webp"]=data
		movie=suite.walk_header(MOVIE)
		index=0

# Isolate the animated links from rendering waits and the motor. Replay
# the identical 60 Hz walk on each rig after warming its drawing resources.
func pose_cost()->void:
	var r=yard.body
	var stamp:=0
	var cycles:=0
	var cpu_us:=0
	var reused:=0
	var micros:=0
	var input:=PackedFloat32Array()
	var moves:=PackedVector3Array()
	var blend:=0.
	for t in END:
		blend=move_toward(blend,1. if t>=BEGIN and t<RISE else 0.,.1/.65)
		input.append(blend)
		moves.append(Vector3.FORWARD*.8 if t>=WALK and t<STOP else Vector3.ZERO)
	yard.character.reset_pose()
	r.first_person(false)
	r.pose(DT,0.,Vector3.ZERO,true,true,0.,0.)
	var memory:=OS.get_static_memory_usage()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	const LOOPS:=12
	for batch in LOOPS:
		var before:PackedInt64Array=cost.meter.thread_work()
		stamp=Time.get_ticks_usec()
		for t in END:
			r.pose(DT,input[t],moves[t],true,true,0.,0.)
			if r.pose_reused:reused+=1
		micros+=Time.get_ticks_usec()-stamp
		var after:PackedInt64Array=cost.meter.thread_work()
		cycles+=after[0]-before[0]
		cpu_us+=after[1]-before[1]
	print("CROUCH rig ticks=",LOOPS*END," solved=",LOOPS*END-reused," cycles=",cycles," elapsed_us=",micros,
		" cpu_us=",cpu_us," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects,
		" retained=",OS.get_static_memory_usage()-memory," peak=",OS.get_static_memory_peak_usage())

# Probe the whole stance through changes of direction, releases and view cuts.
# This uses the same rig and link lengths as the rendered player.
func check_stance()->void:
	var r=yard.body
	var p:Dictionary=r.parts
	var side_gap:=INF
	var seam:=0.
	var foot_max:=0.
	var knee_max:=0.
	var elbow_gap:=INF
	var error:=0.
	var swing_jump:=0.
	var worst:=Vector3i.ZERO
	var min_above:=INF
	var cases:=0
	var last:=[Vector3.ZERO,Vector3.ZERO]
	var directions:=[Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,
		Vector3(1,0,-1).normalized(),Vector3(-1,0,1).normalized(),Vector3.RIGHT,Vector3.FORWARD,
		Vector3.LEFT,Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT]
	for raised in [false,true]:
		yard._select_sample(2 if raised else 0)
		for j in directions.size():
			yard.character.reset_pose()
			r.first_person(false)
			var dir:Vector3=directions[j]
			for t in 140:
				var active:=t>=24 and t<104
				if t==60 and j>=6:
					if j<8:dir=-dir
					else:dir=dir.rotated(Vector3.UP,PI*.5 if j<10 else -PI*.25)
				r.pose(DT,1.,dir*.8 if active else Vector3.ZERO,true,raised,0.,0.)
				if t<15:continue
				cases+=1
				r.fit_skin()
				seam=maxf(seam,maxf(cuff_drift("L"),cuff_drift("R")))
				var left:Vector3=p.BootL.position
				var right:Vector3=p.BootR.position
				if right.x-left.x<side_gap:
					side_gap=right.x-left.x
					worst=Vector3i(j,t,int(raised))
				for i in 2:
					var tag:="L" if i==0 else "R"
					var root:Vector3=p["Thigh"+tag].position
					var knee:Vector3=p["Shin"+tag].position
					var foot:Vector3=p["Boot"+tag].position
					var top:Vector3=p["UpperArm"+tag].position
					var elbow:Vector3=p["Forearm"+tag].position
					var hand:Vector3=p["Hand"+tag].position
					var pair:=Geometry3D.get_closest_points_between_segments(root,knee,elbow,hand)
					elbow_gap=minf(elbow_gap,pair[0].distance_to(pair[1]))
					min_above=minf(min_above,root.y-knee.y)
					knee_max=maxf(knee_max,(knee-root).angle_to(foot-knee))
					foot_max=maxf(foot_max,Vector2(foot.x,foot.z).length())
					if t>15:swing_jump=maxf(swing_jump,foot.distance_to(last[i]))
					last[i]=foot
					error=maxf(error,maxf(absf(root.distance_to(knee)-.45),absf(knee.distance_to(foot)-.45)))
					error=maxf(error,maxf(absf(top.distance_to(elbow)-.30),absf(elbow.distance_to(hand)-.26)))
			suite.check(r.pose_reused and absf(p.BootL.position.y-.09)<.001 and absf(p.BootR.position.y-.09)<.001,"settle at rest")
			var soles:=[p.BootL.position,p.BootR.position]
			for tick in 14:r.pose(DT,1.,Vector3.ZERO,true,not raised,0.,0.)
			suite.check(soles[0].is_equal_approx(p.BootL.position) and soles[1].is_equal_approx(p.BootR.position),"hands independent of stance")
	print("CROUCH directional ticks=",cases," length_error=",error," ankle_gap_mm=",side_gap*1000.," case=",worst,
		" elbow_mm=",elbow_gap*1000.," knee_deg=",rad_to_deg(knee_max)," radius_mm=",foot_max*1000.," foot_tick_mm=",swing_jump*1000.," hip_margin_mm=",min_above*1000.)
	print("CUFF direction_sweep=",cases," offset_mm=",seam*1000.)
	suite.check(seam<.0002,"rolled cuffs follow both arms through turns and reversals")
	suite.check(error<.0001,"arm and leg segment lengths")
	suite.check(side_gap>.14 and foot_max<.4 and swing_jump<.065,"no foot crossing or overshoot on reversal")
	suite.check(elbow_gap>.125 and min_above>=0. and rad_to_deg(knee_max)<121.,"clearance with raised and lowered arms")
	r.first_person(true)
	r.pose(DT,1.,Vector3.ZERO,true,true,0.,0.)
	suite.check(r.crouch_pose.amount==0. and p.BootL.basis==Basis.IDENTITY and p.BootR.basis==Basis.IDENTITY,"clear third-person stance")
	r.first_person(false)
	r.pose(DT,1.,Vector3.ZERO,true,true,0.,0.)
	suite.check(r.crouch_pose.amount==1. and absf(p.Head.position.y-1.)<.012,"enter third person already crouched")
	yard.character.third=false
	yard.character.reset_pose()
	await suite.check_hatchet_wrist(yard,p.HandR,yard.character.held_visual)

# Isolate the two sleeve updates from the motor and draw waits. Hold the
# elbows in a crouch and replay the recorded torso rotations on both sides.
func cuff_cost()->void:
	var r=yard.body
	var p:Dictionary=r.parts
	var chests:Array[Basis]=[]
	yard.character.reset_pose()
	r.first_person(false)
	for t in END:
		r.pose(DT,1.,Vector3.FORWARD*.8 if t>=WALK and t<STOP else Vector3.ZERO,true,true,0.,0.)
		chests.append(p.Torso.basis)
	const LOOPS:=16
	var memory:=OS.get_static_memory_usage()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	cost.start_cost()
	for batch in LOOPS:
		cost.begin_tick()
		for chest in chests:
			r._fit_arm(p.UpperArmL,p.ForearmL,p.HandL,Vector3.LEFT,chest)
			r._fit_arm(p.UpperArmR,p.ForearmR,p.HandR,Vector3.RIGHT,chest)
		cost.end_tick()
	print("CUFF updates=",2*LOOPS*END," cycles=",cost.cycles," elapsed_us=",cost.elapsed,
		" cpu_us=",cost.cpu_us," retained=",OS.get_static_memory_usage()-memory,
		" objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," peak=",OS.get_static_memory_peak_usage())

# At the turned edge (43 mm above the elbow), both materials have
# finished their bend. Compare the rendered axes, not the pose markers.
func cuff_drift(tag:String)->float:
	var limb:MeshInstance3D=yard.body.parts["UpperArm"+tag]
	var hand:MeshInstance3D=yard.body.parts["Hand"+tag]
	var edge:Vector4=limb.get_instance_shader_parameter(&"joint_end")
	var upper:Vector4=hand.get_instance_shader_parameter(&"joint_end")
	var lower:Vector4=hand.get_instance_shader_parameter(&"joint_turn")
	var sleeve:=Quaternion(edge.x,edge.y,edge.z,edge.w)*Vector3.UP
	var arm:=Quaternion(upper.x,upper.y,upper.z,upper.w)*Vector3.UP
	var fore:=Quaternion(lower.x,lower.y,lower.z,lower.w)*Vector3.UP
	return (limb.transform*(sleeve*.257)).distance_to(hand.transform*(-.26*fore-.043*arm))

# Project actual skin and rolled plaid vertices onto the cuff plane.
# Negative clearance means the arm protrudes beyond the outer cloth.
func cuff_clearance(tag:String)->float:
	var sleeve:MeshInstance3D=yard.body.parts["UpperArm"+tag]
	var hand:MeshInstance3D=yard.body.parts["Hand"+tag]
	var edge:Vector4=sleeve.get_instance_shader_parameter(&"joint_end")
	var upper:Vector4=hand.get_instance_shader_parameter(&"joint_end")
	var lower:Vector4=hand.get_instance_shader_parameter(&"joint_turn")
	var cloth:=sleeve.transform*Transform3D(Basis(Quaternion(edge.x,edge.y,edge.z,edge.w)),Vector3.ZERO)
	var fore:=Quaternion(lower.x,lower.y,lower.z,lower.w)*Vector3.UP
	var skin:=cloth.affine_inverse()*hand.transform*Transform3D(Basis(Quaternion(upper.x,upper.y,upper.z,upper.w)),-.26*fore)
	var opening:=PackedVector2Array()
	var ring:=PackedVector2Array()
	var cloth_vertices:PackedVector3Array=sleeve.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var skin_vertices:PackedVector3Array=hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for v in cloth_vertices:
		if v.y>.246:opening.append(Vector2(v.x,v.z))
	for v in skin_vertices:
		if absf(v.y+.303)<.001:
			var at:=skin*(v+Vector3.UP*.26)
			ring.append(Vector2(at.x,at.z))
	suite.check(opening.size()>=24 and ring.size()>=24,"rolled cloth and arm edge loops present "+tag)
	var margin:=INF
	for i in 48:
		var axis:=Vector2.from_angle(i*TAU/48.)
		var fabric:=-INF
		var muscle:=-INF
		for point in opening:fabric=maxf(fabric,axis.dot(point))
		for point in ring:muscle=maxf(muscle,axis.dot(point))
		margin=minf(margin,fabric-muscle)
	return margin

func cuff_review(receipt:String)->void:
	const SIZE:=Vector2i(394,336)
	const TICKS:=[48,93,119]
	var sheet:=Image.create_empty(3*SIZE.x,2*SIZE.y,false,Image.FORMAT_RGBA8)
	var v:=SubViewport.new()
	v.size=SIZE
	v.world_3d=stage.find_world_3d()
	v.msaa_3d=Viewport.MSAA_4X
	v.render_target_update_mode=SubViewport.UPDATE_DISABLED
	suite.root.add_child(v)
	var camera:=Camera3D.new()
	camera.fov=30.
	v.add_child(camera)
	camera.make_current()
	var peak:=0.
	var clearance:=INF
	var midpoint:=0.
	for slot in [0,2]:
		await suite.physics_frame
		yard.warp(2)
		yard.character.look_yaw=0.
		yard.character.look_pitch=0.
		yard.player.reset_at(Vector3(9,0,8),0.)
		yard.character.reset_pose()
		yard._select_sample(slot)
		var drift:=Vector2.ZERO
		for t in range(-10,END):
			await suite.physics_frame
			yard.advance(DT,Vector3.FORWARD if t>=WALK and t<STOP else Vector3.ZERO,false,false,t>=BEGIN and t<RISE)
			if not yard.body.pose_reused:
				yard.presentation.show_frame(.5,yard.character.look_yaw,yard.character.look_pitch,yard.view)
				midpoint=maxf(midpoint,maxf(cuff_drift("L"),cuff_drift("R")))
			yard.character.present(1.,DT)
			if t<0:continue
			drift.x=maxf(drift.x,cuff_drift("L"))
			drift.y=maxf(drift.y,cuff_drift("R"))
			if t not in TICKS:continue
			var col:=TICKS.find(t)
			var tag:="L" if col==1 else "R"
			var centre:Vector3=yard.body.parts["Forearm"+tag].global_position+Vector3(0,.045,-.045)
			var offset:Vector3=[Vector3(.66,.09,.38),Vector3(-.72,.12,.19),Vector3(.70,-.06,-.29)][col]
			camera.look_at_from_position(centre+offset,centre)
			v.render_target_update_mode=SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var shot:=v.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(shot,Rect2i(Vector2i.ZERO,SIZE),Vector2i(col*SIZE.x,(0 if slot==0 else SIZE.y)))
			var gap:=minf(cuff_clearance("L"),cuff_clearance("R"))
			clearance=minf(clearance,gap)
			print("CUFF slot=",slot," tick=",t," margin_mm=",gap*1000.," drift_mm=",Vector2(cuff_drift("L"),cuff_drift("R"))*1000.)
		peak=maxf(peak,maxf(drift.x,drift.y))
		print("CUFF slot=",slot," max_drift_mm=",drift*1000.)
	v.free()
	media["cuffs.webp"]=sheet.save_webp_to_buffer(true,.93)
	write_media(receipt,256*1024)
	print("CUFF midframe_mm=",midpoint*1000.)
	suite.check(midpoint<.006,"interpolated cuff stays within the rolled edge")
	suite.check(peak<.0002,"cuff axis follows the forearm throughout the step")
	suite.check(clearance>=0.,"the rolled edge covers the proximal arm")

func save(receipt:String)->void:
	media["poses.webp"]=poses.save_webp_to_buffer(true,.92)
	media["sequence.webp"]=phases.save_webp_to_buffer(true,.86)
	media["chase.webp"]=chase.save_webp_to_buffer(true,.90)
	write_media(receipt,(2 if proof else 8)*1024*1024)

func write_media(receipt:String,limit_bytes:int)->void:
	var total:=8192
	for file in media:total+=media[file].size()
	print("CROUCH bytes=",total)
	var limit:=maxi(1,limit_bytes>>20)
	if total>limit_bytes:
		suite.check(false,"bounded crouch study")
		return
	var folder:="res://.build/survivor-gait/".path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		suite.check(false,"unique crouch review directory")
		return
	var files:={}
	for file in media:suite.arm_save(folder,file,media[file],limit,files)
	var record:={"files":files,"ticks":END,"physics_hz":60,"display_hz":30,"angles":ANGLES,
		"control":control,"motion_ticks":[BEGIN,WALK,STOP,RISE],"walk_m_s":.80,"eye_m":1.65,
		"source":FileAccess.get_sha256(get_script().resource_path),"model":FileAccess.get_sha256(yard.body.STUDY)}
	if media.has("cuffs.webp"):
		record.erase("angles")
		record["cuff_ticks"]=[48,93,119]
	for path in ["mannequin.gd","player_view.gd","anatomy/crouch.gd"]:
		if FileAccess.file_exists(LAB+path):record[path]=FileAccess.get_sha256(LAB+path)
	suite.arm_save(folder,"review.json",JSON.stringify(record,"  ").to_utf8_buffer(),1,{})
