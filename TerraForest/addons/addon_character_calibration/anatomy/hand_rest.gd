# SPDX-License-Identifier: 0BSD
# 05B pose data CC0-1.0. Fit once in the yard. Keep the survivor's skin,
# forearm shader, wrist origin and every shared vertex at the finger webs.
extends RefCounted

var left:Mesh
var right:Mesh

static var mirror_trial:=OS.get_environment("TF_LEFT_05B")=="1" and OS.get_environment("TF_SUPPORT_FIT")=="1" and paired_review()

# The source GLB has mirrored wrist frames. Reflect the completed skin,
# including the fine index sections, nail splits and thumb atlas.
func use_reflected_skin(source:Mesh,layout:RefCounted)->void:
	var arrays:=source.surface_get_arrays(0)
	for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
		var data:PackedVector3Array=arrays[slot]
		arrays[slot]=Transform3D.FLIP_X*data
	var faces:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	# All triangles share one opaque surface, so reverse winding in bulk.
	faces.reverse()
	arrays[Mesh.ARRAY_INDEX]=faces
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.surface_set_material(0,left.surface_get_material(0))
	result.set_meta(&"reflected_layout",layout)
	result.set_meta(&"reflected_arrays",arrays)
	left=result

static func paired_review()->bool:
	var args:=OS.get_cmdline_user_args()
	return ("--hands-05b" in args or "--rest-grip" in args) and OS.get_environment("TF_PAIRED_HANDS")=="1"

func _init(left_hand:Mesh,right_hand:Mesh,paired:=paired_review(),reflect_left:=false)->void:
	left=left_hand if reflect_left else fit(left_hand,false,paired)
	right=fit(right_hand,true,paired)

# Wrist frames in metres relative to the optical camera. +Y follows the
# fingers and +X runs across the palm. Both hands use the interpolated
# stride already driving the legs, in opposition, with no free running clock.
func wrist(side:float,beat:float)->Transform3D:
	var position:=Vector3(.191,-.123,-.202) if side>0. else Vector3(-.308,-.157,-.16)
	position+=Vector3(.003*beat,.003*beat+.002*beat*beat,-.005*beat)
	var aim:=Vector3(-.60,.106+.026*beat,-.799) if side>0. else Vector3(-.08,-.376+.019*beat,-.879)
	var across:=Vector3(.76,.145,-.63) if side>0. else Vector3(.74,.29,.29)
	var y:=aim.normalized()
	var x:=across.slide(y).normalized()
	return Transform3D(Basis(x,y,x.cross(y)),position)

func elbow(side:float)->Vector3:
	return Vector3(side,-.19 if side>0. else .11,.32)

# build.py emits index, middle, ring, little and thumb in that order,
# with 15 free sections of 16 vertices and a single tip after each web.
const SECTIONS:=[.064,.19,.34,.409,.46,.53,.63,.704,.746,.785,.835,.90,.945,.976,.993,1.]
const DIGIT:=15*16+1
enum Digit { MIDDLE, LITTLE, THUMB }
const ATLAS:=Vector2(1024,1536)

# Ulnar edge of the 05B palm. Each row centre is the outermost vertex
# between the heel and little knuckle. Rows shorten at the thumb opening.
const EDGE_ROW:=[498,538,578,618,658,695,732,769,809,849]
# Offsets in millimetres. Fade out at the wrist, finger webs and back.
const WIDTH:=[0.,.48,2.31,4.14,6.18,6.38,4.86,2.44,1.,0.]
const PAD:=[0.,.52,1.92,3.42,5.25,4.89,2.94,1.31,.39,0.]
const SIDE:=[.01,.07,.17,.36,.57,.79,.96,1.,.89,.59,.32,.11,.015]
const INNER:=[.07,.27,.54,.79,.96,1.,.82,.50,.23,.09,.04,.01,0.]

static func _outer_palm(points:PackedVector3Array,normals:PackedVector3Array,side:=1.)->void:
	for row in range(1,EDGE_ROW.size()-1):
		for col in SIDE.size():
			var i:int=EDGE_ROW[row]+col-7
			points[i]+=Vector3(side*WIDTH[row]*SIDE[col],0.,-PAD[row]*INNER[col])*.001
	for row in range(1,EDGE_ROW.size()-1):
		for col in SIDE.size():
			var j:=col-7
			var i:int=EDGE_ROW[row]+j
			var lengthwise:=points[EDGE_ROW[row+1]+j]-points[EDGE_ROW[row-1]+j]
			var across:=points[i+1]-points[i-1]
			normals[i]=side*lengthwise.cross(across).normalized()

static func _shape(points:PackedVector3Array,normals:PackedVector3Array,uv:PackedVector2Array,
		colors:PackedColorArray,start:int,digit:Digit)->void:
	var thumb:=digit==Digit.THUMB
	var hinge:=Vector3(-.043,.056,-.014)
	var dorsal:=Vector3(-.96,.07,.27).normalized()
	var across:=Vector3(.04,.94,-.32).cross(dorsal).normalized()
	var prior:=Vector3.ZERO
	var posed:=Vector3.ZERO
	var last_bend:=0.
	for k in SECTIONS.size():
		var t:float=SECTIONS[k]
		var first:=start+16*k
		var count:=1 if t==1. else 16
		var centre:=Vector3.ZERO
		for i in range(first,first+count):centre+=points[i]
		centre/=float(count)
		var turn:Quaternion
		var scale:=1.
		if thumb:
			var weight:=smoothstep(.19,.835,t)
			turn=Quaternion.from_euler(Vector3(-.235,.47,.16)*weight)
			posed=hinge+turn*(centre-hinge)+Vector3.UP*(.008*weight)
			scale-=.14*smoothstep(.35,.91,t)
		else:
			# Tilt whole sections around the three finger joints.
			var bend:float
			if digit==Digit.LITTLE:
				bend=.37*smoothstep(.04,.31,t)+.34*smoothstep(.31,.77,t)+.06*smoothstep(.68,.92,t)
			else:
				bend=.29*smoothstep(.04,.31,t)+.38*smoothstep(.31,.60,t)+.065*smoothstep(.68,.84,t)
			if k==0:posed=centre
			else:posed+=Quaternion(Vector3.LEFT,.5*(last_bend+bend))*(centre-prior)
			prior=centre
			last_bend=bend
			turn=Quaternion(Vector3.LEFT,bend)
		for i in range(first,first+count):
			var radial:=points[i]-centre
			if thumb:
				# Keep the oblique nail on the dorsal surface and return
				# to plain skin across the pad, within the same atlas.
				var pixel:=Vector2(224,860)+Vector2(-156,-305)*t
				pixel+=Vector2(.88,-.47)*(radial.dot(across)*4180.)
				pixel+=Vector2(.46,.86)*(maxf(0.,-radial.dot(dorsal))*9300.)
				uv[i]=uv[i].lerp(pixel/ATLAS,smoothstep(.19,.51,t))
				var nail:=smoothstep(.70,.82,t)*smoothstep(.56,.94,radial.normalized().dot(dorsal))
				colors[i]=colors[i].lerp(Color(1.,.98,.96),.72*nail)
			elif digit==Digit.MIDDLE:
				# The original pad doubles back across the nail at the tip.
				# Put the transverse crease at the last joint (t=.746),
				# then wrap the adjacent clear skin over the rounded pad.
				var pad:=smoothstep(-.88,-.12,radial.normalized().dot(Vector3(-.69,-.55,-.45)))
				var u:=510.+radial.dot(Vector3(.70,-.53,-.47))*4650.
				uv[i]=uv[i].lerp(Vector2(u,595.-380.*t)/ATLAS,pad*smoothstep(.31,.63,t))
			points[i]=posed+turn*radial*scale
			normals[i]=turn*normals[i]

static func fit(source:Mesh, is_right:bool,paired:=false)->Mesh:
	var arrays:=source.surface_get_arrays(0)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var thumb:=points.size()-DIGIT
	var middle_start:=points.size()-4*DIGIT
	var study:=paired or (is_right and "--rest-grip" in OS.get_cmdline_user_args())
	var side:=1. if is_right else -1.
	if is_right or paired:
		# Reject a reordered or incompatible bake before editing any sections.
		if middle_start!=1162 or points[695].distance_to(Vector3(side*.0395,.043,-.00369))>.0002 or \
				points[middle_start+DIGIT-1].distance_to(Vector3(side*-.008,.1665,-.0458))>.0002 or \
				points[-1].distance_to(Vector3(side*-.056,.0998,-.0309))>.0002:
			push_error("Unexpected study hand layout")
			return source
	if is_right:
		_shape(points,normals,uv,colors,middle_start,Digit.MIDDLE)
		_shape(points,normals,uv,colors,thumb,Digit.THUMB)
	if study:
		_outer_palm(points,normals,side)
		# Reflection across X commutes with the little finger's X rotations.
		_shape(points,normals,uv,colors,thumb-DIGIT,Digit.LITTLE)
	var end:=thumb-DIGIT if study else thumb
	for i in range(thumb-4*DIGIT if is_right else 0,end if is_right or study else points.size()):
		var p:=points[i]
		if p.y<.054:continue
		if is_right and i>=middle_start and i<middle_start+DIGIT:continue
		# The authoring mesh carries flex weights only on the four digits.
		# The index stays clear of the thumb. Fold the others in behind it.
		if colors[i].a<.995:
			var curl:=smoothstep(-.021,-.016,p.x if is_right else -p.x)
			var base:=Vector3(0,.092,0)
			var middle:=Vector3(0,.128,-.007)
			var tip:=Vector3(0,.15,-.021)
			var q1:=Quaternion(Vector3.LEFT,((.22+.055*curl) if is_right else .40)*smoothstep(.093,.12,p.y))
			var q2:=Quaternion(Vector3.LEFT,((.03+.36*curl) if is_right else .23)*smoothstep(.114,.141,p.y))
			var q3:=Quaternion(Vector3.LEFT,.065*smoothstep(.143,.158,p.y))
			p=tip+q3*(p-tip)
			p=middle+q2*(p-middle)
			points[i]=base+q1*(p-base)
			normals[i]=q1*(q2*(q3*normals[i]))
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_COLOR]=colors
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,source.surface_get_material(0))
	return mesh
