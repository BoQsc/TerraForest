# SPDX-License-Identifier: 0BSD
# TerraForest original reload keys CC0-1.0.
extends RefCounted

const Writer=preload("korven_bake.gd")
const HOME:="res://authoring/ranged_weapons/"
const LENGTH:=240
const FPS:=60.
const START:=.5
var rifle:bool
var stage:Node3D
var base:Node3D
var cam:Camera3D
var left:Node3D
var right:Node3D
var ls:Skeleton3D
var rs:Skeleton3D
var old:Node3D
var fresh:Node3D
var socket:Transform3D
var bind:Transform3D
var lens:float
var title:String
var player:AnimationPlayer

static func ramp(a:float,b:float,n:float)->float:
	var x:=clampf((n-a)/(b-a),0.,1.)
	return x*x*x*(10.+x*(6.*x-15.))

static func turn(degrees:Vector3)->Basis:
	return Basis.from_euler(degrees*PI/180.)

func build(source:Node3D,automatic:bool,muted:bool=false)->bool:
	rifle=automatic
	stage=source
	var model:="KORVEN" if rifle else "VORAN"
	title=model+"_Reload"
	base=stage.get_node(model+"_Assembly")
	cam=stage.get_node("FirstPerson")
	lens=cam.fov
	left=base.get_node("Support")
	right=base.get_node("Primary")
	ls=left.get_node("SupportRig")
	rs=right.get_node("PrimaryRig")
	bind=left.transform
	old=base.find_child("Magazine",true,false)
	if not old or not old.visible:return false
	socket=base.global_transform.affine_inverse()*old.global_transform
	fresh=old.duplicate()
	fresh.name="FreshMagazine"
	old.get_parent().add_child(fresh)
	player=stage.get_node("AnimationPlayer")
	var writer:=Writer.new()
	writer.stage.free()
	writer.stage=stage
	writer.sound.name="MagazineSounds"
	stage.add_child(writer.sound)
	writer.sound.volume_db=linear_to_db(.76)
	var cue:=AudioStreamWAV.load_from_file(HOME+"audio/"+("load_rifle.wav" if rifle else "load_pistol.wav"))
	if not cue or cue.mix_rate!=48000 or not cue.stereo:return false
	var animation:Animation=writer.animation
	animation.resource_name=title
	animation.length=LENGTH/FPS
	animation.step=1./FPS
	animation.loop_mode=Animation.LOOP_LINEAR
	if not muted:
		var audio:=animation.add_track(Animation.TYPE_AUDIO)
		animation.track_set_path(audio,stage.get_path_to(writer.sound))
		animation.audio_track_set_use_blend(audio,false)
		animation.audio_track_insert_key(audio,START,cue)
	for n in LENGTH+1:
		pose(n)
		var t:=n/FPS
		writer.transform_keys(base,t)
		writer.transform_keys(left,t)
		writer.channel(cam,"fov",t,cam.fov)
		for node in [old,fresh]:
			writer.transform_keys(node,t)
			writer.channel(node,"visible",t,node.visible)
		writer.key(rs,rs.get_bone_name(1),Animation.TYPE_ROTATION_3D,t,rs.get_bone_pose_rotation(1))
		for i in range(1,17):
			writer.key(ls,ls.get_bone_name(i),Animation.TYPE_ROTATION_3D,t,ls.get_bone_pose_rotation(i))
	pose(0)
	writer.player.free()
	var lib:=AnimationLibrary.new()
	if lib.add_animation(title,animation)!=OK:return false
	if player.add_animation_library("Handling",lib)!=OK:return false
	title="Handling/"+title
	player.play(title)
	player.seek(0.,true)
	print("RELOAD ",title," tracks=",animation.get_track_count()," socket=",socket.origin)
	return true

func gun(n:float)->float:
	var lift:=ramp(19.,69.,n)*(1.-ramp(166.,222.,n))
	var aim:=ramp(21.,77.,n)*(1.-ramp(161.,220.,n))
	var settle:=ramp(79.,108.,n)*(1.-ramp(134.,159.,n))
	var release:=ramp(46.,52.,n)*(1.-ramp(52.,65.,n))
	var impact:=ramp(128.,133.,n)*(1.-ramp(133.,146.,n))
	var lock:=ramp(150.,154.,n)*(1.-ramp(154.,166.,n))
	var breath:=ramp(0.,15.,n)*(1.-ramp(222.,240.,n))*sin(TAU*n/183.)
	var centre:=Vector3(0.,-.035 if rifle else -.024,0.)
	var hold:=Vector3(-.011,.014,-.492) if rifle else Vector3(.002,.022,-.308)
	var angle:=Vector3(11.,19.,-39.) if rifle else Vector3(12.,38.,-42.)
	var bias:=Vector3(1.7*impact-2.8*release+.3*breath,1.9*settle-1.35*lock,2.2*impact-4.*release+3.1*settle)
	var orient:=Basis.IDENTITY.slerp(cam.basis*turn(angle),aim)*turn(bias)
	var path:=Vector3(.020*sin(PI*lift)-.012*settle,.014*impact-.008*release+.002*breath,-.018*sin(PI*lift)+.012*lock)
	var target:=centre.lerp(cam.transform*hold,lift)+cam.basis*path
	base.transform=Transform3D(orient,target-orient*centre)
	cam.fov=lerpf(lens,43. if rifle else 40.,lift)
	if n<=0. or n>=LENGTH:base.transform=Transform3D.IDENTITY
	bone(rs,right.basis,1,(Vector3(6.,-4.,4.) if rifle else Vector3(8.,4.,14.))*lift)
	return lift

func bone(sk:Skeleton3D,wrist:Basis,i:int,angle:Vector3)->void:
	var rotation:=wrist.inverse()*turn(angle)*wrist
	sk.set_bone_pose_rotation(i,rotation.orthonormalized().get_rotation_quaternion())

func pose(n:int)->void:
	var lift:=gun(n)
	# Fall clear on the original feed axis before tumbling in world space.
	var axis:=Vector3(0.,-1.,-.172 if rifle else .217)
	var dt:=maxf(0.,(n-51.)/FPS)
	var distance:=.16*dt+4.905*dt*dt
	var clear:=maxf(distance-(.089 if rifle else .066),0.)
	var fall:=axis*(distance-clear)+base.basis.inverse()*cam.basis*Vector3(.23,-1.,-.09)*clear
	var spin:=turn(Vector3(-64.,92.,-130.)*clear)
	old.visible=n<80 or n==LENGTH
	var spent:=Transform3D(spin*socket.basis,socket.origin+fall)
	old.global_transform=base.global_transform*(spent if n<80 else socket)
	fresh.visible=n>=86 and n<LENGTH
	# Hand and replacement travel in a single frame up to the seating tap.
	var approach:=ramp(85.,119.,n)
	var lock:=ramp(117.,133.,n)
	var draw:=.091 if rifle else .072
	var off:=Vector3(-.13,-.39,.075) if rifle else Vector3(-.077,-.28,.071)
	var shift:=off.lerp(axis*draw,approach)-axis*draw*lock
	var lead:=turn((Vector3(11.,-22.,16.) if rifle else Vector3(-14.,13.,17.))*(1.-approach))
	var carry:=Transform3D(lead,socket.origin+shift-lead*socket.origin)
	fresh.global_transform=base.global_transform*carry*socket
	var seat:=Transform3D(turn(Vector3(21.,3.,0.) if rifle else Vector3(-11.4,-26.9,59.8))*bind.basis,
			Vector3(-.0596,-.1752,.0235) if rifle else Vector3(-.004,-.1108,.0585))
	var pickup:=carry*seat
	var let_go:=ramp(30.,46.,n)*(1.-ramp(191.,204.,n))
	var out:=ramp(38.,55.,n)*(1.-ramp(174.,194.,n))
	var depart:=ramp(51.,85.,n)
	var back:=ramp(152.,178.,n)
	var loose:=bind.translated((Vector3(0.,-.119,0.) if rifle else Vector3(-.042,-.030,-.070))*out)
	var retreat:=seat.translated((Vector3(-.018,-.133,-.025) if rifle else Vector3(-.022,-.076,.005))*ramp(146.,164.,n))
	if n<86:
		left.transform=loose.interpolate_with(pickup,depart)
		left.position+=Vector3(-.084,-.070,-.038)*sin(depart*PI)
	elif n<140:left.transform=pickup
	else:
		left.transform=retreat.interpolate_with(loose,back)
		left.position+=Vector3(-.044,-.052,-.026)*sin(back*PI)
	if n<=30 or n>=204:left.transform=bind
	var hold:=ramp(61.,84.,n)*(1.-ramp(138.,151.,n))
	var open:=let_go*(1.-hold)
	var arm:=Vector3(14.,-6.,26.) if rifle else Vector3(12.,3.,24.)
	bone(ls,bind.basis,1,arm*lift)
	for d in 5:
		var id:=2+3*d
		var bend:=Vector3(0.,0.,-5.*open) if rifle else Vector3(0.,10.*open*out,0.)
		var mid:=Vector3(0.,0.,7.*hold) if rifle else Vector3(0.,7.*open*out,0.)
		if d==4:
			bend=Vector3(0.,0.,6.5*open-6.*hold if rifle else 6.*open*out-8.*hold)
			mid=Vector3(0.,0.,7.5*open-8.*hold if rifle else -14.*hold)
			bone(ls,bind.basis,id+2,Vector3(0.,0.,0. if rifle else -4.*hold))
		bone(ls,bind.basis,id,bend)
		bone(ls,bind.basis,id+1,mid)
