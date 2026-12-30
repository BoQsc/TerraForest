# SPDX-License-Identifier: 0BSD
# VORAN joint and skin data CC0-1.0. Preserve the wrist-local fitted surfaces.
extends "korven_skin.gd"

# Measured distance along the index from fitted ring 11 to 19, eased at
# the ends. Uneven ring spacing needs a wider blend on the tight inside bend.
const INDEX_TIP:=[0.,.145028,.397243,.564704,.711919,.840604,.934484,.988433,1.]
var skin_node:MeshInstance3D
var inv_mount:Basis
var side:bool

func bind(wrist:Node3D,support_side:bool) -> bool:
	side=support_side
	mount=wrist.transform
	inv_mount=mount.basis.inverse()
	skin_node=wrist.get_node("Skin")
	original=skin_node.mesh
	var data:=original.surface_get_arrays(0)
	rest=data[Mesh.ARRAY_VERTEX]
	ids=data[Mesh.ARRAY_INDEX]
	if rest.size()!=3087 or ids.size()!=17544 or skin_node.transform!=Transform3D.IDENTITY:
		return reject("expected fitted charts")
	skeleton.name="SupportRig" if side else "PrimaryRig"
	wrist.add_child(skeleton)
	joint("Wrist",Vector3.ZERO,-1)
	joint("Forearm",Vector3.ZERO,PALM)
	# Fitted layout has 16 samples on the first ring, 32 on each following
	# index ring, and separate copies for the side seam and nail.
	var map:={}
	var index_of:={}
	for j in 921:index_of[rest[j]]=j
	for finger in 5:
		var parent:=PALM
		var rows:=[0,6,14] if finger==0 else [1,6,11]
		if finger==4:rows=[0,3,7]
		for row in (34 if finger==0 else 16):
			var first:=921 if row==0 else 1918+33*(row-1)
			var count:=16 if row==0 else 32
			if finger>0:
				first=937+(finger-1)*241+16*row
				count=16
			if row==(33 if finger==0 else 15):count=1
			var centre:=Vector3.ZERO
			for i in range(first,first+count):
				centre+=rest[i]
				map[i]=Vector2i(finger,row)
				index_of[rest[i]]=i
			if row in rows:
				var number:=rows.find(row)
				var label:String=["Base","Middle","Tip"][number] if finger!=4 else ["Saddle","Base","Tip"][number]
				joint(DIGITS[finger]+label,centre/count,parent)
				parent=origins.size()-1
	# Root the thumb mound separately for later corrective poses.
	joint("Thenar",origins[14],PALM)
	if index_of.size()!=2926 or origins.size()!=JOINTS:return reject("welded layout")
	skeleton.reset_bone_poses()
	joints.resize(4*rest.size())
	weights.resize(joints.size())
	for i in rest.size():
		if not index_of.has(rest[i]):return reject("unpaired seam")
		var j:int=index_of[rest[i]]
		var mix:Dictionary
		if j<921:
			var fore:=smoothstep(.006,.074,-rest[j].y)
			var thumb:=.32*(1.-smoothstep(.013,.034,rest[j].distance_to(origins[14])))*(1.-fore)
			mix={PALM:1.-fore-thumb,ARM:fore,PAD:thumb}
		else:
			var digit:Vector2i=map[j]
			var id:=2+3*digit.x
			var row:=float(digit.y)
			var dense:=digit.x==0
			var a:=smoothstep(0.,3.,row)
			var b:=smoothstep(4.,8.,row)
			var c:float=INDEX_TIP[clampi(digit.y-11,0,8)] if dense else smoothstep(9.,13.,row)
			if digit.x==4:
				b=smoothstep(2.,5.,row)
				c=smoothstep(6.,9.,row)
			mix={PALM:1.-a,id:a-b,id+1:b-c,id+2:c}
		var sum:=0.
		var prev:=0
		var offset:=i*4
		for k in mix:
			sum+=mix[k]
			var total:=roundi(65535.*sum)
			if total<=prev:continue
			joints[offset]=k
			weights[offset]=float(total-prev)/65535.
			prev=total
			offset+=1
		if prev!=65535:return reject("bind weights")
	data[Mesh.ARRAY_BONES]=joints
	data[Mesh.ARRAY_WEIGHTS]=weights
	var mesh:=ArrayMesh.new()
	var flags:=Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if not side:flags|=Mesh.ARRAY_CUSTOM_RG_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},flags)
	mesh.surface_set_material(0,original.surface_get_material(0))
	var readback:=mesh.surface_get_arrays(0)
	for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,
			Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_COLOR,Mesh.ARRAY_BONES]:
		if readback[channel]!=data[channel]:return reject("changed channel "+str(channel))
	weights=readback[Mesh.ARRAY_WEIGHTS]
	skin_node.mesh=mesh
	skin_node.skeleton=skin_node.get_path_to(skeleton)
	skin_node.skin=skeleton.create_skin_from_rest_transforms()
	skin_node.custom_aabb=mesh.get_aabb().grow(.135)
	return true

func pose(j:int,degrees:Vector3) -> void:
	var local:=inv_mount*Basis.from_euler(degrees*PI/180.)*mount.basis
	skeleton.set_bone_pose_rotation(j,local.orthonormalized().get_rotation_quaternion())

func drive(aim:float,lift:float,reach:float,press:float) -> void:
	var arm:=Vector3(6.,-2.,1.) if side else Vector3(8.,8.,-2.)
	pose(ARM,arm*aim-Vector3.RIGHT*lift*.74)
	if side:return
	# First clear the frame. Finish the curl only inside the guard.
	var bend:=reach*reach
	pose(2,Vector3(-12.*reach,-2.5*reach*(1.-reach),0.))
	pose(3,Vector3(2.*reach,5.*bend,0.))
	pose(4,Vector3(2.*reach,(23.3+3.45*press)*bend,0.))
