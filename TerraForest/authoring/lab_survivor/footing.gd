# SPDX-License-Identifier: 0BSD
# Execute the lab cloth vertex function once per stance in the isolated
# authoring process. Export triangles only. No shader runs in the GLB.
extends RefCounted

const LOWER = preload("res://addons/addon_character_calibration/anatomy/lower.gdshader")
const HEAD := """#version 450
layout(local_size_x=64) in;
layout(set=0, binding=0, std430) buffer Data { vec4 rows[]; };
#define left_thigh rows[0].xyz
#define right_thigh rows[1].xyz
#define left_calf rows[2]
#define right_calf rows[3]
#define foot_angles rows[4].xy
#define boot (rows[4].z > 0.5)
vec3 VERTEX, NORMAL;
vec4 COLOR;
"""
const TAIL := """
void main() {
    uint i = gl_GlobalInvocationID.x;
    if (i >= uint(rows[4].w)) return;
    uint j = 5u+3u*i;
    VERTEX = rows[j].xyz;
    NORMAL = rows[j+1].xyz;
    COLOR = rows[j+2];
    vertex();
    rows[j] = vec4(VERTEX,1.);
    rows[j+1] = vec4(NORMAL,0.);
    rows[j+2] = COLOR;
}
"""

static func stance(s, parts:Dictionary) -> Dictionary:
	var rd := RenderingServer.create_local_rendering_device()
	s.suite.check(rd!=null,"footing device")
	if not rd:return {}
	var source := RDShaderSource.new()
	var text:String = LOWER.code
	source.source_compute = HEAD + text.substr(text.find("mat2 pitch"),text.find("void fragment")-text.find("mat2 pitch")) + TAIL
	var spirv := rd.shader_compile_spirv_from_source(source)
	var error := spirv.get_stage_compile_error(RenderingDevice.SHADER_STAGE_COMPUTE)
	s.suite.check(error.is_empty(),"footing cloth "+error)
	if not error.is_empty():
		rd.free()
		return {}
	var shader := rd.shader_create_from_spirv(spirv)
	var pipeline := rd.compute_pipeline_create(shader)
	var result := {}
	for label in ["Pelvis","BootL","BootR"]:
		var part:MeshInstance3D = parts[label]
		var mesh := part.mesh.surface_get_arrays(0)
		var points:PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array = mesh[Mesh.ARRAY_NORMAL]
		var colors:PackedColorArray = mesh[Mesh.ARRAY_COLOR]
		var data := PackedVector4Array()
		for key in [&"left_thigh",&"right_thigh",&"left_calf",&"right_calf"]:
			var v = parts.Pelvis.get_instance_shader_parameter(key)
			data.append(Vector4(v.x,v.y,v.z,0.) if v is Vector3 else v)
		var rock:Vector2 = Vector2.ZERO if label=="Pelvis" else part.get_instance_shader_parameter(&"foot_angles")
		data.append(Vector4(rock.x,rock.y,float(label!="Pelvis"),points.size()))
		for i in points.size():
			var p := points[i]
			var n := normals[i]
			var col := colors[i]
			data.append(Vector4(p.x,p.y,p.z,1.))
			data.append(Vector4(n.x,n.y,n.z,0.))
			data.append(Vector4(col.r,col.g,col.b,col.a))
		var buffer := rd.storage_buffer_create(data.size()*16,data.to_byte_array())
		var uniform := RDUniform.new()
		uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		uniform.binding = 0
		uniform.add_id(buffer)
		var bindings := rd.uniform_set_create([uniform],shader,0)
		var commands := rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(commands,pipeline)
		rd.compute_list_bind_uniform_set(commands,bindings,0)
		rd.compute_list_dispatch(commands,ceili(points.size()/64.),1,1)
		rd.compute_list_end()
		rd.submit()
		rd.sync()
		var rows := rd.buffer_get_data(buffer).to_float32_array()
		for i in points.size():
			var j := 20+12*i
			points[i] = part.transform*Vector3(rows[j],rows[j+1],rows[j+2])
			normals[i] = part.basis*Vector3(rows[j+4],rows[j+5],rows[j+6])
			colors[i] = Color(rows[j+8],rows[j+9],rows[j+10])
			if not points[i].is_finite() or not normals[i].is_finite():
				s.suite.check(false,"nonfinite "+label)
				break
		mesh[Mesh.ARRAY_VERTEX] = points
		mesh[Mesh.ARRAY_NORMAL] = normals
		mesh[Mesh.ARRAY_COLOR] = colors
		result[label] = s.surface(mesh)
		rd.free_rid(bindings)
		rd.free_rid(buffer)
	rd.free_rid(pipeline)
	rd.free_rid(shader)
	rd.free()
	return result
