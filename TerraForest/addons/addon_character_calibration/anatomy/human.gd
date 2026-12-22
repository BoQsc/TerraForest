# SPDX-License-Identifier: 0BSD
# Local fitting rig. Author in metres with +Y up, looking along -Z.
extends Skeleton3D

const LIBRARY := "res://.build/survivor-study.res"
const DIGITS := ["Index", "Middle", "Ring", "Little"]
# The visible finger roots sit beyond the metacarpal heads. The fingers
# bend inside the hand, with the skin between two rays shared by both.
const ROOTS := [Vector3(-.029,.093,-.001), Vector3(-.008,.096,.0005),
	Vector3(.012,.092,-.002), Vector3(.030,.086,-.006)]
const MCP := [Vector3(-.028,.081,-.001), Vector3(-.008,.083,.0005),
	Vector3(.011,.079,-.0015), Vector3(.028,.075,-.005)]
const LENGTHS := [.083, .089, .084, .069]
const FAN := [-.004,-.001,.001,.0035]
const THUMB := [Vector3(-.032,.036,-.006), Vector3(-.056,.067,-.018), Vector3(-.068,.089,-.027)]
const SHOULDER := Vector3(.204,1.45,0.)
# In the second clay study the arm roots move inward. All offsets distal
# to the shoulder stay in local bone space, including the finger bases.
const INSET := .024
const ELBOW := Vector3(.504,1.45,0.)
const WRIST := Vector3(.764,1.45,0.)

var joints := {}
var origins := {}
var geometry := ArrayMesh.new()
var upper_body:ArrayMesh
var narrow_girdle:=false
var _skins:={}
var body := MeshInstance3D.new()
var vertex_count := 0
var blended_count := 0
var influences := PackedInt32Array()
var _angles := {}

func _joint(label:String, parent:String, point:Vector3) -> void:
	var id:=add_bone(label)
	joints[label]=id
	origins[label]=point
	var offset:=point
	if parent!="":
		set_bone_parent(id,joints[parent])
		offset-=origins[parent]
	set_bone_rest(id,Transform3D(Basis.IDENTITY,offset))

static func lateral(p:Vector3,s:float) -> Vector3:
	return Vector3(s*p.x,p.y,p.z)

# Use right-hand coordinates on both sides. Local +Y runs toward the
# fingers and +Z is dorsal. Both thumbs must point toward world -Z.
static func hand_point(p:Vector3,s:float) -> Vector3:
	return lateral(WRIST+Vector3(p.y,p.z,0.),s)+Vector3.BACK*p.x

static func _ray(digit:int,t:float) -> Vector3:
	# Subtle inward turn of the distal phalanges even at full extension.
	return ROOTS[digit]+Vector3(FAN[digit]*t*(1.4-.4*t),LENGTHS[digit]*t,
		-.0015*t-.002*t*t-.0008*digit*t)

func _bones() -> void:
	_joint("Root","",Vector3.ZERO)
	_joint("Pelvis","Root",Vector3(0,.98,0))
	_joint("Lumbar","Pelvis",Vector3(0,1.064,.014))
	_joint("Spine","Lumbar",Vector3(0,1.205,.014))
	_joint("Chest","Spine",Vector3(0,1.335,.020))
	_joint("Neck","Chest",Vector3(0,1.495,.014))
	_joint("Head","Neck",Vector3(0,1.593,.006))
	for s in [-1.,1.]:
		var tag:="_L" if s<0 else "_R"
		_joint("Clavicle"+tag,"Chest",Vector3(.034*s,1.449,-.064))
		_joint("UpperArm"+tag,"Clavicle"+tag,lateral(SHOULDER,s))
		_joint("Deltoid"+tag,"Clavicle"+tag,lateral(SHOULDER,s))
		_joint("Forearm"+tag,"UpperArm"+tag,lateral(ELBOW,s))
		_joint("Twist"+tag,"Forearm"+tag,lateral(ELBOW.lerp(WRIST,.46),s))
		_joint("Hand"+tag,"Twist"+tag,lateral(WRIST,s))
		for digit in 5:
			var base:String=DIGITS[digit] if digit<4 else "Thumb"
			var parent:="Hand"+tag
			for i in 3:
				var p:Vector3=THUMB[i]
				if digit<4:
					p=MCP[digit] if i==0 else _ray(digit,[0.,.421,.718][i])
				var label:=base+str(i+1)+tag
				_joint(label,parent,hand_point(p,s))
				parent=label
		_joint("Thigh"+tag,"Pelvis",Vector3(s*.098,.98,0))
		_joint("Shin"+tag,"Thigh"+tag,Vector3(s*.103,.53,-.014))
		_joint("Foot"+tag,"Shin"+tag,Vector3(s*.108,.09,0))
		_joint("Toe"+tag,"Foot"+tag,Vector3(s*.108,.031,-.108))
	reset_bone_poses()
	influences.resize(get_bone_count())

func _angle(label:String,axis:Vector3,degrees:float) -> void:
	var q:=Quaternion(axis,deg_to_rad(degrees))
	_angles[joints[label]]=q

func _standing_pose() -> void:
	_angle("Lumbar",Vector3.BACK,-1.15)
	_angle("Chest",Vector3.BACK,1.9)
	_angle("Spine",Vector3.RIGHT,-1.5)
	_angles[joints.Neck]=Quaternion(Vector3.BACK,deg_to_rad(-.75))*Quaternion(Vector3.RIGHT,deg_to_rad(1.5))
	# Spread arm descent over the collarbone, humerus and elbow.
	# The sleeve head follows the acromion before joining the upper arm.
	for s in [-1.,1.]:
		var tag:="_L" if s<0 else "_R"
		_angle("Clavicle"+tag,Vector3.BACK,-3.5*s)
		_angles[joints["UpperArm"+tag]]=Quaternion(Vector3.BACK,deg_to_rad(-77.*s-.75))*Quaternion(Vector3.UP,deg_to_rad(-6.*s))
		_angles[joints["Deltoid"+tag]]=Quaternion.IDENTITY.slerp(_angles[joints["UpperArm"+tag]],.55)
		_angles[joints["Forearm"+tag]]=Quaternion(Vector3.BACK,deg_to_rad(-9.0*s))*Quaternion(Vector3.UP,deg_to_rad(18.*s))
		_angle("Twist"+tag,Vector3.RIGHT,-13.)
		_angle("Hand"+tag,Vector3.UP,-4.*s)
		_angle("Thigh"+tag,Vector3.BACK,1.45*s)
		_angles[joints["Foot"+tag]]=Quaternion(Vector3.BACK,deg_to_rad(-1.45*s))*Quaternion(Vector3.UP,deg_to_rad(-8.*s))
		for digit in 4:
			var base:String=DIGITS[digit]
			# Passive cascade. Converge towards the middle ray as the palm closes.
			var flex:=[[8.,13.,16.,20.],[29.,35.,40.,45.],[11.,14.,17.,19.]]
			for i in 3:
				_angle(base+str(i+1)+tag,Vector3.BACK,-s*flex[i][digit])
			var id:int=joints[base+"1"+tag]
			var gather:=Quaternion(Vector3.UP,deg_to_rad(s*[-5.,-1.,3.5,9.][digit]))
			var roll:=Quaternion(Vector3.RIGHT,deg_to_rad([-1.5,-.5,1.35,3.8][digit]))
			_angles[id]=gather*roll*_angles[id]
		_angle("Thumb1"+tag,Vector3.RIGHT,-27.)
		_angle("Thumb2"+tag,Vector3.BACK,-s*13.)
		_angle("Thumb3"+tag,Vector3.UP,-s*5.)

func set_stance(amount:float,close_hand:=0.) -> void:
	var stance:=clampf(amount,0.,1.)
	if upper_body and body.mesh==upper_body:body.set_blend_shape_value(0,stance)
	var curl:=clampf(close_hand,0.,1.)
	for id in _angles:
		set_bone_pose_rotation(id,Quaternion.IDENTITY.slerp(_angles[id],stance))
	for side in [-1.,1.]:
		var cap:int=joints.Deltoid_L if side<0. else joints.Deltoid_R
		set_bone_pose_position(cap,get_bone_rest(cap).origin+Vector3(-side*.013,-.005,0.)*stance)
	if curl>0.:
		for s in [-1.,1.]:
			var tag:="_L" if s<0 else "_R"
			for digit in DIGITS:
				for i in 3:
					var id:int=joints[digit+str(i+1)+tag]
					var grip:=Quaternion(Vector3.BACK,deg_to_rad(-s*[56.,82.,47.][i]))
					set_bone_pose_rotation(id,get_bone_pose_rotation(id).slerp(grip,curl))
			var thumb:int=joints["Thumb1"+tag]
			set_bone_pose_rotation(thumb,get_bone_pose_rotation(thumb).slerp(Quaternion(Vector3.RIGHT,-.94),curl))

func joint_position(label:String) -> Vector3:
	return get_bone_global_pose(joints[label]).origin

func fit_girdle(narrow:bool)->void:
	if narrow==narrow_girdle:return
	_skins[narrow_girdle]=body.skin
	narrow_girdle=narrow
	for s in [-1.,1.]:
		var tag:="_L" if s<0. else "_R"
		for root in ["UpperArm","Deltoid"]:
			var id:int=joints[root+tag]
			var origin:Vector3=origins[root+tag]-origins["Clavicle"+tag]
			if narrow:origin.x-=s*INSET
			set_bone_rest(id,Transform3D(Basis.IDENTITY,origin))
			set_bone_pose_position(id,origin)
	body.skin=_skins[narrow] if _skins.has(narrow) else create_skin_from_rest_transforms()

func build() -> bool:
	if not ResourceLoader.exists(LIBRARY):return false
	var library:=load(LIBRARY) as MeshLibrary
	if not library or not library.get_meta("relaxed_hands",false):return false
	_bones()
	_standing_pose()
	for label in ["Torso","Pelvis","Head","UpperArmL","UpperArmR","HandL","HandR","BootL","BootR"]:
		var mesh:=library.get_item_mesh(library.find_item_by_name(label)) as ArrayMesh
		for surface in mesh.get_surface_count():
			if mesh.surface_get_name(surface)!="Cap":_surface(label,mesh,surface)
	if geometry.get_surface_count()!=11:return false
	_digits.clear()
	_thumb.clear()
	_indices.clear()
	_weights.clear()
	body.name="Skin"
	body.mesh=geometry
	body.skin=create_skin_from_rest_transforms()
	body.skeleton=NodePath("..")
	body.custom_aabb=AABB(Vector3(-1.06,-.12,-.74),Vector3(2.12,2.1,1.48))
	add_child(body)
	var skull:=BoneAttachment3D.new()
	skull.name="Eyes"
	add_child(skull)
	skull.bone_name="Head"
	for s in [-1.,1.]:
		var eye:=MeshInstance3D.new()
		eye.name="EyeL" if s>0 else "EyeR"
		eye.mesh=library.get_item_mesh(library.find_item_by_name(eye.name))
		eye.position=Vector3(.0315*s,1.679,-.0755)-origins.Head
		eye.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skull.add_child(eye)
		eye.rotation.y=.013*s
		eye.set_instance_shader_parameter(&"eye_pose",Vector4(.013*s,0.,0.,s))
	set_stance(1.)
	return true

# Bind each vertex in character space. The four slots are native Godot
# skin influences. All material changes belong to this rig alone.
var _indices:=PackedInt32Array()
var _weights:=PackedFloat32Array()
var _skin_material:ShaderMaterial

func _pair(i:int,first:String,second:="",amount:=0.) -> void:
	var a:int=joints[first]
	var b:int=joints[second] if second!="" else a
	_indices[i*4]=a
	_indices[i*4+1]=b
	_weights[i*4]=1.-amount
	_weights[i*4+1]=amount
	if amount<1.:influences[a]+=1
	if amount>0.:influences[b]+=1
	if amount>.001 and amount<.999:blended_count+=1

func _surface(label:String,mesh:ArrayMesh,surface:int) -> void:
	var arrays:=mesh.surface_get_arrays(surface)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var side:float=-1. if label.ends_with("L") else 1.
	var tag:="_L" if side<0. else "_R"
	var mat:Material=mesh.surface_get_material(surface)
	var flags:=0
	_indices=PackedInt32Array()
	_weights=PackedFloat32Array()
	_indices.resize(4*points.size())
	_weights.resize(4*points.size())
	vertex_count+=points.size()
	var portrait:=PackedFloat32Array()
	var hand_map:=PackedFloat32Array()
	if label.begins_with("Hand"):
		_open_fingers(points,colors,arrays[Mesh.ARRAY_INDEX],side)
		if _digits.size()!=964 or _thumb.size()!=241:
			push_error("Expected four finger groups and a thumb on "+label)
			return
	for i in points.size():
		var p:=points[i]
		var s:=signf(p.x)
		var half:="_R" if s>0. else "_L"
		if label=="Head":
			# Preserve the original portrait chart in rest space so that
			# the neutral throat and hairline follow the skinned vertices.
			portrait.append_array(PackedFloat32Array([p.x,p.y,p.z,1.]))
			if p.y<-.179:_pair(i,"Chest","Neck",smoothstep(-.215,-.179,p.y))
			else:_pair(i,"Neck","Head",smoothstep(-.179,-.108,p.y))
			points[i]=p+Vector3.UP*1.68
		elif label=="Torso":
			# Ribcage flares above a shaped waist, leaving room for the
			# latissimus below the armhole and keeping the zipper straight.
			var waist:=exp(-pow((p.y-.155)/.102,2))
			var chest:=exp(-pow((p.y-.367)/.09,2))
			# Turn the excess canvas inside the armhole, just outside the binding.
			var facing:=smoothstep(.138,.176,absf(p.x))*smoothstep(.367,.487,p.y)
			var inset:=smoothstep(.144,.182,absf(p.x))*smoothstep(.303,.39,p.y)*(1.-smoothstep(.39,.469,p.y))
			p.x-=s*.009*inset
			p.x-=s*.011*facing
			p.y-=.020*facing
			p.x*=1.+.038*chest-.045*waist
			p.z*=1.-.076*waist-.027*chest
			points[i]=p+origins.Pelvis
			if p.y<.125:_pair(i,"Pelvis","Lumbar",smoothstep(.012,.124,p.y))
			elif p.y<.262:_pair(i,"Lumbar","Spine",smoothstep(.125,.262,p.y))
			elif p.y<.39:_pair(i,"Spine","Chest",smoothstep(.262,.385,p.y))
			else:_pair(i,"Chest","Clavicle"+half,smoothstep(.39,.50,p.y)*smoothstep(.088,.171,absf(p.x)))
		elif label=="Pelvis":
			var d:=-p.y
			if d<.32:
				_pair(i,"Pelvis","Thigh"+half,smoothstep(.012,.17,d)*lerpf(smoothstep(.001,.08,absf(p.x)),1.,smoothstep(.153,.22,d)))
			elif d<.68:_pair(i,"Thigh"+half,"Shin"+half,smoothstep(.36,.54,d))
			else:_pair(i,"Shin"+half,"Foot"+half,.54*smoothstep(.69,.814,d))
			var centre:=s*lerpf(.098,.108,clampf(d/.79,0.,1.))
			var taper:=.095*smoothstep(.13,.41,d)-.065*exp(-pow((d-.58)/.081,2))
			p.x=lerpf(p.x,centre+(p.x-s*.098)*(1.-taper),smoothstep(.08,.202,d))
			p.z-=.013*exp(-pow((d-.43)/.125,2))
			points[i]=p+origins.Pelvis
		elif label.begins_with("Boot"):
			_pair(i,"Foot"+tag,"Toe"+tag,smoothstep(.069,.145,-p.z))
			points[i]=p+origins["Foot"+tag]
		elif label.begins_with("UpperArm"):
			var d:=p.y
			# Let the cloth fall off the shoulder ridge into a flatter outer
			# sleeve. Preserve the underarm gusset and rolled cuff.
			var upper:=1.-smoothstep(.17,.225,d)
			p.x*=1.-.145*upper+.139*exp(-pow((d-.15)/.070,2))
			p.z*=1.-.155*upper+.18*exp(-pow((d-.127)/.068,2))
			var fall:=(.002+.009*smoothstep(-.045,.052,d))*(1.-smoothstep(.060,.170,d))
			p.z-=fall*smoothstep(.0,.050,p.z)
			# Carry the plaid across the clavicle to the strap. The back
			# panel needs more ease than the front over the shoulder blade.
			var yoke:=1.-smoothstep(-.050,.032,d)
			p.x*=1.+yoke*(.23+.065*smoothstep(-.040,.040,side*p.x))
			var rise:=(.027-.017*smoothstep(-.095,-.030,d))*(1.-smoothstep(-.026,.061,d))
			p.z+=rise*smoothstep(-.075,.045,p.z)
			# Cut a deeper gusset. Anchor the inside to the clavicle a
			# little longer so lowering the arm does not lift the armpit.
			var gusset:=smoothstep(0.,.063,-p.z)*(1.-smoothstep(.028,.114,d))
			gusset*=.28+.72*smoothstep(-.046,-.004,d)
			var fullness:=exp(-pow((d-.006)/.028,2))
			p.z-=(.008+.005*fullness)*gusset
			p.x*=1.+(.136+.125*fullness)*gusset
			# Carry the underarm seam down the sleeve. More length at
			# the back prevents the edge folding back across the vest.
			var ease:=.005+.007*smoothstep(-.010,.045,side*p.x)
			d+=ease*gusset*exp(-pow((d-.022)/.023,2))
			var seam:=d+.12*p.z+.46*maxf(0.,-p.z)-.053*gusset
			if seam<.015:_pair(i,"Clavicle"+tag,"Deltoid"+tag,smoothstep(-.081,.015,seam))
			else:_pair(i,"Deltoid"+tag,"UpperArm"+tag,smoothstep(.015,.101,seam))
			points[i]=lateral(SHOULDER,side)+Vector3(side*d,p.z,side*p.x)
		else:
			points[i]=_arm(i,p,side,tag)
			colors[i]*=Color(.84,.80,.85,1.)
	if label.begins_with("Hand"):
		# Fair the shared webs in bind space. Read all neighbors before
		# writing so mirrored hands do not depend on vertex ordering.
		var before:=points.duplicate()
		for i in _webs:
			var average:=Vector3.ZERO
			for j in _webs[i]:average+=before[j]
			points[i]=before[i].lerp(average/_webs[i].size(),.46 if _digits.has(i) else .58)
		_webs.clear()
		# Anchor the detail chart to the final open hand, before skinning.
		hand_map.resize(4*points.size())
		var wrist:=lateral(WRIST,side)
		for i in points.size():
			var q:=points[i]-wrist
			var digit:Vector4=_digits.get(i,Vector4.ZERO)
			hand_map[4*i]=q.z*1000.
			hand_map[4*i+1]=q.x*side*1000.
			hand_map[4*i+2]=q.y*1000.
			hand_map[4*i+3]=fmod(digit.w,1.)/.9-float(_thumb.get(i,0.))
	# Tangents from the old rest pose are invalid. No normal maps are used.
	arrays[Mesh.ARRAY_TANGENT]=null
	if label=="Head":
		arrays[Mesh.ARRAY_CUSTOM0]=portrait
		flags=Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		mat=_portrait(mat)
	else:
		# Recompute the gradients on the reshaped rest surfaces.
		var triangles:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		normals.fill(Vector3.ZERO)
		for j in range(0,triangles.size(),3):
			var a:=triangles[j]
			var b:=triangles[j+1]
			var c:=triangles[j+2]
			var n:=(points[c]-points[a]).cross(points[b]-points[a])
			normals[a]+=n
			normals[b]+=n
			normals[c]+=n
		for j in normals.size():normals[j]=normals[j].normalized()
		if label.begins_with("Hand"):
			arrays[Mesh.ARRAY_CUSTOM0]=hand_map
			flags=Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			mat=_hand_material(mat)
		elif label!="Torso":
			var surface_mat:=StandardMaterial3D.new()
			var param:="fabric" if label=="Pelvis" or label.begins_with("Boot") else "cloth_or_skin"
			surface_mat.albedo_texture=mat.get_shader_parameter(param)
			surface_mat.roughness=mat.get_shader_parameter("roughness")
			surface_mat.vertex_color_use_as_albedo=true
			mat=surface_mat
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_BONES]=_indices
	arrays[Mesh.ARRAY_WEIGHTS]=_weights
	var index:=geometry.get_surface_count()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},flags)
	geometry.surface_set_name(index,label+"_"+str(surface))
	geometry.surface_set_material(index,mat)

var _portrait_shader:Shader
var _detail:Texture2D

func _portrait(source:ShaderMaterial) -> Material:
	_detail=source.get_shader_parameter("atlas")
	# Use the same facial shading as the lab human. Skinning now moves
	# the neck. The studio keeps both lids open for pose inspection.
	if not _portrait_shader:
		_portrait_shader=Shader.new()
		var fragment:=source.shader.code.get_slice("void fragment()",1)
		_portrait_shader.code="""shader_type spatial;
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform float roughness;
varying vec3 rest_position;
varying float lid_skin;
void vertex() {
    rest_position = CUSTOM0.xyz;
    lid_skin = 0.;
    if (UV2.x > 1.5) { UV2 = vec2(0.); COLOR.a = 1.; }
}
void fragment()"""+fragment
	var result:=ShaderMaterial.new()
	result.shader=_portrait_shader
	for key in [&"skin",&"atlas",&"roughness"]:result.set_shader_parameter(key,source.get_shader_parameter(key))
	return result

# Follow the connected finger loops, independent of vertex order. The
# four fingers share their root webs with the palm. The skin mask ends
# at those webs. Each subsequent ring supplies a real section and normal.
const T := [.064,.19,.34,.409,.46,.53,.63,.704,.746,.785,.835,.90,.945,.976,.993,1.]
var _digits:Dictionary={}
var _thumb:Dictionary={}
var _webs:Dictionary={}

func _open_fingers(points:PackedVector3Array,colors:PackedColorArray,triangles:PackedInt32Array,s:float) -> void:
	_digits.clear()
	_thumb.clear()
	# Consume the original topology mask before reusing its alpha channel
	# for the dorsal direction. No additional vertex stream is needed.
	var dorsal:=PackedFloat32Array()
	dorsal.resize(points.size())
	dorsal.fill(.5)
	var edges:={}
	for i in points.size():
		if points[i].y>.018:edges[i]=[]
	for i in range(0,triangles.size(),3):
		for j in 3:
			var a:=triangles[i+j]
			if edges.has(a):
				edges[a].append(triangles[i+(j+1)%3])
	var first:=[{},{},{},{}]
	for i in edges:
		if colors[i].a>=.96:
			# The apex of the thumb fan is the one sixteen-edge pole
			# outside the other four digits. Stop before the shared palm.
			if edges[i].size()==16 and points[i].y>.09 and points[i].x*s<-.045:
				var ring:=[i]
				for k in 16:
					var t:float=T[15-k]
					var centre:=Vector3.ZERO
					for vertex in ring:centre+=points[vertex]
					centre/=float(ring.size())
					# The thumbnail faces outwards across the thumb saddle.
					var axis:=Vector3(-.84*s,.11,.52).normalized()
					for vertex in ring:
						_thumb[vertex]=t
						var radial:=points[vertex]-centre
						dorsal[vertex]=.5+.5*axis.dot(radial.normalized())
						if t>.34:
							var taper:=.115*smoothstep(.34,.59,t)+.076*smoothstep(.75,.99,t)
							points[vertex]=centre+radial*(1.-taper)
					var next:={}
					for vertex in ring:
						for n in edges[vertex]:
							if not _thumb.has(n):next[n]=true
					ring=next.keys()
			continue
		for neighbor in edges[i]:
			if colors[neighbor].a>=.96:
				var x:=points[i].x*s
				var digit:=0 if x<-.019 else (1 if x<.002 else (2 if x<.0227 else 3))
				first[digit][i]=true
				_webs[i]=edges[i]
				_webs[neighbor]=edges[neighbor]
	for digit in 4:
		var rings:Array=[first[digit]]
		var seen:Dictionary=first[digit].duplicate()
		var centers:=PackedVector3Array()
		for k in 16:
			var next:={}
			var centre:=Vector3.ZERO
			for i in rings[k]:
				centre+=points[i]
				for n in edges[i]:
					if colors[n].a<.96 and not seen.has(n):
						seen[n]=true
						next[n]=true
			if rings[k].size()!=(1 if k==15 else 16):
				push_error("Unexpected study finger topology")
				return
			centers.append(centre/rings[k].size())
			rings.append(next)
		for k in 16:
			var t:float=T[k]
			var direction:=(centers[mini(15,k+1)]-centers[maxi(0,k-1)]).normalized()
			var unbend:=Quaternion(direction,Vector3.UP)
			var centre:=lateral(_ray(digit,t),s)
			var shaft:=smoothstep(.064,.31,t)
			var joint:=exp(-pow((t-.421)/.058,2))+.66*exp(-pow((t-.718)/.039,2))
			var tip:=smoothstep(.746,.9,t)
			for i in rings[k]:
				var delta:=unbend*(points[i]-centers[k])
				var back:=delta.normalized().z
				dorsal[i]=.5+.5*back
				# Taper between joints. Keep the volar pads full, with a
				# flattened bed above, and tilt the section along the ray.
				delta.x*=.96-.064*shaft+.029*joint-.033*tip
				delta.z*=.96-.064*shaft+.05*joint-.14*tip*maxf(0.,back)
				delta.y+=delta.z*(.035+.055*t)-s*FAN[digit]/LENGTHS[digit]*delta.x
				var v:=centre+delta
				_digits[i]=Vector4(v.x,v.y,v.z,float(digit)+.9*t)
	for i in points.size():colors[i].a=dorsal[i]

func _digit(i:int,tag:String,s:float) -> Vector3:
	var digit:Vector4=_digits[i]
	var label:String=DIGITS[int(digit.w)]
	var t:=fmod(digit.w,1.)/.9
	if t<.24:
		var joint:Vector3=MCP[int(digit.w)]
		_pair(i,"Hand"+tag,label+"1"+tag,smoothstep(-.012,.022,digit.y-joint.y))
	elif t<.58:_pair(i,label+"1"+tag,label+"2"+tag,smoothstep(.325,.52,t))
	else:_pair(i,label+"2"+tag,label+"3"+tag,smoothstep(.61,.811,t))
	return hand_point(Vector3(digit.x*s,digit.y,digit.z),s)

func _palm(i:int,p:Vector3,tag:String) -> Vector3:
	# Follow the metacarpal arch with two neighboring flexion weights.
	# Shared vertices at the web must never snap to a single finger.
	var a:=0 if p.x<ROOTS[1].x else (1 if p.x<ROOTS[2].x else 2)
	var b:=a+1
	var mix_ray:=smoothstep(ROOTS[a].x,ROOTS[b].x,p.x)
	var pivot:Vector3=MCP[a].lerp(MCP[b],mix_ray)
	var along:=p.y-pivot.y
	var bend:=smoothstep(-.012,.022,along)
	var first:=bend*(1.-mix_ray)
	var second:=bend*mix_ray
	_indices[4*i]=joints["Hand"+tag]
	_indices[4*i+1]=joints[DIGITS[a]+"1"+tag]
	_indices[4*i+2]=joints[DIGITS[b]+"1"+tag]
	_weights[4*i]=1.-bend
	_weights[4*i+1]=first
	_weights[4*i+2]=second
	for slot in range(4*i,4*i+3):
		if _weights[slot]>0.:influences[_indices[slot]]+=1
	if maxf(1.-bend,maxf(first,second))<.999:blended_count+=1
	# Round the heads on the back of the hand. On the other side the
	# fleshy pads soften the transition into the proximal phalanges.
	var saddle:=4.*mix_ray*(1.-mix_ray)
	var back:=smoothstep(-.005,.007,p.z-pivot.z)
	var head:=exp(-pow(along/.010,2))
	p.z+=head*lerpf(-.0019*(1.-.6*saddle),.0014-.0031*saddle,back)
	p.y+=smoothstep(.002,.012,along)*(.0006-.002*back)*saddle
	return p

func _arm(i:int,p:Vector3,s:float,tag:String) -> Vector3:
	if _digits.has(i):return _digit(i,tag,s)
	var y:=p.y
	p.x*=s
	if y>.005 and y<.098:
		# Cup the palm between the thumb pad and the hypothenar eminence.
		var arch:=smoothstep(.005,.033,y)*(1.-smoothstep(.072,.098,y))*smoothstep(.004,.016,-p.z)
		p.z+=arch*(.003*exp(-pow(p.x/.017,2))-.004*exp(-pow((p.x+.023)/.013,2))-.0025*exp(-pow((p.x-.028)/.011,2)))
	var thumb:float=_thumb.get(i,0.)
	if thumb>0.:
		if thumb<.28:_pair(i,"Hand"+tag,"Thumb1"+tag,smoothstep(.0,.28,thumb))
		elif thumb<.60:_pair(i,"Thumb1"+tag,"Thumb2"+tag,smoothstep(.28,.60,thumb))
		else:_pair(i,"Thumb2"+tag,"Thumb3"+tag,smoothstep(.60,.82,thumb))
		# Carry the web out to the metacarpal, leaving room for opposition.
		var tip:=smoothstep(.0,1.,thumb)
		p.x-=.014*tip
		p.y+=.016*tip
		p.z-=.002*tip
	elif y<-.181:
		_pair(i,"UpperArm"+tag,"Forearm"+tag,smoothstep(-.297,-.224,y))
	elif y<-.063:
		_pair(i,"Forearm"+tag,"Twist"+tag,smoothstep(-.18,-.067,y))
	elif y<.060:_pair(i,"Twist"+tag,"Hand"+tag,smoothstep(-.061,.014,y))
	if y>.005 and thumb==0.:
		var knuckles:=smoothstep(.047,.094,y)
		var ulnar:=smoothstep(.0,.034,p.x)
		p.x*=1.-.052*knuckles
		p.y-=knuckles*(.002+.003*ulnar)
		p.z+=knuckles*(.0018-.003*ulnar)
		# Extensor ridges run from the wrist to each metacarpal head.
		var tendon:=0.
		for root in ROOTS:
			var dx:float=p.x-root.x*(.47+.53*knuckles)
			tendon+=exp(-pow(dx/(.004+.004*knuckles),2))
		p.z+=smoothstep(.0,.009,p.z)*smoothstep(.005,.03,y)*tendon*(.0007+.0003*knuckles)
		if y>=.060:p=_palm(i,p,tag)
	if y<.025:
		# Ulnar point behind the elbow, offset flexor/extensor masses,
		# taper into the paired wrist bones rather than a straight cone.
		var back:=smoothstep(.001,.036,p.x)
		var elbow:=exp(-pow((y+.261)/.022,2))
		var muscle:=exp(-pow((y+.185)/.064,2))
		var hollow:=exp(-pow((y+.058)/.047,2))
		p.x+=.008*elbow*back-.0035*muscle*(1.-back)
		p.x*=1.-.025*hollow-.015*elbow
		p.z*=1.+.024*muscle-.04*hollow+.035*elbow
	return hand_point(p,s)

func _hand_material(source:ShaderMaterial) -> Material:
	if _skin_material:return _skin_material
	_skin_material=ShaderMaterial.new()
	_skin_material.shader=Shader.new()
	_skin_material.shader.code=HAND_SKIN
	_skin_material.set_shader_parameter("skin",source.get_shader_parameter("cloth_or_skin"))
	_skin_material.set_shader_parameter("detail",_detail)
	return _skin_material

# Draw the soft creases in millimetres on the palm side. Fade the
# inherited dorsal chart before its mirrored projection reaches the pad.
const HAND_SKIN:="""
shader_type spatial;
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic;
varying vec4 palm;
void vertex() { palm = CUSTOM0; }
float fold(float d, float width) {
    float u = d/width;
    return 1./(1.+u*u);
}
void fragment() {
    vec3 surface = texture(skin,UV).rgb;
    float x = palm.x;
    float y = palm.y;
    float t = abs(palm.w);
    float is_thumb = 1.-step(0.,palm.w);
    float thumb = smoothstep(39.,53.,-x);
    float underside = 1.-smoothstep(-10.,5.,palm.z+thumb*clamp((y-39.)*.43,0.,30.));
    float pad = smoothstep(.01,.15,t);
    float back = COLOR.a;
    float hand = mix(underside,1.-smoothstep(.2,.72,back),pad)*smoothstep(-36.,12.,y);
    float hollow = smoothstep(0.,29.,length(vec2(x,y-48.)));
    // Sample the neutral strip below the hairline of the detail atlas.
    vec3 grain = texture(detail, vec2(.24+.0018*y+.00055*x,.449+.00057*x)).rgb;
    float ridge = (grain.g-.225)*5.;
    float arch = fold(x+5.+.012*(y-43.)*(y-43.)+ridge,.66)*smoothstep(8.,30.,y)*(1.-smoothstep(51.,75.,y));
    float heart = fold(y-69.+.24*x+.006*x*x+ridge,.77)*smoothstep(-34.,-13.,x);
    float head = fold(y-54.+.24*x-.003*x*x+ridge,.61)*(1.-smoothstep(17.,34.,x));
    float wrist = fold(y-5.+.002*x*x,1.)+.53*fold(y+2.+.001*x*x,.69);
    float joints = fold(t-.421,.010)+.53*fold(t-.384,.008)+.77*fold(t-.72,.009);
    float crease = mix((arch+heart+head+wrist)*(1.-thumb),joints,pad);
    // Proximal flexion folds stop short of the webs on either side.
    crease += .78*fold(t-.092+.068*back+.004*ridge,.012)*(1.-smoothstep(.10,.42,back))*(1.-is_thumb);
    vec3 tone = mix(vec3(.50,.252,.157),grain,.73)*(.85+.15*hollow);
    tone += vec3(.046,.008,.002)*pad*smoothstep(.71,.95,t);
    tone *= 1.-.23*crease;
    // Measure the nail across each digit in its own cross section.
    // The soft cuticle wraps the bed. The free edge is slightly paler.
    float across = (1.-back)*mix(7.7,6.6,is_thumb);
    float end = .953-.019*across;
    float bed = .806+.027*across-.018*is_thumb;
    float rim = max(across-1.,max(bed-t,t-end)*13.);
    float nail = 1.-smoothstep(-.10,.08,rim);
    float edge = smoothstep(end-.032,end-.010,t);
    vec3 plate = mix(vec3(.61,.316,.231),vec3(.83,.62,.47),.62*edge);
    plate *= 1.05-.19*clamp(across,0.,1.);
    vec3 base = mix(surface,tone,hand*.92);
    base *= 1.-.12*fold(rim-.08,.12);
    ALBEDO = mix(base,plate,nail*.73)*COLOR.rgb;
    ROUGHNESS = mix(.65+.13*hand,.41,nail);
}
"""
