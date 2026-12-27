# SPDX-License-Identifier: 0BSD
# One right-hand rig per survivor. The open reference is current 05B.
# The closed reference is the fitted axe. Poses supply rotations only.
# Joint angles CC0-1.0, local +Y follows the fingers, +X crosses the palm.
extends RefCounted

const Fit=preload("index_fit.gd")
const Rest=preload("hand_rest.gd")
enum Form { CYLINDER, ROUND, WIDE, THICK_EDGE, THIN_EDGE, CUP, FULL, SHALLOW, CURLED, STEM, EMPTY, AXE, CORNER }

# Degrees relative to the live 05B shape. Each finger has flexion at the
# knuckle and two phalangeal joints, then spread. The last row is the
# thumb's opposition, flexion, approach towards the index and tip bend.
const EDGE:=[
	Vector4(-4,-13,7.06,-3),Vector4(-16,-30,15.91,-.91),
	Vector4(-28,-35.81,21.5,2.69),Vector4(-22.81,-41,20.94,4.19)]
const JOINTS:=[
	[Vector4(14,10,20.12,0),Vector4(0,10,0.12,-2.58),
	 Vector4(-14,10,5.75,1.27),Vector4(-13.34,-0.94,7.31,1.64),Vector4(40.84,11.86,-30.55,12.12)],
	[Vector4(0,20,12.94,1.83),Vector4(0,0,-11.56,-1.08),
	 Vector4(-13.78,0,26.69,1.64),Vector4(18.59,13.75,9.19,0.75),Vector4(36,21,-21.05,19.06)],
	[Vector4(11.38,9.06,49.69,-3.05),Vector4(0.22,0,9.69,0.61),
	 Vector4(-14,0,-0.81,1.88),Vector4(-14,-10,-8,-1.59),Vector4(59.57,11.86,-39.53,24.2)],
	[EDGE[0],EDGE[1],EDGE[2],EDGE[3],Vector4(36,-31.88,17.81,25.75)],
	[EDGE[0],EDGE[1],EDGE[2],EDGE[3],Vector4(34,-15,-7.44,12.25)],
	[Vector4(27,31,13,-2),Vector4(18,10,9,-.6),
	 Vector4(13,6,9,1),Vector4(16,8,14,2),Vector4(42,16,5,21)],
	[Vector4(20,17,17.1,1),Vector4(0,9,14,-.4),
	 Vector4(-11,3,12,-2),Vector4(-8,10,5,1),Vector4(42,27,-28,20)],
	[Vector4(12,16,4,-3),Vector4(0,-3,8,-.4),
	 Vector4(-3,-7,8,1),Vector4(0,1,7,2),Vector4(23,11,21,10)],
	[Vector4(19,25,19,-3),Vector4(2,11,15,-.5),
	 Vector4(1,6,2,.75),Vector4(1,6,8,1),Vector4(41,20,-16,18)],
	[Vector4(32,34,32,1),Vector4(36,21,18,-1),
	 Vector4(35,21,12,-2),Vector4(41,20,11,-4),Vector4(52,0,23,24)]]

# Rotate the thumb metacarpal from the heel. The soft base shares this
# motion with the adjoining palm, keeping the joint out of the opening.
const BASE:=[Vector2(21.94,39.14),Vector2(25.61,29),Vector2(6.79,49.8),
	Vector2(13.19,32.),Vector2(62.,8.), Vector2(9,27),Vector2(29.5,41),
	Vector2(0,8),Vector2(29,34)]
const ROLL:=[-14.,-7.25,-16.75,-30.,-39.]
const HEEL:=Vector3(-.035,.036,-.004)
var _study:=OS.get_cmdline_user_args().has("--rest-grip")
var _web:=PackedInt32Array()
var _weights:=PackedFloat32Array()

var empty:Mesh
var axe:Mesh
var _arrays:Array
var _cache:Dictionary={}
var _digits:Array[Phalanges]=[]
var _splits:=PackedInt32Array()

# Recover the five chains once from the actual mesh. Preserve its relaxed
# joint angles, the broad thumb web and the offset of every nail.
class Phalanges:
	var pivot:=PackedVector3Array()
	var along:=PackedFloat32Array([0.])
	var start:int
	var step:int
	var thumb:bool

	func _init(bind:PackedVector3Array,end:int,digit:int)->void:
		thumb=digit==4
		var index:=digit==0
		start=end+Fit.ROOT+1 if index else end-(5-digit)*Rest.DIGIT
		step=Fit.STRIDE if index else Fit.ROOT
		var last:=Fit.PROFILE.size()-1 if index else Rest.SECTIONS.size()-1
		for k in last+1:
			var count:=1 if k==last else (Fit.SIDES if index else step)
			var centre:=Vector3.ZERO
			for i in count:centre+=bind[start+k*step+i]
			pivot.append(centre/count)
			if k:along.append(along[-1]+pivot[k].distance_to(pivot[k-1]))
		for k in last+1:along[k]/=along[last]

	func turn(a:Vector4,t:float)->Basis:
		if thumb:
			var root:=smoothstep(0.,.44,t)
			return Basis(Vector3.FORWARD,a.z*smoothstep(.22,.58,t))*Basis(Vector3.LEFT,a.y*root) \
				*Basis(Vector3.DOWN,a.x*root+a.w*smoothstep(.58,.78,t))
		var curl:=a.x*smoothstep(0.,.18,t)+a.y*smoothstep(.28,.50,t)+a.z*smoothstep(.61,.8,t)
		return Basis(Vector3.FORWARD,a.w*smoothstep(0.,.20,t))*Basis(Vector3.LEFT,curl)

	func bend(a:Vector4,points:PackedVector3Array,normals:PackedVector3Array,base:=Vector2.ZERO,twist:=0.)->void:
		var root:=Basis(Vector3.LEFT,base.y)*Basis(Vector3.DOWN,base.x)
		var centre:=HEEL+root*(pivot[0]-HEEL)
		# The first section is locked to the undeformed web. Rotate each
		# bone from its parent so closing a finger cannot shorten it.
		for k in range(1,pivot.size()):
			centre+=turn(a,.5*(along[k-1]+along[k]))*(root*(pivot[k]-pivot[k-1]))
			var rot:=turn(a,along[k])
			if thumb:
				var fall:=.21+.79*smoothstep(0.,.44,along[k])
				rot=rot*Basis(Vector3.LEFT,base.y*fall)*Basis(Vector3.DOWN,base.x*fall)
				if twist!=0.:
					# Opposition turns the pad toward the page. Distribute
					# rotation down the thumb without displacing its end.
					var axis:=(pivot[mini(k+1,pivot.size()-1)]-pivot[k-1]).normalized()
					rot=rot*Basis(axis,twist*smoothstep(.06,.77,along[k]))
			for j in (1 if k==pivot.size()-1 else step):
				var i:=start+k*step+j
				points[i]=centre+rot*(points[i]-pivot[k])
				normals[i]=rot*normals[i]

func _init(current:Mesh,fitted:Mesh,layout:Fit.GripSkin)->void:
	empty=current
	axe=fitted
	var count:=layout.vertex_count
	_arrays=empty.surface_get_arrays(0)
	var points:PackedVector3Array=_arrays[Mesh.ARRAY_VERTEX]
	var end:=count-Fit.FREE
	for i in range(end-4*Rest.DIGIT):
		var p:=points[i]
		var w:=smoothstep(.017,.041,-p.x)*smoothstep(.006,.031,p.y)*(1.-smoothstep(.048,.078,p.y))
		if w>.001:
			_web.append(i)
			_weights.append(w)
	for i in 5:_digits.append(Phalanges.new(points,end,i))
	# Follow the exact UV cuts from the fit, even when two posed vertices
	# coincide. The index seams precede the thumb and palm duplicates.
	var split:=points.size()-layout.duplicates.size()-layout.index_sources.size()
	for source in layout.index_sources:
		_splits.append(split)
		_splits.append(source)
		split+=1
	# The shaft grip uses the original index layout. Undo its index offset.
	for original in layout.duplicates:
		var source:=original-Fit.FREE if original>=count-Rest.DIGIT else original
		_splits.append(split)
		_splits.append(source)
		split+=1
	# The rest shader's idle drag would bend posed fingers a second time.
	var colors:PackedColorArray=_arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		if colors[i].a<1.:colors[i].a=1.
	_arrays[Mesh.ARRAY_COLOR]=colors
	_use_axe_palm(count,points.size())

# Read the fitted palm and thumb saddle from the axe itself. The whole
# part of U is shaft-specific shadow, so intermediate poses use neutral
# exposure. Keep its seam sign, atlas coordinates and blend weights.
func _use_axe_palm(count:int,vertex_count:int)->void:
	var baked:PackedVector2Array=axe.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var chart:=PackedVector2Array()
	chart.resize(vertex_count)
	chart.fill(Vector2(255.5,.25))
	var thumb:=count-Rest.DIGIT
	var palm_end:=count-5*Rest.DIGIT
	for i in palm_end+5*Fit.ROOT:
		var j:=i if i<palm_end else thumb+i-palm_end
		var uv:=baked[j]
		uv.x=signf(uv.x)*(255.+fposmod(absf(uv.x),1.))
		# 05B replaces the index after its first ring. The thumb and
		# additional vertices at texture seams follow that change.
		chart[j if i<palm_end else j-Fit.FREE]=uv
	for i in range(0,_splits.size(),2):chart[_splits[i]]=chart[_splits[i+1]]
	_arrays[Mesh.ARRAY_TEX_UV2]=chart

func posed(form:Form)->Mesh:
	if form==Form.EMPTY:return empty
	if form==Form.AXE:return axe
	if _cache.has(form):return _cache[form]
	var key:=form
	# A corner hold uses the edge pinch with two free fingers. Leave their
	# original 05B positions intact, including the nails and fingertip pads.
	var corner:=form==Form.CORNER
	if corner:form=Form.THICK_EDGE
	var a:=_arrays.duplicate()
	var pts:PackedVector3Array=_arrays[Mesh.ARRAY_VERTEX].duplicate()
	var normals:PackedVector3Array=_arrays[Mesh.ARRAY_NORMAL].duplicate()
	var base:=Vector2.ZERO
	if form<BASE.size():
		base=BASE[form]*(PI/180.)
		var root:=_digits[4].pivot[0]
		var delta:Vector3=HEEL+Basis(Vector3.LEFT,base.y)*Basis(Vector3.DOWN,base.x)*(root-HEEL)-root
		var axis:=Basis(Vector3.LEFT,.21*base.y)*Basis(Vector3.DOWN,.21*base.x)
		for j in _web.size()+Fit.ROOT:
			var i:=_web[j] if j<_web.size() else _digits[4].start+j-_web.size()
			var w:=_weights[j] if j<_web.size() else 1.
			pts[i]=pts[i].lerp(root+delta+axis*(pts[i]-root),w)
			normals[i]=normals[i].lerp(axis*normals[i],w).normalized()
	var twist:=deg_to_rad(ROLL[form]) if form<ROLL.size() else 0.
	for i in (2 if corner else 4):
		var angle:Vector4=JOINTS[form][i]
		if _study and i==3:
			if form in [Form.CYLINDER,Form.CUP,Form.FULL,Form.SHALLOW,Form.CURLED]:angle.x-=3.
			if form==Form.WIDE:angle.x-=5.
			if form==Form.THICK_EDGE:angle=Vector4(4,-6,9,0)
			if form==Form.THIN_EDGE:angle=Vector4(-24,-44,17,4.19)
		_digits[i].bend(angle*(PI/180.),pts,normals)
	_digits[4].bend(JOINTS[form][4]*(PI/180.),pts,normals,base,twist)
	for i in range(0,_splits.size(),2):
		pts[_splits[i]]=pts[_splits[i+1]]
		normals[_splits[i]]=normals[_splits[i+1]]
	a[Mesh.ARRAY_VERTEX]=pts
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TANGENT]=null
	var shape:=ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	shape.surface_set_material(0,axe.surface_get_material(0))
	_cache[key]=shape
	return shape
