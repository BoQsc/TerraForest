# SPDX-License-Identifier: 0BSD
# Bind the angular controls to either GLB surface in wrist space.
extends Skeleton3D

const ControlSet=preload("hand_controls.gd")
const Layout=preload("fitted_layout.gd")
const Guard=preload("pose_guard.gd")
var layout:=Layout.new()
var rest_angles:Array
var knots:Array[PackedFloat32Array]=[]
const CUP_PIVOT:=Vector3(0,.026,0)
var source:Mesh
var skin:=MeshInstance3D.new()
var frozen:ShaderMaterial
var original:Array
var chains:Array[PackedVector3Array]=[]
var handed:=1.
var guard:Guard
var controls:Array=[]
var joints:=PackedVector3Array()
var displayed:=PackedVector3Array()

func bone(title:String,parent:int,anchor:Vector3)->int:
	var i:=add_bone(title)
	if parent>=0:set_bone_parent(i,parent)
	var offset:=anchor if parent<0 else anchor-get_bone_global_rest(parent).origin
	set_bone_rest(i,Transform3D(Basis.IDENTITY,offset))
	return i

func bind_survivor(h:Dictionary,mesh:Mesh,left:bool,shaft:bool)->bool:
	handed=-1. if left else 1.
	source=mesh
	original=source.surface_get_arrays(0)
	if not layout.decode(h,original,shaft):return false
	rest_angles=ControlSet.SHAFT if shaft else ControlSet.REST
	var material:=source.surface_get_material(0) as ShaderMaterial
	if not material or not material.get_shader_parameter("palm"):return false
	# Keep the signed nail and palm chart and the GLB's grip shader. An
	# authored pose must not also receive the open-hand idle finger bend.
	frozen=material.duplicate()
	frozen.set_shader_parameter("free_fingers",false)
	var wrist:=bone("Wrist",-1,Vector3.ZERO)
	for d in 5:
		var chain:=layout.centers(original[Mesh.ARRAY_VERTEX],d)
		chains.append(chain)
		# Locate joint weights by distance along the stored finger profile.
		# The dense index has more than twice as many sections.
		var samples:=PackedFloat32Array()
		for t in layout.at[d]:
			var hi:=1
			while hi<h.sections.size()-1 and h.sections[hi]<t:hi+=1
			samples.append(hi-1+clampf(inverse_lerp(h.sections[hi-1],h.sections[hi],t),0.,1.))
		knots.append(samples)
		var parent:=wrist
		var title:String=ControlSet.DIGITS[d]
		if d<4:parent=bone(title+" metacarpal",parent,CUP_PIVOT)
		for k in 3:
			var joint:String=(["MCP","PIP","DIP"] if d<4 else ["CMC","MCP","IP"])[k]
			var ring:=layout.landmark(d,[.064,.409,.704][k])
			parent=bone(title+" "+joint,parent,chain[ring])
	reset_bone_poses()
	guard=Guard.new(original,layout,handed)
	if not guard.valid:return false
	add_child(skin)
	skin.skeleton=NodePath("")
	return true

func flex(degrees:float)->Basis:
	return Basis(Vector3.RIGHT,-deg_to_rad(degrees))

func yaw(degrees:float)->Basis:
	return Basis(Vector3.UP,handed*deg_to_rad(degrees))

func spread(degrees:float)->Basis:
	return Basis(Vector3.BACK,handed*deg_to_rad(degrees))

func cup(degrees:float,lane:float)->Basis:
	var angle:=degrees*smoothstep(-.012,.041,lane)
	return flex(angle*.64)*yaw(angle)

func rotations(a:Array)->Array[Basis]:
	var out:Array[Basis]=[spread(a[1])*flex(a[0])*yaw(a[2])]
	for d in 4:
		var j:=4+d*4
		out.append(cup(a[3],chains[d][0].x*handed))
		var seat:=guard.alignment
		out.append(spread(a[j+3])*seat.inverse()*flex(a[j]-rest_angles[j])*seat)
		out.append(seat.inverse()*flex(a[j+1]-rest_angles[j+1])*seat)
		out.append(seat.inverse()*flex(a[j+2]-rest_angles[j+2])*seat)
	out.append(flex(a[20]-rest_angles[20])*yaw(rest_angles[21]-a[21]))
	out.append(spread(rest_angles[22]-a[22]))
	out.append(spread(rest_angles[23]-a[23]))
	return out

# A smooth angular field is integrated along the original links. Interpolating
# positions at a bent hinge would shorten the finger. Transport each complete
# section, including the nail and its tangent frame, in a single rigid basis.
# Rest rings are unevenly spaced. Give more rotation to long links and
# less to the short inside crease at the middle and distal knuckles.
const WEIGHTS:=[
	[.34,.83,1.,1.,1.,1.,1.,1.,1.,1.,1.,1.,1.,1.,1.,1.],
	[0.,.04,.41,.53,.57,.75,1.,1.,1.,1.,1.,1.,1.,1.,1.,1.],
	[0.,0.,0.,0.,0.,0.,.18,.42,.52,.70,1.,1.,1.,1.,1.,1.]]
func frame(r:Array[Basis],base:int,k:float)->Basis:
	var result:=Basis.IDENTITY
	for j in 3:
		var t:=lerpf(WEIGHTS[j][floori(k)],WEIGHTS[j][ceili(k)],k-floorf(k))
		result*=Basis.IDENTITY.slerp(r[base+j],t)
	return result

func carry(a:Array,i:int,p:Vector3,b:Basis)->void:
	a[Mesh.ARRAY_VERTEX][i]=p
	a[Mesh.ARRAY_NORMAL][i]=b*original[Mesh.ARRAY_NORMAL][i]

func build(a:Array)->Dictionary:
	var r:=rotations(a)
	var out:=original.duplicate(true)
	var src:PackedVector3Array=original[Mesh.ARRAY_VERTEX]
	var marks:=PackedVector3Array([Vector3.ZERO])
	var neutral:=a==rest_angles
	if not neutral:
		for i in layout.palm:
			var p:=src[i]
			if p.y<-.075:continue
			var w:=Basis.IDENTITY.slerp(r[0],smoothstep(-.075,.012,p.y))
			var m:=cup(a[3]*smoothstep(.028,.090,p.y),p.x*handed)
			carry(out,i,w*(CUP_PIVOT+m*(p-CUP_PIVOT)),w*m)
	for d in 5:
		var chain:=chains[d]
		var j:=2+d*4 if d<4 else 17
		var metacarpal:=r[j-1] if d<4 else Basis.IDENTITY
		var base:=r[0]*metacarpal
		var center:=r[0]*(CUP_PIVOT+metacarpal*(chain[0]-CUP_PIVOT))
		for k in chain.size():
			var u:=knots[d][k]
			if k>0:center+=base*frame(r,j,.5*(u+knots[d][k-1]))*(chain[k]-chain[k-1])
			if k in [0,layout.landmark(d,.409),layout.landmark(d,.704),chain.size()-1]:marks.append(center)
			if neutral:continue
			var section:=base*frame(r,j,u)
			for i in layout.rings[d][k]:
				carry(out,i,center+section*(src[i]-chain[k]),section)
	if not neutral:
		for i in layout.seams:
			for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
				out[slot][i]=out[slot][layout.seams[i]]
	return {"arrays":out,"basis":r,"marks":marks,"values":a.duplicate(),"neutral":neutral,
		"screen":guard.passive(src) if neutral else out[Mesh.ARRAY_VERTEX]}

func accept(candidate:Dictionary)->void:
	var result:=source
	if not candidate.neutral:
		result=ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,candidate.arrays)
		result.surface_set_material(0,source.surface_get_material(0))
	for i in get_bone_count():set_bone_pose_rotation(i,candidate.basis[i].get_rotation_quaternion())
	skin.material_override=null if candidate.neutral else frozen
	skin.mesh=result
	controls=candidate.values
	joints=candidate.marks
	displayed=candidate.screen
