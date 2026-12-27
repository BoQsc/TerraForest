# SPDX-License-Identifier: 0BSD
# Pose and hand shape data CC0-1.0. Only the interactive human study uses this.
extends RefCounted

const Fit=preload("index_fit.gd")
const Rest=preload("hand_rest.gd")
const Figure=preload("../mannequin.gd")
const CONTACT:=11./60.
const DURATION:=.48
enum Shape { FIST, POINT, SUPPORT, PINCH }
# Centre of a small portion between the left index and thumb pads.
const PORTION:=Vector3(.039,.116,-.053)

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

static func _pose_digit(points:PackedVector3Array,normals:PackedVector3Array,
		start:int,finger:int,rebuilt:bool,edges:Dictionary,pose:Shape)->void:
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
		var u:float=(t-t0)/(1.-t0)
		if pose==Shape.PINCH:
			# Curl the index from its own web and oppose the thumb pad.
			# The other three fingers retain the relaxed 05B silhouette.
			if finger==4:
				goals.append(centres[0].bezier_interpolate(Vector3(.061,.079,-.020),
					Vector3(.058,.093,-.050),PORTION+Vector3(.007,-.010,-.002),u))
			else:
				goals.append(centres[0].bezier_interpolate(Vector3(.031,.130,-.009),
					Vector3(.031,.154,-.056),PORTION+Vector3(-.005,.011,.000),u))
		elif pose==Shape.SUPPORT or (pose==Shape.POINT and finger==0):
			# Length comes from the fitted 05B digit, including the nail.
			# Open it from the web with a little flex at the last joint.
			if k==0:goals.append(centres[0])
			else:
				var tangent:=Vector3(-.050,.996,-.045-.21*u*u).normalized()
				if pose==Shape.SUPPORT:
					tangent=Vector3(.51*(1.-u),1.,.11) if finger==4 else Vector3(.021-.014*finger,1.,-.052-.058*u)
					tangent=tangent.normalized()
				goals.append(goals[k-1]+tangent*centres[k-1].distance_to(centres[k]))
		else:
			var full:=_path(centres[0],u,finger)
			goals.append(centres[k].lerp(full,.36+.045*finger) if pose==Shape.POINT else full)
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
static func make_gesture(source:Mesh,rest_count:int,pose:Shape)->ArrayMesh:
	var a:=source.surface_get_arrays(0)
	var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX].duplicate()
	var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL].duplicate()
	var revised:=points.size()!=rest_count
	var first:=rest_count-5*Rest.DIGIT
	var end:=rest_count-Fit.FREE if revised else rest_count
	var edges:={}
	for digit in (4 if pose==Shape.POINT else 5): # Keep the 05B thumb relaxed when pointing.
		if pose==Shape.PINCH and digit>0 and digit<4:continue
		var start:=first+digit*Rest.DIGIT
		if revised:start=end+Fit.ROOT+1 if digit==0 else start-Fit.FREE
		_pose_digit(points,normals,start,digit,revised and digit==0,edges,pose)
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
	mesh.add_blend_shape(["Fist","Point","Support","Pinch"][pose])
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
		_closed=make_gesture(_open,body.open_right_hand().surface_get_array_len(0),Shape.FIST)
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
	var inverse:=eye.affine_inverse()
	var rest:=inverse*hand.transform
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
	# Swing the chest around the body. Pose both arms in the same level
	# camera frame as the resting hands, then fit the sleeves to the turn.
	const HALF:=Vector3.RIGHT*(Figure.S.SPAN*.5)
	var centre:Vector3=body.parts.Neck.position
	var pivot:=centre-HALF*.68
	var turn:=Basis(Vector3.UP,.339*lead-.068*load_back-.022*settle)
	var twist:=Transform3D(turn,pivot-turn*pivot)
	var chest:Node3D=body.parts.Torso
	chest.transform=twist*chest.transform
	var optical:=Figure.level_shoulder(body.arm_state.x)-eye.origin-centre
	var left:=twist*(centre-HALF)
	var right:=twist*(centre+HALF)
	var support:Node3D=body.parts.HandL
	var socket:=left+optical
	var guard:=inverse*support.position+Vector3(.018,.022,.005)*brace
	guard=socket+(guard-socket).limit_length(Figure.S.ARM+Figure.S.FOREARM-.001)
	var left_pole:=Vector3(-1.,.11,.32) if _profile else Vector3(-.51,-1.,.78)
	var joint:=eye*Figure.hinge(socket,guard,left_pole,Figure.S.ARM,Figure.S.FOREARM)
	body.bone("UpperArmL",Figure.sleeve_anchor(left,joint),joint)
	body.bone("ForearmL",joint,eye*guard)
	support.transform=Transform3D(support.basis*Basis(Vector3.UP,.10*brace),eye*guard)

	var top:=right+optical
	var wrist:=top+(target-top).limit_length(Figure.S.ARM+Figure.S.FOREARM-.003)
	var pole:=Vector3(1.,-.19,.32) if _profile else Vector3(.51,-1.,.78)
	pole=pole.lerp(Vector3(1.,-.21,.05),lead)
	pole.y-=.14*load_back+.20*settle
	var bend:=Figure.hinge(top,wrist,pole,Figure.S.ARM,Figure.S.FOREARM)
	var elbow:=eye*bend
	body.bone("UpperArmR",Figure.sleeve_anchor(right,elbow),elbow)
	body.bone("ForearmR",elbow,eye*wrist)
	# Stack the knuckles over the forearm through contact. The relaxed
	# pose's wrist angle only returns as the fingers open.
	var stack:=Quaternion(palm.y,(wrist-bend).normalized())
	var alignment:=.98*smoothstep(0.,.102,t)*(1.-smoothstep(.245,.439,t))
	hand.transform=eye*Transform3D(Basis(Quaternion.IDENTITY.slerp(stack,alignment))*palm,wrist)
	body.fit_skin(twist)
