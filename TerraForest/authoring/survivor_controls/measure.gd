# SPDX-License-Identifier: 0BSD
# Compare actual deformed vertices to the hand mesh that started each hold.
extends RefCounted
const R=preload("motion.gd")
const C=preload("controller.gd")
const H=preload("holds.gd")
var suite
var holds:H
var max_delta:=Vector2.ZERO
var reach:=0.
var lengths:=0.
var error:=0.
var digits:=0
var samples:=0
var wrist:=0.
var rate:=0.
var markers:=0
var stations:=0
var count:=0
var bad:={}
var csv:FileAccess
var contact:=preload('contact.gd').new()

func hand(f:Dictionary,side:int)->Vector2:
	var limb:Dictionary=f.arms[side]
	var posed:PackedVector3Array=limb.wrist.affine_inverse()*C.surface(limb)
	var source:PackedVector3Array=limb.shape.points
	var layout=limb.shape.guard.layout
	var worst:=Vector2.ZERO
	for d in 5:
		var delta:Vector2=(layout.profile(posed,d)-layout.profile(source,d)).abs()
		worst=worst.max(delta)
		digits+=1
	for copy in layout.seams:
		if posed[copy].distance_squared_to(posed[layout.seams[copy]])>1.e-12:
			suite.expect(false,"seam split")
	return worst

func audit(f:Dictionary,last:Dictionary,id:int,key:int,tick:int)->void:
	var tag:String=H.NAMES[id]+" "+H.TITLES[id][key]+" "+str(tick)
	var grip:float=suite.grip_error(f,id)
	error=maxf(grip,error)
	suite.expect(grip<.01,"grip "+tag)
	if id<3:stations+=2
	var speed:=0.
	if last:
		suite.expect(C.discontinuity(last,f)=="","abrupt motion "+tag)
		for j in R.COUNT:
			var channel:=R.channel(j)
			var limit:float=R.SPEED[channel] if channel<11 else (135. if channel<14 else 185.)
			speed=maxf(speed,absf(last.values[j]-f.values[j])*C.FPS/limit)
	rate=maxf(rate,speed)
	if speed>1.001 and not bad.has(id):bad[id]=tag
	var delta:=Vector2.ZERO
	var angles:=[]
	var elbow:=[]
	for side in 2:
		var arm:Dictionary=f.arms[side]
		var leg:Dictionary=f.legs[side]
		var ax:Vector3=arm.wrist.basis.y
		var deviation:=rad_to_deg(ax.angle_to(arm.tip-arm.elbow))
		angles.append(snappedf(deviation,.01))
		elbow.append(snappedf(arm.bend,.01))
		wrist=maxf(wrist,deviation)
		reach=maxf(reach,arm.reach)
		var size:=Vector4(arm.shoulder.distance_to(arm.elbow),arm.elbow.distance_to(arm.tip),leg.hip.distance_to(leg.knee),leg.knee.distance_to(leg.ankle))
		var e:Vector4=(size-Vector4(holds.rules.length.x,holds.rules.length.y,holds.rules.leg.x,holds.rules.leg.y)).abs()
		var mm:=e[e.max_axis_index()]*1000.
		lengths=maxf(lengths,mm)
		suite.expect(mm<.003 and arm.bend>=R.MIN_BEND-.01 and arm.bend<=R.MAX_BEND+.01 and deviation<55.01,tag+" limb")
		suite.expect((arm.wrist*(arm.turn*(Vector3.DOWN*.26))).distance_to(arm.elbow)<.000002,tag+" cuff")
		suite.expect(leg.bend<=130. and leg.flex<=116. and leg.tilt<=40.,tag+" planted leg")
		if tick%8==0:delta=delta.max(hand(f,side))
	if tick%8==0:
		max_delta=max_delta.max(delta)
		suite.expect(delta.x<=.30 and delta.y<=.30,"hand dimensions "+tag+" "+str(delta))
	for m in f.bones.values():
		suite.expect(m.is_finite() and absf(1.-m.basis.determinant())<.00001,"bones "+tag)
	if tick==0:
		markers+=1
		contact.inspect(holds,f,id,key)
		var row:=[H.NAMES[id],H.TITLES[id][key],f.values[0],elbow[0],elbow[1],angles[0],angles[1],snappedf(grip,.00001),delta.x,delta.y]
		csv.store_csv_line(PackedStringArray(row))
	samples+=1

func baseline()->void:
	# Two repeats of the unmodified solver on the exact single-hand inputs.
	var work:=[]
	for id in range(3,16):
		for k in 4:
			var a:=holds.single(id,k)
			var b:=holds.single(id,(k+1)%4)
			for i in 4:work.append(R.blend(a,b,i*.25))
	for run in 3:
		var anchor:=Vector3.ZERO
		var used:=OS.get_static_memory_usage()
		var start:=Time.get_ticks_usec()
		var idx:=0
		for a in work:
			var f:=holds.rules.solve(a)
			var item:=3+idx/16
			if run==2 and not f.has("error"):
				f=holds.player.inspect(f,a,[holds.left,holds.shapes[holds.props[item].shape]],false)
			if not f.has("error"):anchor+=f.arms[1].tip
			idx+=1
		var elapsed:=Time.get_ticks_usec()-start
		print("COST ",run," 208 poses us ",elapsed," retained ",OS.get_static_memory_usage()-used," checksum ",anchor)

func run(host)->void:
	suite=host
	holds=suite.holds
	contact.setup(suite.directory)
	baseline()
	csv=FileAccess.open(suite.directory.path_join("poses.csv"),FileAccess.WRITE)
	csv.store_csv_line(["item","phase","crouch_pct","left_elbow_deg","right_elbow_deg","left_wrist_deg","right_wrist_deg","grip_drift_mm","finger_length_change_mm","pad_change_mm"])
	var start:=Time.get_ticks_usec()
	for id in H.NAMES.size():
		var last:={}
		var first:={}
		var local:=0.
		for k in 4:
			var steps:=H.steps(id,k)
			for i in steps:
				var f:=holds.sample(id,k,float(i)/steps)
				if f.has("error"):
					suite.expect(false,"%s %d %d "%[H.NAMES[id],k,i]+f.error)
					break
				if first.is_empty():first=f
				audit(f,last,id,k,i)
				local=maxf(local,suite.grip_error(f,id))
				last=f
		if first and last:
			suite.expect(C.discontinuity(last,first).is_empty(),"return "+H.NAMES[id])
			var end:=holds.sample(id,3,1.)
			suite.expect(not end.has("error") and end.mount.is_equal_approx(first.mount),"loop "+H.NAMES[id])
		print("ITEM ",H.NAMES[id]," drift mm ",local)
	csv.close()
	contact.file.close()
	print("ITEM contact warnings ",contact.failures," of ",contact.rows)
	suite.expect(bad.is_empty(),"rate "+str(bad))
	suite.expect(markers==64,"pose coverage")
	print("COST sampling us ",Time.get_ticks_usec()-start," static peak ",OS.get_static_memory_peak_usage())
	print("ITEM frames ",samples," poses ",markers," solves ",holds.rules.evaluations," seating iterations ",holds.alignments)
	print("ITEM peak lengths mm ",lengths," wrist deg ",wrist," reach ",reach," rate ",rate)
	print("ITEM grip mm ",error," double seats ",stations," digits ",digits," delta mm ",max_delta)
