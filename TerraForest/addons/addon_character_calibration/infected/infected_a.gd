# SPDX-License-Identifier: 0BSD
# Candidate A. One immutable material set per dressed archetype.
extends "civilian.gd"

const Portrait = preload("portrait.gdshader")
const Eye = preload("clouded.gdshader")
const Fabric = preload("fabric.gdshader")
const Hands = preload("hands.gdshader")
var _overrides := {}
var _eye := ShaderMaterial.new()

# Drop the chin in head-local space before the standard skin weights are built.
# Both portrait charts share the same deformation at their boundaries.
func _surface(label:String, mesh:ArrayMesh, surface:int) -> void:
	if label != "Head":
		super._surface(label, mesh, surface)
		return
	if surface != 0: return
	var head := ArrayMesh.new()
	for i in mesh.get_surface_count():
		if mesh.surface_get_name(i) == "Cap": continue
		var arrays := mesh.surface_get_arrays(i)
		var points:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in points.size():
			var p := points[v]
			var jaw := smoothstep(.057,.071,-p.y) * (1.-smoothstep(.107,.164,-p.y))
			jaw *= smoothstep(.018,.083,-p.z)
			var hollow := exp(-pow((p.y+.069)/.006,2)-pow(p.x/.022,2))
			p.z += .004*jaw + .006*hollow*smoothstep(.04,.07,-p.z)
			p.y -= .012*jaw
			points[v] = p
		arrays[Mesh.ARRAY_VERTEX] = points
		head.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		head.surface_set_material(i,mesh.surface_get_material(i))
	# Bind the two portrait charts once on the first head call.
	for i in head.get_surface_count():
		super._surface(label, head, i)

func build() -> bool:
	if not super.build(): return false
	_eye.shader = Eye
	for i in geometry.get_surface_count():
		var label := geometry.surface_get_name(i)
		var original := geometry.surface_get_material(i)
		var layer := ShaderMaterial.new()
		match label:
			"Head_0", "Head_1":
				layer.shader = Portrait
				for key in [&"skin", &"atlas"]:
					layer.set_shader_parameter(key, original.get_shader_parameter(key))
			"HandL_0", "HandR_0":
				layer.shader = Hands
				for key in [&"skin", &"detail"]:
					layer.set_shader_parameter(key, original.get_shader_parameter(key))
			"UpperArmL_0", "Torso_1":
				layer.shader = Fabric
				layer.set_shader_parameter(&"cloth", original.albedo_texture)
				layer.set_shader_parameter(&"sleeve", label == "UpperArmL_0")
			_: continue
		_overrides[i] = layer
	return _overrides.size() == 6

func instantiate_actor() -> Skeleton3D:
	var actor := super.instantiate_actor()
	if actor == null: return null
	actor.name = "InfectedA"
	var skin := actor.get_node("Skin") as MeshInstance3D
	for i in _overrides: skin.set_surface_override_material(i, _overrides[i])
	for eye in ["Eyes/EyeL", "Eyes/EyeR"]:
		actor.get_node(eye).material_override = _eye
	return actor
