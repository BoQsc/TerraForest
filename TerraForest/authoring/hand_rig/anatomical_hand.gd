# SPDX-License-Identifier: 0BSD
# Original grip parameters CC0-1.0. All dimensions internal to the solve are mm.
# Fit a wrist-local, pre-shaped pair of hands to any set of target triangles.
# The same solver accepts either side. Its only inputs are skin, target and
# a mask of independently operated digits (e.g. a pointing index).
extends RefCounted

const Limits=preload("res://authoring/hand_rig/grip_limits.gd")
const Surface=preload("res://authoring/hand_rig/grasp_surface.gd")
const DEG:=PI/180.
const ROOT:=921
const SIZE:=241
const ITERATIONS:=24
const MARGIN:=.65

class Digit:
	# Two axes at the knuckle followed by two local flexion hinges.
	# The thumb has a two-axis saddle and separate MCP and IP.
	var offset:int
	var thumb:bool
	var locked:bool
	var base:=PackedVector3Array()
	var center:=PackedVector3Array()
	var skin:=PackedVector3Array()
	var frames:Array[Basis]=[]
	var lateral:Vector3
	var hinge:Vector3
	var last_axis:Vector3
	var first:int
	var last:int
	var low:Vector4
	var high:Vector4
	var rest:Vector4
	var angle:=Vector4.ZERO
	var step:=Vector4.ZERO

	func _init(p:PackedVector3Array,id:int,fixed:bool)->void:
		thumb=id==4
		offset=ROOT+SIZE*id
		locked=fixed
		base=Limits.centers(p,offset)
		for k in 16:
			base[k]*=1000.
			frames.append(Basis.IDENTITY)
		center=base.duplicate()
		for j in SIZE:skin.append(p[offset+j]*1000.-base[j/16])
		# Read the two hinge locations from the authored section tangents.
		# Aim poses may start partially curled. Keep their bend plane,
		# including opposition for the thumb, throughout flexion.
		var a:=base[0].direction_to(base[1])
		var b:=base[5].direction_to(base[6])
		var c:=base[10].direction_to(base[12])
		hinge=a.cross(b).normalized()
		if hinge.is_zero_approx():hinge=Vector3.LEFT.slide(a).normalized()
		if hinge.is_zero_approx():hinge=Vector3.UP
		lateral=hinge.cross(a).normalized()
		last_axis=b.cross(c).normalized()
		if last_axis.is_zero_approx() or last_axis.dot(hinge)<.25:last_axis=hinge
		first=pivot(1,5)
		last=pivot(6,10)
		var proximal:=atan2(-a.z,a.y)
		rest=Vector4(asin(clampf(a.x,-1.,1.)),proximal,a.angle_to(b),b.signed_angle_to(c,last_axis))
		if thumb:
			rest.x=0.
			rest.y=0.
		# These are rig limits for this mesh. Thumb opposition is relative
		# to the saddle chosen for the grasp, independent of finger curl.
		low=(Vector4(-32,-32,0,-12) if thumb else Vector4(-23,-12,0,0))*DEG
		high=(Vector4(32,32,68,72) if thumb else Vector4(23,100,111,80))*DEG
		clamp_joints()

	func pivot(start:int,end:int)->int:
		var best:=0.
		var joint:=start
		for i in range(start,end+1):
			var bend:=(base[i]-base[i-1]).angle_to(base[i+1]-base[i])
			if bend>best:
				best=bend
				joint=i
		return joint

	func clamp_joints()->void:
		if locked:
			angle=Vector4.ZERO
			return
		var q:=(rest+angle).clamp(low,high)
		if not thumb:
			# Deep flexion draws the fingers together. Limit independent
			# rotation at the fingertip when the middle joint straightens.
			var limit:=lerpf(23.,12.,smoothstep(.72,1.67,q.y))*DEG
			q.x=clampf(q.x,-limit,limit)
			q.w=minf(q.w,.81*q.z+12.*DEG)
		angle=q-rest

	func forward()->void:
		var root:=Basis(lateral,angle.x)*Basis(hinge,angle.y)
		frames[0]=Basis.IDENTITY
		for k in range(1,16):
			# Distribute a joint rotation across the skin either side of
			# its pivot while keeping every adjacent ring distance fixed.
			var p:=smoothstep(first-.8,first+.8,k-.5)
			var q:=smoothstep(last-.8,last+.8,k-.5)
			var turn:=root*Basis(hinge,p*angle.z)*Basis(last_axis,q*angle.w)
			frames[k]=turn
			center[k]=center[k-1]+turn*(base[k]-base[k-1])
		for k in range(1,15):frames[k]=frames[k].slerp(frames[k+1],.5)

	func radius(k:int,dir:Vector3)->float:
		var local:=frames[k].transposed()*dir
		var value:=0.
		for i in 16:value=maxf(value,local.dot(skin[16*k+i]))
		return value

	func derivative(k:int,n:Vector3)->Vector4:
		if locked or k==0:return Vector4.ZERO
		var arm:=(center[k]-center[0]).cross(n)
		var axes:=frames[1]*hinge
		var v:=Vector4(arm.dot(lateral),arm.dot(axes),0.,0.)
		if k>first:v.z=(center[k]-center[first]).cross(n).dot(axes)
		if k>last:v.w=(center[k]-center[last]).cross(n).dot(frames[last-1]*last_axis)
		# Less freedom sideways than in flexion. Weight distal and
		# proximal motion separately instead of pulling individual vertices.
		v.x*=.8 if thumb else .48
		return v

	func project(k:int,n:Vector3,mm:float)->void:
		var j:=derivative(k,n)
		# When a joint reaches its stop, transfer the remaining correction
		# to the other joints, instead of continuing to push on the stop.
		var q:=rest+angle
		for i in 4:
			if (q[i]>=high[i]-.0001 and j[i]*mm>0.) or (q[i]<=low[i]+.0001 and j[i]*mm<0.):j[i]=0.
		step+=j*((mm-j.dot(step))/(j.length_squared()+7.))

	func contact(surface:Surface,pull:bool)->float:
		var nearest:=INF
		var closest:=0
		var aim:=Vector3.ZERO
		var limits:Array[Vector4]=[]
		var bounds:=PackedFloat32Array()
		for k in range(1,15):
			var p:=center[k]
			var q:=surface.nearest(p,34. if k>=6 and pull else (24. if k>=5 else 14.))
			if not q.is_finite():continue
			var dir:=p.direction_to(q)
			var gap:=p.distance_to(q)-radius(k,dir)
			if k>=5 and gap<nearest:
				nearest=gap
				closest=k
				aim=dir
			if gap<3.:
				limits.append(Vector4(dir.x,dir.y,dir.z,k))
				bounds.append(gap)
		if pull and closest and nearest>MARGIN:
			project(closest,aim,minf(2.,(nearest-MARGIN)*.68))
		for i in limits.size():
			var limit:=limits[i]
			var k:=int(limit.w)
			var gap:=bounds[i]
			var dir:=Vector3(limit.x,limit.y,limit.z)
			if derivative(k,dir).dot(step)>gap-MARGIN:project(k,dir,gap-MARGIN)
		return nearest

	func advance()->void:
		if locked:return
		angle+=step.clampf(-.082,.082)*.8
		clamp_joints()
		forward()

	func apply(p:PackedVector3Array)->void:
		if locked:return
		for i in range(16,SIZE):
			var k:=i/16
			p[offset+i]=(center[k]+frames[k]*skin[i])*.001

# Project the deepest opposing pair in each sweep. The independent
# triangle test also runs on the interpolated meshes after skinning.
static func separate(a:Digit,b:Digit)->void:
	var worst:=0.
	var u:=0
	var v:=0
	var n:=Vector3.ZERO
	for i in 15:
		for j in 15:
			if not i and not j:continue
			var delta:=a.center[i]-b.center[j]
			if delta.length_squared()>27.*27.:continue
			var dir:=delta.normalized()
			var depth:=a.radius(i,-dir)+b.radius(j,dir)+.45-delta.length()
			if depth>worst:
				worst=depth
				u=i
				v=j
				n=dir
	if worst==0.:return
	var ga:=a.derivative(u,n)
	var gb:=b.derivative(v,-n)
	var correction:=(worst-ga.dot(a.step)-gb.dot(b.step))/(ga.length_squared()+gb.length_squared()+5.)
	if correction>0.:
		a.step+=ga*correction
		b.step+=gb*correction

func fit(p:PackedVector3Array,surface:Surface,mask:int=0)->void:
	var digits:Array[Digit]=[]
	for d in 5:
		var finger:=Digit.new(p,d,bool(mask&(1<<d)))
		finger.forward()
		digits.append(finger)
	var before:=[]
	var after:=[]
	for iteration in ITERATIONS:
		for finger in digits:
			finger.step=Vector4.ZERO
			if finger.locked:continue
			var gap:=finger.contact(surface,iteration<ITERATIONS-5)
			if not iteration:before.append(snappedf(minf(99.,gap),.1))
		for a in 4:
			for b in range(a+1,5):separate(digits[a],digits[b])
		for finger in digits:finger.advance()
	for finger in digits:
		if finger.locked:continue
		finger.apply(p)
		after.append(snappedf(minf(99.,finger.contact(surface,true)),.1))
	print("WRAP before_mm=",before," fitted_mm=",after," skin=",surface.pad_gaps(p))
