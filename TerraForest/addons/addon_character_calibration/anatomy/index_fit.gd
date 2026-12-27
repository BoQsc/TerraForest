# SPDX-License-Identifier: 0BSD
# Original shape and mapping data CC0-1.0. Shared study survivor skin.
extends RefCounted

const Rest=preload("hand_rest.gd")
const SIDES:=32
const STRIDE:=SIDES+1 # split the UV seam on the side facing the middle finger
const ROOT:=16
const FREE:=Rest.DIGIT-ROOT

# Position along the restored finger, then half-width, dorsal height and
# pad depth in mm. Keep the two joints wider than the shafts. The last
# sections turn the pad under a flatter nail and round off the free end.
const PROFILE:=[
	Vector4(.064,9.9,9.8,9.9), Vector4(.118,9.55,9.5,9.65),
	Vector4(.190,9.03,8.85,9.36), Vector4(.265,8.61,8.44,9.06),
	Vector4(.340,8.57,8.46,8.81), Vector4(.381,8.83,8.71,8.63),
	Vector4(.409,9.04,8.96,8.41), Vector4(.431,9.14,9.08,8.25),
	Vector4(.449,9.05,9.01,8.34), Vector4(.475,8.75,8.69,8.55),
	Vector4(.530,7.99,7.90,8.69), Vector4(.591,7.55,7.40,8.35),
	Vector4(.642,7.32,7.15,7.99), Vector4(.682,7.42,7.24,7.60),
	Vector4(.704,7.54,7.31,7.46), Vector4(.725,7.57,7.33,7.52),
	Vector4(.746,7.48,7.19,7.64), Vector4(.766,7.31,6.94,7.83),
	Vector4(.785,7.12,6.62,8.02), Vector4(.798,7.03,6.47,8.16),
	Vector4(.808,6.99,6.31,8.23), Vector4(.818,6.96,6.29,8.32),
	Vector4(.835,6.96,6.33,8.47), Vector4(.870,6.94,6.28,8.57),
	Vector4(.900,6.83,6.14,8.36), Vector4(.925,6.64,5.91,7.88),
	Vector4(.945,6.39,5.63,7.22), Vector4(.957,6.05,5.34,6.58),
	Vector4(.966,5.64,5.07,5.96), Vector4(.976,5.00,4.41,5.04),
	Vector4(.986,4.01,3.54,3.93), Vector4(.993,2.93,2.57,2.81),
	Vector4(.998,1.59,1.44,1.53)]
const CUTICLE:=20
const EDGE:=27
const NAIL_L:=4
const NAIL_R:=12

var points:PackedVector3Array
var normals:PackedVector3Array
var colors:PackedColorArray
var uv:PackedVector2Array
var faces:PackedInt32Array
var anchor:=0
var start:=0
var tip:=0
var centres:=PackedVector3Array()

# GripR shares the open hand's thumb and web layout, but retains the
# original index and has reversed winding. Keep just the corrected patch
# from the fit, so changing tools never reads back the player hand.
class GripSkin:
	var vertex_count:int
	var thumb_band:int
	var duplicates:=PackedInt32Array()
	# Source vertices for the open hand's index UV splits, in append order.
	var index_sources:=PackedInt32Array()
	var web:=PackedInt32Array()
	var web_uv:=PackedVector2Array()
	var web_tints:=PackedColorArray()
	var pixels:=PackedVector2Array()
	var tints:=PackedColorArray()
	var triangles:PackedInt32Array
	var _generic:Mesh
	var material:ShaderMaterial
	var open_material:ShaderMaterial
	var chart:=PackedVector2Array()

	# The baked grip uses the original index length. Remap its thumb to
	# the rebuilt index layout and strip the shaft's contact shadow.
	func map_palm(grip:Mesh,size:int)->void:
		var baked:PackedVector2Array=grip.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		chart.resize(size)
		chart.fill(Vector2(255.5,.25))
		var thumb:=vertex_count-Rest.DIGIT
		var palm_end:=vertex_count-5*Rest.DIGIT
		for i:int in palm_end+5*ROOT:
			var j:=i if i<palm_end else thumb+i-palm_end
			var uv:=baked[j]
			uv.x=signf(uv.x)*(255.+fposmod(absf(uv.x),1.))
			chart[j if i<palm_end else j-FREE]=uv
		var split:=size-duplicates.size()
		for v:int in duplicates:
			chart[split]=chart[v-FREE if v>=thumb else v]
			split+=1
		material=grip.surface_get_material(0)
		open_material=material.duplicate() as ShaderMaterial
		open_material.set_shader_parameter(&"free_fingers",true)

	func capture(first:int,band:int,split:int,coords:PackedVector2Array,colors:PackedColorArray,faces:PackedInt32Array)->void:
		var tip:=first+Rest.DIGIT
		vertex_count=tip+FREE
		thumb_band=band
		pixels=coords.slice(first,tip)+coords.slice(split)
		tints=colors.slice(first,tip)+colors.slice(split)
		for i in duplicates.size():
			if duplicates[i]>=first:duplicates[i]+=FREE
			else:web.append(duplicates[i]) # Original side of the web seam.
		# Include the saddle between the palm and first free section.
		triangles=faces.slice(band-ROOT*6,band+14*ROOT*6+ROOT*3)
		for i in triangles.size():
			var v:=triangles[i]
			if v>=split:triangles[i]=vertex_count+v-split
			elif v>=first:triangles[i]=v+FREE
			elif not web.has(v):web.append(v)
		for v in web:
			web_uv.append(coords[v])
			web_tints.append(colors[v])
		triangles.reverse()

	func apply(arrays:Array)->void:
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		if vertices.size()!=vertex_count:
			push_error("Grip and study thumb layouts differ")
			return
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var coords:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
		var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		for v in duplicates:
			vertices.append(vertices[v])
			normals.append(normals[v])
		for i in web.size():
			coords[web[i]]=web_uv[i]
			colors[web[i]]=web_tints[i]
		var base:=vertex_count-Rest.DIGIT
		arrays[Mesh.ARRAY_VERTEX]=vertices
		arrays[Mesh.ARRAY_NORMAL]=normals
		arrays[Mesh.ARRAY_TEX_UV]=coords.slice(0,base)+pixels
		arrays[Mesh.ARRAY_COLOR]=colors.slice(0,base)+tints
		arrays[Mesh.ARRAY_INDEX]=indices.slice(0,-triangles.size())+triangles
		arrays[Mesh.ARRAY_TANGENT]=null

	func generic(source:Mesh)->Mesh:
		if _generic:return _generic
		var arrays:=source.surface_get_arrays(0)
		apply(arrays)
		# The generic grip still has the original index count.
		var uv2:=chart.slice(0,vertex_count-5*Rest.DIGIT)
		uv2.resize(vertex_count)
		for i in range(vertex_count-5*Rest.DIGIT,vertex_count-Rest.DIGIT):uv2[i]=Vector2(255.5,.25)
		for i in range(vertex_count-Rest.DIGIT,vertex_count):uv2[i]=chart[i-FREE]
		for v in duplicates:uv2.append(uv2[v])
		arrays[Mesh.ARRAY_TEX_UV2]=uv2
		_generic=ArrayMesh.new()
		_generic.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		_generic.surface_set_material(0,material)
		return _generic

var grip_skin:=GripSkin.new()

# Recover the pose *after* 05B flexion. Interpolate through its centres
# instead of straightening the finger or applying another curl.
static func centreline(vertices:PackedVector3Array)->PackedVector3Array:
	var path:=PackedVector3Array()
	var first:=vertices.size()-5*Rest.DIGIT
	for k in 15:
		var centre:=Vector3.ZERO
		for j in ROOT:centre+=vertices[first+k*ROOT+j]
		path.append(centre/float(ROOT))
	path.append(vertices[first+Rest.DIGIT-1])
	return path

func _centre(t:float)->Vector3:
	var section:=1
	while Rest.SECTIONS[section]<t:section+=1
	var before:=maxi(0,section-2)
	var after:=mini(15,section+1)
	var a:=centres[section-1]
	var b:=centres[section]
	var lo:float=Rest.SECTIONS[section-1]
	var hi:float=Rest.SECTIONS[section]
	var first:Vector3=(b-centres[before])*((hi-lo)/(hi-Rest.SECTIONS[before]))
	var last:Vector3=(centres[after]-a)*((hi-lo)/(Rest.SECTIONS[after]-lo))
	return a.bezier_interpolate(a+first/3.,b-last/3.,b,(t-lo)/(hi-lo))

static func _bell(x:float,width:float)->float:
	var a:=x/width
	return exp(-a*a)

func _ring(k:int)->void:
	var section:Vector4=PROFILE[k]
	var t:=section.x
	var centre:=_centre(t)
	if t>.2 and t<.8:
		centre=centre.lerp(.5*(_centre(t-.054)+_centre(t+.054)),.48)
	var axis:=(_centre(minf(1.,t+.055))-_centre(maxf(.064,t-.055))).normalized()
	var side:=Vector3.RIGHT.slide(axis).normalized()
	var top:=side.cross(axis)
	var knuckle:=_bell(t-.43,.068)+.68*_bell(t-.72,.042)
	var nail:=smoothstep(.774,.819,t)*(1.-smoothstep(.958,.989,t))
	var blend:=smoothstep(.064,.205,t)
	var weight:=1.-minf(1.,t/.42)*.71
	# Slightly closer lateral columns model the nail folds. All sections
	# share their winding, including the seam through the inner edge.
	for j in STRIDE:
		var col:=float(j)
		if j==3 or j==13:col+=.40*nail*signf(8.-j)
		var corner:=.75*_bell(t-.808,.018)+.60*_bell(t-.957,.013)
		if j>=NAIL_L and j<=NAIL_R:col+=corner*(8.-j)/4.
		var phi:=0. if j==SIDES else TAU*col/float(SIDES)
		var x:=cos(phi)
		var z:=sin(phi)
		var extensor:=maxf(0.,z)
		var pad:=maxf(0.,-z)
		var lateral:=signf(x)*pow(absf(x),.90-.12*knuckle)
		var width:=section.y*lateral*(1.+.037*z-.045*pad*pad)
		var height:=section.z*pow(extensor,.82)-section.w*pow(pad,.98)
		# Tendon, knuckle shoulders, and off-centre pulp. Creases stop at
		# the sides rather than cutting a groove around the entire digit.
		var crease:=_bell(t-.430-.011*x,.012)+.72*_bell(t-.705+.01*x,.010)
		var tendon:=_bell(x,.32)*extensor*(1.-nail)
		height+=.32*tendon+.31*crease*pad*pad
		height-=.25*knuckle*_bell(absf(x)-.54,.18)*extensor
		width+=.45*pad*pad*_bell(t-.895,.105)
		var edge:=absf(float(j)-8.)
		var rim:=_bell(edge-4.,.36)
		var fold:=_bell(t-.808,.007)
		var border:=1.-smoothstep(4.,5.45,edge)
		var longitudinal:=0.
		if z>0. and edge<5.3:
			var plate:=section.z-1.20*pow((col-8.)/4.,2.)
			height=lerpf(height,plate,nail*border)
			height-=.40*nail*rim+.34*fold*border+.31*_bell(t-.966,.005)*border
			# Curve both ends of the nail towards the lateral folds.
			longitudinal=(.95*_bell(t-.81,.038)-1.12*_bell(t-.957,.029))*minf(1.,edge*edge/16.)*border
		var point:=centre+.001*(side*width+top*height+axis*longitudinal)
		# A quiet, continuous band of the original hand texture runs from
		# the back over the outer side and around the pad. No nail pixels
		# or transverse dorsal folds on either lateral plane.
		var span:=1.-.6*smoothstep(.96,1.,t)
		var coord:=Vector2(534.+(float(j)-16.)*10.*span,735.+410.*t+7.*x)
		var tone:=Color(.77,.765,.89).lerp(Color(.91,.855,.94),pad*pad)
		tone*=1.-.20*crease*pad*pad-.04*knuckle*extensor-.21*nail*rim-.16*fold*border
		# A wider lateral shadow under the joint and a warmer distal pad.
		# Feather out the baked knuckle shadow at the shared palm boundary.
		tone*=1.-.055*knuckle*_bell(z-.12,.49)
		tone.g*=1.-.037*knuckle
		tone.b*=1.-.031*knuckle
		tone.g*=1.-.083*_bell(t-.903,.089)
		tone.b*=1.-.05*_bell(t-.903,.089)
		var base:=1.-smoothstep(.064,.225,t)
		tone*=1.-.25*base*_bell(float(j)-16.,4.)
		tone.a=weight
		if k==0:
			if j%2:continue
			var original:=anchor+(6+j/2)%ROOT
			point=points[original]
			tone.a=colors[original].a
		elif blend<1.:
			var approximate:=anchor+(6+j/2)%ROOT
			var other:=anchor+(7+j/2)%ROOT
			var old:=points[approximate].lerp(points[other],.5 if j%2 else 0.)
			point=point.lerp(centre+(old-centres[0])*.94,(1.-blend)*.45)
		points.append(point)
		normals.append(normals[anchor+(6+j/2)%ROOT] if k==0 else Vector3.ZERO)
		colors.append(tone)
		uv.append(coord/Rest.ATLAS)

func _normals()->void:
	var rows:=PROFILE.size()
	for k in range(1,rows):
		var row:=start+k*STRIDE
		for j in STRIDE:
			var i:=row+j
			var across:=points[row+(j+1)%SIDES]-points[row+(j+SIDES-1)%SIDES]
			var prior:=points[i-STRIDE] if k>1 else points[anchor+(6+j/2)%ROOT]
			var following:=points[i+STRIDE] if k+1<rows else points[tip]
			var along:=(following-points[i]).normalized()+(points[i]-prior).normalized()
			normals[i]=along.cross(across).normalized()
	normals[tip]=(centres[-1]-centres[-3]).normalized()

# The back has its own strip. Align the dorsal folds with the joint peaks,
# finish the cuticle in the atlas and keep the side and pad independent.
const BACK_Y:=[542,517,482,449,417,399,385,372,363,350,323,
	290,264,248,237,226,213,200,184,173,165,158,150,135,122,110,101,95]

func _back()->PackedInt32Array:
	var ids:=PackedInt32Array()
	for k in range(1,EDGE+1):
		var t:=clampf(inverse_lerp(PROFILE[CUTICLE].x,PROFILE[EDGE].x,PROFILE[k].x),0.,1.)
		for j in range(NAIL_L,NAIL_R+1):
			var i:=start+k*STRIDE+j
			if j==NAIL_L or j==NAIL_R or k==CUTICLE or k==EDGE:
				grip_skin.index_sources.append(i)
				points.append(points[i])
				normals.append(normals[i])
				uv.append(uv[i])
				colors.append(colors[i])
				i=points.size()-1
			var side:=(8.-float(j))/4.
			var amount:=smoothstep(.064,.42,PROFILE[k].x)
			var radius:=lerpf(40.,33.,amount) if k<CUTICLE else 27.+6.*sin(t*PI)
			var lift:=lerpf(-7.,6.,t) if k>=CUTICLE else -4.*_bell(PROFILE[k].x-.798,.03)
			uv[i]=Vector2(lerpf(365.,356.,amount)+side*radius,BACK_Y[k]+lift*side*side)/Rest.ATLAS
			var tint:=Color(.81,.81,.81,colors[i].a)
			tint*=1.+.085*pow(side,4.)*(1.-smoothstep(.44,.55,PROFILE[k].x))
			tint.a=colors[i].a
			if k>=CUTICLE:
				var value:=.83-.17*pow(side,6.)-.18*(1.-smoothstep(0.,.09,t))
				tint=Color(value,value*.99,value*.99,colors[i].a)
				if k==EDGE:tint=Color(.99,.98,.95,colors[i].a)
			colors[i]=tint
			ids.append(i)
	return ids

func _connect()->void:
	# Two-to-one transition to the sixteen original web vertices.
	var base:=start+STRIDE-ROOT-1
	var plate:=_back()
	for j in ROOT:
		var a:=base+j
		var b:=start+STRIDE+2*j
		if 2*j>=NAIL_L and 2*j<NAIL_R:
			a=anchor+6+j
			var m:=j*2-NAIL_L
			faces.append_array(PackedInt32Array([a,a+1,plate[m+1], a,plate[m+1],plate[m], a+1,plate[m+2],plate[m+1]]))
		else:faces.append_array(PackedInt32Array([a,a+1,b+1, a,b+1,b, a+1,b+2,b+1]))
	for k in range(1,PROFILE.size()-1):
		for j in SIDES:
			var i:=start+k*STRIDE+j
			var a:=i
			var b:=i+1
			var c:=i+STRIDE
			var d:=c+1
			if k<EDGE and j>=NAIL_L and j<NAIL_R:
				var step:=NAIL_R-NAIL_L+1
				var n:=(k-1)*step+j-NAIL_L
				a=plate[n]
				b=plate[n+1]
				c=plate[n+step]
				d=plate[n+step+1]
			faces.append_array(PackedInt32Array([a,b,c, c,b,d]))
	for j in SIDES:
		var a:=tip-STRIDE+j
		faces.append_array(PackedInt32Array([a,a+1,tip]))

# Replace only the free digit, leaving the shared web, other fingers and
# original shader in one indexed draw. All lengths are in metres here.
func build(source:Mesh,grip:Mesh=null)->Mesh:
	var arrays:=source.surface_get_arrays(0)
	var original:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	anchor=original.size()-5*Rest.DIGIT
	var end:=anchor+Rest.DIGIT
	if anchor<0 or original[end-1].distance_to(Vector3(-.027,.15551,-.05222))>.0002:
		push_error("Index comparison requires the 05B study hand")
		return source
	centres=centreline(original)
	var cut:=anchor+ROOT
	points=original.slice(0,cut)+original.slice(end)
	normals=arrays[Mesh.ARRAY_NORMAL].slice(0,cut)+arrays[Mesh.ARRAY_NORMAL].slice(end)
	colors=arrays[Mesh.ARRAY_COLOR].slice(0,cut)+arrays[Mesh.ARRAY_COLOR].slice(end)
	uv=arrays[Mesh.ARRAY_TEX_UV].slice(0,cut)+arrays[Mesh.ARRAY_TEX_UV].slice(end)
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	faces.resize(indices.size())
	var count:=0
	for i in range(0,indices.size(),3):
		var a:=indices[i]
		var b:=indices[i+1]
		var c:=indices[i+2]
		if (a>=cut and a<end) or (b>=cut and b<end) or (c>=cut and c<end):continue
		faces[count]=a-FREE if a>=end else a
		faces[count+1]=b-FREE if b>=end else b
		faces[count+2]=c-FREE if c>=end else c
		count+=3
	faces.resize(count)
	start=points.size()+ROOT+1-STRIDE
	for k in PROFILE.size():_ring(k)
	tip=points.size()
	points.append(centres[-1])
	colors.append(Color(.91,.855,.88,colors[-1].a))
	uv.append(Vector2(534,1148)/Rest.ATLAS)
	normals.append(Vector3.ZERO)
	_normals()
	_connect()
	if grip:return thumb_skin(source,grip)
	return _mesh(source)

func _mesh(source:Mesh)->Mesh:
	var output:=[]
	output.resize(Mesh.ARRAY_MAX)
	output[Mesh.ARRAY_VERTEX]=points
	output[Mesh.ARRAY_COLOR]=colors
	output[Mesh.ARRAY_NORMAL]=normals
	output[Mesh.ARRAY_TEX_UV]=uv
	output[Mesh.ARRAY_INDEX]=faces
	if grip_skin.material:output[Mesh.ARRAY_TEX_UV2]=grip_skin.chart
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,output)
	result.surface_set_material(0,grip_skin.open_material if grip_skin.open_material else source.surface_get_material(0))
	return result

# Linear colour ratios sampled on either side of the cuticle and its
# two edges in the Bare hands atlas. Its baked side lighting would
# otherwise leave a hard line across the thumb. Keep flex in alpha.
const CUTICLE_RATIO:=[
	Vector3(1.31,1.41,2.17),Vector3(1.28,1.43,2.15),Vector3(1.27,1.39,1.95),Vector3(1.12,1.10,1.32),
	Vector3(.95,.81,.85),Vector3(.72,.60,.57),Vector3(.55,.55,.61),Vector3(.45,.59,.85)]
const INNER_RATIO:=[
	Vector3(.45,.59,.85),Vector3(.47,.57,.86),Vector3(.51,.53,.74),Vector3(.56,.57,.75),
	Vector3(.84,.87,1.21),Vector3(.92,.79,.99),Vector3(1.15,1.08,1.64),Vector3(1.44,1.65,2.64)]

func _thumb_edge(k:int,j:int,plate:int,pad:int)->void:
	var ratio:Vector3=CUTICLE_RATIO[j-5]
	if j==12:ratio=INNER_RATIO[k-7]
	elif j==5:ratio=ratio.lerp(Vector3(1.28,1.18,1.70),smoothstep(.76,.94,Rest.SECTIONS[k]))
	var gain:=Vector3(sqrt(ratio.x),sqrt(ratio.y),sqrt(ratio.z))
	var skin:=(Vector3(.85,.84,.91)*gain).min(Vector3(.99,.99,1.)).min(ratio)
	var nail:=skin/ratio
	colors[plate]=Color(nail.x,nail.y,nail.z,colors[plate].a)
	colors[pad]=Color(skin.x,skin.y,skin.z,colors[pad].a)

# Finish the thumb texture on the rebuilt hand. The thumb still
# precedes the replacement index in the vertex buffer. Keep the original
# thumbnail and cuticle, and unfold the shaft and pad over clear skin.
func thumb_skin(source:Mesh,grip:Mesh=null)->Mesh:
	# Consume the arrays built by the index fit. Reading the mesh
	# back would round-trip compressed normals and stall on the renderer.
	var first:=anchor+4*Rest.DIGIT-FREE
	var last:=first+Rest.DIGIT-1
	# build.py emits fourteen bands of sixteen quads and a tip fan.
	var fan:=faces.find(last)
	fan-=fan%3
	var band:=fan-14*ROOT*6
	if band<0 or fan+ROOT*3>faces.size() or first<0 or last>=points.size():
		push_error("Unexpected study thumb layout")
		return source
	var chart:=PackedInt32Array()
	var split_start:=points.size()
	chart.resize(15*(ROOT+1)+1)
	for k in Rest.SECTIONS.size():
		var t:float=Rest.SECTIONS[k]
		# The seam runs down the inside of the pad. Only duplicate
		# boundary vertices, with exactly the same normal and flex weight.
		for j in (1 if k==15 else ROOT+1):
			var i:=last if k==15 else first+k*ROOT+(j+4)%ROOT
			var index:=i
			if k>7 and j>5 and j<12:continue
			if k==15 or (k>=7 and j>=5 and j<=12) or (k>0 and j==ROOT):
				index=points.size()
				grip_skin.duplicates.append(i)
				points.append(points[i])
				normals.append(normals[i])
				colors.append(colors[i])
				uv.append(uv[i])
			chart[k*(ROOT+1)+j]=index
			if k==0:continue
			var side:=0. if k==15 else float(j-8)*(1.-.77*smoothstep(.90,1.,t))
			var pixel:=Vector2(310.+365.*t+5.*sin(side*.36),865.+side*19.+56.*t)
			pixel+=Vector2(-39.,14.+2.*side)*(1.-smoothstep(.19,.42,t))
			uv[index]=pixel/Rest.ATLAS
			if k>=7 and k<15 and j>=5 and j<=12:
				_thumb_edge(k,j,i,index)
			else:
				# Local warmth at the joint. Fade the darker outer edge
				# into the base instead of encircling the shaft.
				var back:=_bell(side,3.8)
				var joint:=back*_bell(t-.55,.09)
				var shade:=.83-.17*_bell(side-3.,1.95)*smoothstep(.34,.63,t)
				colors[index]=Color(shade+.065*joint,shade-.058*joint,shade+.055-.067*joint,colors[i].a)
	# Retain the nail island on the back of the distal phalanx. No triangle
	# interpolates across the painted knuckle between these two UV islands.
	for k in 15:
		var step:=3 if k==14 else 6
		for j in ROOT:
			if k>=7 and j>=9:continue
			var col:=(j+ROOT-4)%ROOT
			for offset in step:
				var slot:=band+k*ROOT*6+j*step+offset
				var local:=faces[slot]-first
				var row:=local/ROOT
				if row<k or row>k+1 or (row!=15 and local%ROOT!=j and local%ROOT!=(j+1)%ROOT):
					push_error("Unexpected study thumb triangle order")
					return source
				var x:=0 if row==15 else col+int(local%ROOT!=j)
				faces[slot]=chart[row*(ROOT+1)+x]
	_thumb_base(first,band)
	grip_skin.capture(first,band,split_start,uv,colors,faces)
	if grip:grip_skin.map_palm(grip,points.size())
	return _mesh(source)

# The two strips on either side of the thumb root used to fold the
# same painted crease back on itself. Unwrap them together, keeping
# the next ring fixed. Match the baked lighting at the outer edges.
const BASE_PIXELS:=[
	Vector2(300,842),Vector2(293,868),Vector2(290,897),
	Vector2(294,924),Vector2(303,950),Vector2(314,974),
	Vector2(251,849),Vector2(250,879),Vector2(253,904),Vector2(259,927),Vector2(267,950)]
const BASE_GAIN:=[
	Color(.85,.79,.68),Color(.79,.73,.64),Color(.89,.86,.83),
	Color(1.01,.99,.98),Color(.95,.92,.85),Color(.77,.73,.68),
	Color(.63,.59,.44),Color(.63,.64,.59),Color(.69,.69,.68),Color(.88,.86,.79),Color(.92,.93,.93)]

func _thumb_base(first:int,band:int)->void:
	# Six points around the root and their five neighbours along the web.
	# Split only the perimeter so every adjacent triangle keeps its UVs.
	var original:=[first+11,first+12,first+13,first+14,first+15,first,636,637,638,639,600]
	var split:={}
	for j in original.size():
		var i:int=original[j]
		var pixel:Vector2=BASE_PIXELS[j]
		var tint:Color=colors[i]*BASE_GAIN[j]
		if j>0 and j<5:
			uv[i]=pixel/Rest.ATLAS
			colors[i]=tint
		else:
			split[i]=points.size()
			grip_skin.duplicates.append(i)
			points.append(points[i])
			normals.append(normals[i])
			colors.append(tint)
			uv.append(pixel/Rest.ATLAS)
	# Last nine triangles joining the palm to the root, and the nine
	# continuing from sector 11 along the thumb. No other faces move.
	const SLOTS:=9*3
	for start_slot in [band-SLOTS,band+11*6]:
		for slot in range(start_slot,start_slot+SLOTS):
			if split.has(faces[slot]):faces[slot]=split[faces[slot]]
