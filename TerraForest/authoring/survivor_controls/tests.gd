# SPDX-License-Identifier: 0BSD
# Deterministic adversarial fixtures, valid motions and sweeps on both sides.
extends RefCounted
const R=preload("motion.gd")
const C=preload("controller.gd")
var suite
var rules:R
var player:C
var maxima:=Vector4.ZERO
var joints:=Vector2.ZERO
var counts:=Vector3i.ZERO

func expect(ok:bool,what:String)->void:
	suite.expect(ok,what)

func refused(a:Array,why:String,part:="")->void:
	var old:=C.serialize(player.current)
	var n:=player.history.size()
	expect(not player.edit(a,false),why+" must fail")
	expect(not player.reason.is_empty() and (part.is_empty() or player.reason.contains(part)),why+" advice "+player.reason)
	expect(player.history.size()==n and old==C.serialize(player.current),why+" rollback")

func dimensions(f:Dictionary)->void:
	for side in 2:
		var arm:Dictionary=f.arms[side]
		var leg:Dictionary=f.legs[side]
		var tag:String="_"+R.SOCKET[side]
		var lengths:=Vector4(arm.shoulder.distance_to(arm.elbow),arm.elbow.distance_to(arm.tip),
			leg.hip.distance_to(leg.knee),leg.knee.distance_to(leg.ankle))
		var error:=(lengths-Vector4(rules.length.x,rules.length.y,rules.leg.x,rules.leg.y)).abs()
		maxima=maxima.max(error)
		expect(error.length()<.000003,"rigid links")
		expect(arm.bend>=R.MIN_BEND-.01 and arm.bend<=R.MAX_BEND+.01 and arm.lift<=154.,"shoulder and elbow")
		expect(leg.bend<=130. and leg.flex<=116. and leg.tilt<=40.,"hip knee ankle")
		var base:Vector3=rules.rest.Pelvis+rules.rest["Thigh"+tag]+rules.rest["Shin"+tag]+rules.rest["Foot"+tag]
		expect(base.distance_to(leg.ankle)<.000001 and leg.knee.z<leg.hip.z,"planted forward knee")
		var w:Transform3D=arm.wrist
		expect(w.basis.is_finite() and absf(w.basis.determinant()-1.)<.00001,"no reflection or shear")
		expect(rad_to_deg(w.basis.y.angle_to(arm.tip-arm.elbow))<=55.01,"wrist cone")
		var gap:float=(w*(arm.turn*(Vector3.DOWN*.26))).distance_to(arm.elbow)
		var drift:float=(w.basis*(arm.end*Vector3.UP)).distance_to((arm.elbow-arm.shoulder).normalized())
		joints=joints.max(Vector2(gap,drift))
		expect(gap<.000002,"cuff returns to elbow")
		expect(drift<.00001,"elbow seam follows upper arm")
		var axis:Vector3=(arm.tip-arm.shoulder).normalized()
		expect((arm.elbow-arm.shoulder).slide(axis).normalized().dot(arm.guide)>.9999,"elbow guide hemisphere")
		expect(f.bones["Hand"+tag].origin.distance_to(arm.tip)<.000001,"wrist socket")
		expect(f.bones["Twist"+tag].origin.distance_to(arm.elbow.lerp(arm.tip,.46))<.000001,"twist station")
	for key in f.bones:
		var m:Transform3D=f.bones[key]
		expect(m.is_finite() and absf(m.basis.determinant()-1.)<.00001,"rigid bone "+key)

func limits()->void:
	var a:=R.preset(1)
	for i in R.COUNT:
		var bounds:=R.span(i)
		for v in [bounds.x-.1,bounds.y+.1,NAN,INF,-INF,"wrong",null]:
			var bad:=a.duplicate()
			bad[i]=v
			refused(bad,R.label(i),R.label(i))
	refused(a.slice(0,63),"incomplete")
	refused(a+[4],"trailing channel")
	for doc in ["{}","[]","null",'{"format":"survivor-controls-1","shaft":false,"controls":[1]}']:
		var old:=C.serialize(player.current)
		expect(not player.restore(doc) and C.serialize(player.current)==old,"reject invalid import")
	for edits in [{1:46,2:40},{2:45,4:46},{1:44,5:-32}]:
		var bad:=a.duplicate()
		for i in edits:bad[i]=edits[i]
		refused(bad,"combined torso or gaze")
	for side in 2:
		var j:=R.offset(side)
		for edits in [{0:0,1:0,2:0},{0:24,1:0,2:55},{5:49,6:21},{5:52,7:65},{10:0,11:63},{9:88,12:16}]:
			var bad:=a.duplicate()
			for i in edits:bad[j+i]=edits[i]
			refused(bad,"invalid paired motion")
		for edits in [{5:55,6:0,7:0},{5:-50,6:0,7:0},{7:-65},{7:65},{5:0,6:25,7:0},{5:0,6:-22,7:0}]:
			var edge:=a.duplicate()
			for i in edits:edge[j+i]=edits[i]
			var f:=rules.solve(edge)
			expect(not f.has("error"),"wrist boundary "+str(edits))
			if not f.has("error"):dimensions(f)
	var blocked:=R.preset(1)
	for side in 2:
		var j:=R.offset(side)
		blocked[j]=-21
		blocked[j+1]=-7
		blocked[j+2]=36
	refused(blocked,"two wrists at same point")
	var tip:=R.preset(1)
	tip[35]=-21
	tip[36]=22
	tip[37]=6
	refused(tip,"head clearance")

func symmetry(f:Dictionary)->void:
	var l:Dictionary=f.arms[0]
	var r:Dictionary=f.arms[1]
	var flip:=Vector3(-1,1,1)
	for key in ["shoulder","elbow","tip","palm"]:
		expect(l[key].distance_to(r[key]*flip)<.000002,"paired "+key)
	for axis in 3:
		expect(l.wrist.basis[axis].distance_to(r.wrist.basis[axis]*flip*(-1. if axis==0 else 1.))<.000002,"handed axis")

func sweep()->void:
	var a:=R.preset(1)
	a[1]=0
	var obstacles:={}
	for crouch in [0,45,95]:
		a[0]=crouch
		for x in [-34,-25,-16,-6,0,9,21,31,46]:
			for y in range(-55,55,10):
				for z in [-6,0,8,17,26,34,41,49,56]:
					for side in 2:
						var j:=R.offset(side)
						a[j]=x
						a[j+1]=y
						a[j+2]=z
					var f:=rules.solve(a)
					if f.has("error"):
						counts.y+=1
						var category:String=f.error.split(".")[0]
						obstacles[category]=obstacles.get(category,0)+1
						continue
					counts.x+=1
					dimensions(f)
					symmetry(f)
	expect(counts.x>300 and counts.y>300,"workspace sweep has positive and negative cases")
	expect(obstacles.keys().any(func(k):return k.contains("torso")),"torso block")
	expect(obstacles.keys().any(func(k):return k.contains("thigh")),"thigh block")
	print("CONTROL grid accepted/rejected ",counts.x,"/",counts.y," reasons ",obstacles)

func transitions()->void:
	var samples:=[]
	for i in R.NAMES.size():
		var f:=player.evaluate(R.preset(i),false)
		expect(not f.has("error"),"endpoint "+R.NAMES[i])
		if f.has("error"):return
		samples.append(f)
	for i in samples.size():
		for j in samples.size():
			if i==j:continue
			var path:=player.path(samples[i],samples[j])
			if path.is_empty():
				print("CONTROL rejected ",R.NAMES[i]," to ",R.NAMES[j]," ",player.reason)
				expect(player.reason.begins_with("Frame "),"between-key advice")
				continue
			expect(path.front().values==samples[i].values and path.back().values==samples[j].values,"endpoints retained")
			for tick in path.size():
				var f:Dictionary=path[tick]
				dimensions(f)
				counts.z+=1
				if tick==0:continue
				var last:Dictionary=path[tick-1]
				for k in R.COUNT:
					var channel:=R.channel(k)
					var limit:float=R.SPEED[channel] if channel<11 else (135. if channel<14 else 185.)
					expect(absf(last.values[k]-f.values[k])*60.<limit+.01,"channel rate "+R.label(k))
	expect(counts.z==1296,"all ordered preset paths")
	# Individually valid endpoints, but their midpoint folds too close
	# to the shoulder. The entire transaction must be rejected.
	var a:=R.preset(1)
	var b:=a.duplicate()
	for side in 2:
		var j:=R.offset(side)
		a[j]=5
		b[j]=5
		a[j+1]=-38
		b[j+1]=38
		a[j+2]=16
		b[j+2]=16
	var first:=player.evaluate(a,false)
	var last:=player.evaluate(b,false)
	expect(not first.has("error") and not last.has("error"),"crossing-path endpoints")
	if not first.has("error") and not last.has("error"):
		var state:=C.serialize(player.current)
		expect(player.path(first,last).is_empty() and player.reason.contains("reach"),"interior reach rejected")
		expect(C.serialize(player.current)==state,"blocked path kept original")

func hands()->void:
	expect(player.edit(R.preset(1),false),"ready")
	var before:=C.serialize(player.current)
	for pose in ["Open","Relaxed","Curl","Point","Source","Shaft"]:
		expect(player.fingers(pose,1,true),pose+" "+player.reason)
		for side in 2:
			var limb:Dictionary=player.current.arms[side]
			var src:=player.rig.closed[side] if player.current.shaft else player.rig.opened[side]
			expect(src.layout.sealed(limb.shape.mesh.surface_get_arrays(0)),"posed nail and thumb seams")
			expect(src.guard.self_contact(limb.shape.points).is_empty(),"self contact")
		var saved:=C.serialize(player.current)
		expect(player.restore(saved),"round trip "+pose+" "+player.reason)
		expect(player.current.values.size()==R.COUNT,"valid controls")
	var closed:=player.current
	var altered:Array=closed.values.duplicate()
	altered[15]+=1
	expect(not player.edit(altered,true) and player.current==closed,"reject modified shaft grip")
	expect(player.restore(before),"return to rest")
	expect(player.path(closed,player.current).is_empty(),"separate topologies")
	var initial:=player.current
	var target:Array=initial.values.duplicate()
	target[R.offset(1)+9]+=3.
	var end:=player.evaluate(target,false)
	expect(not end.has("error"),"small finger curl "+str(end.get("error","")))
	if not end.has("error"):
		var path:=player.path(initial,end)
		expect(path.size()>1,"checked finger interpolation "+player.reason)
	expect(player.edit(R.preset(2),false) and player.undo(),"undo")
	expect(player.current.values==initial.values,"undo all channels")

func benchmark()->void:
	var tasks:=[]
	for i in 240:
		tasks.append(R.blend(R.preset(1),R.preset(2),float(i%60)/59.))
	for run in 3:
		var retained:=OS.get_static_memory_usage()
		var start:=Time.get_ticks_usec()
		var sum:=Vector3.ZERO
		for a in tasks:
			var solved:=rules.solve(a)
			if not solved.has("error"):sum+=solved.arms[1].tip
		var elapsed:=Time.get_ticks_usec()-start
		print("COST body 240 solves us ",elapsed," retained ",OS.get_static_memory_usage()-retained," peak ",OS.get_static_memory_peak_usage()," checksum ",sum)

func run(host)->void:
	suite=host
	rules=suite.rules
	player=suite.controller
	thumb_route()
	limits()
	sweep()
	transitions()
	hands()
	benchmark()
	print("CONTROL ticks ",counts.z," worst segment mm ",maxima*1000.," shapes ",player.builds," cuff mm / elbow direction ",Vector2(joints.x*1000.,joints.y))

func thumb_route()->void:
	var neutral:=R.preset(1)
	for side in 2:
		var j:=R.offset(side)+5
		var goal:=neutral.duplicate()
		var bend:=R.Hand.preset("Curl")
		for i in range(3,24):goal[j+i]=bend[i]
		var end:=player.evaluate(goal,false)
		expect(not end.has("error"),"curl endpoint")
		if end.has("error"):continue
		for pose in ["Source","Open","Relaxed","Point"]:
			var start:=neutral.duplicate()
			var shape:=R.Hand.preset(pose)
			for i in range(3,24):start[j+i]=shape[i]
			var begin:=player.evaluate(start,false)
			expect(not begin.has("error"),"start "+pose)
			if begin.has("error"):continue
			var path:=player.path(begin,end)
			if pose=="Source":
				expect(path.is_empty() and player.reason.contains("Thumb into palm") and player.reason.contains("Open"),"warn about thumb contact")
				print("CONTROL source ",R.SOCKET[side]," ",player.reason)
				continue
			expect(path.size()>1,pose+" curl "+player.reason)
			var release:=player.path(end,begin)
			expect(release.size()==path.size(),pose+" release "+player.reason)
			for f in path:
				var retained:Dictionary=f.arms[1-side]
				expect(retained.shape.mesh==begin.arms[1-side].shape.mesh,"opposite hand fixed")
			print("CONTROL ",R.SOCKET[side]," ",pose," curl/release ticks ",path.size(),"/",release.size())
