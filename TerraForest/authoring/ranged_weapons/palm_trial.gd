# SPDX-License-Identifier: 0BSD
# Static comparison on one fitted open hand. The first metacarpal and
# its entire socket turn together. Only the intervening palm can follow.
extends "res://authoring/survivor_controls/palm_opposition.gd"

var baseline:=PackedVector3Array()
var shift:=PackedVector3Array()

func expected(i:int,point:Vector3)->Vector3:
	var weight:=smoothstep(0.,.012,_source[Mesh.ARRAY_VERTEX][i].y)
	return baseline[i].lerp(point,weight)+shift[i]

func turn_at(anchor:Vector3,degrees:Vector3)->Transform3D:
	var r:=Basis.from_euler(degrees*(PI/180.),EULER_ORDER_XYZ)
	return Transform3D(r,anchor-r*anchor)

# Solve a harmonic displacement on the connected palm triangles.
# Use each welded edge once. Fix the wrist, the four finger attachments
# and the entire socket boundary before solving for the interior.
func carry_socket(p:PackedVector3Array)->bool:
	var rest:PackedVector3Array=_source[Mesh.ARRAY_VERTEX]
	var neighbors:Dictionary={}
	shift.resize(p.size())
	var fixed:Dictionary={}
	for i in _chart.palm:
		neighbors[i]={}
		if rest[i].y<=0.:fixed[i]=true
	for j in range(0,_web.size(),2):
		var i:=_web[j]
		fixed[i]=true
		if _chart.digit[_web[j+1]]==4:shift[i]=thumb*p[i]-p[i]
	for j in range(0,_faces.size(),3):
		for k in 3:
			var a:=_faces[j+k]
			var b:=_faces[j+(k+1)%3]
			if not neighbors.has(a) or not neighbors.has(b):continue
			var w:=pow(rest[a].distance_to(rest[b])*1000.,-1.25)
			if not is_finite(w):return _fail("Zero palm edge")
			neighbors[a][b]=w
			neighbors[b][a]=w
	for i in fixed:neighbors.erase(i)
	for step in 480:
		var peak:=0.
		for i in neighbors:
			var row:Dictionary=neighbors[i]
			var total:=0.
			var sum:=Vector3.ZERO
			for j in row:
				sum+=shift[j]*row[j]
				total+=row[j]
			if total<=0.:return _fail("Unconnected palm")
			var change:=sum/total-shift[i]
			peak=maxf(peak,change.length())
			shift[i]+=change*1.35
		if peak<.000000003:return true
	return _fail("Palm solve failed to converge")

func pose_thumb(reference:Array,candidate:Dictionary,base:Vector3,local_turn:Vector3)->bool:
	if not _ready or _chart.shaft or _side>0.:return _fail("Expected a fitted left open hand")
	if not base.is_finite() or not local_turn.is_finite():
		return _fail("Invalid thumb angles")
	if base.abs()[base.abs().max_axis_index()]>19. or local_turn.abs()[local_turn.abs().max_axis_index()]>17.:
		return _fail("Metacarpal turn outside trial")
	var arrays:Array=candidate.arrays
	var src:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var rest:PackedVector3Array=_source[Mesh.ARRAY_VERTEX]
	baseline=reference[Mesh.ARRAY_VERTEX]
	var rest_normals:PackedVector3Array=reference[Mesh.ARRAY_NORMAL]
	var normal:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var points:=src.duplicate()
	var out:=normal.duplicate()
	# Fix the wrist plane to the control before calculating any palm motion.
	for i in _chart.palm:
		points[i]=baseline[i].lerp(src[i],smoothstep(0.,.012,rest[i].y))
	var center:=_chart.centers(src,4)[0]
	thumb=turn_at(Vector3(.017,.018,-.004),base)*turn_at(center,local_turn)
	if not carry_socket(points):return false
	for i in _chart.palm:points[i]+=shift[i]
	for ring in _chart.rings[4]:
		for i in ring:
			points[i]=thumb*src[i]
			out[i]=thumb.basis*normal[i]
	metrics={"edge_min":1.,"edge_max":1.,"area_min":1.,"normal_dot_min":1.}
	if not _measure(src,points) or not _surface(src,points,normal,out):return false
	for i in _chart.palm:
		if rest[i].y<=0.:out[i]=rest_normals[i]
		elif _socket.has(i):out[i]=thumb.basis*normal[i]
	for i in _chart.seams:
		points[i]=points[_chart.seams[i]]
		out[i]=out[_chart.seams[i]]
	var locked:=0
	for i in points.size():
		if _chart.digit[i]==4 or (_chart.digit[i]<0 and rest[i].y>0.):continue
		if points[i]!=baseline[i] or out[i]!=rest_normals[i]:
			return _fail("Changed a locked vertex "+str(i))
		locked+=1
	print("FIT locked wrist, forearm and four fingers vertices=",locked," position/normal drift=0")
	var marks:PackedVector3Array=candidate.marks
	for i in range(marks.size()-4,marks.size()):marks[i]=thumb*marks[i]
	candidate.marks=marks
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=out
	candidate.screen=points
	return true
