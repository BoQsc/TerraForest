# SPDX-License-Identifier: 0BSD
# Pose curves and key times CC0-1.0. No gameplay or animation-player state.
extends RefCounted

const Surface=preload("fit_surface.gd")
const Profiles=preload("weapon_poses.gd")
const Rig=preload("weapon_hand.gd")
const Controls=preload("res://authoring/hand_rig/hand_controls.gd")
const Studio=preload("res://authoring/survivor_controls/motion.gd")
const RATE:=24
const FRAMES:=132
const REACH:=20
const DRAW:=10
const HOLD:=6

var mount:=Node3D.new()
var rifle:bool
var support:Rig
var primary:Rig
var primary_rest:Transform3D
var primary_mesh:Mesh
var receiver:Node3D
var receiver_rest:Transform3D
var rest:Transform3D
var landing:Transform3D
var profile:Array
var pickup:Array
var magazine:Node3D
var socket:Transform3D
var start_arm:Vector3
var start_roll:float
var fixed:=Surface.new()
var load_part:=Surface.new()
var other:=Surface.new()
var right_points:PackedVector3Array
var keys:={}
var failures:=0
var builds:=0
var tick:=0
var peak_wrist_squared:=0.
var peak_wrist_step:=0
var peak_wrist_angles:=Vector3.ZERO

static func wrist_load_squared(w:Vector3)->float:
	return Studio.wrist_load(w.x,w.y,w.z).length_squared()

static func eye(r:bool)->Transform3D:
	var pos:=Vector3(-.108,.222,.37) if r else Vector3(-.104,.123,.43)
	var focus:=Vector3(.014,-.121,-.568) if r else Vector3(-.09335,.04165,-.18)
	return Transform3D(Basis.IDENTITY,pos).looking_at(focus)

static func fov(r:bool)->float:
	return 42.14 if r else 40.

static func hand_frame(record:Array,left:bool)->Transform3D:
	var t:Vector3=record[2]*PI/180.
	var b:=Basis(Vector3.BACK,t.z)*Basis(Vector3.UP,t.y)*Basis(Vector3.RIGHT,t.x)*Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)
	var origin:Vector3=record[1]*.001-b*Vector3(0,.060,-.013)
	if left:
		b=Basis.FLIP_X*b*Basis.FLIP_X
		origin.x=-origin.x
	return Transform3D(b,origin)

func bind(model:Node3D,id:String,hands:Array,samples:Array,arm:Vector3)->void:
	rifle=id!="voran"
	support=hands[0]
	primary=hands[1]
	right_points=samples[1]
	start_arm=arm
	start_roll=support.thumb_roll
	peak_wrist_angles=support.wrist_degrees
	peak_wrist_squared=wrist_load_squared(peak_wrist_angles)
	model.get_parent().add_child(mount)
	for item:Node3D in [model,support,primary]:item.reparent(mount)
	primary_rest=primary.transform
	primary_mesh=primary.skin.mesh
	receiver=model
	receiver_rest=model.transform
	rest=support.transform
	profile=Profiles.TABLE[id][0]
	pickup=Profiles.MAG_GRIP if rifle else Profiles.BASE_PAD
	landing=hand_frame(pickup,true)
	magazine=model.find_child("Magazine",true,false)
	socket=magazine.global_transform
	for node:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not node.mesh or not node.is_visible_in_tree() or absf(node.global_basis.determinant())<.01:continue
		var part:=load_part if node==magazine or magazine.is_ancestor_of(node) else fixed
		part.add_faces(Surface.MM*node.global_transform*node.mesh.get_faces(),str(node.name))
	var faces:=PackedVector3Array()
	for i in primary.guard.index:faces.append(right_points[i])
	other.add_faces(faces,"primary")
	keys[0]=[support.skin.mesh,support.transform,samples[0]]

func verify(message:String)->void:
	if message.is_empty():return
	if failures<12:print("MOVE step=",tick," ",message)
	failures+=1

# Separate from the fingers and web first. Turn the palm only in free space.
# The same curve is traversed backwards after seating the magazine.
func reach(step:int)->Array:
	var peel:=smoothstep(0.,6.,step)
	var turn:=smoothstep(5.,15.,step)
	var settle:=smoothstep(14.,20.,step)
	var open:=peel-settle
	var a:Array=[]
	for i in 24:a.append(lerpf(profile[3][i],pickup[3][i],turn))
	for j in [4,8,12,16]:
		var opening:=open if rifle else peel*(1.-turn)
		a[j]-=(9. if rifle else 12.)*opening
		a[j+1]-=minf(a[j+1],13. if rifle else 20.)*opening
		a[j+2]*=1.-.28*opening
	if rifle:a[20]+=lerpf(12.,5.,turn)*open+4.*smoothstep(0.,2.,step)*(1.-turn)
	verify(Controls.reject(a))
	support.pickup_blend=turn
	support.thumb_roll=start_roll*(1.-turn)
	var candidate:=support.build(a)
	verify(support.guard.reject(candidate,false))
	support.accept(candidate)
	builds+=1
	var offset:=Vector3(0,-.102,0) if rifle else Vector3(-.034,-.025,-.054)
	var lift:=Vector3(0,-.09,0) if rifle else Vector3(0,-.063,0)
	var path:=rest.interpolate_with(landing,turn)
	path.origin+=offset.lerp(lift,turn)*open
	path.origin.y-=(.095 if rifle else .055)*sin(turn*PI)
	support.transform=path
	# Swing the elbow outward while the palm turns. Keeping the original
	# elbow line through pickup overloaded the combined wrist envelope.
	var arm:=start_arm.lerp(Vector3(-.205,-.058,.110).normalized(),turn)
	arm.y+=.9*turn*(1.-turn)
	var p:=support.wrist_arc(candidate,arm)
	var load_squared:=wrist_load_squared(support.wrist_degrees)
	if load_squared>peak_wrist_squared:
		peak_wrist_squared=load_squared
		peak_wrist_step=step
		peak_wrist_angles=support.wrist_degrees
	if not is_finite(load_squared) or load_squared>1.00001:verify("combined wrist limit at "+str(support.wrist_degrees))
	verify(support.wrist_check(p))
	return [support.skin.mesh,path,Surface.MM*path*p]

func pose(frame:int)->void:
	var t:=clampi(frame-46,0,2*(REACH+DRAW)+HOLD)
	tick=mini(mini(t,2*(REACH+DRAW)+HOLD-t),REACH+DRAW)
	# The primary contact samples stay valid for the entire transfer only
	# while the hand and receiver move together. The magazine is separate.
	if primary.skin.mesh!=primary_mesh or primary.transform!=primary_rest or receiver.transform!=receiver_rest:
		verify("primary grip changed relative to receiver")
	var amount:=smoothstep(REACH,REACH+DRAW,tick)
	var shift:=(Vector3(0,-.128,-.022) if rifle else Vector3(0,-.057,.012))*amount
	magazine.global_transform=mount.global_transform*socket.translated(shift)
	var key:=mini(tick,REACH)
	var fresh:=not keys.has(tick)
	if not keys.has(key):keys[key]=reach(key)
	var data:Array=keys[key]
	support.skin.mesh=data[0]
	support.transform=data[1].translated(shift)
	if not fresh:return
	# All other changes are common rigid transforms. Compare each unique
	# relative pose once, including every moving frame of the magazine.
	keys[tick]=data
	var points:PackedVector3Array=data[2]
	var delta:=Transform3D(Basis.IDENTITY,shift*1000.)
	if tick<=REACH:verify(load_part.intersection(points,support))
	if tick==REACH:
		var result:=load_part.inspect(points,support,"pickup")
		if result.gaps[0]>3.:verify("missing palm landing")
		if rifle:
			for g in result.gaps:
				if g>3.:verify("missing wrap")
	if tick>REACH:
		verify(load_part.intersection(delta.inverse()*right_points,primary))
		points=delta*points
	verify(fixed.intersection(points,support))
	verify(other.intersection(points,support))

# Scrub from the exact authored eye pose through the sight picture and
# a side inspection of the handoff. The final key is the same as the first.
func view(camera:Camera3D,frame:int)->void:
	var aim:=smoothstep(9.,23.,frame)-smoothstep(33.,45.,frame)
	var side:=smoothstep(40.,61.,frame)-smoothstep(99.,120.,frame)
	var sight:=Vector3(0,.165,.425) if rifle else Vector3(0,.055,.49)
	var angle:=Vector3(-.555,-.042,.265) if rifle else Vector3(-.29,-.042,.275)
	var focus:=Vector3(0,-.111,-.032) if rifle else Vector3(0,-.06,.008)
	var normal:=eye(rifle)
	var aimed:=Transform3D(Basis.IDENTITY,sight).looking_at(Vector3(0,sight.y-.016,-.6))
	var side_eye:=Transform3D(Basis.IDENTITY,angle).looking_at(focus)
	# Raise the entire fitted assembly around the player's fixed eye.
	# Keep the separate inspection camera free to orbit the magazine.
	var raised:=normal.interpolate_with(aimed,aim)
	mount.transform=normal*raised.affine_inverse() if aim>0. else Transform3D.IDENTITY
	camera.transform=normal.interpolate_with(side_eye,side)
	camera.fov=lerpf(fov(rifle),46. if rifle else 37.,side)-aim*3.
