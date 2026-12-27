extends RefCounted

const SCALE=.01
var active:=false
var entries:Dictionary={}
var materials:Dictionary={}
var held_supplies:=false
var _woodland:Shader

# Woodland meshes also serve as in-hand stone and sprigs. Specialise only
# the protected surface. The shared world shader, its textures and all
# pickup instances keep their original code, parameters and depth.
func _held_woodland(source:ShaderMaterial)->Material:
	if not _woodland:
		const START:="void vertex() {"
		if not source.shader.code.contains(START):return source
		_woodland=Shader.new()
		_woodland.code=source.shader.code.replace(START,
			"instance uniform float first_person_depth_scale = 1.0;\n"+START+"\n    Z_CLIP_SCALE = first_person_depth_scale;")
	var copy:=source.duplicate() as ShaderMaterial
	copy.shader=_woodland
	copy.set_shader_parameter("wind_strength",0.)
	materials[source]=copy
	return copy

func protected_material(source:Material)->Material:
	if materials.has(source):return materials[source]
	if source is BaseMaterial3D:
		var copy:BaseMaterial3D=source.duplicate()
		copy.use_z_clip_scale=true;copy.z_clip_scale=SCALE
		materials[source]=copy
		return copy
	if held_supplies and source is ShaderMaterial and source.shader \
			and source.shader.resource_path=="res://addons/world_ecosystem/woodland.gdshader":
		return _held_woodland(source)
	return source

func register(node:GeometryInstance3D)->void:
	if entries.has(node):return
	if node.has_signal("equipment_mesh_changed"):
		node.connect("equipment_mesh_changed",_capture.bind(node))
	_capture(node)

func _capture(node:GeometryInstance3D)->void:
	# Held models replace their mesh and clear overrides on an equip. Reapply
	# depth protection from the new surfaces without accumulating sort offsets.
	if entries.has(node):node.sorting_offset=entries[node].sorting
	var surfaces:Array=[]
	if node is MeshInstance3D and node.mesh!=null:
		for surface in node.mesh.get_surface_count():surfaces.append(node.get_surface_override_material(surface))
	entries[node]={"override":node.material_override,"surfaces":surfaces,"sorting":node.sorting_offset}
	apply(node)

func apply(node:GeometryInstance3D)->void:
	if not is_instance_valid(node):return
	var original:Dictionary=entries[node]
	node.sorting_offset=original.sorting+(64.0 if active else 0.0)
	node.material_override=protected_material(original.override) if active else original.override
	if node is MeshInstance3D and node.mesh!=null:
		for surface in mini(original.surfaces.size(),node.mesh.get_surface_count()):
			var source:Material=original.surfaces[surface]
			if active and original.override==null:
				if source==null:source=node.mesh.surface_get_material(surface)
				node.set_surface_override_material(surface,protected_material(source))
			else:node.set_surface_override_material(surface,source)
	# Skinned hands supply shaders on their mesh surfaces. Only the local
	# instance changes depth. The material and its joint uniforms stay shared.
	var shader_material:=original.override as ShaderMaterial
	if original.override==null and node is MeshInstance3D and node.mesh and node.mesh.get_surface_count():
		shader_material=node.get_active_material(0) as ShaderMaterial
	if shader_material and shader_material.shader and shader_material.shader.code.contains("first_person_depth_scale"):
		node.set_instance_shader_parameter("first_person_depth_scale",SCALE if active else 1.0)

func release(node:GeometryInstance3D)->void:
	if not entries.has(node):return
	if node.has_signal("equipment_mesh_changed"):node.disconnect("equipment_mesh_changed",_capture.bind(node))
	var previous:=active;active=false;apply(node);active=previous
	entries.erase(node)

func set_active(value:bool)->void:
	if active==value:return
	active=value
	for node:Variant in entries:
		if is_instance_valid(node):apply(node)

func dispose()->void:
	set_active(false)
	for node:Variant in entries.keys():
		if is_instance_valid(node):release(node)
	entries.clear();materials.clear()
	_woodland=null
