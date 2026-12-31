# SPDX-License-Identifier: 0BSD
# Original posture keys are CC0-1.0. All dimensions in the tables are cm.
extends RefCounted
const R=preload("motion.gd")
const C=preload("controller.gd")
const NAMES=["Pickaxe","Axe","Shovel","Hatchet","Hammer","Torch","Assembly","Bucket",
	"Water bottle","Apple","Bread","Tin of beans","Berry tray","Field manual","Letter","Journal"]
const ACTION=["PickWide","AxeChop","ShovelDig","Hatchet","Hammer","Torch","Assembly","Scoop",
	"Use230","Use229","Use218","Use217","Use219","Use214","Use215","Use216"]
const TITLES=[
	["Carry","Lift","Lower","Low brace"],["Ready","Draw back","Present","Low guard"],
	["Brace","Raise","Turn","Lower"],["Ready","Draw back","Extend","Crouch"],
	["Ready","Raise","Present","Low reach"],["Carry","Light high","Look left","Low search"],
	["Rest","Raise","Reach","Low work"],["Carry","Lift","Offer","Set down"],
	["Carry","Raise","Inspect","Offer"],["Hold","Lift","Inspect","Offer"],
	["Carry","Check","Pass","Lower"],["Hold","Raise","Inspect","Lower"],
	["Carry","Raise","Offer","Lower"],["Hold","Raise","Inspect","Lower"],
	["Hold","Check","Present","Lower"],["Carry","Lift","Inspect","Offer"]]
# Crouch, lean, turn, head pitch, grip midpoint, shaft direction in
# chest space. The left palm is nearer the butt on these diagonal holds.
const LONG=[
	[[6,7,0,-6,5,-11,-38,50,80,15],[0,-3,-18,12,7,23,-43,62,67,68],
	[16,19,14,-10,2,-3,-48,55,80,17],[72,28,8,-14,3,-10,-45,60,78,-10]],
	[[8,7,-9,-5,2,-6,-43,57,74,15],[3,0,-25,7,9,13,-37,74,57,58],
	[19,14,20,-8,1,1,-46,67,73,32],[86,27,10,-10,4,-8,-43,52,80,2]],
	[[7,7,-12,-4,6,-13,-39,54,78,9],[0,2,2,6,6,6,-39,66,65,56],
	[17,12,23,-8,2,-4,-44,64,69,32],[61,25,5,-13,5,-11,-42,56,78,1]]]
const SPANS=[.210,.193,.275]
# Right hand controls, plus an independent counterbalance on the left.
# Body percentages and angles, then offset from right shoulder, swivel,
# flex, deviation and axial roll. Hand shape is selected by the saved item.
const KEYS={
	"belt":[4,4,0,-4,8,-33,22,18,3,-4,7],
	"ready":[7,7,-6,-3,1,-19,35,16,5,0,10],
	"wind":[1,-3,-27,6,15,12,23,26,-9,6,25],
	"high":[2,-4,-13,14,9,26,34,11,-7,7,12],
	"drive":[16,14,14,-8,-7,-13,50,10,5,-8,16],
	"low":[72,28,8,-16,3,-24,42,18,6,-6,18],
	"tap":[64,24,-10,-14,0,-18,45,19,0,-12,7],
	"pass":[8,11,15,-8,-4,-14,46,16,2,-2,32],
	"search":[50,18,23,-11,11,-10,40,15,8,2,24],
	"show":[1,4,0,3,-5,-4,35,13,-6,9,29],
	"read":[4,8,-5,-7,-9,-13,34,18,-6,2,52],
	"think":[9,10,13,-10,-8,-16,28,25,4,-3,44],
	"palm":[5,7,0,-8,0,-22,33,16,-3,-2,53],
	"offer":[12,12,10,-12,-6,-21,44,13,1,-3,52],
	"down":[41,19,-6,-11,7,-27,33,20,5,1,34],
	"hang":[4,1,-8,-5,14,-42,19,20,0,-4,18],
	"pail":[18,10,12,-10,11,-27,38,19,-3,-5,8],
	"place":[74,26,4,-18,11,-32,34,19,3,-6,5]}
const ROUTES=[
	[],[],[],["ready","wind","drive","low"],["belt","show","drive","tap"],
	["ready","high","search","low"],["belt","ready","pass","tap"],
	["hang","ready","pail","place"],["belt","show","think","pass"],
	["palm","show","think","offer"],["palm","read","offer","down"],
	["ready","show","read","down"],["palm","think","offer","down"],
	["palm","show","read","down"],["palm","think","pass","down"],["ready","read","think","offer"]]

var player:C
var rules:R
var props:=[]
var shapes:={}
var shaft:Array
var left:Dictionary
var alignments:=0

func setup(control:C)->void:
	player=control
	rules=player.rules
	shaft=player.rig.solve_bar()
	left=player.shape(R.preset(1),0,false)
	for id in NAMES.size():
		var action:String=ACTION[id]
		var take:Dictionary=player.rig.reader.performance.takes[action]
		var shape:String=take.poses[1]
		if id<3:shape="PowerGrip"
		if not shapes.has(shape):shapes[shape]=grip(shape)
		var frame:Dictionary=player.rig.reader.pose(action,0)
		var extra:={}
		for key in take.get("children",{}):
			var raw:=player.rig.reader.bytes(take.children[key])
			if raw.decode_float(48)<.5 or key.ends_with("Morsel"):continue
			var m:=raw.slice(0,48).to_vector3_array()
			extra[key]=Transform3D(m[0],m[1],m[2],m[3])
		props.append({"name":take.prop,"shape":shape,"mount":frame.Tool,"extra":extra})

func grip(name:String)->Dictionary:
	# Use the fitted packet for each original supply. No remeshing or
	# second procedural finger curl over an already authored shape.
	var pair:=player.rig
	if name=="PowerGrip":
		var a:=R.preset(1)
		for k in range(3,24):
			a[11+k]=shaft[k]
			a[40+k]=shaft[k]
		shapes["Left"]=player.shape(a,0,true)
		return player.shape(a,1,true)
	var src:=pair.opened[1]
	var mesh:=pair.reader.hand(true,name)
	var arr:=mesh.surface_get_arrays(0)
	var pts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var marks:=PackedVector3Array([Vector3.ZERO])
	for d in 5:
		var c:=src.layout.centers(pts,d)
		for i in [0,src.layout.landmark(d,.409),src.layout.landmark(d,.704),c.size()-1]:marks.append(c[i])
	var why:=src.guard.reject({"arrays":arr,"screen":pts},false)
	print("ITEM source ",name," ",why if why else "ok")
	return {"mesh":mesh,"material":src.frozen,"points":pts,"tips":marks,"guard":src.guard,"source_note":why}

static func single(id:int,k:int)->Array:
	var key:Array=KEYS[ROUTES[id][k]]
	var a:=R.preset(1)
	a[0]=key[0]
	a[1]=key[1]
	a[2]=key[2]
	a[4]=-key[2]*.43
	a[5]=key[3]
	for i in 4:a[35+i]=key[4+i]
	for i in 3:a[40+i]=key[8+i]
	var counter:Array=[[9,-45,15,16],[4,-33,22,21],[10,-28,23,25],[8,-35,19,20]][k]
	for i in 4:a[6+i]=counter[i]
	return a

# Solve to two fixed stations on one shaft. Re-evaluate the moving
# clavicle, elbow plane and wrist-to-palm displacement at every iteration.
func station(a:Array,world:Dictionary,side:int,seat:Vector3,axis:Vector3)->String:
	var j:=R.offset(side)
	var sign_side:=1. if side else -1.
	var delta:=seat-Vector3(.208*sign_side,.115,-.04)+Vector3(.025*sign_side,-.025,.046)
	var chest:Transform3D=world.Chest
	var local:=player.rig.closed[side].guard.alignment.inverse()*Vector3(0,.05230,-.022595)
	a[j+3]=14. if side else 25.
	a[j+4]=0.
	a[j+5]=0.
	for it in 16:
		a[j]=delta.x*sign_side*100.
		a[j+1]=delta.y*100.
		a[j+2]=-delta.z*100.
		a[j+6]=0.
		a[j+7]=0.
		var arm:=rules.arm(a,world,side)
		if arm.has("error"):return arm.error
		var b:Basis=chest.basis.transposed()*arm.wrist.basis
		var deviation:=.235-asin(clampf(b.y.dot(axis),-1.,1.))
		var roll:=atan2(b.z.dot(axis),-sign_side*b.x.dot(axis))
		a[j+6]=rad_to_deg(deviation)
		a[j+7]=rad_to_deg(roll)
		var rot:=b*Basis(Vector3.UP,roll*sign_side)*Basis(Vector3.BACK,deviation*sign_side)
		var correction:Vector3=seat-(chest.affine_inverse()*arm.tip+rot*local)
		alignments+=1
		if correction.length()<.000002:return ""
		delta+=correction
	return "Cannot seat both hands"

func long_frame(id:int,k:int,u:float)->Dictionary:
	var first:Array=LONG[id][k]
	var last:Array=LONG[id][(k+1)%4]
	var v:=[]
	for i in first.size():v.append(lerpf(first[i],last[i],u))
	var a:=R.preset(1)
	a[0]=v[0]
	a[1]=v[1]
	a[2]=v[2]
	a[4]=-v[2]*.4
	a[5]=v[3]
	var w:={}
	rules.trunk(a,w)
	var mid:=Vector3(v[4],v[5],v[6])*.01
	var axis:=Vector3(v[7],v[8],v[9]).normalized()
	for side in 2:
		var centre:Vector3=mid+axis*SPANS[id]*(.5 if side else -.5)
		var error:=station(a,w,side,centre,axis)
		if error:return {"error":error}
		for i in range(3,24):a[R.offset(side)+5+i]=shaft[i]
	var f:=rules.solve(a)
	if f.has("error"):return f
	var tool_axis:Vector3=w.Chest.basis*axis
	var front:Vector3=(-w.Chest.basis.z).slide(tool_axis).normalized()
	var orientation:=Basis(front,tool_axis,front.cross(tool_axis))
	if id==2:orientation*=Basis(Vector3.UP,PI*.5)
	var scale:float=props[id].mount.basis.y.length()
	var centre_local:=Vector3(.0197 if id==2 else -.012,-.052 if id==2 else -.046,0)
	var basis:=orientation.scaled(Vector3.ONE*scale)
	f.mount=Transform3D(basis,w.Chest*mid-basis*centre_local)
	f.local_centre=centre_local
	f.axis=tool_axis
	return player.inspect(f,a,[shapes.Left,shapes.PowerGrip],true)

func sample(id:int,k:int,t:float)->Dictionary:
	if id<3:return long_frame(id,k,smoothstep(0.,1.,t))
	var a:=R.blend(single(id,k),single(id,(k+1)%4),t)
	var f:=rules.solve(a)
	if f.has("error"):return f
	f.mount=f.arms[1].wrist*props[id].mount
	return player.inspect(f,a,[left,shapes[props[id].shape]],false)

static func steps(id:int,k:int)->int:
	if id<3:return 78
	var n:=C.seconds(single(id,k),single(id,(k+1)%4))*60.
	return maxi(39,ceili(n/3.)*3)
