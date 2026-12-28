# SPDX-License-Identifier: 0BSD
# Original collapse tracks CC0-1.0. All coordinates in actor space.
extends RefCounted

# Time, pelvis height and drift, absolute pitch of pelvis and rib cage,
# head flexion, pair of thigh, shin and boot angles from vertical.
# The backward impact sits the pelvis down first. The shoulder blades
# and skull hit later, followed by a brief unopposed rebound.
const BACK := [
	[.00,.92,.01,-.06,-.34,.22, .05,.42, -.52,-.21, -.22,0.],
	[.13,.91,.08,.04,.32,.49, .15,.51, -.51,-.14, -.31,.04],
	[.30,.78,.19,.16,.29,-.10, .84,.93, -.398,-.21, -.21,.05],
	[.47,.50,.31,.40,.22,-.28, 1.72,1.69, -.08,.41, -.08,.24],
	[.61,.12,.43,.83,.65,-.40, 2.43,2.12, .74,1.02, .38,.61],
	[.71,.15,.46,1.13,1.14,-.38, 2.24,2.04, .84,1.27, .66,1.04],
	[.833,.104,.49,1.56,1.575,-.14, 2.06,2.04, 1.11,1.47, 1.07,1.45],
	[.902,.108,.49,1.56,1.55,.18, 2.01,2.02, 1.15,1.46, 1.16,1.45],
	[1.04,.106,.49,1.53,1.49,-.22, 1.95,1.63, 1.24,1.46, 1.19,1.31],
	[1.20,.106,.49,1.56,1.556,.07, 1.94,1.72, 1.24,1.46, 1.22,1.36],
	[1.51,.106,.49,1.56,1.553,.01, 1.90,1.64, 1.27,1.446, 1.23,1.43],
	[1.82,.106,.49,1.56,1.553,.01, 1.90,1.64, 1.27,1.446, 1.23,1.43],
]
# Momentum takes the left knee, then the right. The leading arm reaches
# past the face and the other arm is left behind as the chest falls.
const FRONT := [
	[.00,.84,-.03,-.20,-.81,.48, .24,.34, -.54,-.84, 0.,-.56],
	[.11,.82,-.06,-.18,-.54,.72, .03,.88, -.74,-.45, -.50,-.27],
	[.25,.68,-.08,-.24,-.87,-.08, -.14,1.18, -1.16,-.49, -.83,-.03],
	[.385,.515,-.09,-.25,-.98,-.31, -.12,.95, -1.57,-.77, -1.12,-.24],
	[.49,.47,-.145,-.48,-.77,-.32, -.49,.44, -1.68,-1.34, -1.53,-.90],
	[.62,.39,-.235,-.84,-.93,-.13, -.81,-.29, -1.66,-1.55, -1.84,-1.29],
	[.755,.20,-.37,-1.19,-1.49,.08, -1.29,-1.12, -1.88,-1.69, -2.04,-1.67],
	[.836,.103,-.42,-1.52,-1.55,.09, -1.51,-1.44, -2.01,-1.80, -2.29,-2.07],
	[.96,.122,-.457,-1.51,-1.48,.16, -1.53,-1.49, -1.88,-2.08, -2.26,-2.19],
	[1.14,.105,-.475,-1.56,-1.523,.06, -1.51,-1.51, -1.64,-1.76, -2.04,-2.18],
	[1.32,.105,-.48,-1.56,-1.523,.025, -1.51,-1.50, -1.68,-1.67, -2.11,-2.06],
	[1.68,.105,-.48,-1.56,-1.523,.025, -1.51,-1.50, -1.66,-1.64, -2.14,-2.08],
]

var active := false
var _settled := false
var _source:Array[Transform3D]
var _values := PackedFloat32Array()

func begin(driver:RefCounted) -> void:
	active = true
	_settled = false
	_source.resize(57)
	for i in 57: _source[i] = driver.rig.get_bone_pose(i)
	_values.resize(12)

# Time-aware Hermite tangents. Stop at local extrema, including impact.
static func slope(keys:Array,i:int,k:int) -> float:
	if i == 0 or i+1 == keys.size(): return 0.
	var a:float = (keys[i][k]-keys[i-1][k])/(keys[i][0]-keys[i-1][0])
	var b:float = (keys[i+1][k]-keys[i][k])/(keys[i+1][0]-keys[i][0])
	return 2.*a*b/(a+b) if a*b > 0. else 0.

func _track(keys:Array,t:float) -> void:
	var j := 0
	while j+2 < keys.size() and t >= keys[j+1][0]: j += 1
	var span:float = keys[j+1][0]-keys[j][0]
	var u := clampf((t-keys[j][0])/span,0.,1.)
	for k in range(1,12):
		_values[k] = lerpf(keys[j][k],keys[j+1][k],u*u*(3.-2.*u)) + span*u*(1.-u)*(
			(1.-u)*slope(keys,j,k)-u*slope(keys,j+1,k))

func _joint_rotation(rig:Skeleton3D,id:int,b:Basis,w:float) -> void:
	rig.set_bone_pose_rotation(id,_source[id].basis.get_rotation_quaternion().slerp(b.get_rotation_quaternion(),w))

func pose(driver:RefCounted,t:float,front:bool,left_lead:=false) -> void:
	if _settled: return
	_settled = t >= 1.82
	var rig:Skeleton3D = driver.rig
	var j:Dictionary = driver.joints
	var v := _values
	_track(FRONT if front else BACK,t)
	var w := smoothstep(0.,.212,t)
	var shock := smoothstep(0.,.141,t)
	var settle := smoothstep(.50,1.48,t)
	var pitch := v[3]
	var pelvis := Basis(Vector3.RIGHT,pitch)
	var root := _source[j.Pelvis].origin.lerp(Vector3(0.,v[1],v[2]),w)
	rig.set_bone_pose(j.Pelvis,Transform3D(_source[j.Pelvis].basis.slerp(pelvis,w),root))
	var bend := v[4]-pitch
	var twist := (.28 if front else -.31)*(1.-smoothstep(.15,.83,t))
	_joint_rotation(rig,j.Lumbar,Basis(Vector3.RIGHT,.38*bend),shock)
	_joint_rotation(rig,j.Spine,Basis.from_euler(Vector3(.38*bend,twist*.59,0.)),shock)
	_joint_rotation(rig,j.Chest,Basis.from_euler(Vector3(.24*bend,twist*.41,0.)),shock)
	var face := (1.29 if front else -.91)*smoothstep(.47,1.23,t)
	# Let the head loll to one side as the weight leaves the neck.
	var slack := (-.444 if front else .264)*smoothstep(.72,1.56,t)
	_joint_rotation(rig,j.Neck,Basis.from_euler(Vector3(.42*v[5]+slack,.41*face,0.)),shock)
	_joint_rotation(rig,j.Head,Basis.from_euler(Vector3(.58*v[5],.59*face+.41*twist,.06*settle)),shock)
	var chest := rig.get_bone_global_pose(j.Chest).basis
	for leg in driver.legs:
		var s:float = leg.s
		var r := int(s>0.)
		var out := Basis(Vector3.UP,s*settle*((.235 if r else .076) if front else (-.121 if r else -.34)))
		var thigh := out*Basis(Vector3.RIGHT,v[6+r])
		var sink := (-.013 if r else .037) if front else (-.053 if r else -.122)
		var shin := out*Basis(Vector3.RIGHT,v[8+r]+sink*settle)
		var foot := out*Basis(Vector3.RIGHT,v[10+r])*Basis(Vector3.BACK,s*settle*(.29 if front else -.32))
		_joint_rotation(rig,leg.hip,pelvis.transposed()*thigh,w)
		_joint_rotation(rig,leg.knee,thigh.transposed()*shin,w)
		_joint_rotation(rig,leg.ankle,shin.transposed()*foot,w)
		_joint_rotation(rig,leg.toe,Basis.IDENTITY,w)
	var floor_offset := support(driver,false,front)
	root.y -= minf(floor_offset,0.)+maxf(floor_offset,0.)*smoothstep(.0,.17,t)
	rig.set_bone_pose_position(j.Pelvis,root)
	for leg in driver.legs:
		_arm(rig,leg,chest,t,front,left_lead)

func _arm(rig:Skeleton3D,l:RefCounted,chest:Basis,t:float,front:bool,left_lead:bool) -> void:
	var right:bool = (l.s>0.)!=left_lead
	var w := smoothstep(.052,.302,t)
	var impact := smoothstep(.29,.83,t)
	var release := smoothstep(.81,1.58,t)
	var reach := 0.
	var spread := 0.
	var bend := 0.
	if front:
		reach = lerpf(.74,1.476,impact) if right else lerpf(-.56,-1.445,impact)
		spread = lerpf(1.31,.91,impact)-.18*release if right else lerpf(.98,1.197,impact)
		bend = .31+.49*impact-.19*release if right else .235+.15*release
	else:
		reach = lerpf(.66,1.36,impact) if right else lerpf(.13,-1.27,impact)
		spread = lerpf(1.19,.618,impact)-.21*release if right else lerpf(1.08,.61,impact)
		bend = .52-.34*impact if right else .36+.21*impact
	_joint_rotation(rig,l.clavicle,Basis.IDENTITY,w)
	var shoulder := rig.get_bone_global_pose(l.upper).origin
	# Respect the ground independently at elbow and wrist. Once contact
	# is imminent swing the elbow out along the floor.
	var flat := smoothstep(.30,.75,t)
	var s:float = l.s
	var yaw := (1.19 if right else -1.17) if front else (.67 if right else .89)
	var fore := (.82 if right else -.58) if front else (.33 if right else 1.34)
	var elevation := asin(clampf((shoulder.y-.055)/.30,-.85,.94))
	var arm_roll := -1.46 if front else 1.46
	var upper := Basis(Vector3.RIGHT,reach)*Basis(Vector3.BACK,-s*spread)
	var supported := Basis(Vector3.UP,s*yaw)*Basis(Vector3.BACK,-s*elevation)*Basis(Vector3.RIGHT,arm_roll)
	upper = upper.slerp(supported,flat)
	upper = _limit_drop(upper,s,(shoulder.y-.055)/.30)
	var local := chest.transposed()*upper
	_joint_rotation(rig,l.upper,local,w)
	_joint_rotation(rig,l.cap,Basis.IDENTITY.slerp(local,.55),w)
	var height := (.047 if right else .056) if front else (.079 if right else .055)
	var down := asin(clampf((shoulder.y+.30*s*upper.x.y-height)/.26,-.92,.93))
	var forearm := Basis(Vector3.UP,s*fore)*Basis(Vector3.BACK,-s*down)*Basis(Vector3.RIGHT,arm_roll)
	var elbow := Basis(Vector3.UP,s*bend)*Basis(Vector3.BACK,s*.21*impact)
	elbow = elbow.slerp(upper.transposed()*forearm,flat)
	var clearance := shoulder.y+.30*s*upper.x.y
	elbow = upper.transposed()*_limit_drop(upper*elbow,s,minf((clearance-.045)/.26,(clearance-.031)/.415))
	_joint_rotation(rig,l.elbow,elbow,w)
	_joint_rotation(rig,l.twist,Basis(Vector3.RIGHT,-.83 if right else -.37),w)
	_joint_rotation(rig,l.hand,Basis.IDENTITY,flat)

static func _limit_drop(b:Basis,s:float,drop:float) -> Basis:
	var axis := b.x*s
	if axis.y >= -drop: return b
	var projected := axis.slide(Vector3.UP).normalized()
	var y := clampf(-drop,-1.,1.)
	var target := projected*sqrt(1.-y*y)+Vector3.UP*y
	return Basis(Quaternion(axis.normalized(),target.normalized()))*b

# Ground the lowest boot, knee, hip, rib, elbow, hand or head proxy.
static func support(driver:RefCounted,arms:=true,front:=false) -> float:
	var rig:Skeleton3D = driver.rig
	var j:Dictionary = driver.joints
	var low := rig.get_bone_global_pose(j.Pelvis).origin.y-(.144 if front else .14)
	low = minf(low,rig.get_bone_global_pose(j.Chest).origin.y-(.14 if front else .126))
	var face := rig.get_bone_global_pose(j.Head)
	low = minf(low,(face*Vector3(0.,.078,-.01)).y-.076)
	low = minf(low,(face*Vector3(0.,.156,-.145)).y-.008)
	for l in driver.legs:
		var boot := rig.get_bone_global_pose(l.ankle)
		low = minf(low,(boot*Vector3(0.,-.09,-.14418)).y)
		low = minf(low,(boot*Vector3(0.,-.09,.0761)).y)
		low = minf(low,boot.origin.y-.066)
		low = minf(low,rig.get_bone_global_pose(l.knee).origin.y-.074)
		if not arms: continue
		low = minf(low,rig.get_bone_global_pose(l.elbow).origin.y-.052)
		low = minf(low,rig.get_bone_global_pose(l.hand).origin.y-.034)
		low = minf(low,(rig.get_bone_global_pose(l.hand)*Vector3(.155*l.s,0,0)).y-.019)
	return low
