# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures := 0
var checks := 0
func check(value: bool,label: String) -> void:
	checks += 1
	if not value: failures += 1
	print("PASS " if value else "FAIL ",label)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	check(ClassDB.class_exists("NativeVehicleBuoyancy"),"installed vehicle runtime provides a reusable native buoyancy solver")
	if not ClassDB.class_exists("NativeVehicleBuoyancy"): finish(); return
	var kernel: RefCounted = ClassDB.instantiate("NativeVehicleBuoyancy")
	var hull := PackedVector3Array([Vector3(-1,0,-2),Vector3(1,0,-2),Vector3(-1,0,2),Vector3(1,0,2)])
	var pose := Transform3D(Basis.IDENTITY,Vector3(100,30,100))
	check(kernel.sample_points(pose).is_empty() and kernel.solve(pose,Vector3.ZERO,Vector3.ZERO,PackedFloat64Array([0,0,0,0])).is_empty(),"unconfigured solver publishes no partial samples or forces")
	check(kernel.configure(hull,500.0,0.6),"one immutable hull description configures native lift and damping")
	var points: PackedVector3Array = kernel.sample_points(pose)
	check(points==PackedVector3Array([Vector3(99,30,98),Vector3(101,30,98),Vector3(99,30,102),Vector3(101,30,102)]),"native hull sampling uses exact host world coordinates")
	var dry: PackedVector3Array = kernel.solve(pose,Vector3(10,0,0),Vector3(0,1,0),PackedFloat64Array([0,0,0,0]))
	check(dry==PackedVector3Array([Vector3.ZERO,Vector3.ZERO]),"known dry hull produces no water lift or drag")
	var equilibrium := PackedFloat64Array([0.4,0.4,0.4,0.4])
	var stable: PackedVector3Array = kernel.solve(pose,Vector3.ZERO,Vector3.ZERO,equilibrium)
	check(stable.size()==2 and stable[0].is_equal_approx(Vector3(0,4900,0)) and stable[1].is_zero_approx(),"symmetric designed draft balances the body's existing gravity without torque")
	var deep: PackedVector3Array = kernel.solve(pose,Vector3.ZERO,Vector3.ZERO,PackedFloat64Array([256,256,256,256]))
	check(deep.size()==2 and deep[0].is_equal_approx(Vector3(0,7350,0)) and deep[1].is_zero_approx(),"submergence lift saturates at the declared hull displacement")
	var side: PackedVector3Array = kernel.solve(pose,Vector3.ZERO,Vector3.ZERO,PackedFloat64Array([0.6,0,0.6,0]))
	check(side.size()==2 and side[0].y>0 and side[1].z<0 and is_zero_approx(side[1].x),"uneven submergence produces a restoring roll torque at actual hull offsets")
	var velocity := Vector3(4,-1,2); var spin := Vector3(.2,.5,-.1)
	var moving: PackedVector3Array = kernel.solve(pose,velocity,spin,equilibrium)
	check(moving.size()==2 and (moving[0]-stable[0]).dot(velocity)+moving[1].dot(spin)<0,"water damping removes linear/angular energy rather than injecting motion")
	var yaw := Transform3D(Basis(Vector3.UP,PI/2),pose.origin)
	var turned: PackedVector3Array = kernel.sample_points(yaw)
	check(turned.size()==4 and turned[0].is_equal_approx(yaw*hull[0]),"rotated hull sampling follows the body transform without per-probe script math")
	var yawed: PackedVector3Array = kernel.solve(yaw,Vector3.ZERO,Vector3.ZERO,PackedFloat64Array([.6,0,.6,0]))
	print("BUOYANCY_ROTATION ",JSON.stringify({"actual":yawed[1],"expected":yaw.basis*side[1],"error":yawed[1].distance_to(yaw.basis*side[1]),"side":side[1]}))
	check(yawed.size()==2 and yawed[1].distance_to(yaw.basis*side[1]) <= side[1].length()*0.000001,"lift torque rotates with the hull while gravity stays world-up")
	var borrowed: PackedVector3Array = kernel.sample_points(pose); borrowed[0]=Vector3.ZERO
	hull[0]=Vector3.INF
	check(kernel.sample_points(pose)==points,"caller edits cannot mutate the configured hull or later sample results")
	var valid_hull := PackedVector3Array([Vector3(-1,0,-2),Vector3(1,0,-2),Vector3(-1,0,2),Vector3(1,0,2)])
	var invalid_hulls := [PackedVector3Array(),PackedVector3Array([Vector3.INF]),PackedVector3Array([Vector3(33,0,0)])]
	var too_many := PackedVector3Array(); too_many.resize(17); invalid_hulls.append(too_many)
	for bad: PackedVector3Array in invalid_hulls:check(not kernel.configure(bad,500.0,.6),"invalid or unbounded hull is rejected before replacing its prior configuration")
	for bad: float in [-1.0,0.0,NAN,INF,100001.0]:check(not kernel.configure(valid_hull,bad,.6),"invalid mass is rejected atomically")
	check(not kernel.configure(valid_hull,500,0) and not kernel.configure(valid_hull,500,.6,-1) and not kernel.configure(valid_hull,500,.6,9.8,0) and not kernel.configure(valid_hull,500,.6,9.8,1.5,-1) and not kernel.configure(valid_hull,500,.6,9.8,1.5,2,INF),"invalid lift/draft/gravity/damping parameters cannot replace the working hull")
	check(kernel.sample_points(pose)==points and kernel.solve(pose,Vector3.ZERO,Vector3.ZERO,equilibrium)==stable,"all rejected configurations preserve the previous valid kernel outputs")
	for bad: PackedFloat64Array in [PackedFloat64Array(),PackedFloat64Array([.4,.4]),PackedFloat64Array([.4,.4,NAN,.4]),PackedFloat64Array([.4,.4,-1,.4])]:
		check(kernel.solve(pose,Vector3.ZERO,Vector3.ZERO,bad).is_empty(),"unavailable/incomplete water observations publish no partial force")
	var scaled := Transform3D(Basis.IDENTITY.scaled(Vector3(2,1,1)),pose.origin)
	var reflected := Transform3D(Basis.IDENTITY.scaled(Vector3(-1,1,1)),pose.origin)
	check(kernel.sample_points(scaled).is_empty() and kernel.sample_points(reflected).is_empty() and kernel.solve(scaled,Vector3.ZERO,Vector3.ZERO,equilibrium).is_empty(),"scaled/reflected body poses are refused before inconsistent hull forces")
	check(kernel.solve(pose,Vector3.INF,Vector3.ZERO,equilibrium).is_empty() and kernel.solve(pose,Vector3(201,0,0),Vector3.ZERO,equilibrium).is_empty() and kernel.solve(pose,Vector3.ZERO,Vector3(0,65,0),equilibrium).is_empty(),"nonfinite or unsupported body velocity cannot reach the solver")
	var other: RefCounted = ClassDB.instantiate("NativeVehicleBuoyancy")
	check(other.configure(valid_hull,1000,.6) and other.solve(pose,Vector3.ZERO,Vector3.ZERO,equilibrium)[0].is_equal_approx(stable[0]*2) and kernel.solve(pose,Vector3.ZERO,Vector3.ZERO,equilibrium)==stable,"independent per-body kernels have no global mutable hull state")
	check(not ResourceLoader.has_cached("res://addons/tf_ranger/car.tscn") and not ResourceLoader.has_cached("res://demo/world.gd"),"native buoyancy requires no Ranger, scene tree, input or game world")
	finish()
func finish() -> void:
	print("BOAT_BUOYANCY checks=",checks," failures=",failures)
	quit(int(failures>0))
