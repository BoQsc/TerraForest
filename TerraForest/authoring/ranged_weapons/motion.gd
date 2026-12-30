# SPDX-License-Identifier: 0BSD
# Camera-local positions in metres. Original grip targets and timing CC0-1.0.
extends RefCounted

const HandRig = preload("res://addons/addon_character_calibration/anatomy/survivor_hands.gd")
const Seat = preload("res://addons/addon_character_calibration/anatomy/hatchet_grip.gd")
const IndexPose=preload("res://authoring/ranged_weapons/index_pose.gd")
const SHOT := 1.5
const RELOAD := 2.25
const DURATION := 5.5
# The source cycle has four shots at 0.20 s spacing. Double the speed in
# this studio only, matching the Ranger's .10 s presentation interval.
const INTERVAL:=.1
const BURST:=4
const PISTOL_TIMES:=[.5,1.5]
const RIFLE_TIMES:=[.5,.6,.7,.8,1.5,1.6,1.7,1.8]

class Reference extends Node3D:
	var grip_skin:RefCounted
	var empty_pose:RefCounted
	var source:MeshLibrary=load("res://addons/addon_character_calibration/anatomy/survivor.res")
	func open_right_hand()->Mesh:
		return source.get_item_mesh(source.find_item_by_name("HandR"))

var reference:=Reference.new()
var rig:=HandRig.new(reference)
var right:=MeshInstance3D.new()
var left:=MeshInstance3D.new()
var rifle:bool
var holo:bool
var frame:Node3D
var housing:Node3D
var magazine:Node3D
var spare:Node3D
var anim:AnimationPlayer
var tip:Vector3
var effects:=preload("res://authoring/ranged_weapons/effects.gd").new()
var shot_age:float
var grip:Vector3
var palm:Basis
var shots:Array
var banks:={}
const Surface=preload("res://authoring/hand_rig/grasp_surface.gd")
var sampling:=false
var phases:=[-1,-1]
var cuffs:=[Quaternion.IDENTITY,Quaternion.IDENTITY]

func prepare(stage:Node3D,prop:Node3D) -> void:
	frame=prop
	right.mesh=rig.sliding_grip().right
	left.mesh=rig.sliding_grip().left
	stage.add_child(right)
	stage.add_child(left)
	effects.prepare(stage)

func equip(model:Node3D,player:AnimationPlayer,is_rifle:bool,optic:bool) -> void:
	rifle=is_rifle
	holo=optic
	anim=player
	housing=model.find_child("Housing" if rifle else "Body",true,false)
	magazine=model.find_child("Magazine",true,false)
	spare=model.find_child("SpareMagazine",true,false)
	if rifle:
		for key in ["Flash","SpentCase","SpentCaseB"]:
			model.find_child(key,true,false).hide()
	tip=Vector3(0.,.06536,-.46) if rifle else Vector3(0.,.03273,-.1432)
	grip=Vector3(.017,-.034,.178) if rifle else Vector3(.011,-.032,.003)
	palm=IndexPose.palm(rifle)
	shots=RIFLE_TIMES if rifle else PISTOL_TIMES
	if not banks.has(rifle):
		var pair:=rig.sliding_grip()
		var base:=reference.open_right_hand()
		var layout:=reference.grip_skin
		sampling=true
		var clock:=Time.get_ticks_usec()
		update(.26)
		var rear:=Surface.new()
		rear.add_model(right.global_transform,model)
		if not rifle:
			update(2.70)
			rear.add_model(right.global_transform,magazine)
			update(.26)
		right.mesh=IndexPose.build(pair.right,layout,base,rifle,false,rear)
		var support:=Surface.new()
		support.add_model(left.global_transform,model)
		# The other palm and the outside of its wrapped fingers are load
		# surfaces too. Capture the fitted right hand at the indexed pose.
		support.add_model(left.global_transform,right)
		if not rifle:
			# Include the swept volume of the trigger finger at approach
			# and press. Do not bend the support thumb into its path.
			var faces:PackedInt32Array=right.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
			var keys:=right.mesh.surface_get_blend_shape_arrays(0)
			for k in [19,23,27,55]:
				var skin:PackedVector3Array=keys[k][Mesh.ARRAY_VERTEX]
				var swept:=PackedVector3Array()
				for j in range(0,faces.size(),3):
					var i:=faces[j]
					if i>=921 and i<1162:
						swept.append(skin[i])
						swept.append(skin[faces[j+1]])
						swept.append(skin[faces[j+2]])
				support.add_triangles(left.transform.affine_inverse()*right.transform,swept)
		update(3.49)
		var load_surface:=Surface.new()
		load_surface.add_model(left.global_transform,model)
		left.mesh=IndexPose.build(pair.left,layout,base,rifle,true,support,load_surface)
		banks[rifle]=[right.mesh,left.mesh]
		sampling=false
		print("RIG bake_us=",Time.get_ticks_usec()-clock," visits=",rear.visits+support.visits+load_surface.visits)
	right.mesh=banks[rifle][0]
	left.mesh=banks[rifle][1]
	phases=[-1,-1]

func play_at(clip:String,t:float) -> void:
	if anim.current_animation!=clip:anim.play(clip)
	anim.seek(t,true)

func mechanism(t:float) -> void:
	# Return each independent track to rest, even on reverse scrubs.
	var reload_time:=t-RELOAD
	if rifle:
		var burst:=t-(.5 if t<1. else SHOT)
		play_at("ContinuousFire",0.)
		play_at("Reload",clampf(reload_time,0.,2.6))
		if burst>=0. and burst<INTERVAL*BURST:
			play_at("ContinuousFire",burst*2.)
	else:
		play_at("Magazine",clampf(reload_time-.32,0.,1.32))
		play_at("Trigger",clampf((shot_age+.09)*1.8,0.,.6))
		play_at("Slide",clampf(shot_age*2.9,0.,.5))

func age_at(t:float) -> float:
	var u:=t-(.5 if t<1. else SHOT)
	if rifle:u-=clampi(floori((u+.000001)/INTERVAL),0,BURST-1)*INTERVAL
	return 0. if absf(u)<.000001 else u

func pose(t:float) -> Transform3D:
	var age:=age_at(t)
	var ready:=Vector3(.149,-.199,-.419) if rifle else Vector3(.127,-.093,-.398)
	var sight:=.16125 if holo else (.139 if rifle else .049)
	var aim:=Vector3(0.,-sight,-.399 if rifle else -.502)
	var rest:=Vector3(-.039,.225,-.033) if rifle else Vector3(-.07,.31,-.133)
	var weight:=smoothstep(.93,1.32,t)*(1.-smoothstep(2.01,2.36,t))
	var position:=ready.lerp(aim,weight)
	var angles:=rest.lerp(Vector3.ZERO,weight)
	var lift:=smoothstep(0.,.32,t)
	position+=Vector3(.055,-.28,.074)*(1.-lift)
	angles.x-=.4*(1.-lift)
	var u:=t-RELOAD
	var end:=2.6 if rifle else 1.95
	var turn:=smoothstep(0.,.38,u)*(1.-smoothstep(end-.44,end,u))
	position=position.lerp(Vector3(.087,-.085,-.456) if rifle else Vector3(.063,-.035,-.372),turn)
	angles=angles.lerp(Vector3(.123,.405,.48) if rifle else Vector3(.21,.6,.54),turn)
	var rise:=smoothstep(0.,.048,age)*(1.-smoothstep(.048,.24,age))
	if rifle:
		var u_shot:=t-(.5 if t<1. else SHOT)
		var lift_shot:=smoothstep(0.,.32,u_shot)*(1.-smoothstep(.345,.5,u_shot))
		rise=smoothstep(0.,.024,age)*(1.-smoothstep(.024,.10,age))
		angles.x+=lift_shot*.019
		angles.y+=lift_shot*.005
	var settle:=smoothstep(.14,.26,age)*(1.-smoothstep(.26,.39,age))
	var recoil:=rise-.11*settle
	angles.x+=recoil*(.022 if rifle else .16)
	angles.z-=.028*rise
	position.z+=rise*(.009 if rifle else .036)
	position.y+=rise*.009+(1.-weight)*.002*sin(1.7*t)
	var basis:=Basis.from_euler(angles)
	# Rotate around the grip instead of the model's export origin.
	return Transform3D(basis,position+grip-basis*grip)

func wrist(hand:MeshInstance3D,contact:Vector3,axes:Basis,flex:float,other:float) -> void:
	var side:=1. if hand==right else -1.
	var flip:=Basis.IDENTITY if side>0. else Basis.FLIP_X
	var basis:=axes*flip*Seat.seat().transposed()*flip
	hand.transform=Transform3D(basis,contact-basis*flip*Seat.SOCKET)
	if sampling:return
	var slot:=1 if side>0. else 0
	phases[slot]=IndexPose.Limits.set_phase(hand,flex+other*2.,phases[slot])
	# Point the shared sleeve towards the elbow, independently of wrist roll.
	var elbow:=Vector3(.29*side,-.344,.021)
	if rifle and side>0.:elbow.y-=.20*smoothstep(.35,.52,-frame.position.y)
	var local:=basis.transposed()*(hand.position-elbow).normalized()
	var rotate:=Quaternion(Vector3.UP,local)
	cuffs[1 if hand==right else 0]=rotate
	hand.set_instance_shader_parameter("joint_turn",Vector4(rotate.x,rotate.y,rotate.z,rotate.w))
	hand.set_instance_shader_parameter("joint_end",Vector4(rotate.x,rotate.y,rotate.z,rotate.w))

func update(t:float) -> void:
	shot_age=age_at(t)
	frame.transform=pose(t)
	mechanism(t)
	# Follow the animated housing once. +X in KORVEN becomes Godot -Z.
	var body:=frame.transform
	if rifle:
		var bind:=Transform3D(Basis(Vector3.UP,PI/2.),Vector3(0.,.0645,.03698))
		body=housing.global_transform*bind.affine_inverse()
	var cycle:=t-(.5 if t<1. else SHOT)
	var last:=.30 if rifle else 0.
	var contact:=smoothstep(-.19,-.032,cycle)*(1.-smoothstep(last+.11,last+.195,cycle))
	var press:=smoothstep(-.045,.009,cycle)*(1.-smoothstep(last+.017,last+.11,cycle))
	wrist(right,body*grip,body.basis*palm,contact*(1.-press),contact*press)
	support_hand(t-RELOAD,body)
	if sampling:return
	effects.update(shot_age,body,tip,rifle,t>1.)
	for i in shots.size():
		var age:=t-float(shots[i])
		if age>=0. and age<.49:effects.trail(i%BURST,age,pose(shots[i]),tip,rifle,i)

func support_hand(u:float,body:Transform3D) -> void:
	var seat:=Vector3(.003,.017,-.136) if rifle else Vector3(-.030,-.054,-.014)
	var start:=Transform3D(body.basis*IndexPose.brace(rifle),body*seat)
	var leave:=smoothstep(.02,.53 if rifle else .36,u)
	var return_to_hold:=smoothstep(1.88 if rifle else 1.59,2.49 if rifle else 2.01,u)
	var travel:=leave*(1.-return_to_hold)
	var turn:=IndexPose.feed(rifle)
	var end:Transform3D
	var grab:float
	if rifle:
		var fetch:=Transform3D(body.basis*turn,body*Vector3(-.168,-.266,.021))
		var mag_frame:=spare.global_transform
		# The spare passes to an identical seated mesh near the end. Never
		# derive the hand frame from the tiny hidden proxy.
		if u>=2.31:mag_frame=magazine.global_transform
		var carry:=fetch
		if u>=.83:
			var axes:=mag_frame.basis.orthonormalized()*Basis(Vector3.UP,-PI/2.)
			carry=Transform3D(axes*turn,mag_frame.origin+axes*Vector3(-.029,-.052,-.041))
		# Close from in front of the floor plate, with the wrist already
		# aligned to the tilted magazine when the pads make contact.
		var reach:=smoothstep(.83,1.08,u)
		end=fetch.interpolate_with(carry,reach)
		end.origin+=carry.basis*turn.transposed()*Vector3(-.044+.084*reach,0.,-.157)*sin(PI*reach)
		grab=smoothstep(.865,1.055,u)*(1.-smoothstep(1.905,2.09,u))
	else:
		end=Transform3D(body.basis*turn,magazine.global_position+body.basis*Vector3(.002,-.091,.020))
		var lower:=1.-smoothstep(.45,.64,u)+smoothstep(1.37,1.58,u)
		end.origin+=body.basis*Vector3(0.,-.017,0.)*lower
		grab=smoothstep(.14,.43,u)*(1.-smoothstep(1.35,1.65,u))
	var hand:=start.interpolate_with(end,travel)
	var sweep:=sin(PI*travel)
	hand.origin+=body.basis*Vector3(-.145 if rifle else -.054,-.069,.016)*sweep
	# Ease the thumb clear of the mag well before extending the fingers.
	if rifle:
		# The fingers wrap the far face. Move below it before drawing
		# the hand back across the bore.
		var drop:=smoothstep(.0,.111,u)*(1.-smoothstep(.13,.30,u))
		hand.origin+=body.basis*Vector3(.013,-.072,-.033)*drop
		var peel:=smoothstep(1.85,1.98,u)*(1.-smoothstep(1.98,2.18,u))
		hand.origin+=body.basis*Vector3(-.015,-.006,-.045)*peel
		var land:=smoothstep(2.26,2.41,u)*(1.-smoothstep(2.41,2.56,u))
		hand.origin+=body.basis*Vector3(-.004,-.072,-.033)*land
	if not rifle:
		# Release along the outside of the wrapped fingers. The joint
		# sweep starts after the support palm has left the firing thumb.
		var escape:=smoothstep(.0,.09,u)*(1.-smoothstep(.10,.24,u))
		var reseat:=smoothstep(1.70,1.87,u)*(1.-smoothstep(1.87,2.01,u))
		hand.origin+=body.basis*Vector3(-.029,0.,-.065)*(escape+reseat)
	var open:=smoothstep(.036,.202,u)*(1.-smoothstep(2.25 if rifle else 1.67,2.535 if rifle else 1.90,u))
	wrist(left,hand.origin,hand.basis,open*(1.-grab),grab)
