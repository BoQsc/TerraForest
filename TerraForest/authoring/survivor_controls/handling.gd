# SPDX-License-Identifier: 0BSD
extends SceneTree
const Session=preload("../hand_rig/pose_session.gd")
const Rules=preload("motion.gd")
const ControlModel=preload("controller.gd")
const Holds=preload("holds.gd")
const Figure=preload("figure.gd")
var pair:=Session.new()
var rules:=Rules.new()
var controller:=ControlModel.new()
var holds:=Holds.new()
var directory:=""
var failures:=0
var checks:=0
var drift:=0.

func _initialize()->void:
	call_deferred("run")

func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		if failures<24:print("FAIL ",what)
		failures+=1

func run()->void:
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):directory=arg.trim_prefix("--check-evidence-dir=")
	if directory.is_empty() or not "--temporary" in args:
		quit(2)
		return
	root.add_child(pair)
	pair.hide()
	if not pair.setup() or not rules.bind(pair.reader.data.bones) or not controller.setup(pair,rules):
		print("FAIL fitted source")
		quit(1)
		return
	holds.setup(controller)
	if "--handling" in args:
		test()
		if not failures:preload("measure.gd").new().run(self)
	elif "--gallery" in args or "--pairs" in args or "--reel" in args:
		var stage:=preload("review.gd").new()
		if stage.setup(self):
			if "--gallery" in args:await stage.gallery()
			if "--pairs" in args:await stage.pairs()
			if "--reel" in args:await stage.reel()
		else:expect(false,"studio")
	else:
		expect(false,"unknown mode")
	print("CONTROL ",checks," checks, ",failures," failures")
	if not failures:print("CONTROL PASS")
	quit(1 if failures else 0)

func test()->void:
	var out:=FileAccess.open(directory.path_join("poses.csv"),FileAccess.WRITE)
	out.store_csv_line(["item","phase","tick","left_elbow_deg","right_elbow_deg","left_wrist_deg","right_wrist_deg","grip_mm"])
	for id in Holds.NAMES.size():
		var count:=0
		for k in 4:
			for i in 9:
				var f:=holds.sample(id,k,i/8.)
				if f.has("error"):
					expect(false,"%s %d %d "%[Holds.NAMES[id],k,i]+f.error)
					break
				count+=1
				var row:=[Holds.NAMES[id],Holds.TITLES[id][k],i]
				for arm in f.arms:row.append(snappedf(arm.bend,.01))
				for arm in f.arms:row.append(snappedf(rad_to_deg(arm.wrist.basis.y.angle_to(arm.tip-arm.elbow)),.01))
				var err:=grip_error(f,id)
				drift=maxf(drift,err)
				expect(err<.01,"grip "+str(err))
				row.append(err)
				out.store_csv_line(PackedStringArray(row))
		print("ITEM ",Holds.NAMES[id]," samples ",count)
	out.close()
	print("ITEM peak mm ",drift)

func grip_error(f:Dictionary,id:int)->float:
	var e:=0.
	if id<3:
		for side in 2:
			var seat:=pair.closed[side].guard.alignment.inverse()*Vector3(0,.05230,-.022595)
			var line:=pair.closed[side].guard.alignment.inverse()*(Vector3.LEFT if side else Vector3.RIGHT)
			for offset in [-.04,.04]:
				var actual:Vector3=f.arms[side].wrist*(seat+line*offset)
				var target:Vector3=f.mount*f.local_centre+f.mount.basis.y.normalized()*(Holds.SPANS[id]*(.5 if side else -.5)+offset)
				e=maxf(e,actual.distance_to(target))
	else:
		var local:Transform3D=f.arms[1].wrist.affine_inverse()*f.mount
		var src:Transform3D=holds.props[id].mount
		for p in [Vector3.ZERO,Vector3.UP*.15,Vector3.RIGHT*.15,Vector3.FORWARD*.15]:
			e=maxf(e,(src*p).distance_to(local*p))
	return e*1000.
