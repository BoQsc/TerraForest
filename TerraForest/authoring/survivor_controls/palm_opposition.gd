# SPDX-License-Identifier: 0BSD
# Optional static authoring control. The caller supplies one wrist-local
# pose and performs hand, wrist, prop and self-contact checks afterwards.
# No asset loading, runtime mesh changes or item-specific coordinates.
extends RefCounted

const Layout=preload("../hand_rig/fitted_layout.gd")
const Guard=preload("../hand_rig/pose_guard.gd")
# Experimental search limits in degrees. The surface tests below still
# apply to each combined pose inside this box.
const LIMIT:=Vector3(24.,20.,14.)
const EDGE_MIN:=.65
const EDGE_MAX:=1.40
const AREA_MIN:=.50
var reason:=""
var metrics:={}
var thumb:=Transform3D.IDENTITY
var fingers:=Transform3D.IDENTITY
var saddle:=Vector3.ZERO
var heel:=Vector3.ZERO
var _chart:Layout
var _source:Array
var _skin:=PackedVector2Array()
var _web:=PackedInt32Array()
var _faces:=PackedInt32Array()
var _socket:=PackedInt32Array()
var _side:=1.
var _ready:=false

func _fail(message:String)->bool:
	reason=message
	return false

func _canonical(i:int)->int:
	return _chart.seams.get(i,i)

func _distance(p:PackedVector3Array,ids:PackedInt32Array,point:Vector3)->float:
	var best:=INF
	for i in ids:best=minf(best,p[i].distance_squared_to(point))
	return sqrt(best)

# The two layouts put the socket in different places. Find both sides
# of each attachment edge on the welded chart, including the nail splits.
func bind(layout:Layout,original:Array,left:bool)->bool:
	_ready=false
	metrics={}
	reason=""
	thumb=Transform3D.IDENTITY
	fingers=Transform3D.IDENTITY
	_skin.clear()
	_faces.clear()
	_web.clear()
	_socket.clear()
	if not layout or layout.rings.size()!=5 or original.size()!=Mesh.ARRAY_MAX:return _fail("Missing hand layout")
	_chart=layout
	_side=-1. if left else 1.
	var p:PackedVector3Array=original[Mesh.ARRAY_VERTEX]
	var index:PackedInt32Array=original[Mesh.ARRAY_INDEX]
	if p.size()!=layout.digit.size() or p.size()!=(2170 if layout.shaft else 3087) \
			or original[Mesh.ARRAY_NORMAL].size()!=p.size() or not layout.sealed(original):
		return _fail("Unsealed hand or wrong chart")
	var roots:=PackedInt32Array()
	var rim:=PackedInt32Array()
	for j in range(0,index.size(),3):
		var a:=_canonical(index[j])
		var b:=_canonical(index[j+1])
		var c:=_canonical(index[j+2])
		if mini(layout.digit[a],mini(layout.digit[b],layout.digit[c]))>=0:continue
		_faces.append(a)
		_faces.append(b)
		_faces.append(c)
		for edge:Vector2i in [Vector2i(a,b),Vector2i(b,c),Vector2i(c,a)]:
			if layout.digit[edge.x]>=0 or layout.digit[edge.y]<0:continue
			_web.append(edge.x)
			_web.append(edge.y)
			if layout.digit[edge.y]==4:
				if not roots.has(edge.x):roots.append(edge.x)
			elif not rim.has(edge.x):rim.append(edge.x)
	# Include both endpoints of the thumb attachment even if only one
	# direction of the triangle edge is used in the workbench web check.
	for i in roots:_socket.append(i)
	for i in layout.rings[4][0]:_socket.append(i)
	if roots.size()!=16 or rim.size()!=49:return _fail("Unrecognised attachment")
	var index_root:=layout.centers(p,0)[0]
	var thumb_root:=layout.centers(p,4)[0]
	var forward:=0.
	for d in 4:forward+=layout.centers(p,d)[0].y*.25
	if index_root.x*_side>=0. or thumb_root.x*_side>=0. or forward<=0.:
		return _fail("Side or wrist frame does not match the input")
	# Place the virtual CMC on the radial side of the proximal palm.
	# Scale the lever from this hand's finger bases, never a weapon socket.
	heel=Vector3(0.,.18*forward,0.)
	saddle=heel+Vector3(.56*index_root.x,0.,.20*thumb_root.z)
	_skin.resize(p.size())
	for i in layout.palm:
		var x:=p[i]
		var t:=_distance(p,roots,x)
		var f:=_distance(p,rim,x)
		# Pin the forearm and the ulnar heel. Blend by physical distance
		# to the three boundaries, independently of local vertex density.
		var u:=Vector3(maxf(0.,.006-x.x*_side),x.y-.002,x.z)
		var h:=maxf(0.,minf(x.y+.048,u.length()-.012))
		var w:=Vector3(h*f,h*t,t*f)
		w=Vector3(w.x*sqrt(w.x),w.y*sqrt(w.y),w.z*sqrt(w.z))
		var total:=w.x+w.y+w.z
		if total<=0. or not w.is_finite():return _fail("Overlapping attachments")
		_skin[i]=Vector2(w.x,w.y)/total
	for d in 5:
		for ring in layout.rings[d]:
			for i in ring:_skin[i]=Vector2.RIGHT if d==4 else Vector2.DOWN
	for i in layout.seams:_skin[i]=_skin[layout.seams[i]]
	_source=original
	_ready=true
	return true

# Position mapping for the independent palm drift test. On digit rings
# and their attachments this is a single rigid frame. In the soft region
# it is a blend. Use the transported normals from apply(), not this basis.
func frame(i:int)->Transform3D:
	var w:=_skin[i]
	if w==Vector2.RIGHT:return thumb
	if w==Vector2.DOWN:return fingers
	if w==Vector2.ZERO:return Transform3D.IDENTITY
	var rest:=1.-w.x-w.y
	var b:=Basis.IDENTITY
	for j in 3:b[j]=b[j]*rest+thumb.basis[j]*w.x+fingers.basis[j]*w.y
	return Transform3D(b,thumb.origin*w.x+fingers.origin*w.y)

func _measure(p:PackedVector3Array,q:PackedVector3Array)->bool:
	var bind_points:PackedVector3Array=_source[Mesh.ARRAY_VERTEX]
	var top:=0.
	var delta:=0.
	for k in range(0,_web.size(),2):
		var a:=_web[k]
		var b:=_web[k+1]
		var distance:=q[a].distance_to(q[b])
		top=maxf(top,distance-bind_points[a].distance_to(bind_points[b]))
		delta=maxf(delta,absf(distance-p[a].distance_to(p[b])))
	var bottom:=INF
	for i in _socket:bottom=minf(bottom,q[i].y)
	var drift:=0.
	for d in 5:
		var old:=_chart.centers(p,d)
		var now:=_chart.centers(q,d)
		for j in range(1,old.size()):
			drift=maxf(drift,absf(old[j-1].distance_to(old[j])-now[j-1].distance_to(now[j])))
	metrics.web_mm=top*1000.
	metrics.web_change_mm=delta*1000.
	metrics.socket_min_y_mm=bottom*1000.
	metrics.link_error_mm=drift*1000.
	if metrics.web_mm>Guard.WEB_ALLOWANCE:return _fail("Web over shared limit")
	if maxf(drift,delta)>.000001:return _fail("Link or socket length drift")
	return true

# Transport the bind normal by the change in local surface orientation.
# Recomputing smooth normals outright would erase authored skin details.
func _surface(p:PackedVector3Array,q:PackedVector3Array,n:PackedVector3Array,out:PackedVector3Array)->bool:
	var before:=PackedVector3Array()
	var after:=PackedVector3Array()
	before.resize(p.size())
	after.resize(p.size())
	for j in range(0,_faces.size(),3):
		var a:=_faces[j]
		var b:=_faces[j+1]
		var c:=_faces[j+2]
		if _skin[a]==Vector2.ZERO and _skin[b]==Vector2.ZERO and _skin[c]==Vector2.ZERO:continue
		var m:=(p[b]-p[a]).cross(p[c]-p[a])
		var v:=(q[b]-q[a]).cross(q[c]-q[a])
		if not m.is_finite() or not v.is_finite() or minf(m.length_squared(),v.length_squared())<1.0e-22:
			return _fail("Degenerate palm face")
		metrics.area_min=minf(metrics.area_min,v.length()/m.length())
		metrics.normal_dot_min=minf(metrics.normal_dot_min,m.normalized().dot(v.normalized()))
		for k in range(j,j+3):
			var i:=_faces[k]
			var other:=_faces[k+1] if k<j+2 else a
			before[i]+=m
			after[i]+=v
			var ratio:=q[i].distance_to(q[other])/p[i].distance_to(p[other])
			metrics.edge_min=minf(metrics.edge_min,ratio)
			metrics.edge_max=maxf(metrics.edge_max,ratio)
	if metrics.normal_dot_min<=0.:return _fail("Palm face reversed")
	if metrics.area_min<AREA_MIN:return _fail("Palm face compressed")
	if metrics.edge_min<EDGE_MIN or metrics.edge_max>EDGE_MAX:return _fail("Palm edge strain")
	for i in _chart.palm:
		var w:=_skin[i]
		if w==Vector2.ZERO or w==Vector2.DOWN or w==Vector2.RIGHT:continue
		var a:=before[i].normalized()
		var b:=after[i].normalized()
		if not a.is_normalized() or not b.is_normalized() or a.dot(b)<=0.:return _fail("Unstable skin normal")
		out[i]=Quaternion(a,b)*n[i]
	return true

# Input is the fresh local pose before bending the wrist. The joint
# orientation and cup are applied once. Rebuild from the same bind for
# each trial. The result is a detached copy, including at zero degrees.
func apply(arrays:Array,degrees:Vector3)->Array:
	reason=""
	metrics={"edge_min":1.,"edge_max":1.,"area_min":1.,"normal_dot_min":1.,
		"web_mm":0.,"web_change_mm":0.,"link_error_mm":0.,"seam_error_mm":0.,"socket_min_y_mm":0.}
	thumb=Transform3D.IDENTITY
	fingers=Transform3D.IDENTITY
	if not _ready or arrays.size()!=Mesh.ARRAY_MAX:
		reason="Bind the matching chart first"
		return []
	if not degrees.is_finite() or absf(degrees.x)>LIMIT.x or absf(degrees.y)>LIMIT.y or absf(degrees.z)>LIMIT.z:
		reason="Opposition control outside trial limits"
		return []
	for key in [Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
		if arrays[key]!=_source[key]:
			reason="Different chart or skin"
			return []
	var p:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	if p.size()!=_skin.size() or n.size()!=p.size() or not _chart.sealed(arrays):
		reason="Mismatched or unsealed pose"
		return []
	var result:=arrays.duplicate(true)
	var q:=p.duplicate()
	var normals:=n.duplicate()
	result[Mesh.ARRAY_VERTEX]=q
	result[Mesh.ARRAY_NORMAL]=normals
	for i in p.size():
		if not p[i].is_finite() or not n[i].is_finite():
			reason="Invalid input point or normal"
			return []
	if degrees!=Vector3.ZERO:
		var centre:=_chart.centers(p,4)[_chart.landmark(4,.409)]
		var axis:=saddle.direction_to(centre)
		if not axis.is_normalized():
			reason="Missing thumb metacarpal"
			return []
		var turn:=Basis(Vector3.DOWN,_side*deg_to_rad(degrees.x))*Basis(axis,_side*deg_to_rad(degrees.y))
		var curl:=Basis(Vector3.LEFT,deg_to_rad(degrees.z))
		thumb=Transform3D(turn,saddle-turn*saddle)
		fingers=Transform3D(curl,heel-curl*heel)
		for i in p.size():
			if _skin[i]==Vector2.ZERO:continue
			var motion:=frame(i)
			q[i]=motion*p[i]
			if _skin[i]==Vector2.RIGHT or _skin[i]==Vector2.DOWN:normals[i]=motion.basis*n[i]
	if not _measure(p,q):return []
	if degrees!=Vector3.ZERO and not _surface(p,q,n,normals):return []
	for i in _chart.seams:
		var source:int=_chart.seams[i]
		metrics.seam_error_mm=maxf(metrics.seam_error_mm,q[i].distance_to(q[source])*1000.)
		q[i]=q[source]
		normals[i]=normals[source]
	if metrics.seam_error_mm>.001 or not _chart.sealed(result):
		reason="Split thumb or nail"
		return []
	return result
