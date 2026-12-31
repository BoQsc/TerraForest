# SPDX-License-Identifier: 0BSD
# One fitted pair for the survivor and all first-person actions.
extends RefCounted

const Rest=preload("hand_rest.gd")
const Package=preload("survivor_package.gd")
const IndexFit=preload("index_fit.gd")
const Hatchet=preload("hatchet.gd")
const HandStandard=preload("hand_standard.gd")
var rest:=Rest.new()
var current:Mesh
var hatchet:=Hatchet.new()
var shared_carry:=true
var _layout:IndexFit.GripSkin
var _standard:HandStandard
var _guide:Mesh
var _sliding:Rest

# Give the wood room to run through a cupped hand. Work in the baked
# power grip's original ring order, before its reflected copy. Thumb
# split vertices share the exact final position and normal of their source.
func sliding_grip()->Rest:
	if _sliding:return _sliding
	var closed:=hatchet.grip_mesh(current,null)
	var arrays:=closed.surface_get_arrays(0)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var axis:=Hatchet.Grip.seat().x
	# Unlike the relaxed hand, the closed bake keeps the original index.
	var first:=_layout.vertex_count-5*Rest.DIGIT
	for digit in 5:
		var previous:=Vector3.ZERO
		var moved:=Vector3.ZERO
		var angle:=0.
		for k in Rest.SECTIONS.size():
			var start:=first+digit*Rest.DIGIT+k*16
			var count:=1 if k==15 else 16
			var centre:=Vector3.ZERO
			for j in count:centre+=points[start+j]
			centre/=count
			var t:float=Rest.SECTIONS[k]
			var bend:=.165*smoothstep(.07,.31,t)+.47*smoothstep(.29,.54,t)+.21*smoothstep(.62,.84,t)
			if digit==4:bend=-.28*smoothstep(.07,.63,t)
			if k==0:moved=centre
			else:moved+=Basis(axis,(angle+bend)*.5)*(centre-previous)
			var rotate:=Basis(axis,bend)
			for j in count:
				points[start+j]=moved+rotate*(points[start+j]-centre)
				normals[start+j]=rotate*normals[start+j]
			previous=centre
			angle=bend
	var base:=first+5*Rest.DIGIT
	for j in _layout.duplicates.size():
		var source:=_layout.duplicates[j]
		points[base+j]=points[source]
		normals[base+j]=normals[source]
	_sliding=Rest.new()
	_sliding.right=_loosen(closed,points,normals)
	_sliding.left=_loosen(shaft_guide(),Transform3D.FLIP_X*points,Transform3D.FLIP_X*normals)
	return _sliding

static func _loosen(source:Mesh,points:PackedVector3Array,normals:PackedVector3Array)->Mesh:
	var shape:=[]
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX]=points
	shape[Mesh.ARRAY_NORMAL]=normals
	var mesh:=ArrayMesh.new()
	mesh.add_blend_shape("Feed")
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(0),[shape])
	mesh.surface_set_material(0,source.surface_get_material(0))
	return mesh

# Close the support hand around a shaft with the fitted right grip's
# exact palm atlas, split vertices, surface material and flex weights.
func shaft_guide()->Mesh:
	if not _guide:
		var closed:=Rest.new()
		closed.pair(hatchet.grip_mesh(current,null).duplicate(),null)
		_guide=closed.left
	return _guide

# Both the shaft grip and intermediate poses use this survivor's originals.
# Defer the fit until a presenter actually needs to pose an object.
func right_hand()->HandStandard:
	if not _standard:
		_standard=HandStandard.new(current,hatchet.grip_mesh(current,null),_layout)
	return _standard

func _init(body:Node3D)->void:
	# Production and the playable yard both consume the exact same slots.
	# Bare authoring fixtures keep the construction rig for comparisons.
	if body.human and body.survivor_library==body.CURRENT:
		if not Package.ready():
			push_error("Missing or invalid survivor presentation package")
			return
		rest.right=Package.pose("RelaxedR")
		rest.left=Package.pose("RelaxedL")
		current=rest.right
		hatchet._right=Package.pose("PowerGripR")
		_guide=Package.pose("PowerGripL")
		_sliding=Rest.new()
		_sliding.left=Package.pose("SlideL")
		_sliding.right=Package.pose("SlideR")
		body.empty_pose=rest
		return
	var open:=Rest.fit(body.open_right_hand())
	var fit:=IndexFit.new()
	current=fit.build(open,hatchet.grip_mesh(open,null))
	_layout=fit.grip_skin
	rest.pair(current,_layout)
	body.grip_skin=_layout
	body.empty_pose=rest

func equip(body:Node3D,item:int,tool:MeshInstance3D)->void:
	if body.human and (item==2 or (shared_carry and Hatchet.HANDLES.has(item))):
		hatchet.reset(item,shared_carry and body.local_view and body.reach>=.999)
		body.carry_pose=hatchet
		tool.transform=Hatchet.rack_attachment(item,tool.mesh.get_aabb().get_longest_axis_size())
		# The square assembly handle has a wider corner than the hatchet.
		if item==4 and HandStandard.fitted:tool.position+=Vector3(0,.004,.0005)
	else:
		body.carry_pose=null
