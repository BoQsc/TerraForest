# SPDX-License-Identifier: 0BSD
extends Resource
## Immutable CPU mesh data for a declared model; mutable anatomy stays per actor.
@export var source_model:PackedScene:
	set(value):
		source_model=value
		_cache=null
		_invalidated=false
		_render_invalidated=false
		_refresh_needed=false
		_render_sources.clear()
		if value==null:return
		# Watch the imported resources as soon as the bundle loads, including
		# edits before its first actor. SceneState access creates no scene nodes.
		var state:=value.get_state()
		for node in state.get_node_count():
			for property in state.get_node_property_count(node):
				var resource:Variant=state.get_node_property_value(node,property)
				if resource is Mesh or resource is Skin:
					if not resource.changed.is_connected(_source_changed):resource.changed.connect(_source_changed)
					if resource is Mesh:
						_render_sources[resource.resource_path]=resource
						for surface in resource.get_surface_count():
							var material:Material=resource.surface_get_material(surface)
							_watch_render_resource(material)
							if material is StandardMaterial3D:
								_watch_render_resource(material.albedo_texture)
								_watch_render_resource(material.normal_texture)
@export var data:Dictionary={}
@export var render_packets:Dictionary={}
@export var merged_render:Dictionary={}
var _render_sources:Dictionary={}
var _render_invalidated:=false
var _cache:RefCounted
var _invalidated:=false
var _refresh_needed:=false
var last_prepare_us:=0
var last_readback_us:=0

func _watch_render_resource(resource:Resource)->void:
	if resource!=null and not resource.changed.is_connected(_render_changed):resource.changed.connect(_render_changed)

func _render_changed()->void:
	_render_invalidated=true

func has_merged_render()->bool:
	return not _invalidated and not _render_invalidated and not merged_render.is_empty()

func merged_render_packet(mesh:Mesh,watched_materials:Dictionary={})->Dictionary:
	if not has_merged_render() or _render_sources.get(mesh.resource_path)!=mesh:return {}
	var result:Dictionary=merged_render.get(mesh.resource_path,{})
	if result.is_empty():return {}
	var rendered:ArrayMesh=result.mesh
	# Preserve the live preparation path's invalidation, without regenerating
	# immutable textures, meshes or LODs during actor admission.
	if not rendered.changed.is_connected(mesh.emit_changed):rendered.changed.connect(mesh.emit_changed)
	var material:ShaderMaterial=rendered.surface_get_material(0)
	# Parts share one material. Resolve its six texture arrays once per
	# admission, keeping the per-mesh invalidation above for every part.
	if watched_materials.has(material):return result
	watched_materials[material]=true
	_watch_render_resource(material)
	_watch_render_resource(material.shader)
	for family:String in ["colors","normals"]:
		for size:int in [256,512,1024]:_watch_render_resource(material.get_shader_parameter(family+str(size)))
	return result

func _source_changed()->void:
	_invalidated=true
	_refresh_needed=true
	# Keep the previous native listener alive until this signal emission ends.
	# Preparation replaces it later, after all asset invalidation callbacks run.

func statistics()->Dictionary:
	var result:Dictionary=_cache.geometry_stats() if _cache!=null else {}
	result["invalidated"]=_invalidated
	result["preparation_us"]=last_prepare_us
	return result

func render_packet(mesh:Mesh)->Dictionary:
	# A duplicate can inherit a resource path without being the declared source.
	if _invalidated or _render_sources.get(mesh.resource_path)!=mesh:return {}
	var packet:Dictionary=render_packets.get(mesh.resource_path,{})
	var surfaces:int=mesh.get_surface_count()
	if packet.get("surfaces",[]).size()!=surfaces or packet.get("morphs",[]).size()!=surfaces or packet.get("formats",[]).size()!=surfaces:return {}
	for surface in surfaces:
		var arrays:Array=packet.surfaces[surface]
		if arrays.size()!=Mesh.ARRAY_MAX or not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:return {}
		if arrays[Mesh.ARRAY_VERTEX].size()!=mesh.surface_get_array_len(surface):return {}
		if packet.morphs[surface].size()!=mesh.get_blend_shape_count():return {}
		if mesh is ArrayMesh and packet.formats[surface]!=(mesh.surface_get_format(surface)&(4095<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)):return {}
	return packet

func prepare(skeleton:Skeleton3D,meshes:Dictionary,definitions:Dictionary)->RefCounted:
	last_prepare_us=0;last_readback_us=0
	if _cache!=null and not _refresh_needed and _cache.geometry_stats().valid:return _cache
	var began:=Time.get_ticks_usec()
	var next:RefCounted=ClassDB.instantiate("NativeZombieAnatomy")
	if next==null or not next.configure(definitions):return null
	if not next.set_hit_meshes(skeleton,meshes,null,{} if _invalidated else data):return null
	if next.fit_collision_shapes().size()!=15:return null
	last_readback_us=next.geometry_stats().readback_us
	last_prepare_us=Time.get_ticks_usec()-began
	_cache=next
	_refresh_needed=false
	return _cache
