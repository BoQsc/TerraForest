# SPDX-License-Identifier: 0BSD
# Studio-only restoration of the survivor's first portrait. Original
# measurements and fitting data CC0-1.0, in millimetres. See PROVENANCE.md.
extends RefCounted

const JointFit=preload("joint_fit.gd")
const REST:=.095
const REFERENCE:="f8bb180fd375f149581bf6607bd9cb04d56f0a88"

# Front surface depth of Head_0 in 8cc709fd minus that in 95f5e04e.
# Sample the forward triangle at each row, from x=0 to 50 in 5 mm steps.
# Mirror the transverse profile. Skip the eye openings, the turn under
# the jaw and the edge of the scalp where the two UV charts meet.
const PROFILE_Y:=[42,32,24,17,13,9,3,-4,-8,-12,-17,-23,-29,-34,-38,-42,-46,-51,-56,-59,-62,-65.6,-69,-73,-77,-81,-85,-89,-92,-95,-98,-101,-105,-110]
const PROFILE_DELTA:=[
	[3.0,3.0,3.0,3.0,3.0,3.0,3.0,3.0,2.9,3.0,3.0],
	[1.9,1.8,1.8,1.8,1.8,1.9,1.9,1.9,1.9,2.0,2.3],
	[-0.9,-1.1,-1.3,-1.3,-1.2,-1.0,-0.9,-0.6,-0.4,-0.1,0.4],
	[-1.4,-1.9,-2.2,-2.2,-2.0,-1.5,-1.1,-0.6,-0.2,0.1,0.8],
	[-0.6,-1.1,-1.5,-1.5,-1.2,-0.7,-0.2,0.3,0.6,0.9,1.4],
	[1.0,0.4,-0.3,-0.6,-0.5,0.0,0.4,0.8,1.0,1.1,1.6],
	[3.1,2.4,1.2,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0],
	[2.1,1.7,0.8,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0],
	[0.8,0.6,0.1,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0],
	[-0.1,-0.1,-0.5,-1.1,-1.6,-1.7,-1.5,-1.4,-1.6,-1.8,-2.0],
	[-0.7,-0.6,-0.8,-1.6,-2.4,-2.7,-2.7,-2.6,-2.6,-2.5,-2.7],
	[-1.1,-0.9,-1.0,-1.8,-2.6,-3.1,-3.2,-3.0,-2.9,-2.7,-2.8],
	[-1.4,-1.2,-1.2,-1.8,-2.5,-2.7,-2.7,-2.4,-2.1,-2.1,-2.0],
	[-1.6,-1.5,-1.7,-1.9,-2.1,-2.1,-2.0,-1.6,-1.2,-1.0,-0.9],
	[-1.5,-1.6,-2.0,-1.9,-1.7,-1.6,-1.4,-0.9,-0.5,-0.2,-0.2],
	[-1.1,-1.2,-1.5,-1.2,-1.1,-1.2,-0.9,-0.4,0.1,0.4,0.3],
	[-0.9,-1.1,-1.1,-0.6,-0.3,-0.8,-0.6,0.0,0.4,0.7,0.6],
	[-1.2,-1.6,-1.2,-0.7,0.2,-0.2,-0.3,0.2,0.6,0.9,0.7],
	[-1.5,-2.0,-1.5,-1.2,0.2,0.2,-0.2,0.2,0.6,0.7,0.4],
	[-1.9,-2.2,-1.8,-1.5,-0.3,0.4,-0.1,0.1,0.3,0.4,0.0],
	[-2.0,-2.3,-2.0,-1.6,-0.7,0.5,-0.1,-0.3,-0.2,-0.3,-1.0],
	[-1.1,-1.3,-1.2,-1.0,-0.5,0.6,-0.3,-0.7,-0.9,-1.1,-2.5],
	[-1.1,-1.1,-1.0,-0.8,-0.7,-0.2,-0.5,-1.0,-1.5,-2.1,-3.9],
	[0.1,0.0,-0.1,-0.2,-0.4,-0.4,-0.7,-1.4,-2.0,-3.1,0.0],
	[0.4,0.4,0.1,0.0,-0.4,-0.6,-1.0,-1.7,-2.8,0.0,0.0],
	[0.1,0.1,-0.2,-0.3,-0.7,-1.0,-1.4,-2.5,0.0,0.0,0.0],
	[-2.7,-2.4,-2.7,-2.4,-2.4,-2.2,-2.3,-2.8,0.0,0.0,0.0],
	[-5.6,-5.1,-5.1,-4.3,-3.7,-2.8,-2.7,0.0,0.0,0.0,0.0],
	[-6.2,-5.7,-5.4,-4.3,-3.8,-3.7,0.0,0.0,0.0,0.0,0.0],
	[-5.9,-5.5,-5.2,-4.7,-4.5,-4.4,0.0,0.0,0.0,0.0,0.0],
	[-4.8,-4.5,-4.5,-3.8,-3.5,0.0,0.0,0.0,0.0,0.0,0.0],
	[-2.7,-2.5,-2.7,-2.3,-2.3,0.0,0.0,0.0,0.0,0.0,0.0],
	[-0.6,-0.5,-0.6,-0.7,-1.1,0.0,0.0,0.0,0.0,0.0,0.0],
	[0.0,0.0,-0.3,-0.3,-0.3,0.0,0.0,0.0,0.0,0.0,0.0],
]

static func _depth(x:float,y:float)->float:
	var k:=0
	while y<PROFILE_Y[k+1]:k+=1
	var col:=floori(x/5.)
	var f:=x/5.-col
	var upper:=lerpf(PROFILE_DELTA[k][col],PROFILE_DELTA[k][col+1],f)
	var lower:=lerpf(PROFILE_DELTA[k+1][col],PROFILE_DELTA[k+1][col+1],f)
	return lerpf(upper,lower,inverse_lerp(PROFILE_Y[k],PROFILE_Y[k+1],y))

static func build(reference:ArrayMesh)->ArrayMesh:
	var mesh:=reference.duplicate() as ArrayMesh
	var id:=mesh.surface_find_by_name("Head_0")
	var rows:=mesh.surface_get_arrays(id)
	var src:PackedVector3Array=rows[Mesh.ARRAY_VERTEX]
	var points:=src.duplicate()
	var rest:PackedFloat32Array=rows[Mesh.ARRAY_CUSTOM0]
	var chart:PackedVector2Array=rows[Mesh.ARRAY_TEX_UV2]
	var border:={}
	for p in mesh.surface_get_arrays(mesh.surface_find_by_name("Head_1"))[Mesh.ARRAY_VERTEX]:
		border[p]=true
	for i in src.size():
		if chart[i].x>1.5 or border.has(src[i]):continue
		# Work from the authored face before the studio jaw adjustment.
		# Keep the neck roll, jaw hinge, jaw width and throat attachments.
		var x:=absf(rest[4*i])*1000.
		var y:=rest[4*i+1]*1000.
		var z:=rest[4*i+2]*1000.
		if x>=50. or y>=42. or y<=-110. or z>=-36.:continue
		var strength:=smoothstep(36.,63.,-z)*(1.-smoothstep(39.,50.,x))
		strength*=smoothstep(-110.,-97.,y)*(1.-smoothstep(32.,42.,y))
		strength*=smoothstep(1.,1.43,Vector2((x-31.5)/17.,(y+1.6)/8.1).length())
		# Fade before the depth rays start hitting the side of the
		# neck. A hard cutoff here leaves a diagonal crease on the jaw.
		var jaw_edge:=clampf(51.+.86*(y+70.),23.,51.)
		strength*=1.-smoothstep(jaw_edge-17.,jaw_edge,x)
		var target:=z-_depth(x,y)
		# The original lip contact line rises .55 mm at the corners.
		# Set it level at rest, leaving the skin above the eyes relaxed.
		var level:=.78*minf(1.,x*x/625.)*JointFit.bell(x,22.,15.)*JointFit.bell(y,-65.6,8.)
		points[i].y-=level*strength*.001
		points[i].z=lerpf(src[i].z,target*.001,strength)
	rows[Mesh.ARRAY_NORMAL]=JointFit._normals(src,points,rows[Mesh.ARRAY_INDEX],rows[Mesh.ARRAY_NORMAL])
	rows[Mesh.ARRAY_VERTEX]=points
	var material:=_with_lids(mesh.surface_get_material(id))
	mesh.surface_remove(id)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var last:=mesh.get_surface_count()-1
	mesh.surface_set_name(last,"Head_0")
	mesh.surface_set_material(last,material)
	return mesh

# The lab's neck shader drives a rigid mesh in head space. In this
# skinned copy the authored positions are in CUSTOM0. Sweep the lids
# over the same 14 mm spheres, then rotate just the offset with the head.
static func _with_lids(source:ShaderMaterial)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	var code:=source.shader.code
	mat.shader=Shader.new()
	mat.shader.code=code.get_slice("void vertex()",0)+"""
instance uniform vec2 lid_pose = vec2(0.);
instance uniform vec3 lid_up = vec3(0.,1.,0.);
instance uniform vec3 lid_front = vec3(0.,0.,-1.);
void vertex() {
    rest_position = CUSTOM0.xyz;
    lid_skin = 0.;
    if (UV2.x > 1.5) {
        float follow = UV2.x - 3.;
        float unfold = smoothstep(.005, .15, follow) * lid_pose.x;
        float inner = 1. - smoothstep(.019,.024,abs(rest_position.x));
        lid_skin = COLOR.a * max(unfold,inner);
        COLOR.a = 1. + .24*inner;
        float rise = UV2.y*lid_pose.x + abs(follow)*(follow>0. ? 1. : .40)*lid_pose.y*(1.-lid_pose.x);
        float x = abs(rest_position.x)*1000. - 31.5;
        float y = rest_position.y*1000. + 1.;
        float r2 = 196. - x*x;
        float forward = sqrt(max(r2-(y+rise)*(y+rise),0.)) - sqrt(max(r2-y*y,0.));
        VERTEX += (lid_up*rise + lid_front*forward)*.001;
        rest_position.yz += vec2(rise,-forward)*.001;
        vec3 right_axis = cross(lid_front,lid_up);
        vec3 closed = normalize(right_axis*sign(rest_position.x)*x + lid_up*(y+rise) + lid_front*13.);
        NORMAL = normalize(mix(NORMAL,closed,.82*unfold));
        UV2 = vec2(0.);
    }
}
void fragment()"""+code.get_slice("void fragment()",1)
	for key in [&"skin",&"atlas",&"roughness"]:mat.set_shader_parameter(key,source.get_shader_parameter(key))
	return mat

static func look(model:Skeleton3D,direction:Vector2,blink:float)->void:
	var closure:=lerpf(REST,1.,clampf(blink,0.,1.))
	for eye in model.get_node("Eyes").get_children():
		var side:=signf(eye.position.x)
		var turn:=.013*side-direction.x
		eye.basis=Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,direction.y)
		eye.set_instance_shader_parameter(&"eye_pose",Vector4(turn,direction.y,closure,side))
	model.body.set_instance_shader_parameter(&"lid_pose",Vector2(closure,direction.y*6.5))
	orient(model)

static func orient(model:Skeleton3D)->void:
	var skull:=model.get_bone_global_pose(model.joints.Head).basis
	model.body.set_instance_shader_parameter(&"lid_up",skull.y)
	model.body.set_instance_shader_parameter(&"lid_front",-skull.z)
