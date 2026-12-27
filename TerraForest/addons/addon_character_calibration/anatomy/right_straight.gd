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

# Study only. Advance each ring by its original centreline distance.
# The two foods use the same pinch but have different radii.
static var support_trial:=OS.get_environment("TF_SUPPORT_FIT")=="1" and ("--hands-05b" in OS.get_cmdline_user_args() or "--rest-grip" in OS.get_cmdline_user_args())
const BEAN:=Vector3(.03914,.10457,-.03864)
const BERRY:=Vector3(.04511,.10565,-.0398)
const CRADLE:=[Vector3(.09,1,-.18),Vector3(.035,1,-.16),Vector3(-.02,1,-.181),Vector3(-.075,1,-.21),Vector3(.48,1,-.14)]
const MIRROR_CRADLE:=[Vector3(.09,1,-.187),Vector3(.035,1,-.183),Vector3(-.02,1,-.188),Vector3(-.075,1,-.21),Vector3(.48,1,-.17)]
const INDEX_ARC:=[
	Vector3(.2241,.9695,-.0993),Vector3(.2115,.9483,-.2367),Vector3(.1988,.8133,-.5469),
	Vector3(.186,.6494,-.7374),Vector3(.1731,.3814,-.9081),Vector3(.1601,.0612,-.9852),
	Vector3(.147,-.1842,-.9718),Vector3(.1338,-.3298,-.9345),Vector3(.1205,-.4588,-.8803),
	Vector3(.1072,-.6107,-.7846),Vector3(.0939,-.7216,-.6859),Vector3(.0805,-.7669,-.6367),
	Vector3(.067,-.7963,-.6012),Vector3(.0535,-.812,-.5813),Vector3(.04,-.8185,-.5731)]
const THUMB_ARC:=[
	Vector3(.347,.7845,-.514),Vector3(.2961,.7499,-.5916),Vector3(.2425,.7426,-.6242),
	Vector3(.1867,.7504,-.6341),Vector3(.1289,.7552,-.6427),Vector3(.0698,.7564,-.6504),
	Vector3(.01,.7558,-.6547),Vector3(-.0499,.7573,-.6512),Vector3(-.1093,.7703,-.6283),
	Vector3(-.1676,.7843,-.5974),Vector3(-.2241,.8001,-.5564),Vector3(-.2785,.8046,-.5245),
	Vector3(-.3304,.8012,-.499),Vector3(-.3794,.7909,-.4802),Vector3(-.4254,.7758,-.4661)]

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
		start:int,finger:int,rebuilt:bool,edges:Variant,pose:Shape,cradle:bool)->void:
	var stride:=Fit.STRIDE if rebuilt else Fit.ROOT
	var rings:=Fit.PROFILE.size()-1 if rebuilt else Rest.SECTIONS.size()-1
	var t0:float=Fit.PROFILE[1].x if rebuilt else Rest.SECTIONS[0]
	var centres:=PackedVector3Array()
	var goals:=PackedVector3Array()
	for k:int in rings+1:
		var count:=1 if k==rings else (Fit.SIDES if rebuilt else stride)
		var centre:=Vector3.ZERO
		for i:int in count:centre+=points[start+k*stride+i]
		centres.append(centre/float(count))
		var t:float=1. if k==rings else (Fit.PROFILE[k+1].x if rebuilt else Rest.SECTIONS[k])
		var u:float=(t-t0)/(1.-t0)
		if cradle or (support_trial and pose==Shape.PINCH):
			if k==0:goals.append(centres[0])
			else:
				var direction:Vector3
				if cradle:direction=MIRROR_CRADLE[finger] if Rest.mirror_trial else CRADLE[finger]
				elif rebuilt:
					var section:=1
					while Rest.SECTIONS[section]<t:section+=1
					var blend:=inverse_lerp(Rest.SECTIONS[section-1],Rest.SECTIONS[section],t)
					direction=INDEX_ARC[maxi(0,section-2)].lerp(INDEX_ARC[section-1],blend)
				else:direction=THUMB_ARC[k-1] if finger==4 else INDEX_ARC[k-1]
				goals.append(goals[k-1]+direction.normalized()*centres[k-1].distance_to(centres[k]))
		elif pose==Shape.PINCH:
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
	for k:int in rings+1:
		var lo:=maxi(0,k-1)
		var hi:=mini(k+1,rings)
		var from:Vector3=(centres[hi]-centres[lo]).normalized()
		var to:Vector3=(goals[hi]-goals[lo]).normalized()
		var q:=Quaternion(from,to)
		if k==0:q=Quaternion.IDENTITY.slerp(q,.38)
		var length:=1 if k==rings else stride
		var origin:=centres[k]
		var target:=goals[k]
		for j:int in length:
			var i:=start+k*stride+j
			if edges!=null and (rebuilt or finger==4):edges[points[i]]=i
			points[i]=target+q*(points[i]-origin)
			normals[i]=q*normals[i]

# One cached blend target. Match split nail and UV vertices by their
# original positions so the seams stay welded as the fist closes.
static func make_gesture(source:Mesh,rest_count:int,pose:Shape,cradle:=false)->ArrayMesh:
	# Use the original reflected arrays for all three targets. Each pose
	# replaces its own array slots without reading the uploaded mesh back.
	var a:Array=source.get_meta(&"reflected_arrays").duplicate() if source.has_meta(&"reflected_arrays") else source.surface_get_arrays(0)
	var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX].duplicate()
	var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL].duplicate()
	var revised:=points.size()!=rest_count
	var first:=rest_count-5*Rest.DIGIT
	# The forearm shader trails the free fingers by up to 0.1 radian.
	# Only lock the fingers that are bearing weight on this cached mesh.
	if cradle or (support_trial and pose==Shape.PINCH):
		var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
		var index_end:=first+Rest.DIGIT*(4 if cradle else 1)
		if revised:index_end-=Fit.FREE
		for i:int in range(first,index_end):colors[i]=Color(colors[i],1.)
		if revised:
			for i:int in range(rest_count-Fit.FREE,rest_count-Fit.FREE+Fit.ROOT+1+Fit.STRIDE*(Fit.PROFILE.size()-1)+1):
				colors[i]=Color(colors[i],1.)
		a[Mesh.ARRAY_COLOR]=colors
	var end:=rest_count-Fit.FREE if revised else rest_count
	var layout:Fit.GripSkin=source.get_meta(&"reflected_layout",null) if source.has_meta(&"reflected_layout") else null
	var edges:Variant=null if layout or not revised else {}
	for digit in (4 if pose==Shape.POINT else 5): # Keep the 05B thumb relaxed when pointing.
		if pose==Shape.PINCH and digit>0 and digit<4:continue
		var start:=first+digit*Rest.DIGIT
		if revised:start=end+Fit.ROOT+1 if digit==0 else start-Fit.FREE
		_pose_digit(points,normals,start,digit,revised and digit==0,edges,pose,cradle)
	if layout:
		# The fit already records the seam sources in append order.
		# Thumb indices in GripSkin include the extra free grip rings.
		var at:=end+Fit.ROOT+1+Fit.STRIDE*(Fit.PROFILE.size()-1)+1
		for v:int in layout.index_sources:
			points[at]=points[v]
			normals[at]=normals[v]
			at+=1
		for v:int in layout.duplicates:
			var src:=v-Fit.FREE if v>=rest_count-Rest.DIGIT else v
			points[at]=points[src]
			normals[at]=normals[src]
			at+=1
	elif revised:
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
