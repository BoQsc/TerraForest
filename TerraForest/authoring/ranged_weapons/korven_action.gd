# SPDX-License-Identifier: 0BSD
# KORVEN K20 performance keys CC0-1.0. Absolute time drives every
# channel, so scrubbing, dropped display frames and looping agree.
extends RefCounted

const RATE:=60
const LENGTH:=300
const FIRE:=132
const STEP:=6
const COUNT:=4
const SIGHT:=Vector3(0.,.16125,.04149)
const STOCK:=Vector3(0.,.041,.411)
# The source ContinuousFire bolt keys occur every 1/30 s. Play the four
# cycles at twice the source speed, matching the existing study cue.
const SLIDE_MM:=[0.,20.21,43.43,41.28,16.77,1.72,0.]
const DRIFT:=[-.13,.27,.11,-.19]
const KICK:=[1.,.91,1.12,.96]

var ready:Transform3D
var aimed:Transform3D
var start_fov:float
var sight:Vector3
var plain:=false
var base:Node3D
var trigger:Node3D
var slide:Node3D
var trigger_rest:Transform3D
var slide_rest:Transform3D
var nozzle:Vector3
var effects:=preload("effects.gd").new()
var events:Array[Transform3D]=[]
var camera:Camera3D
var support
var primary
var aim:=0.
var squeeze:=0.
var pressure:=0.
var curl:=0.
var rack:=0.
var latest:=-1
var frames_applied:=0

static func blend_step(a:float,b:float,x:float) -> float:
	var u:=clampf((x-a)/(b-a),0.,1.)
	return u*u*u*(10.+u*(6.*u-15.))

func setup(scene,model:String,left,right) -> bool:
	support=left
	primary=right
	camera=scene.camera
	ready=camera.transform
	start_fov=camera.fov
	plain=model=="korven"
	var prop:Node3D=scene.prop
	trigger=prop.find_child("Control",true,false)
	slide=prop.find_child("Slide",true,false)
	var flash:Node3D=prop.find_child("Flash",true,false)
	if not trigger or not slide or not flash:return false
	nozzle=flash.global_position
	for id in ["Flash","SpentCase","SpentCaseB","SpareMagazine"]:
		var part:Node3D=prop.find_child(id,true,false)
		if part:part.hide()
	if not plain:
		var dot_node:MeshInstance3D=prop.find_child("HoloDot",true,false)
		if not dot_node:return false
		sight=dot_node.global_transform*dot_node.get_aabb().get_center()
		if sight.distance_to(SIGHT)>.0001:return false
		aimed=Transform3D(Basis.IDENTITY,Vector3(0.,sight.y,.410))
	else:
		sight=Vector3(0.,.14005,-.329)
		var rear:=Vector3(0.,.135,.161)
		aimed=Transform3D(Basis.IDENTITY,rear+(rear-sight)*.56).looking_at(sight)
	trigger_rest=trigger.transform
	slide_rest=slide.transform
	base=Node3D.new()
	base.name="KORVEN_Assembly"
	scene.stage.add_child(base)
	for item:Node3D in [prop,scene.hands[0],scene.hands[1]]:item.reparent(base,false)
	effects.prepare(scene.stage)
	# Use the matching textured casing from this exact Clyoan model.
	var case_source:MeshInstance3D=prop.find_child("SpentCase",true,false)
	if not case_source or not case_source.mesh:return false
	for casing in effects.cases:casing.mesh=case_source.mesh
	effects.lamp.light_specular=.22
	effects.lamp.omni_range=.64
	for k in COUNT:events.append(placement(float(FIRE+k*STEP)))
	print("TRACK sight_mm=",sight*1000.," muzzle_mm=",nozzle*1000.)
	return true

func placement(frame:float) -> Transform3D:
	# Lock the actual optical centre on the eye ray. Interpolate around the
	# sight, rather than orbiting the camera or doubling the housing kick.
	aim=blend_step(54.,104.,frame)*(1.-blend_step(200.,260.,frame))
	var brace:=blend_step(86.,115.,frame)*(1.-blend_step(166.,209.,frame))
	var u:=frame/float(LENGTH)
	var t:=frame/float(RATE)
	var envelope:=blend_step(0.,23.,frame)*(1.-blend_step(278.,300.,frame))
	var breath:=envelope*(1.-brace)*sin(TAU*u*1.7)
	var lateral:=envelope*(1.-brace)*sin(TAU*u*1.28+.58)
	var lift:=sin(PI*aim)
	var turn:=Basis.IDENTITY.slerp(ready.basis*aimed.basis.transposed(),aim)
	var drift:=Vector3(.0026*lateral+.0047*lift,.0035*breath-.003*lift,-.003*breath+.012*lift)
	var roll:=.34*lateral-2.25*lift
	var vertical:=.19*breath
	var horizontal:=.26*lateral
	var push:=0.
	pressure=0.
	latest=-1
	for k in COUNT:
		var age:=t-float(FIRE+k*STEP)/RATE
		if age<0.:continue
		latest=k
		# Fast rearward impulse, slower muzzle rise and damped recovery
		# about the stock. Residual motion accumulates between discharges.
		var fall:=1.-blend_step(.35,.68,age)
		var recoil:=(1.-exp(-135.*age))*exp(-19.*age)*fall
		var climb:=(1.-exp(-78.*age))*exp(-11.*age)*fall
		var load:=(1.-exp(-29.*age))*exp(-5.*age)*fall
		var settle:=sin(19.*age)*exp(-7.*age)*fall
		push+=(.0165*recoil+.003*settle)*KICK[k]
		vertical+=(1.37*climb+.43*load+.22*settle)*KICK[k]
		horizontal+=DRIFT[k]*(1.9*climb+.75*load)
		roll+=(.52 if k%2==0 else -.36)*climb
		pressure+=.49*recoil+.55*load
	var muscle:=blend_step(91.,126.,frame)*(1.-blend_step(161.,194.,frame))
	pressure=clampf(pressure+.18*muscle,0.,1.)
	var centre:=sight.lerp(ready*(aimed.affine_inverse()*sight),aim)+ready.basis*drift
	var seating:=Transform3D(turn,centre-turn*sight)
	var kick:=Basis.from_euler(Vector3(vertical,horizontal,roll)*PI/180.)
	var recoil_pose:=Transform3D(kick,STOCK-kick*STOCK+Vector3.BACK*push)
	if frame<=0. or frame>=LENGTH:return Transform3D.IDENTITY
	return seating*recoil_pose

func seek(frame:float) -> void:
	var pose:=placement(frame)
	base.transform=pose
	camera.fov=lerpf(start_fov,32.2,aim)
	var last:=float(FIRE+(COUNT-1)*STEP)
	squeeze=blend_step(124.,FIRE,frame)*(1.-blend_step(last+4.,last+13.,frame))
	curl=.82*blend_step(87.,123.,frame)*(1.-blend_step(last+10.,last+36.,frame))+.18*squeeze
	rack=0.
	if latest>=0:
		var f:=frame-FIRE-latest*STEP
		if f>=0. and f<STEP:
			var n:=floori(f)
			rack=lerpf(SLIDE_MM[n],SLIDE_MM[n+1],f-n)*.001
	slide.position=slide_rest.origin-Vector3.RIGHT*rack
	trigger.basis=trigger_rest.basis*Basis(Vector3.BACK,deg_to_rad(-11.6*squeeze))
	if support:
		support.apply(aim,pressure,curl)
		primary.apply(aim,pressure,curl)
	var age:=(frame-FIRE-maxi(latest,0)*STEP)/RATE
	effects.update(age,pose,nozzle,true,true)
	if effects.flash.visible:
		effects.lamp.light_energy*=.48
		effects.core.scale*=1.53
		effects.set_alpha(effects.core,.76*exp(-age*64.))
	for k in COUNT:
		var age_k:=(frame-FIRE-k*STEP)/RATE
		if age_k<0. or age_k>.5:continue
		effects.trail(k,age_k,events[k],nozzle,true,k)
		var casing:=effects.cases[k]
		if casing.visible:
			var dt:=age_k-.025
			var release:=events[k]
			var velocity:=Vector3(1.88+.11*k,1.42+.04*k,.22+.04*k)
			var pos:=release*(Vector3(.022,.086,.029)+velocity*dt)+Vector3.DOWN*(4.905*dt*dt)
			var spin:=Basis.from_euler(Vector3(21.*dt+.3*k,14.*dt-1.1,24.*dt+.11*k))
			casing.transform=Transform3D(release.basis*spin,pos)
	frames_applied+=1
