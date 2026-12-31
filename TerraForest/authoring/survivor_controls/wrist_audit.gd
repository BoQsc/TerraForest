# SPDX-License-Identifier: 0BSD
# Inspect authoring coordinates. Never change a saved attachment or play a
# correction. This is a rig convention, not a medical assessment of a joint.
extends SceneTree

const Reader=preload("../lab_survivor/fitted.gd")
const Rules=preload("motion.gd")
const Hand=preload("../hand_rig/hand_controls.gd")
var reader:=Reader.new()
var rules:=Rules.new()
var checks:=0
var failures:=0
var totals:=Vector4i.ZERO
var visible:=Vector2i.ZERO
var axes:=Vector3i.ZERO
var worst:=0.
var log_file:FileAccess

func _initialize()->void:
	call_deferred("run")

func require(ok:bool,what:String)->void:
	checks+=1
	if ok:return
	if failures<8:print("FAIL ",what)
	failures+=1

# Invert the order used in Rules.arm. The lower arm sets +Y. The elbow
# plane determines zero roll. A collinear arm has no identifiable roll.
static func angles(shoulder:Vector3,elbow:Vector3,tip:Vector3,hand:Basis,side:int)->Vector3:
	var sign_side:=1. if side else -1.
	var upper:=(elbow-shoulder).normalized()
	var lower:=(tip-elbow).normalized()
	var axis:=upper.cross(lower)*sign_side
	if axis.length_squared()<.000001:return Vector3(NAN,NAN,NAN)
	axis=axis.normalized()
	var rel:=Basis(lower.cross(axis),lower,axis).transposed()*hand
	return Vector3(rad_to_deg(atan2(rel.z.y,rel.y.y)),sign_side*rad_to_deg(asin(clampf(rel.x.y,-1.,1.))),
		sign_side*rad_to_deg(atan2(-rel.x.z,rel.x.x)))

static func limits(q:Vector3)->Vector3i:
	var out:=Vector3i.ZERO
	for i in 3:
		var allowed:=Hand.limits(i)
		out[i]=int(q[i]<allowed.x-.001 or q[i]>allowed.y+.001)
	return out

static func load_ratio(q:Vector3)->float:
	return Rules.wrist_load(q.x,q.y,q.z).length()

# At fixed shoulder and wrist positions the elbow pivots on a circle.
# Measure the smallest possible longitudinal and sideways bends on that
# circle. These are necessary tests only. A passing direction may still
# fail roll, clearance, reach, combined limits or motion continuity.
static func at_fixed_grip(shoulder:Vector3,elbow:Vector3,tip:Vector3,hand:Basis,side:int)->Vector3:
	var aim:=(tip-shoulder).normalized()
	var angle:=aim.angle_to(tip-elbow)
	var min_bend:=rad_to_deg(absf(aim.angle_to(hand.y)-angle))
	var x:=aim.dot(hand.x)*(1. if side else -1.)
	var c:=cos(angle)*x
	var r:=sin(angle)*sqrt(maxf(0.,1.-x*x))
	return Vector3(min_bend,rad_to_deg(asin(clampf(c-r,-1.,1.))),rad_to_deg(asin(clampf(c+r,-1.,1.))))

func fixtures()->void:
	for i in Rules.NAMES.size():
		var pose:=Rules.preset(i)
		var frames:=rules.solve(pose)
		require(not frames.has("error"),Rules.NAMES[i])
		if frames.has("error"):continue
		for side in 2:
			var f:Dictionary=frames.arms[side]
			var at:=Rules.offset(side)+5
			var target:=Vector3(pose[at],pose[at+1],pose[at+2])
			var q:=angles(f.shoulder,f.elbow,f.tip,f.wrist.basis,side)
			require(target.distance_to(q)<.001,Rules.NAMES[i]+" signed wrist")
			# Test actual limits on each hand, using the real forward order.
			for flex in [-50.,-22.,0.,55.]:
				for dev in [-22.,0.,17.,25.]:
					for roll in [-65.,0.,65.]:
						var sample:=pose.duplicate()
						sample[at]=flex
						sample[at+1]=dev
						sample[at+2]=roll
						var limb:=rules.arm(sample,frames.bones.duplicate(),side)
						require(not limb.has("error"),"arm fixture")
						if limb.has("error"):continue
						q=angles(limb.shoulder,limb.elbow,limb.tip,limb.wrist.basis,side)
						require(q.distance_to(Vector3(flex,dev,roll))<.001,"three-axis inversion")
						var reject:=limits(q)!=Vector3i.ZERO or load_ratio(q)*load_ratio(q)>1.00001
						require(reject==(Rules.request_error(sample)!=""),"same studio verdict")
	require(not angles(Vector3.ZERO,Vector3.UP,Vector3.UP*2.,Basis.IDENTITY,0).is_finite(),"indeterminate elbow")
	require(limits(Vector3(0.,-23.,0.)).y==1 and limits(Vector3(0.,23.,0.)).y==0,"asymmetric side limit")
	require(limits(Vector3(0.,0.,66.)).z==1 and load_ratio(Vector3(0.,0.,66.))<1.,"separate roll limit")
	require(limits(Vector3(44.,20.,0.))==Vector3i.ZERO and load_ratio(Vector3(44.,20.,0.))>1.,"combined limit")

func inspect(key:String,side:int,n:int)->void:
	var name:String=Rules.SOCKET[side]
	var flagged:=Vector4i.ZERO
	var counts:=Vector3i.ZERO
	var other:=Vector2i.ZERO
	var peak:=-1.
	var at:=-1
	var shown:=Vector3.ZERO
	var best:=Vector3.ZERO
	var highest:=-1.
	var load_tick:=-1
	for tick in n:
		var f:=reader.pose(key,tick)
		var s:Vector3=f["UpperArm"+name].origin
		var e:Vector3=f["Forearm"+name].origin
		var t:Vector3=f["Hand"+name].origin
		var hand:Basis=f["Hand"+name].basis
		var q:=angles(s,e,t,hand,side)
		require(q.is_finite() and absf(hand.determinant()-1.)<.00001,key+" wrist frame")
		if not q.is_finite():return
		var bend:=rad_to_deg((t-e).angle_to(hand.y))
		var check:=rad_to_deg(acos(clampf(cos(deg_to_rad(q.x))*cos(deg_to_rad(q.y)),-1.,1.)))
		worst=maxf(worst,absf(check-bend))
		require(absf(check-bend)<.002,key+" direction reconstructed")
		var feasible:=at_fixed_grip(s,e,t,hand,side)
		require(feasible.x<=bend+.002 and feasible.y<=q.y+.002 and feasible.z>=q.y-.002,key+" pivot range")
		var dev:=Hand.limits(1)
		var blocked:=feasible.x>55.001 or feasible.y>dev.y+.001 or feasible.z<dev.x-.001
		var each:=limits(q)
		var r:=load_ratio(q)
		var combined:=r*r>1.00001
		var reject:=each!=Vector3i.ZERO or combined
		counts+=each
		flagged+=Vector4i(1,int(bend>55.),int(reject),int(reject and bend<=55.))
		other+=Vector2i(int(combined and each==Vector3i.ZERO),int(blocked))
		if bend>peak:
			peak=bend
			at=tick
			shown=q
			best=feasible
		if r>highest:
			highest=r
			load_tick=tick
	totals+=flagged
	visible+=other
	axes+=counts
	var row:=[key,name,n,flagged.y,flagged.z,flagged.w,counts.x,counts.y,counts.z,other.x,other.y,at]
	for v in [peak,shown.x,shown.y,shown.z,load_ratio(shown),best.x,best.y,best.z,highest]:
		row.append(snappedf(v,.0001))
	row.append(load_tick)
	log_file.store_csv_line(PackedStringArray(row))

func run()->void:
	var dir:=""
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):dir=arg.trim_prefix("--check-evidence-dir=")
	if dir.is_empty() or not "--temporary" in args or not "--limits" in args:
		quit(2)
		return
	if not reader.read_current() or not rules.bind(reader.data.bones):
		print("FAIL fitted source")
		quit(1)
		return
	fixtures()
	log_file=FileAccess.open(dir.path_join("wrist_limits.csv"),FileAccess.WRITE)
	if not log_file:
		quit(1)
		return
	log_file.store_csv_line(["clip","side","ticks","axis_flags","wrist_flags","missed_by_axis","flex_flags",
		"deviation_flags","roll_flags","combined_only","blocked_at_fixed_grip","peak_tick","peak_axis_deg",
		"flex_deg","deviation_deg","roll_deg","load","lower_bound_deg","min_deviation_deg","max_deviation_deg","peak_load","load_tick"])
	var clips:=0
	for key in reader.performance.takes:
		var take:Dictionary=reader.performance.takes[key]
		if not take.has("frames"):continue
		for side in 2:inspect(key,side,int(take.frames[1])/356)
		clips+=1
	log_file.close()
	require(clips==115 and totals.x==20212,"all captured arms")
	print("ITEM samples, old, full, missed ",totals," flex, side, roll ",axes," combined only, fixed grip blocks ",visible)
	print("ITEM max angle reconstruction error ",worst," degrees")
	print("CONTROL ",checks," checks, ",failures," failures")
	if failures==0:print("CONTROL PASS")
	quit(1 if failures else 0)
