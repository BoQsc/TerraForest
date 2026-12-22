# SPDX-License-Identifier: 0BSD
# Local CC0-1.0 cloth fit and walking poses. Uses the neutral study's
# continuous shoulder, corrective, elbows, forearms and welded hands.
extends RefCounted

const MANNEQUIN=preload("../mannequin.gd")
const PERIOD:=MANNEQUIN.STRIDE_LENGTH/MANNEQUIN.WALK_PACE
const CUFF:=.467
const JointFit=preload("joint_fit.gd")
var joint_fit:=false
var rig:Skeleton3D
var clothes:ArrayMesh
var arms:=MeshInstance3D.new()
var marks:=MeshInstance3D.new()
var track:=ShaderMaterial.new()
var ankles:=[Vector3.ZERO,Vector3.ZERO]
var _cloth:ShaderMaterial
var _skin:ShaderMaterial
var _charts:=[]
var _first_hand:=0
var _inset:=0.
var relaxed_posture:=false

func fit(model:Skeleton3D,refit:=false)->void:
	rig=model
	joint_fit=refit
	_inset=rig.INSET if rig.narrow_girdle else 0.
	var original:ArrayMesh=rig.geometry
	clothes=original.duplicate()
	for i in range(original.get_surface_count()-1,-1,-1):
		var part:=original.surface_get_name(i)
		if part.begins_with("UpperArm"):
			var flannel:StandardMaterial3D=original.surface_get_material(i)
			if not _cloth:
				_cloth=ShaderMaterial.new()
				_cloth.shader=Shader.new()
				_cloth.shader.code=FLANNEL
				_cloth.set_shader_parameter("plaid",flannel.albedo_texture)
			clothes.surface_remove(i)
		if part.begins_with("Hand"):
			_charts.push_front(original.surface_get_arrays(i))
			_skin=original.surface_get_material(i)
			clothes.surface_remove(i)
	if _inset>0.:_fit_vest()
	if joint_fit:JointFit.portrait(clothes)
	var study:ArrayMesh=rig.upper_body
	var src:=study.surface_get_arrays(0)
	var lowered:=study.surface_get_blend_shape_arrays(0)[0] as Array
	var mesh:=ArrayMesh.new()
	mesh.add_blend_shape("LowerArm")
	if joint_fit:
		mesh.add_blend_shape("Elbow_L")
		mesh.add_blend_shape("Elbow_R")
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var points:PackedVector3Array=src[Mesh.ARRAY_VERTEX]
	# The study appends the two original articulated hands in library
	# order. Match their charts through the entire shared wrist boundary.
	var lookup:=PackedInt32Array()
	for hand in _charts.size():
		var v:PackedVector3Array=_charts[hand][Mesh.ARRAY_VERTEX]
		for j in v.size():
			if absf(v[j].x)*1000.>=729.:lookup.append(hand*65536+j)
	_first_hand=points.size()-lookup.size()
	var faces:PackedInt32Array=src[Mesh.ARRAY_INDEX]
	var cloth:=PackedInt32Array()
	var skin:=PackedInt32Array()
	for i in range(0,faces.size(),3):
		var p:=(points[faces[i]]+points[faces[i+1]]+points[faces[i+2]])/3.
		# The vest covers the inner edge. Both materials use exactly the
		# same vertices at the rolled hem, including on a moving elbow.
		if absf(p.x)<.105 or p.y<1.307:continue
		var dst:=cloth if absf(p.x)+_inset<CUFF else skin
		for j in 3:dst.append(faces[i+j])
	_panel(mesh,src,lowered,cloth,lookup,true)
	_panel(mesh,src,lowered,skin,lookup,false)
	_charts.clear()
	arms.name="FittedArms"
	arms.mesh=mesh
	arms.skin=rig.body.skin
	arms.skeleton=NodePath("..")
	arms.custom_aabb=rig.body.custom_aabb
	rig.add_child(arms)
	arms.visible=false
	# Subtle moving calibration marks give the planted foot a fixed
	# reference even though the view travels with the model.
	var plane:=PlaneMesh.new()
	plane.size=Vector2(2.,2.)
	track.shader=Shader.new()
	track.shader.code=TRACK
	track.set_shader_parameter("spacing",MANNEQUIN.STRIDE_LENGTH*.25)
	plane.material=track
	marks.mesh=plane
	marks.name="StepMarks"
	marks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marks.position.y=.001
	rig.add_child(marks)
	marks.hide()

func _fit_vest()->void:
	# Adjust only the upper canvas and binding. Retain the centre zip,
	# pocket layout, authored UVs, weights and materials from the outfit.
	for i in range(clothes.get_surface_count()-1,-1,-1):
		var label:=clothes.surface_get_name(i)
		if not label.begins_with("Torso"):continue
		var rows:=clothes.surface_get_arrays(i)
		var mat:=clothes.surface_get_material(i)
		var points:PackedVector3Array=rows[Mesh.ARRAY_VERTEX]
		for j in points.size():
			var p:=points[j]
			var strap:=smoothstep(.085,.153,absf(p.x))*smoothstep(1.295,1.475,p.y)
			p.x-=signf(p.x)*_inset*.53*strap
			p.y-=.006*strap
			points[j]=p
		rows[Mesh.ARRAY_VERTEX]=points
		clothes.surface_remove(i)
		clothes.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows)
		var id:=clothes.get_surface_count()-1
		clothes.surface_set_name(id,label)
		clothes.surface_set_material(id,mat)

func _panel(mesh:ArrayMesh,src:Array,lowered:Array,indices:PackedInt32Array,lookup:PackedInt32Array,cloth:bool)->void:
	var v:=PackedVector3Array()
	var n:=PackedVector3Array()
	var down:=PackedVector3Array()
	var dn:=PackedVector3Array()
	var bones:=PackedInt32Array()
	var weights:=PackedFloat32Array()
	var uv:=PackedVector2Array()
	var pattern:=PackedVector2Array()
	var colors:=PackedColorArray()
	var palm:=PackedFloat32Array()
	var remap:=PackedInt32Array()
	remap.resize(src[Mesh.ARRAY_VERTEX].size())
	remap.fill(-1)
	var faces:=PackedInt32Array()
	for index in indices:
		if remap[index]!=-1:
			faces.append(remap[index])
			continue
		remap[index]=v.size()
		faces.append(v.size())
		for j in range(4*index,4*index+4):
			bones.append(src[Mesh.ARRAY_BONES][j])
			weights.append(src[Mesh.ARRAY_WEIGHTS][j])
		var p:Vector3=src[Mesh.ARRAY_VERTEX][index]
		var normal:Vector3=src[Mesh.ARRAY_NORMAL][index]
		var q:Vector3=lowered[Mesh.ARRAY_VERTEX][index]
		var low_normal:Vector3=lowered[Mesh.ARRAY_NORMAL][index]
		# Cloth, rolled cuff and skin atlas share the original distance
		# from the shoulder. The entire chain has moved inboard together.
		var x:=absf(p.x)+_inset
		var h:=p.y-1.45
		var angle:=atan2(p.z,h)
		# Dress the shoulder in its raised pattern. Add fabric ease to
		# both endpoints of the corrective, never to the underlying skin.
		var ease:=0.
		if x<.476:
			var slack:=exp(-pow((x-.394)/.051,2.))
			var fold:=slack*(.0028*sin(146.*x+2.6*sin(angle))+.0015*sin(248.*x-1.8*cos(angle)))
			var yoke:=smoothstep(.119,.19,x)*smoothstep(1.321,1.376,p.y)
			var roll:=smoothstep(.417,.433,x)*(1.-smoothstep(.457,.468,x))
			ease=yoke*((.0075+fold)*(1.-smoothstep(.458,.47,x))+.008*roll)
			if _inset>0.:
				var cap:=exp(-pow((x-.228)/.074,2.))
				var seam:=x+.028*cos(angle)-.219
				var crease:=exp(-pow(seam/.009,2.))
				var pull:=exp(-pow((x-.295)/.066,2.))*smoothstep(.12,.87,-cos(angle))
				ease+=yoke*(cap*(.001-.004*cos(angle))-.002*crease+.0018*pull*sin(104.*x+3.*angle))
		if joint_fit:ease*=1.-smoothstep(.405,.442,x)
		v.append(p+normal*ease)
		down.append(q+low_normal*ease)
		n.append(normal)
		dn.append(low_normal)
		if cloth:
			var depth:=clampf(1.-smoothstep(.156,.30,x),0.,1.)
			uv.append(Vector2(p.z,h+.027*depth))
			pattern.append(Vector2(x+.21*depth*h,x-.004*sin(angle)*smoothstep(.395,.433,x)))
		elif index>=_first_hand:
			var id:=lookup[index-_first_hand]
			var chart:Array=_charts[id/65536]
			var j:=id%65536
			uv.append(chart[Mesh.ARRAY_TEX_UV][j])
			colors.append(chart[Mesh.ARRAY_COLOR][j])
			for k in range(4*j,4*j+4):palm.append(chart[Mesh.ARRAY_CUSTOM0][k])
		else:
			var a:=p.z/maxf(.001,Vector2(p.z,h).length())
			# Forearm and palm share the 1024 × 1536 hand atlas.
			uv.append(Vector2(530.+165.*a*(.82+.18*a*a),1136.+(.764-x)*1120.)/Vector2(1024.,1536.))
			colors.append(Color(.638,.608,.646,1.))
			palm.append_array(PackedFloat32Array([p.z*1000.,(x-.764)*1000.,h*1000.,0.]))
	var rows:=[]
	var shape:=[]
	rows.resize(Mesh.ARRAY_MAX)
	shape.resize(Mesh.ARRAY_MAX)
	rows[Mesh.ARRAY_VERTEX]=v
	rows[Mesh.ARRAY_NORMAL]=n
	rows[Mesh.ARRAY_INDEX]=faces
	rows[Mesh.ARRAY_BONES]=bones
	rows[Mesh.ARRAY_WEIGHTS]=weights
	rows[Mesh.ARRAY_TEX_UV]=uv
	var flags:=0
	if cloth:rows[Mesh.ARRAY_TEX_UV2]=pattern
	else:
		rows[Mesh.ARRAY_COLOR]=colors
		rows[Mesh.ARRAY_CUSTOM0]=palm
		flags=Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	shape[Mesh.ARRAY_VERTEX]=down
	shape[Mesh.ARRAY_NORMAL]=dn
	var shapes:=JointFit.panels(rows,shape,_inset,cloth) if joint_fit else [shape]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows,shapes,{},flags)
	var surface:=mesh.get_surface_count()-1
	mesh.surface_set_name(surface,"Plaid" if cloth else "Skin")
	mesh.surface_set_material(surface,_cloth if cloth else _skin)

const TRACK:="""
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform float travel;
uniform float spacing;
varying vec2 ground;
void vertex() { ground=VERTEX.xz; }
void fragment() {
    vec2 grid=(ground-vec2(0.,travel))/spacing;
    vec2 dist=abs(fract(grid+.5)-.5)/max(fwidth(grid),vec2(.0001));
    float line=1.-smoothstep(.20,1.05,min(dist.x,dist.y));
    ALBEDO=vec3(.014,.028,.034);
    ALPHA=.22*line*(1.-smoothstep(.46,.79,length(ground)));
}
"""

const FLANNEL:="""
shader_type spatial;
uniform sampler2D plaid : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
void fragment() {
    float x=UV2.x;
    float hem=UV2.y;
    float a=atan(UV.x,UV.y);
    float repeat=6.0/6.28318530718;
    vec2 weave=vec2(a*repeat+.14,x/.056+.36);
    // Differentiate the continuous direction, including across the inner seam.
    vec2 grad=vec2(UV.y,-UV.x)*repeat/max(dot(UV,UV),.00001);
    vec3 fabric=textureGrad(plaid,weave,vec2(dot(grad,dFdx(UV)),dFdx(weave.y)),
                                      vec2(dot(grad,dFdy(UV)),dFdy(weave.y))).rgb;
    float shade=1.-.29*exp(-abs(hem-.427)*490.)-.22*exp(-abs(hem-.459)*690.);
    shade*=1.-.21*smoothstep(.458,.466,hem);
    shade+=.14*exp(-abs(hem-.431)*520.)+.08*exp(-abs(hem-.456)*630.);
    shade*=1.-.10*smoothstep(.35,.414,x)*(.5+.5*cos(x*217.+sin(a)*2.));
    ALBEDO=fabric*shade;
    ROUGHNESS=.89;
}
"""

func dress()->void:
	rig.body.mesh=clothes
	rig.get_node("Eyes").visible=true
	arms.show()

func reset()->void:
	arms.hide()
	marks.hide()
	rig.reset_bone_poses()

func stand(amount:float)->void:
	marks.hide()
	rig.reset_bone_poses()
	rig.set_stance(amount)
	arms.set_blend_shape_value(0,amount)
	if relaxed_posture and amount>0.:
		_carry(Quaternion.IDENTITY,0.,0.,amount)
	if joint_fit:_elbows(amount)
	rig.force_update_all_bone_transforms()

func _elbows(stance:float)->void:
	# All three shapes include the same shoulder correction. Share its
	# weight between them so flexing one arm never moves the other.
	var left:=rig.get_bone_pose_rotation(rig.joints.Forearm_L)
	var right:=rig.get_bone_pose_rotation(rig.joints.Forearm_R)
	var l:=clampf((-2.*atan2(left.y,left.w)-.23)*2.6,0.,stance)
	var r:=clampf((2.*atan2(right.y,right.w)-.23)*2.6,0.,stance-l)
	arms.set_blend_shape_value(0,stance-l-r)
	arms.set_blend_shape_value(1,l)
	arms.set_blend_shape_value(2,r)

# Absolute inclinations in character space. Let the ribcage and base of
# the neck come forward, then balance the skull independently. The leg
# solver still owns the pelvis and both feet.
func _carry(pelvis:Quaternion,a:float,motion:float,weight:float)->void:
	var j:Dictionary=rig.joints
	var shift:=sin(a-.13)*motion
	var turn:=cos(a-.17)*motion
	var load:=sin(2.*a-.4)*motion
	var lumbar:=Quaternion(Vector3.BACK,-.012*shift)*Quaternion(Vector3.UP,-.035*cos(a-.07)*motion)*Quaternion(Vector3.RIGHT,.025-.04*motion-.014*load)
	var spine:=Quaternion(Vector3.BACK,.016*shift)*Quaternion(Vector3.UP,.036*turn)*Quaternion(Vector3.RIGHT,-.062-.026*motion-.018*load)
	var chest:=Quaternion(Vector3.BACK,.012+.035*shift)*Quaternion(Vector3.UP,.103*turn)*Quaternion(Vector3.RIGHT,-.126-.034*motion-.021*sin(2.*a-.75)*motion)
	var neck:=Quaternion(Vector3.BACK,.014*shift)*Quaternion(Vector3.UP,.051*cos(a-.34)*motion)*Quaternion(Vector3.RIGHT,-.226-.022*motion-.017*sin(2.*a-1.)*motion)
	var head:=Quaternion(Vector3.BACK,.008*shift)*Quaternion(Vector3.UP,.021*cos(a-.5)*motion)*Quaternion(Vector3.RIGHT,-.042-.013*sin(2.*a-1.24)*motion)
	rig.set_bone_pose_rotation(j.Lumbar,Quaternion.IDENTITY.slerp(pelvis.inverse()*lumbar,weight))
	rig.set_bone_pose_rotation(j.Spine,Quaternion.IDENTITY.slerp(lumbar.inverse()*spine,weight))
	rig.set_bone_pose_rotation(j.Chest,Quaternion.IDENTITY.slerp(spine.inverse()*chest,weight))
	rig.set_bone_pose_rotation(j.Neck,Quaternion.IDENTITY.slerp(chest.inverse()*neck,weight))
	rig.set_bone_pose_rotation(j.Head,Quaternion.IDENTITY.slerp(neck.inverse()*head,weight))
	for side in [-1.,1.]:
		var tag:="_L" if side<0. else "_R"
		var clavicle:int=j["Clavicle"+tag]
		# Follow the opposite foot. The elbow and wrist reach their
		# extremes slightly later than the shoulder.
		var reach:float=side*motion*cos(a-.23)
		var glide:=Quaternion(Vector3.UP,(side*.055+.042*turn)*weight)*Quaternion(Vector3.BACK,side*(-.047+.015*reach)*weight)
		rig.set_bone_pose_rotation(clavicle,glide*rig.get_bone_pose_rotation(clavicle))
		var swing:=Quaternion(Vector3.RIGHT,(.092+.029*motion+.294*reach)*weight)*Quaternion(Vector3.BACK,side*(.041+.026*motion)*weight)
		var upper:int=j["UpperArm"+tag]
		var cap:int=j["Deltoid"+tag]
		rig.set_bone_pose_rotation(upper,swing*rig.get_bone_pose_rotation(upper))
		rig.set_bone_pose_rotation(cap,Quaternion.IDENTITY.slerp(swing,.52)*rig.get_bone_pose_rotation(cap))
		var forearm:int=j["Forearm"+tag]
		var bend:=Quaternion(Vector3.UP,(.061*side+.135*motion*cos(a-.55))*weight)
		rig.set_bone_pose_rotation(forearm,rig.get_bone_pose_rotation(forearm)*bend)
		var hand:int=j["Hand"+tag]
		var wrist:=Quaternion(Vector3.UP,(-.03*side+.067*motion*cos(a-.81))*weight)
		rig.set_bone_pose_rotation(hand,rig.get_bone_pose_rotation(hand)*wrist)

# One complete left and right step. In the first half of each foot's
# cycle the boot is fixed on the moving ground. The return curve meets
# that contact with the same velocity at both ends.
func walk(seconds:float)->void:
	var t:=fposmod(seconds/PERIOD,1.)
	marks.show()
	track.set_shader_parameter("travel",t*MANNEQUIN.STRIDE_LENGTH)
	var a:=t*TAU
	var lead:=cos(a)
	var transfer:=sin(a)
	var bob:=cos(2.*a)
	var hip:=Vector3(.021*transfer,.936-.032*bob,0.)
	var pelvis:=Quaternion(Vector3.BACK,-.032*transfer)*Quaternion(Vector3.UP,.071*lead)
	if relaxed_posture:
		# Right foot supports the first half-cycle. Its hip advances on
		# contact, with weight settling over it through mid-stance.
		hip=Vector3(.026*sin(a+.08),.934-.026*cos(2.*a-.08),0.)
		pelvis=Quaternion(Vector3.BACK,.037*transfer)*Quaternion(Vector3.UP,.087*lead)*Quaternion(Vector3.RIGHT,-.062+.012*sin(2.*a))
	rig.set_stance(1.)
	arms.set_blend_shape_value(0,1.)
	var j:Dictionary=rig.joints
	rig.set_bone_pose_position(j.Pelvis,hip)
	rig.set_bone_pose_rotation(j.Pelvis,pelvis)
	# The upper body follows the opposite foot, half a cycle later.
	if relaxed_posture:_carry(pelvis,a+PI,1.,1.)
	else:_upright(pelvis,a,transfer,lead,bob)
	if joint_fit:_elbows(1.)
	_legs(t,hip,pelvis)
	rig.force_update_all_bone_transforms()

func _upright(pelvis:Quaternion,a:float,transfer:float,lead:float,bob:float)->void:
	var j:Dictionary=rig.joints
	var chest:=Quaternion(Vector3.BACK,.025*transfer)*Quaternion(Vector3.RIGHT,-.067)*Quaternion(Vector3.UP,-.099*lead)
	var twist:=pelvis.inverse()*chest
	rig.set_bone_pose_rotation(j.Lumbar,Quaternion.IDENTITY.slerp(twist,.25))
	rig.set_bone_pose_rotation(j.Spine,Quaternion.IDENTITY.slerp(twist,.4))
	rig.set_bone_pose_rotation(j.Chest,Quaternion.IDENTITY.slerp(twist,.35))
	var level:=chest.inverse()*Quaternion(Vector3.RIGHT,-.018+.012*bob)*Quaternion(Vector3.UP,-.016*lead)
	rig.set_bone_pose_rotation(j.Neck,Quaternion.IDENTITY.slerp(level,.63))
	rig.set_bone_pose_rotation(j.Head,Quaternion.IDENTITY.slerp(level,.37))
	for i in 2:
		var s:float=-1. if i==0 else 1.
		var tag:="_L" if i==0 else "_R"
		var beat:=s*cos(a-.16)
		var upper:int=j["UpperArm"+tag]
		var cap:int=j["Deltoid"+tag]
		var forearm:int=j["Forearm"+tag]
		var swing:=Quaternion(Vector3.RIGHT,-.29*beat)*Quaternion(Vector3.BACK,(.035+.014*absf(transfer))*s)
		rig.set_bone_pose_rotation(upper,swing*rig.get_bone_pose_rotation(upper))
		rig.set_bone_pose_rotation(cap,Quaternion.IDENTITY.slerp(swing,.52)*rig.get_bone_pose_rotation(cap))
		var flex:=.067-.11*s*cos(a-.55)
		rig.set_bone_pose_rotation(forearm,rig.get_bone_pose_rotation(forearm)*Quaternion(Vector3.UP,s*flex))
		var hand:int=j["Hand"+tag]
		rig.set_bone_pose_rotation(hand,rig.get_bone_pose_rotation(hand)*Quaternion(Vector3.UP,s*.052*cos(a-.74)))

func _legs(t:float,hip:Vector3,pelvis:Quaternion)->void:
	var j:Dictionary=rig.joints
	for i in 2:
		var s:float=-1. if i==0 else 1.
		var tag:="_L" if i==0 else "_R"
		var u:=fposmod(t+(.5 if i==0 else 0.),1.)
		var airborne:=maxf(0.,2.*u-1.)
		var lift:=sin(PI*airborne)
		var travel:=MANNEQUIN.STRIDE_LENGTH*(u-.25-smoothstep(0.,1.,airborne))
		var clearance:=.092*(1.+.26*cos(PI*airborne)) if relaxed_posture else .085
		var ankle:=Vector3(s*(.108+.009*lift),.09+clearance*lift,travel)
		var start:=hip+pelvis*Vector3(.098*s,0.,0.)
		var axis:=(ankle-start).normalized()
		var pole:=Vector3(.145*s,0.,-1.).slide(axis).normalized()
		var thigh:=Vector3(.005*s,-.45,-.014)
		var shin:=Vector3(.005*s,-.44,.014)
		var length:=start.distance_to(ankle)
		var along:=(length*length+thigh.length_squared()-shin.length_squared())/(2.*length)
		var knee:=start+axis*along+pole*sqrt(maxf(0.,thigh.length_squared()-along*along))
		var femur:=Quaternion(thigh.normalized(),(knee-start).normalized())
		var tibia:=Quaternion(shin.normalized(),(ankle-knee).normalized())
		var foot:=Quaternion(Vector3.UP,-.11*s)*Quaternion(Vector3.RIGHT,-.28*sin(TAU*airborne)*lift)
		rig.set_bone_pose_rotation(j["Thigh"+tag],pelvis.inverse()*femur)
		rig.set_bone_pose_rotation(j["Shin"+tag],femur.inverse()*tibia)
		rig.set_bone_pose_rotation(j["Foot"+tag],tibia.inverse()*foot)
		ankles[i]=ankle
