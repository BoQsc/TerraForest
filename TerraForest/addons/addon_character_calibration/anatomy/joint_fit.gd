# SPDX-License-Identifier: 0BSD
# Local CC0-1.0 anatomical fit for the textured studio. Work in millimetres
# in bind space. Preserve the portrait chart, eyes, hand loops and finger rig.
extends RefCounted

static func bell(x:float,centre:float,radius:float)->float:
	var t:=(x-centre)/radius
	return exp(-t*t)

# Carry the original smooth normals across duplicated UV vertices. Only
# rotate by the local change of plane, including on the lowered corrective.
static func _normals(src:PackedVector3Array,dst:PackedVector3Array,indices:PackedInt32Array,n:PackedVector3Array)->PackedVector3Array:
	var before:=PackedVector3Array()
	var after:=PackedVector3Array()
	before.resize(src.size())
	after.resize(src.size())
	for i in range(0,indices.size(),3):
		var a:=indices[i]
		var b:=indices[i+1]
		var c:=indices[i+2]
		if src[a]==dst[a] and src[b]==dst[b] and src[c]==dst[c]:continue
		var u:=(src[c]-src[a]).cross(src[b]-src[a])
		var v:=(dst[c]-dst[a]).cross(dst[b]-dst[a])
		before[a]+=u
		before[b]+=u
		before[c]+=u
		after[a]+=v
		after[b]+=v
		after[c]+=v
	var result:=n.duplicate()
	for i in src.size():
		if before[i].length_squared()<1e-18 or after[i].length_squared()<1e-18:continue
		result[i]=(Quaternion(before[i].normalized(),after[i].normalized())*n[i]).normalized()
	return result

static func portrait(mesh:ArrayMesh)->void:
	for surface in range(mesh.get_surface_count()-1,-1,-1):
		var label:=mesh.surface_get_name(surface)
		if not label.begins_with("Head_"):continue
		var rows:=mesh.surface_get_arrays(surface)
		var src:PackedVector3Array=rows[Mesh.ARRAY_VERTEX]
		var points:=src.duplicate()
		var blend:PackedVector2Array=rows[Mesh.ARRAY_TEX_UV2]
		var weights:PackedFloat32Array=rows[Mesh.ARRAY_WEIGHTS]
		for i in src.size():
			var p:=src[i]*1000.
			var x:=absf(p.x)
			var y:=p.y-1680.
			var z:=p.z
			if y< -219. or y> -58.:continue
			# Raise the floor of the mouth behind the chin and draw the
			# throat inward. The lower jaw flares near its posterior corner.
			var front:=1.-smoothstep(-52.,-6.,z)
			var chin:=bell(y,-96.,13.)*smoothstep(66.,82.,-z)
			var shelf:=bell(y,-111.,13.)*bell(z,-61.,16.)
			var corner:=bell(y,-86.-.19*(z+18.),15.)*bell(z,-15.,30.)
			var neck:=smoothstep(-215.,-163.,y)*(1.-smoothstep(-118.,-81.,y))
			var hollow:=bell(y,-128.,25.)
			var tendon:=bell(x,clampf(15.+(y+174.)*.47,12.,49.),7.)*front*neck
			p.y+=3.4*shelf-.9*chin-1.4*corner
			p.z+=front*(6.7*hollow+2.6*neck-2.9*chin-2.4*tendon-2.1*bell(y,-150.,10.)*bell(x,0.,10.))
			var nape:=smoothstep(14.,65.,z)
			p.z-=nape*bell(y,-105.,32.)*(1.9-1.6*bell(x,21.,14.))
			p.x+=signf(p.x)*smoothstep(10.,45.,x)*(2.7*corner-3.8*neck-1.2*bell(y,-105.,16.)+2.2*tendon)
			points[i]=p*.001
			# Keep the neck on the neutral skin strip down to the
			# collar. The scalp and the face retain their painted UVs.
			var fade:=smoothstep(-193.,-136.,y)*(1.-smoothstep(-93.,-70.,y))
			var chart:=blend[i]
			chart.y=lerpf(chart.y,.96,fade*(1.-front))
			blend[i]=chart
			# Keep the jaw on the skull. The same height on the nape
			# stays mobile and the throat follows the neck for longer.
			if y>=-179.:
				var edge:=-83.-26.*front+9.*nape
				var skull:=smoothstep(edge-45.-24.*nape,edge+4.+10.*nape,y)
				weights[4*i]=1.-skull
				weights[4*i+1]=skull
		rows[Mesh.ARRAY_NORMAL]=_normals(src,points,rows[Mesh.ARRAY_INDEX],rows[Mesh.ARRAY_NORMAL])
		rows[Mesh.ARRAY_TEX_UV2]=blend
		rows[Mesh.ARRAY_VERTEX]=points
		rows[Mesh.ARRAY_WEIGHTS]=weights
		var mat:=mesh.surface_get_material(surface)
		mesh.surface_remove(surface)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var id:=mesh.get_surface_count()-1
		mesh.surface_set_name(id,label)
		mesh.surface_set_material(id,mat)

# A continuous section sweeps from the distal triceps to the wrist. The
# dorsal border of the ulna stays long while the radial mass tapers sooner.
static func _section(p:Vector3,x:float)->Vector3:
	var h:=p.y-1450.
	var angle:=atan2(p.z,h)
	var c:=cos(angle)
	var s:=sin(angle)
	var joint:=bell(x,498.,23.)
	var fullness:=bell(x,558.,62.)
	var taper:=smoothstep(556.,736.,x)
	var span:=35.5+2.5*joint+3.9*fullness-14.5*taper
	var width:=span+2.1*c*fullness
	var front:=1.-smoothstep(-.8,-.28,s)
	var rear:=smoothstep(.20,.87,s)
	var radial:=bell(x,548.,70.)*bell(c,.72-.003*(x-540.),.35)
	var extensor:=bell(x,567.,69.)*bell(c,.52-.003*(x-542.),.42)
	var flexor:=bell(x,564.,61.)*bell(c,-.38+.003*(x-560.),.43)
	var depth:=38.-8.*taper+3.2*fullness
	var bias:=1.6*joint-1.8*fullness
	var y:=c*width+1.4*fullness*s
	y+=c*bell(s,.20,.46)*bell(x,496.+3.*c,15.)*3.1
	y+=1.3*radial*front-1.2*extensor*rear
	var z:=bias+s*depth
	z+=front*(1.2*joint+1.2*bell(x,504.+.23*h,12.)-3.7*radial-3.2*flexor)
	z+=rear*(4.4*bell(x,505.,21.)*bell(c,-.12,.48)+2.6*extensor)
	z-=rear*2.1*bell(c,-.32+.002*(x-569.),.23)*bell(x,584.,76.)
	# Continue the rolled hem on a shallow bias. Both panels reference
	# the same positions and skin weights along this edge.
	var edge:=bell(x,457.,33.)*(3.*c-2.4*s+1.5*sin(3.*angle))
	var section:=Vector3(p.x+signf(p.x)*edge,1450.+y,z)
	return p.lerp(section,smoothstep(405.,461.,x)*(1.-smoothstep(650.,716.,x)))

static func _flex(p:Vector3,x:float)->Vector3:
	# Positive flexion closes the anterior fold and carries the muscle
	# just beyond it. Maintain volume around the outside of the bend.
	var h:=p.y-1450.
	var front:=1.-smoothstep(-32.,-9.,p.z)
	var crease:=bell(x,505.+.28*h,11.)*bell(h,0.,23.)
	var pad:=bell(x,541.,34.)*bell(h,10.,27.)
	p.z+=front*(2.4*crease-2.8*pad)+smoothstep(14.,34.,p.z)*bell(x,507.,25.)*1.8
	p.y+=signf(h)*smoothstep(8.,32.,absf(h))*bell(x,512.,39.)*1.7
	return p

static func panels(rows:Array,lowered:Array,inset:float,cloth:bool)->Array:
	var src:PackedVector3Array=rows[Mesh.ARRAY_VERTEX]
	var low:PackedVector3Array=lowered[Mesh.ARRAY_VERTEX]
	var weights:PackedFloat32Array=rows[Mesh.ARRAY_WEIGHTS]
	var indices:PackedInt32Array=rows[Mesh.ARRAY_INDEX]
	var v:=src.duplicate()
	var down:=low.duplicate()
	var colors:=PackedColorArray() if cloth else rows[Mesh.ARRAY_COLOR] as PackedColorArray
	for i in src.size():
		var p:=src[i]*1000.
		var x:=absf(p.x)+1000.*inset
		if x<=405. or x>=716.:continue
		var q:=_section(p,x)
		if cloth:
			var a:=atan2(q.z,q.y-1450.)
			var roll:=bell(x,448.+2.*sin(2.*a),14.)
			var tuck:=bell(x,429.+3.*cos(a),7.)
			var hem:=smoothstep(405.,439.,x)*(1.-smoothstep(454.,463.,x))
			var loft:=hem*(8.+5.5*roll-2.3*tuck+1.7*sin(a*3.+x*.09))
			q+=Vector3(0.,cos(a),sin(a))*loft
		else:
			# Warm the thin skin over the tip. A shallow oblique line
			# follows the crease and fades before reaching the sides.
			var warm:=bell(x,505.,29.)*smoothstep(7.,38.,q.z)
			var fold:=bell(x,504.+.23*(q.y-1450.),6.)*(1.-smoothstep(-36.,-11.,q.z))
			var shade:=1.-.14*fold-.11*(1.-smoothstep(468.,482.,x))
			var tint:=colors[i]
			tint.r*=shade*(1.+.065*warm)
			tint.g*=shade*(1.-.11*warm)
			tint.b*=shade*(1.-.085*warm)
			colors[i]=tint
		if x>=462. and x<539.:
			var rear:=smoothstep(-32.,32.,p.z)
			var w:=smoothstep(462.+8.*rear,539.-4.*rear,x-4.*rear)
			weights[4*i]=1.-w
			weights[4*i+1]=w
		v[i]=q*.001
		down[i]+=(q-p)*.001
	rows[Mesh.ARRAY_NORMAL]=_normals(src,v,indices,rows[Mesh.ARRAY_NORMAL])
	lowered[Mesh.ARRAY_NORMAL]=_normals(low,down,indices,lowered[Mesh.ARRAY_NORMAL])
	rows[Mesh.ARRAY_VERTEX]=v
	rows[Mesh.ARRAY_WEIGHTS]=weights
	if not cloth:rows[Mesh.ARRAY_COLOR]=colors
	lowered[Mesh.ARRAY_VERTEX]=down
	var poses:=[lowered]
	for side in [-1.,1.]:
		if cloth:
			poses.append(lowered)
			continue
		var pose:=lowered.duplicate()
		var bent:=down.duplicate()
		for i in down.size():
			var x:float=side*src[i].x+inset
			if x>.471 and x<.645:bent[i]=_flex(down[i]*1000.,x*1000.)*.001
		pose[Mesh.ARRAY_VERTEX]=bent
		pose[Mesh.ARRAY_NORMAL]=_normals(down,bent,indices,lowered[Mesh.ARRAY_NORMAL])
		poses.append(pose)
	return poses
