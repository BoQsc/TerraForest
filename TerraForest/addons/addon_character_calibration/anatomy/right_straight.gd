# SPDX-License-Identifier: 0BSD
# Pose and hand shape data CC0-1.0. Only the interactive human study uses this.
extends RefCounted

const Fit=preload("index_fit.gd")
const Rest=preload("hand_rest.gd")
const Figure=preload("../mannequin.gd")
const CONTACT:=11./60.
const DURATION:=.48

var active:=false
var elapsed:=0.
var _open:Mesh
var _closed:ArrayMesh
var _profile:RefCounted

# Fit each existing cross section around a curled finger. The first knuckle
# stays attached to the palm. The final segment folds back under it.
static func _path(root:Vector3,t:float,finger:int)->Vector3:
	if finger==4:
		# Oppose the thumb across the outside of the index and middle fingers.
		return root.bezier_interpolate(Vector3(-.052,.070,-.020),
			Vector3(-.047,.088,-.054),Vector3(-.012,.086,-.054),t)
	var size:float=[.98,1.04,.98,.84][finger]
	var offset:Vector3
	if t<.42:
		offset=Vector3.ZERO.bezier_interpolate(Vector3(0,.004,-.006),
			Vector3(0,.003,-.026),Vector3(0,-.002,-.033),t/.42)
	else:
		offset=Vector3(0,-.002,-.033).bezier_interpolate(Vector3(0,-.010,-.043),
			Vector3(0,-.036,-.047),Vector3(0,-.037,-.023),(t-.42)/.58)
	offset.x=(.002-.0015*finger)*t
	return root+size*offset

static func _close_digit(points:PackedVector3Array,normals:PackedVector3Array,
		start:int,finger:int,rebuilt:bool,edges:Dictionary)->void:
	var stride:=Fit.STRIDE if rebuilt else Fit.ROOT
	var rings:=Fit.PROFILE.size()-1 if rebuilt else Rest.SECTIONS.size()-1
	var t0:float=Fit.PROFILE[1].x if rebuilt else Rest.SECTIONS[0]
	var centres:=PackedVector3Array()
	var goals:=PackedVector3Array()
	for k in rings+1:
		var count:=1 if k==rings else (Fit.SIDES if rebuilt else stride)
		var centre:=Vector3.ZERO
		for i in count:centre+=points[start+k*stride+i]
		centres.append(centre/float(count))
		var t:float=1. if k==rings else (Fit.PROFILE[k+1].x if rebuilt else Rest.SECTIONS[k])
		goals.append(_path(centres[0],(t-t0)/(1.-t0),finger))
	for k in rings+1:
		var lo:=maxi(0,k-1)
		var hi:=mini(k+1,rings)
		var from:Vector3=(centres[hi]-centres[lo]).normalized()
		var to:Vector3=(goals[hi]-goals[lo]).normalized()
		var q:=Quaternion(from,to)
		if k==0:q=Quaternion.IDENTITY.slerp(q,.38)
		for j in (1 if k==rings else stride):
			var i:=start+k*stride+j
			if rebuilt or finger==4:edges[points[i]]=i
			points[i]=goals[k]+q*(points[i]-centres[k])
			normals[i]=q*normals[i]

# One cached blend target. Match split nail and UV vertices by their
# original positions so the seams stay welded as the fist closes.
static func make_fist(source:Mesh,rest_count:int)->ArrayMesh:
	var a:=source.surface_get_arrays(0)
	var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX].duplicate()
	var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL].duplicate()
	var revised:=points.size()!=rest_count
	var first:=rest_count-5*Rest.DIGIT
	var end:=rest_count-Fit.FREE if revised else rest_count
	var edges:={}
	for digit in 5:
		var start:=first+digit*Rest.DIGIT
		if revised:start=end+Fit.ROOT+1 if digit==0 else start-Fit.FREE
		_close_digit(points,normals,start,digit,revised and digit==0,edges)
	if revised:
		var tip:=end+Fit.ROOT+1+Fit.STRIDE*(Fit.PROFILE.size()-1)
		for i in range(tip+1,points.size()):
			var match_id:int=edges.get(points[i],-1)
			if match_id>=0:
				points[i]=points[match_id]
				normals[i]=normals[match_id]
	var shape:=[]
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX]=points
	shape[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TANGENT]=null
	var mesh:=ArrayMesh.new()
	mesh.add_blend_shape("Fist")
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[shape])
	mesh.surface_set_material(0,source.surface_get_material(0))
	return mesh

func start(body:Node3D)->void:
	var hand:MeshInstance3D=body.parts.HandR
	_profile=body.empty_pose
	# A pose toggle and a click can arrive before the next physics sample.
	var source:Mesh=_profile.right if _profile else body.open_right_hand()
	if source!=_open:
		_open=source
		_closed=make_fist(_open,body.open_right_hand().surface_get_array_len(0))
	if _profile:_profile.right=_closed
	hand.mesh=_closed
	hand.set_blend_shape_value(0,0.)
	elapsed=0.
	active=true

func cancel(body:Node3D)->void:
	if not active:return
	if _profile and _profile.right==_closed:_profile.right=_open
	_profile=null
	var hand:MeshInstance3D=body.parts.HandR
	if hand.mesh==_closed:hand.mesh=_open
	active=false

# Accelerate into the last fifth of the stroke. Brake over just the final
# fraction, then let the wrist rebound ahead of the elbow and shoulder.
static func _drive(t:float)->float:
	var x:=clampf((t-.068)/(CONTACT-.068),0.,1.)
	if x<.8:return x*x/.8
	return 1.-(1.-x)*(1.-x)/.2

# The normal presentation has already interpolated the live walking pose.
# Start there on every draw, including frames between two physics samples.
func sample(body:Node3D,eye:Transform3D,dt:float)->void:
	elapsed+=dt
	var hand:MeshInstance3D=body.parts.HandR
	if elapsed>=DURATION or hand.mesh!=_closed:
		cancel(body)
		return
	var t:=elapsed
	var close:=smoothstep(0.,.098,t)*(1.-smoothstep(.262,.448,t))
	hand.set_blend_shape_value(0,close)
	var load_back:=smoothstep(0.,.068,t)*(1.-smoothstep(.068,.145,t))
	var drive:=_drive(t)
	var back:=smoothstep(.19,.254,t)*.17+smoothstep(.227,.402,t)*.83
	var reach:=drive*(1.-back)
	var settle:=smoothstep(.257,.38,t)*(1.-smoothstep(.38,DURATION,t))
	var rest:=eye.affine_inverse()*hand.transform
	# Lift on the way out. Retract lower and a little wider than the strike.
	var target:=rest.origin.lerp(Vector3(.211,-.113,-.182),load_back)
	target=target.lerp(Vector3(.115,-.035,-.399),reach)
	target.y+=.019*4.*drive*(1.-drive)
	target+=Vector3(.013,-.012,.003)*settle
	var aim:=Vector3(-.406,.156,-.900).normalized()
	var across:=Vector3(1.,-.12,0.).slide(aim).normalized()
	var strike:=Basis(across,aim,across.cross(aim))*Basis(Vector3.UP,-.53)
	var roll:=smoothstep(.096,.19,t)*(1.-smoothstep(.225,.399,t))
	var palm:Basis=(rest.basis*Basis(Vector3.UP,.23*load_back)).slerp(strike,roll)

	# Lead with the rib cage. The off hand tucks in to counterbalance the
	# drive, then settles slightly later. Neither arm moves the camera.
	var lead:=smoothstep(.045,.174,t)*(1.-smoothstep(.217,.416,t))
	var brace:=smoothstep(.028,.155,t)*(1.-smoothstep(.209,.46,t))
	var left:Node3D=body.parts.UpperArmL
	var shoulder:Node3D=body.parts.UpperArmR
	var pivot:=left.position.lerp(shoulder.position,.16)
	var turn:=Basis(Vector3.UP,.339*lead-.068*load_back-.022*settle)
	var top:=pivot+turn*(shoulder.position-pivot)
	var chest:Node3D=body.parts.Torso
	chest.transform=Transform3D(turn*chest.basis,pivot+turn*(chest.position-pivot))
	var support:Node3D=body.parts.HandL
	var socket:=pivot+turn*(left.position-pivot)
	var guard:=support.position+eye.basis*Vector3(.018,.022,.005)*brace
	guard=socket+(guard-socket).limit_length(Figure.S.ARM+Figure.S.FOREARM-.001)
	var left_pole:=Vector3(-1.,.11,.32) if _profile else Vector3(-.51,-1.,.78)
	var joint:=Figure.hinge(socket,guard,left_pole,Figure.S.ARM,Figure.S.FOREARM)
	body.bone("UpperArmL",socket,joint)
	body.bone("ForearmL",joint,guard)
	support.transform=Transform3D(support.basis*Basis(Vector3.UP,.10*brace),guard)

	var wrist:=top+(eye*target-top).limit_length(Figure.S.ARM+Figure.S.FOREARM-.003)
	var pole:=Vector3(1.,-.19,.32) if _profile else Vector3(.51,-1.,.78)
	pole=pole.lerp(eye.basis*Vector3(1.,-.21,.05),lead)
	pole.y-=.14*load_back+.20*settle
	var bend:=Figure.hinge(top,wrist,pole,Figure.S.ARM,Figure.S.FOREARM)
	body.bone("UpperArmR",top,bend)
	body.bone("ForearmR",bend,wrist)
	# Stack the knuckles over the forearm through contact. The relaxed
	# pose's wrist angle only returns as the fingers open.
	var facing:=eye.basis*palm
	var stack:=Quaternion(facing.y,(wrist-bend).normalized())
	var alignment:=.98*smoothstep(0.,.102,t)*(1.-smoothstep(.245,.439,t))
	hand.transform=Transform3D(Basis(Quaternion.IDENTITY.slerp(stack,alignment))*facing,wrist)
	body.fit_skin()
