# SPDX-License-Identifier: 0BSD
# Reuse the same seeded particle fan. Only a fitted hatchet has a blade decal.
extends RefCounted

const COUNT := 56
const DURATION := .32
const HEEL := Vector3(.06359,.081904,0.)
const TOE := Vector3(.06359,.170422,0.)
var spray := MultiMeshInstance3D.new()
var stain:MeshInstance3D
var _flight := ShaderMaterial.new()
var _film:ShaderMaterial
var age := 0.
var bursts := 0
var pending := false
var _point := Vector3.ZERO
var _depth := 0.
var _bound := 0.

func _init(yard:Node,tool:MeshInstance3D=null) -> void:
	# Precompute independent samples without disturbing the encounter RNG.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7053
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2.,2.)
	drops.mesh = quad
	drops.instance_count = COUNT
	for i in COUNT:
		drops.set_instance_transform(i,Transform3D.IDENTITY)
		drops.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	_flight.shader = preload("hatchet_spray.gdshader")
	spray.multimesh = drops
	spray.material_override = _flight
	spray.custom_aabb = AABB(Vector3(-1.3,-1.8,-1.3),Vector3(2.6,3.1,2.6))
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	spray.hide()
	yard.add_child(spray)

	if not tool:return
	# Reuse the pickup surface so the film follows both bevels. Child
	# registration also gives it the yard's foreground depth correction.
	stain = MeshInstance3D.new()
	_film = ShaderMaterial.new()
	_film.shader = preload("hatchet_residue.gdshader")
	stain.mesh = tool.mesh
	stain.material_override = _film
	stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stain.hide()
	tool.add_child(stain)

func clear() -> void:
	pending = false
	spray.hide()
	if stain:stain.hide()
	bursts = 0

func release() -> void:
	clear()
	spray.queue_free()
	if stain:stain.queue_free()

func land(foe:CharacterBody3D,strength:=1.,eye_height:=0.) -> void:
	var hit = foe.impact
	var head:bool = hit.bone==foe.gait.joints.Head
	var trunk:bool = hit.bone==foe.gait.joints.Chest or hit.bone==foe.gait.joints.Pelvis
	_point = hit.point
	_depth = .134 if head else (.19 if trunk else .085)
	_bound = .16 if head or trunk else .037
	# Ragdoll queries give the outer skin directly. Keep the spray on
	# that part even if this stroke wakes a sleeping link.
	if hit.on_body:
		_depth = .021
		_bound = .024
	bursts += 1
	_flight.set_shader_parameter("strength",strength*(.88 if hit.on_body else (1. if head else (.82 if trunk else .69))))
	var stroke:Vector3 = hit.impulse.normalized()
	if hit.on_body:stroke = stroke.slide((foe.player.global_position+Vector3.UP*eye_height-_point).normalized())
	_flight.set_shader_parameter("stroke",stroke)
	_flight.set_shader_parameter("variation",float(bursts))
	_flight.set_shader_parameter("age",0.)
	age = 0.
	if not stain:
		# A joint can lie inside the mesh. Emerge on the side facing
		# the attacker and stay in world space as the camera moves.
		var outward:Vector3 = (foe.player.global_position+Vector3.UP*eye_height-_point).normalized()
		spray.global_position = _point+outward*_depth
		_flight.set_shader_parameter("outward",outward)
		spray.multimesh.visible_instance_count = clampi(roundi(COUNT*strength),12,COUNT)
		spray.show()
		return
	pending = true
	_film.set_shader_parameter("coats",minf(bursts,3.))
	stain.show()

# Sample once after the fitted elbow and wrist have been solved. Following
# the tool again on subsequent draws would pull the spray back to the eye.
func place(camera:Camera3D,tool:MeshInstance3D) -> void:
	pending = false
	var view := camera.get_camera_transform()
	var inverse := view.affine_inverse()
	var blade := inverse*tool.global_transform
	# The downward collision sweep can resolve below the visible edge.
	# Project the calibrated blade onto the near side of the struck part.
	# Limit the correction to that part, leaving damage and impulse intact.
	var local := inverse*_point
	var surface := local-local.limit_length(minf(_depth,local.length()*.38))
	var a := blade*HEEL
	var b := blade*TOE
	var edge := Geometry3D.get_closest_point_to_segment(surface,a*(surface.z/a.z),b*(surface.z/b.z))
	# A head contact can start under the brim and sweep to the neck.
	# Stay on the edge ray, moving deeper if needed to keep the burst
	# within the struck body part's reach of the resolved contact.
	var projected := surface+(edge-surface).limit_length(_bound)
	var axis := projected.normalized()
	var nearest := axis*local.dot(axis)
	var distance := sqrt(maxf(0.,.226*.226-nearest.distance_squared_to(local)))
	spray.global_position = view*(nearest+(projected-nearest).limit_length(distance))
	_flight.set_shader_parameter("outward",(view.origin-spray.global_position).normalized())
	spray.show()

func advance(dt:float) -> void:
	if not pending and not spray.visible:return
	age += dt
	if age>=DURATION:
		pending = false
		spray.hide()
	else:_flight.set_shader_parameter("age",age)
