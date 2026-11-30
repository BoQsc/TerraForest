# SPDX-License-Identifier: 0BSD
extends RigidBody3D
## Scene/input coordination only. Bounded hull forces come from the shared
## native solver; Godot owns collision response and position integration.
const State = preload("boat_state.gd")
@export_file("*.json") var definition := "rowboat.json"
var boat_name := "Rowboat"
var paint := Color(.3,.16,.07,1)
var waiting := false
var _queries: RefCounted
var _hull: RefCounted
var _probes := PackedVector3Array()
var _definition := {}
var _gravity := 0.0
var _hull_mass := 0.0
var _local_controls := false
var _throttle := 0.0
var _steering := 0.0
var _thrust := 0.0
var _turn := 0.0
var _held_pose := Transform3D.IDENTITY
var _held_linear := Vector3.ZERO
var _held_angular := Vector3.ZERO
var _material: StandardMaterial3D

func bind_world_queries(queries: RefCounted) -> bool:
	var path: String = definition if definition.is_absolute_path() else get_script().resource_path.get_base_dir().path_join(definition)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("probes") is Array or data.probes.size()>16: return false
	var points := PackedVector3Array()
	for point: Variant in data.probes:
		if not point is Array or point.size()!=3: return false
		for coordinate: Variant in point:
			if not coordinate is float and not coordinate is int: return false
		points.append(Vector3(point[0],point[1],point[2]))
	for field: String in ["mass","draft","lift","drag","angular_drag","thrust","steering"]:
		if not data.get(field) is float and not data.get(field) is int: return false
		if not is_finite(data[field]): return false
	if data.thrust<0 or data.thrust>10000 or data.steering<0 or data.steering>10000: return false
	var hull: RefCounted = ClassDB.instantiate("NativeVehicleBuoyancy")
	if hull==null: return false
	_queries=queries; _hull=hull; _probes=points; _definition=data
	mass=data.mass; _thrust=data.thrust; _turn=data.steering
	if not _configure_hull(float(ProjectSettings.get_setting("physics/3d/default_gravity",9.8))*gravity_scale): return false
	center_of_mass_mode=CENTER_OF_MASS_MODE_CUSTOM; center_of_mass=Vector3.ZERO
	custom_integrator=true; can_sleep=false
	_material=StandardMaterial3D.new(); _material.roughness=.85
	for node: MeshInstance3D in find_children("*","MeshInstance3D",true,false): node.material_override=_material
	set_paint(paint); reset_motion(global_transform)
	return queries!=null

func _configure_hull(gravity: float) -> bool:
	if not _hull.configure(_probes,mass,_definition.draft,gravity,_definition.lift,_definition.drag,_definition.angular_drag): return false
	_gravity=gravity; _hull_mass=mass; return true

func set_paint(value: Color) -> bool:
	if not State.valid_paint(value): return false
	paint=value
	if _material!=null: _material.albedo_color=paint
	return true

## Trusted local authority input. A network adapter authenticates the actor at
## its existing command boundary; this body never reads a remote identity.
func set_drive(throttle: float, steering: float) -> bool:
	if not is_finite(throttle) or not is_finite(steering) or absf(throttle)>1 or absf(steering)>1: return false
	_throttle=throttle; _steering=steering
	return true

func set_controls_enabled(enabled: bool) -> void:
	_local_controls=enabled
	if not enabled: set_drive(0,0)

func reset_motion(pose: Transform3D) -> void:
	_held_pose=pose; _held_linear=Vector3.ZERO; _held_angular=Vector3.ZERO; waiting=false

func _physics_process(_delta: float) -> void:
	if _local_controls:
		set_drive(float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S)),float(Input.is_physical_key_pressed(KEY_A))-float(Input.is_physical_key_pressed(KEY_D)))

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _queries==null or _hull==null: return
	var pose := _held_pose if waiting else state.transform
	var response: Dictionary = _queries.water_samples(_hull.sample_points(pose))
	var gravity := state.total_gravity
	var supported_gravity := gravity.is_finite() and is_zero_approx(gravity.x) and is_zero_approx(gravity.z) and gravity.y<0
	if supported_gravity and (not is_equal_approx(_gravity,-gravity.y) or not is_equal_approx(_hull_mass,mass)):
		supported_gravity=_configure_hull(-gravity.y)
	var available: bool = supported_gravity and response.ok and _queries.collision_ready(AABB(pose.origin-Vector3(2,1,2.5),Vector3(4,2,5)))
	var linear := _held_linear if waiting else state.linear_velocity
	var angular := _held_angular if waiting else state.angular_velocity
	var forces: PackedVector3Array = _hull.solve(pose,linear,angular,response.depths) if available else PackedVector3Array()
	if forces.size()!=2:
		waiting=true; state.transform=_held_pose
		state.linear_velocity=Vector3.ZERO; state.angular_velocity=Vector3.ZERO
		return
	if waiting:
		state.transform=_held_pose; state.linear_velocity=_held_linear; state.angular_velocity=_held_angular
	waiting=false
	# Custom force integration runs once here. The native engine applies gravity,
	# damping, collision impulses and transforms; no second pose integrator runs.
	state.integrate_forces()
	var propulsion := pose.basis.z*_thrust*_throttle
	var steering := Vector3.UP*_turn*_steering
	# Dry ground receives no paddle thrust; the hull solver supplies zero lift.
	if response.depths.is_empty() or forces[0].y<=0: propulsion=Vector3.ZERO; steering=Vector3.ZERO
	state.linear_velocity+=(forces[0]+propulsion)*state.inverse_mass*state.step
	state.angular_velocity+=state.inverse_inertia_tensor*(forces[1]+steering)*state.step
	_held_pose=state.transform; _held_linear=state.linear_velocity; _held_angular=state.angular_velocity
