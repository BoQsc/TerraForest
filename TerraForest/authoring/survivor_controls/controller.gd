# SPDX-License-Identifier: 0BSD
# A validated frame is the only object a preview can display. Failed edits
# and failed transitions leave the current frame and undo history intact.
extends RefCounted

const Rules=preload("motion.gd")
const Pair=preload("../hand_rig/pose_session.gd")
const Hand=Rules.Hand
const FPS:=60
const FORMAT:="survivor-controls-1"
var rig:Pair
var rules:Rules
var current:Dictionary
var history:Array=[]
var reason:=""
var cache:=[{},{}]
var shaft_angles:Array=[]
var builds:=0
var checks:=0

func setup(pair:Pair,solver:Rules)->bool:
	rig=pair
	rules=solver
	return edit(Rules.preset(0),false,false)

func shape(a:Array,side:int,shaft:bool)->Dictionary:
	# Rotation belongs to the single arm chain. The hand builder receives
	# only cup and digit angles, never the wrist angles a second time.
	var j:=Rules.offset(side)+5
	var v:=a.slice(j,j+24)
	v[0]=0
	v[1]=0
	v[2]=0
	var key:=var_to_bytes([shaft,PackedFloat64Array(v)]).hex_encode()
	var memo:Dictionary=cache[side]
	if memo.has(key):return memo[key]
	var source:=rig.closed[side] if shaft else rig.opened[side]
	var candidate:=source.build(v)
	builds+=1
	candidate.screen=candidate.arrays[Mesh.ARRAY_VERTEX]
	var error:=source.guard.reject(candidate,shaft)
	if error:
		return {"error":("Left " if side==0 else "Right ")+error+". Ease the last finger change."}
	var mesh:Mesh=source.source
	if not candidate.neutral:
		mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,candidate.arrays)
		mesh.surface_set_material(0,source.frozen)
	# Freeze the idle finger trail on posed hands. Preserve the wrist bend.
	var out:={"mesh":mesh,"material":source.frozen,"points":candidate.screen,"tips":candidate.marks,"guard":source.guard}
	if memo.size()>=24:memo.erase(memo.keys()[0])
	memo[key]=out
	return out

# Transform the contact geometry with the same cuff and elbow blend as
# grip.gdshader when the hands come close enough for a triangle check.
static func surface(arm:Dictionary)->PackedVector3Array:
	var p:PackedVector3Array=arm.shape.points.duplicate()
	var turn:Quaternion=arm.turn
	var end:Quaternion=arm.end
	var axis:Vector3=(end+turn).normalized()*Vector3.UP
	var shift:=turn*(Vector3.UP*.26)
	for i in p.size():
		var v:=p[i]
		if v.y<-.14:
			var u:=smoothstep(-.290,-.222,v.y)
			var q:Quaternion=(end*(1.-u)+turn*u).normalized()
			var t:=v.y+.26
			var dir:=axis*signf(t)
			var tip:=q*(v+Vector3.UP*.26)
			p[i]=tip+dir*maxf(.08*absf(t)-tip.dot(dir),0.)-shift
		elif v.y<.024:
			var u:=smoothstep(-.047,.024,v.y)
			p[i]=(turn*(1.-u)+Quaternion.IDENTITY*u).normalized()*v
	return arm.wrist*p

func evaluate(a:Array,shaft:bool)->Dictionary:
	checks+=1
	var f:=rules.solve(a)
	if f.has("error"):return f
	if shaft:
		if shaft_angles.is_empty():shaft_angles=rig.solve_bar()
		for side in 2:
			var j:=Rules.offset(side)+5
			for k in range(3,24):
				if absf(a[j+k]-shaft_angles[k])>.00001:return {"error":"Shaft grip changed. Refit the hand or select Source."}
	var shapes:=[]
	for side in 2:
		var hand:=shape(a,side,shaft)
		if hand.has("error"):return hand
		shapes.append(hand)
	return inspect(f,a,shapes,shaft)

# The handling study uses the same clearance tests on saved grip meshes.
func inspect(f:Dictionary,a:Array,shapes:Array,shaft:bool)->Dictionary:
	for side in 2:
		var hand:Dictionary=shapes[side]
		var arm:Dictionary=f.arms[side]
		arm.shape=hand
		var other:Dictionary=f.arms[1-side]
		var tips:PackedVector3Array=arm.wrist*hand.tips
		var face:Vector3=f.bones.Head*Vector3(0,.068,-.032)
		for d in 5:
			var tip:=tips[4+4*d]
			if tip.distance_to(face)<.13 or Geometry3D.get_closest_point_to_segment(tip,f.bones.Pelvis.origin,f.bones.Chest.origin).distance_to(tip)<.15:
				return {"error":("Left " if side==0 else "Right ")+Hand.DIGITS[d]+" meets the body. Reach farther forward."}
			if Geometry3D.get_closest_point_to_segment(tip,other.elbow,other.tip).distance_to(tip)<.053:
				return {"error":"Finger meets the opposite arm. Increase spacing."}
	if f.arms[0].tip.distance_to(f.arms[1].tip)<.46:
		var left:=surface(f.arms[0])
		var right:=surface(f.arms[1])
		if overlap(left,right,f.arms[0].shape.guard,f.arms[1].shape.guard):
			return {"error":"Hands intersect. Move the wrists apart or change the roll."}
	f.values=a.duplicate()
	f.shaft=shaft
	return f

func edit(a:Array,shaft:bool,record:=true)->bool:
	var proposed:=evaluate(a,shaft)
	reason=proposed.get("error","")
	if reason:return false
	if record and not current.is_empty() and (current.values!=a or current.shaft!=shaft):
		history.append(current)
		if history.size()>48:history.pop_front()
	current=proposed
	return true

func undo()->bool:
	if history.is_empty():
		reason="No earlier pose."
		return false
	current=history.pop_back()
	reason=""
	return true

func fingers(name:String,side:int,linked:bool,frame:Dictionary={})->bool:
	if frame.is_empty():frame=current
	var closed:=name=="Shaft"
	if closed and shaft_angles.is_empty():shaft_angles=rig.solve_bar()
	var values:Array=shaft_angles if closed else Hand.preset(name)
	var a:Array=frame.values.duplicate()
	for index in 2:
		if not linked and side!=index and closed==frame.shaft:continue
		for i in range(3,24):a[Rules.offset(index)+5+i]=values[i]
	return edit(a,closed)

static func serialize(frame:Dictionary)->String:
	return JSON.stringify({"format":FORMAT,"shaft":frame.shaft,"controls":frame.values},"",true,true)

func restore(data:String)->bool:
	var doc:Variant=JSON.parse_string(data)
	if doc is Dictionary and doc.get("format")==FORMAT and doc.get("controls") is Array and doc.get("shaft") is bool:
		return edit(doc.controls,doc.shaft)
	reason="Invalid survivor pose."
	return false

static func seconds(a:Array,b:Array)->float:
	var duration:=.35
	for i in Rules.COUNT:
		var k:=Rules.channel(i)
		var rate:float=Rules.SPEED[k] if k<11 else (135. if k<14 else 185.)
		# Maximum derivative of cubic ease-in / ease-out is 1.5.
		duration=maxf(duration,1.5*absf(b[i]-a[i])/rate)
	return duration

static func discontinuity(last:Dictionary,f:Dictionary)->String:
	for side in 2:
		var a:Dictionary=last.arms[side]
		var b:Dictionary=f.arms[side]
		if a.guide.dot(b.guide)<.94 or a.elbow.distance_to(b.elbow)>.06:return "Elbow moves too fast"
		if a.wrist.basis.get_rotation_quaternion().angle_to(b.wrist.basis.get_rotation_quaternion())>deg_to_rad(10.):return "Wrist moves too fast"
	for key in f.bones:
		var old:Transform3D=last.bones[key]
		var now:Transform3D=f.bones[key]
		if old.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion())>deg_to_rad(14.):return str(key)+" changes direction too quickly"
	return ""

# Validate every displayed tick before making the clip available. No
# interpolation of meshes or hand indices across incompatible GLB charts.
func path(first:Dictionary,last:Dictionary)->Array:
	reason=""
	if first.shaft!=last.shaft:
		reason="Use the same hand layout at both ends. Capture a new start."
		return []
	var frames:=[]
	var n:=ceili(FPS*seconds(first.values,last.values))
	for i in n+1:
		var row:Array=first.values if i==0 else (last.values if i==n else Rules.blend(first.values,last.values,float(i)/n))
		var f:=evaluate(row,first.shaft)
		reason=f.get("error","")
		if not reason and i:reason=discontinuity(frames.back(),f)
		if reason:
			var hint:="Start with Open or Relaxed." if reason.contains("Thumb into palm") else "Try an intermediate pose."
			reason="Frame %d of %d. "%[i,n]+reason+" "+hint
			return []
		frames.append(f)
	return frames

# A free supporting hand and a closed tool grip have different topology.
# Do not address the right vertices with the open hand's triangle indices.
static func overlap(left:PackedVector3Array,right:PackedVector3Array,a,b)->bool:
	if left.size()==right.size():return a.between(left,right)
	var one:PackedVector3Array=a.MM*left
	var two:PackedVector3Array=b.MM*right
	if not a.bounds(one,a.index).intersects(b.bounds(two,b.index)):return false
	var combined:=one+two
	var boxes:Array[AABB]=[]
	var groups:Array=b.palm+b.patches
	for group in groups:boxes.append(b.bounds(two,group))
	for group in a.palm+a.patches:
		var box:AABB=a.bounds(one,group)
		for j in boxes.size():
			if not box.intersects(boxes[j]):continue
			var other:PackedInt32Array=groups[j].duplicate()
			for i in other.size():other[i]+=one.size()
			if a.Separate.crosses(combined,group,other) or a.Separate.crosses(combined,other,group):return true
	return false
