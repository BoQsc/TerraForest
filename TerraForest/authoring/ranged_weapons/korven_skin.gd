# SPDX-License-Identifier: 0BSD
# K20 bind and joint data CC0-1.0. All positions are in metres in
# wrist space. There is only one skinning pass over the sculpted rest.
extends RefCounted

const Pad=preload("thenar_width.gd")
const Layout=preload("../hand_rig/fitted_layout.gd")
const Studio=preload("../survivor_controls/motion.gd")
const DIGITS:=["Index","Middle","Ring","Little","Thumb"]
const PALM:=0
const ARM:=1
const PAD:=17
const JOINTS:=18

var skeleton:=Skeleton3D.new()
var original:Mesh
var rest:PackedVector3Array
var ids:PackedInt32Array
var joints:=PackedInt32Array()
var weights:=PackedFloat32Array()
var origins:=PackedVector3Array()
var angles:=PackedVector3Array()
var fingers:=PackedInt32Array()
var arm_vertices:=PackedInt32Array()
var pad_vertices:=PackedInt32Array()
var arm_axis:=Vector3.ZERO
var arm_angle:=0.
var arm_direction:=Vector3.ZERO
var arm_roll:=0.
var handed:=0.
var mount:Transform3D
var is_left:=false
var bones_written:=0
var seams:=0
var bind_calls:=0
var wrist_load:=0.
var max_stencil:=0
var reason:=""

func reject(message:String) -> bool:
	reason=message
	print("RIG rejected ",message)
	return false

func joint(label:String, centre:Vector3, parent:int) -> void:
	var j:=skeleton.add_bone(label)
	if parent>=0:skeleton.set_bone_parent(j,parent)
	var offset:=centre if parent<0 else centre-origins[parent]
	skeleton.set_bone_rest(j,Transform3D(Basis.IDENTITY,offset))
	origins.append(centre)

func original_weights(hand, i:int) -> Dictionary:
	var d:int=hand.layout.digit[i]
	if d<0:
		var arm:=smoothstep(.004,.064,-hand.guard.bind[i].y)
		return {PALM:1.-arm,ARM:arm}
	var u:float=hand.layout.at[d][hand.layout.row[i]]
	var base:=2+3*d
	var first:=smoothstep(.064,.225,u)
	var second:=smoothstep(.34,.475,u)
	var last:=smoothstep(.63,.785,u)
	# Fully rigid distal pad and nail. Fingers share the same landmarks
	# even though the fitted index has twice as many cross-sections.
	return {PALM:1.-first,base:first-second,base+1:second-last,base+2:last}

func pad_zone(p:Vector3) -> float:
	var offset:=p*1000.-Pad.PIVOT
	var x:=offset.dot(Pad.ACROSS)
	var y:=offset.dot(Pad.LENGTH)
	var z:=offset.dot(Pad.DEPTH)
	return (1.-smoothstep(3.,16.,absf(x+3.)))*(1.-smoothstep(4.,19.,absf(y-3.))) \
			*(1.-smoothstep(1.,13.,z))*smoothstep(-16.,-8.,z)

func bind_hand(hand, left:bool) -> bool:
	is_left=left
	handed=hand.handed
	mount=hand.transform
	original=hand.skin.mesh
	var data:=original.surface_get_arrays(0)
	rest=data[Mesh.ARRAY_VERTEX]
	ids=data[Mesh.ARRAY_INDEX]
	if hand.layout.shaft or hand.layout.digit.size()!=3087 or rest.size()!=(11070 if left else 3087):
		return reject("unexpected hand chart")
	if hand.skin.transform!=Transform3D.IDENTITY:return reject("non-local skin")
	var begin:=Time.get_ticks_usec()
	var memory:=OS.get_static_memory_usage()
	skeleton.name="SupportRig" if left else "PrimaryRig"
	hand.add_child(skeleton)
	joint("Wrist",Vector3.ZERO,-1)
	joint("Forearm",Vector3.ZERO,PALM)
	for d in 5:
		var chain:PackedVector3Array=hand.layout.centers(rest,d)
		var parent:=PALM
		for k in 3:
			var row:int=hand.layout.landmark(d,[.064,.409,.704][k])
			var label:String=["Base","Middle","Tip"][k] if d!=4 else ["Saddle","Base","Tip"][k]
			joint(DIGITS[d]+label,chain[row],parent)
			parent=origins.size()-1
	# Keep the digit bones independent of the small pressure change on
	# the free side of the thenar pad. No motion is applied to its nails.
	joint("Thenar",Pad.PIVOT*.001 if left else origins[14],PALM)
	if skeleton.get_bone_count()!=JOINTS:return reject("joint count")
	skeleton.reset_bone_poses()
	var w:Vector3=hand.wrist_degrees*PI/180.
	arm_roll=hand.wrist_degrees.z
	var dx:float=-sin(w.y)*handed
	arm_direction=Vector3(dx,-cos(w.x)*cos(w.y),-sin(w.x)*cos(w.y))
	arm_axis=arm_direction.cross(Vector3.DOWN).normalized()
	arm_angle=arm_direction.angle_to(Vector3.DOWN)
	var inv:=mount.basis.inverse()
	for pair in [Vector2(-3.,0.),Vector2(-10.,16.),Vector2(1.,12.)]:
		# Receiver-frame axes expressed in this hand's bind. No stretch.
		angles.append(inv*Vector3.RIGHT*deg_to_rad(pair.x))
		angles.append(inv*Vector3.UP*deg_to_rad(pair.y))
	var charts:Array[Dictionary]=[]
	for i in hand.layout.digit.size():
		charts.append(original_weights(hand,i))
	if left:
		# Reconstruct the exact subdivision stencil from the authored
		# texture chart. Never choose a nearby point on another finger.
		var file:=FileAccess.open(preload("palm_surface.gd").SOURCE,FileAccess.READ)
		if not file:return reject("subdivision map unavailable")
		while not file.eof_reached():
			var line:=file.get_line()
			if not line.begins_with("# edge "):continue
			var edge:=line.split(" ",false)
			var mix:Dictionary={}
			for k in [2,3]:
				var id:=edge[k].to_int()-1
				if id<0 or id>=charts.size():return reject("bad edge")
				for j in charts[id]:
					mix[j]=float(mix.get(j,0.))+.5*charts[id][j]
			charts.append(mix)
		file.close()
	if charts.size()!=rest.size():return reject("missing weights")
	var welded:={}
	var counts:=PackedInt32Array()
	counts.resize(JOINTS)
	joints.resize(4*charts.size())
	weights.resize(joints.size())
	for i in charts.size():
		var mix:Dictionary=charts[i]
		var press:=pad_zone(rest[i]) if left else 0.
		if press>0.:
			for j in mix:mix[j]*=1.-press
			mix[PAD]=press
		# Skin weights use UNORM16 storage in the ArrayMesh. Quantize
		# cumulative weight once so each row sums to exactly 65535.
		var keys:=mix.keys()
		keys.sort()
		var portion:=0.
		var previous:=0
		var n:=0
		for j in keys:
			portion+=mix[j]
			var total:=roundi(portion*65535.)
			if total<=previous:continue
			if n>=4:return reject("more than four influences")
			joints[i*4+n]=j
			weights[i*4+n]=float(total-previous)/65535.
			if j==ARM:arm_vertices.append(i)
			if j==PAD:pad_vertices.append(i)
			if j>=2 and j<5:fingers.append(i)
			counts[j]+=1
			previous=total
			n+=1
		if previous!=65535:return reject("weight sum")
		max_stencil=maxi(max_stencil,n)
		if welded.has(rest[i]):
			var src:int=welded[rest[i]]
			for k in 4:
				if joints[src*4+k]!=joints[i*4+k] or weights[src*4+k]!=weights[i*4+k]:
					return reject("unequal joint stencil at seam")
			seams+=1
		else:welded[rest[i]]=i
	for i in (JOINTS if left else JOINTS-1):
		if not counts[i]:return reject("unused joint "+str(i))
	if seams!=(299 if left else 161):return reject("weld count "+str(seams))
	var mesh:=ArrayMesh.new()
	data[Mesh.ARRAY_BONES]=joints
	data[Mesh.ARRAY_WEIGHTS]=weights
	var flags:=(Mesh.ARRAY_CUSTOM_R_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) if left else 0
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},flags)
	mesh.surface_set_material(0,original.surface_get_material(0))
	var readback:=mesh.surface_get_arrays(0)
	for channel in [Mesh.ARRAY_INDEX,Mesh.ARRAY_VERTEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR,Mesh.ARRAY_BONES]:
		if readback[channel]!=data[channel]:return reject("roundtrip of channel "+str(channel))
	if left and readback[Mesh.ARRAY_CUSTOM0]!=data[Mesh.ARRAY_CUSTOM0]:return reject("nail mask")
	weights=readback[Mesh.ARRAY_WEIGHTS]
	var worst:=0.
	for i in rest.size():
		var k:=i*4
		var s:=weights[k]+weights[k+1]+weights[k+2]+weights[k+3]
		worst=maxf(worst,absf(s-1.))
	if worst>.00005:return reject("weight upload")
	hand.skin.skeleton=hand.skin.get_path_to(skeleton)
	hand.skin.skin=skeleton.create_skin_from_rest_transforms()
	hand.skin.mesh=mesh
	hand.skin.custom_aabb=mesh.get_aabb().grow(.050)
	bind_calls+=1
	print("RIG ",skeleton.name," bones=",skeleton.get_bone_count()," vertices=",rest.size()," seams=",seams,
		" influences=",max_stencil," weight_error=",worst," press=",pad_vertices.size()," arm=",arm_vertices.size(),
		" bind_us=",Time.get_ticks_usec()-begin," retained=",OS.get_static_memory_usage()-memory)
	return true

func index_rotation(i:int, amount:float) -> Quaternion:
	var a:=angles[2*i]
	var b:=angles[2*i+1]
	var q:=Quaternion(a.normalized(),a.length()*amount)
	if b.length_squared()>0.:q=q*Quaternion(b.normalized(),b.length()*amount)
	return q.normalized()

func apply(aim:float, pressure:float, curl:float) -> void:
	# Bending back toward neutral reduces the wrist load as the stock
	# comes up. The shoulder end lags on recoil. Keep all grip anchors.
	var a:=arm_angle*((.083 if is_left else .057)*aim+.011*pressure)
	var rotation:=Quaternion(arm_axis,a)
	skeleton.set_bone_pose_rotation(ARM,rotation)
	bones_written+=1
	if is_left:
		skeleton.set_bone_pose_position(PAD,origins[PAD]+Pad.DEPTH*(.00032*pressure))
		bones_written+=1
	else:
		for k in 3:
			skeleton.set_bone_pose_rotation(2+k,index_rotation(k,curl))
			bones_written+=1
	var dir:=rotation*arm_direction
	wrist_load=Studio.wrist_load(rad_to_deg(-atan2(dir.z,-dir.y)),
			-handed*rad_to_deg(asin(clampf(dir.x,-1.,1.))),arm_roll).length()

# CPU reconstruction is for contact audits only. Playback uses the
# already-bound Skin and never builds a new hand mesh per frame.
func matrices() -> Array[Transform3D]:
	var result:Array[Transform3D]=[]
	for j in JOINTS:
		var x:=skeleton.get_bone_global_pose(j)
		result.append(Transform3D(x.basis,x.origin-x.basis*origins[j]))
	return result

func points() -> PackedVector3Array:
	var palette:=matrices()
	var result:=rest.duplicate()
	for j in rest.size():
		var d:=Vector3.ZERO
		for k in range(4*j,4*j+4):
			if weights[k]<=0.:break
			d+=weights[k]*(palette[joints[k]]*rest[j]-rest[j])
		result[j]+=d
	return result
