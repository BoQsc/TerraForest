# SPDX-License-Identifier: 0BSD
# Original digit targets CC0-1.0. All positions are in the common wrist frame.
extends RefCounted

const Pistol=preload("res://authoring/ranged_weapons/voran_hold.gd")
const Rig=preload("res://authoring/hand_rig/anatomical_hand.gd")
const Limits=preload("res://authoring/hand_rig/grip_limits.gd")
const Sculpt = preload("res://authoring/hand_rig/hand_detail.gd")
const Hand = preload("res://addons/addon_character_calibration/anatomy/hand_rest.gd")
const Seat = preload("res://addons/addon_character_calibration/anatomy/hatchet_grip.gd")
enum Form { INDEXED, CONTACT, PRESS, SUPPORT, OPEN, FEED }

static func palm(rifle:bool) -> Basis:
	return Basis(Vector3.RIGHT,-.385 if rifle else -.218)*Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)

static func brace(rifle:bool) -> Basis:
	if rifle:return Basis(Vector3.BACK,-.24)*Basis(Vector3.FORWARD,Vector3.RIGHT,Vector3.DOWN)
	return Basis(Vector3.RIGHT,-.285)*Basis(Vector3.UP,-.23)*Basis(Vector3.UP,Vector3.FORWARD,Vector3.LEFT)

static func feed(rifle:bool) -> Basis:
	if not rifle:return Basis(Vector3.FORWARD,Vector3.RIGHT,Vector3.DOWN)
	return Basis(Vector3.UP,-.24)*Basis(Vector3.UP,Vector3.FORWARD,Vector3.LEFT)

static func arc(t:float,a:Vector3,b:Vector3,c:Vector3,first:=.40,last:=.715) -> Vector3:
	# Spread each hinge over neighbouring sections, with one tangent per ring.
	return a.normalized().slerp(b.normalized(),smoothstep(first-.13,first+.13,t)).slerp(
		c.normalized(),smoothstep(last-.115,last+.115,t)).normalized()

static func path(t:float,d:int,form:int,rifle:bool) -> Vector3:
	var s:=d-1.5
	if form<=Form.PRESS:
		if d==0:
			if form==Form.INDEXED:
				return arc(t,Vector3(.08,.27,-1.),Vector3(.02,.10,-1.),Vector3(-.11,-.08,-1.))
			var flex:=.19 if form==Form.PRESS else 0.
			if rifle:
				return arc(t,Vector3(-.07,.33,-1.),Vector3(-1.,.11,-.48+flex),Vector3(-.86,-.18,.32+flex),.48)
			return arc(t,Vector3(.018,-.015,-1.),Vector3(-1.,.01,-.095+flex),Vector3(-.75,-.10,.76+flex),.40)
		if d==4:
			return arc(t,Vector3(-1.,-.12,-.23),Vector3(-.39 if rifle else -.24,-.17,-1.),Vector3(.09 if rifle else .21,-.19,-1.),.33,.68)
		var a:=Vector3(.035,-.028*s,-1.)
		var b:=Vector3(-1.,.02*s,-.06)
		var c:=Vector3(-.07,.063,.98)
		# The pistol guard sits just above the middle knuckle. Let the
		# little finger curl in front of the projecting magazine heel.
		if not rifle and d==1:
			return arc(t,Vector3(.04,-.20,-1.),Vector3(-1.,-.01,-.02),Vector3(.24,.02,1.),.214,.592)
		if not rifle and d==2:
			return arc(t,Vector3(.04,-.085,-1.),Vector3(-1.,.04,-.045),Vector3(.11,.04,1.),.232,.662)
		if not rifle and d==3:
			return arc(t,Vector3(-.25,-.04,-1.),Vector3(-1.,-.01,-.05),Vector3(.05,.07,1.),.206,.69)
		return arc(t,a,b,c,(.172 if rifle else .212)+s*.026,.78 if rifle else .696)
	if form==Form.OPEN:
		# Open in palm space while the wrist travels between the two seats.
		if d==4:return arc(t,Vector3(.27,.12,-1.),Vector3(.2,.48,-1.),Vector3(.21,.76,-1.))
		return arc(t,Vector3(-.095*s,1.,-.21),Vector3(-.095*s,.88,-.62),Vector3(-.024*s,.41,-1.))
	if form==Form.SUPPORT and rifle:
		# The palm cradles the underside. Four separate pads turn up the far
		# face. The thumb runs forward along the near face below the rail.
		if d==4:return arc(t,Vector3(-.06,1.,-.17),Vector3(.056,.54,-1.),Vector3(.067,.12,-1.))
		return arc(t,Vector3(1.09+.19*s,.92,.076*s),Vector3(.04*s,1.,-.021*s),Vector3(-.22+.054*s,.97,-.20),.342,.76)
	if form==Form.SUPPORT:
		if d==4:return arc(t,Vector3(-.28,.32,-1.),Vector3(-.10,.34,-1.),Vector3(.19,-.085,-1.))
		return arc(t,Vector3(.54,-.064,-1.),Vector3(1.,-.04,-.15-.12*s),Vector3(.66,.03,.87),.316-.004*s,.762)
	if not rifle:
		if d==4:return arc(t,Vector3(.14,1.,.09),Vector3(.293,.91,-.08),Vector3(.06,.84,-.12))
		if d>=2:return arc(t,Vector3(.16,.94,-.04*s),Vector3(-.95,.49,-.09),Vector3(-.69,-.88,-.17),.325,.58)
		return arc(t,Vector3(.075,.94,.03*s),Vector3(-.085,.94,.16),Vector3(-.16,.94,.08))
	# Fitted around the front edge of the magazine. The support thumb
	# stays on the opposite face from the fingers during the lift.
	if d==4:return arc(t,Vector3(.13,.41,-1.),Vector3(.31,.27,-1.),Vector3(.34,.13,-1.))
	return arc(t,Vector3(.43,-.063*s,-1.),Vector3(1.,-.092*s,.04),Vector3(.175,-.04*s,1.),.225+.048*s,.75)

static func center(pts:PackedVector3Array,first:int,k:int) -> Vector3:
	var count:=16 if k<15 else 1
	var sum:=Vector3.ZERO
	for j in count:sum+=pts[first+16*k+j]
	return sum/count

# Open the palm arch inherited from the narrower tool handle. Displace
# the heel and thenar pad in millimetres from the wrist socket. Taper
# before the four knuckles. The free fingers keep their section lengths.
static func arch(p:Vector3,form:int,rifle:bool) -> Vector3:
	if form==Form.SUPPORT:
		if rifle:
			return p+Vector3(-9.,-4.,0.)*smoothstep(8.,30.,p.y)*(1.-smoothstep(-18.,5.,p.x))
		return p+Vector3(-11.,0.,3.)*smoothstep(3.,34.,p.z)
	if form==Form.FEED:
		return p+Vector3(-16.,0.,0.)*smoothstep(0.,32.,p.z) if rifle else p
	var back:=smoothstep(-16.,38.,p.z)
	var heel:=1.-smoothstep(-10.,35.,p.y)
	var web:=smoothstep(-21.,4.,p.z)*(1.-smoothstep(10.,35.,p.z))
	if rifle:
		return p+Vector3(14.*web+10.*back,0.,23.*back*heel+10.*back)
	return p+Vector3(9.*web,0.,7.*back*heel)

static func shape_palm(points:PackedVector3Array,normals:PackedVector3Array,to_wrist:Basis,flip:Basis,form:int,rifle:bool) -> void:
	if form==Form.OPEN:return
	var origin:=flip*Seat.SOCKET
	var axes:=to_wrist.transposed()
	for i in 921:
		var p:=axes*(points[i]-origin)*1000.
		var q:=arch(p,form,rifle)
		var jac:=Basis(arch(p+Vector3.RIGHT,form,rifle)-q,
			arch(p+Vector3.UP,form,rifle)-q,arch(p+Vector3.BACK,form,rifle)-q)
		points[i]=origin+to_wrist*(q*.001)
		normals[i]=(to_wrist*jac.inverse().transposed()*axes*normals[i]).normalized()

static func pose(source:Mesh,layout:RefCounted,rest:PackedVector3Array,form:int,rifle:bool,target:RefCounted=null,hold:Array=[]) -> Array:
	var support:=form>=Form.SUPPORT
	var flip:=Basis.FLIP_X if support else Basis.IDENTITY
	var axes:=palm(rifle)
	if form==Form.SUPPORT:axes=brace(rifle)
	if form==Form.FEED:axes=feed(rifle)
	if form==Form.OPEN:axes=Basis.IDENTITY
	var to_wrist:=(axes*flip*Seat.seat().transposed()*flip).transposed()
	var base:=source.surface_get_arrays(0)
	var points:PackedVector3Array=base[Mesh.ARRAY_VERTEX].duplicate()
	var normals:PackedVector3Array=base[Mesh.ARRAY_NORMAL].duplicate()
	# Rotate the thumb metacarpal and taper its influence through the palm.
	# Keep the entire root ring rigid and rotate the skin normals with it.
	var thumb:int=layout.vertex_count-Hand.DIGIT
	var web:=center(points,thumb,0)
	var joint:=Vector3(-.037,.018,.002)
	var axis:=Basis.IDENTITY
	if not support:
		var offset:=Vector3(-.023,-.006,.02) if rifle else Vector3(-.014,.001,.010)
		joint=web-to_wrist*Vector3(-.032,0.,-.03)
		axis=Basis(Quaternion((web-joint).normalized(),(web+to_wrist*offset-joint).normalized()))
	for j in 937:
		var i:=j if j<921 else thumb+j-921
		var amount:=1. if j>=921 else 1.-smoothstep(.017,.062,web.distance_to(points[i]))
		points[i]=points[i].lerp(joint+axis*(points[i]-joint),amount)
		normals[i]=normals[i].lerp(axis*normals[i],amount).normalized()
	shape_palm(points,normals,to_wrist,flip,form,rifle)
	Sculpt.knuckles(points,support)
	# Carry the thumb root as a unit with the revised saddle.
	var saddle:=Vector3(-.002,0.,0.) if not support else Vector3.ZERO
	if form==Form.SUPPORT and rifle:saddle=Vector3(-.012,-.001,0.)
	if not support and rifle:saddle=Vector3(-.013,0.,.003)
	if form==Form.SUPPORT and not rifle:saddle=Vector3(-.019,-.002,.011)
	if form==Form.FEED and rifle:saddle=Vector3(-.016,0.,0.)
	for i in Hand.DIGIT:points[thumb+i]+=to_wrist*saddle
	if not rifle and form<=Form.SUPPORT:Pistol.cup(points,flip*Seat.SOCKET,to_wrist,support)
	var worst:=0.
	for digit in 5:
		var start:int=layout.vertex_count-5*Hand.DIGIT+digit*Hand.DIGIT
		var src:=PackedVector3Array()
		var dst:=PackedVector3Array()
		var last:=center(rest,start,0)
		for k in 16:
			src.append(center(points,start,k))
			if not k:
				dst.append(src[0])
				continue
			var section:=center(rest,start,k)
			var length:=section.distance_to(last)
			var dir:=to_wrist*path((Hand.SECTIONS[k]+Hand.SECTIONS[k-1])*.5,digit,form,rifle)
			dst.append(dst[k-1]+dir*length)
			worst=maxf(worst,absf(dst[k].distance_to(dst[k-1])-length))
			last=section
		# Parallel transport each section so the nail cannot flip when the
		# bent source and new distal segments point in opposite directions.
		var old:=Vector3.ZERO
		var next:=Vector3.ZERO
		var rot:=Basis.IDENTITY
		for k in range(1,16):
			var end:=mini(15,k+1)
			var a:=(src[end]-src[k-1]).normalized()
			var b:=(dst[end]-dst[k-1]).normalized()
			if k==1:rot=Basis(Quaternion(a,b))
			else:rot=Basis(Quaternion(next,b))*rot*Basis(Quaternion(a,old))
			old=a
			next=b
			for i in (1 if k==15 else 16):
				var v:=start+k*16+i
				points[v]=dst[k]+rot*(points[v]-src[k])
				normals[v]=(rot*normals[v]).normalized()
		var nail:=Vector3.ZERO
		if digit==4:nail=Vector3.RIGHT if form==Form.OPEN else Vector3.LEFT
		if digit==0 and form==Form.INDEXED:nail=Vector3(.88,.47,0.)
		if form==Form.FEED and not rifle and digit==4:nail=Vector3(-1.,0.,.26)
		if digit==3 and not support and not rifle:Pistol.little_root(points,dst,to_wrist)
		Sculpt.section(points,dst,start,digit,support,to_wrist*nail)
	assert(worst<.000001)
	Sculpt.finish(points,normals,base[Mesh.ARRAY_INDEX].duplicate(),layout)
	if not rifle and form<=Form.SUPPORT:
		if hold:
			for i in 921:points[i]=hold[Mesh.ARRAY_VERTEX][i]
		else:Pistol.web(points,base[Mesh.ARRAY_INDEX].duplicate(),layout,target,support,to_wrist)
	if target:
		Rig.new().fit(points,target,1 if form==Form.INDEXED else 0)
	if hold:
		for i in range(921+Hand.DIGIT,layout.vertex_count):points[i]=hold[Mesh.ARRAY_VERTEX][i]
	Sculpt.normals_for_pose(points,normals,base[Mesh.ARRAY_INDEX].duplicate(),layout)
	for j in layout.duplicates.size():
		var v:int=layout.vertex_count+j
		var from:int=layout.duplicates[j]
		points[v]=points[from]
		normals[v]=normals[from]
	base[Mesh.ARRAY_VERTEX]=points
	base[Mesh.ARRAY_NORMAL]=normals
	return base

static func build(source:Mesh,layout:RefCounted,original:Mesh,rifle:bool,support:bool,target:RefCounted,transfer:RefCounted=null) -> ArrayMesh:
	var rest:PackedVector3Array=original.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var form:=Form.SUPPORT if support else Form.INDEXED
	var base:=pose(source,layout,rest,form,rifle,target)
	var mesh:=ArrayMesh.new()
	var shapes:Array[Array]=[]
	var previous:=base
	for i in [1,2]:
		var data:=pose(source,layout,rest,form+i,rifle,transfer if i==2 else null,[] if support else base)
		var name:String=["Open","Feed"][i-1] if support else ["Contact","Press"][i-1]
		for step in range(1,Limits.STEPS+1):
			shapes.append(Limits.solve(previous,data,float(step)/Limits.STEPS,rest,layout,\
				(Seat.seat()*palm(rifle).transposed()*Vector3.UP) if i==1 and not support else Vector3.ZERO))
			mesh.add_blend_shape(name+str(step))
		previous=data
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	Sculpt.coordinates(base,layout)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,shapes,{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0,Sculpt.material(source.surface_get_material(0)))
	return mesh
