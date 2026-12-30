# SPDX-License-Identifier: 0BSD
# Original static pose and section data CC0-1.0.
# Centrelines are authored in the VORAN model's frame in millimetres.
# Begin with the unbent survivor. No motion bank, object solve or sampled clip.
extends RefCounted


# Static skin compression. Keep the crease between neighbouring pads at
# a common boundary, weighted by the two local widths. No bone rotations.
static func contact(both:Array,prop:Node3D)->void:
	var centers:=PackedVector3Array()
	var widths:=PackedFloat32Array()
	for a:Array in both:
		var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		for d in 5:
			for k in 16:
				var c:=Vector3.ZERO
				var n:=1 if k==15 else 16
				for j in n:c+=p[FIRST+STRIDE*d+16*k+j]/n
				centers.append(c)
				widths.append(RADIUS[d]*SHAPE[k] if k<15 else .1)
	var surface:=preload("res://authoring/hand_rig/grasp_surface.gd").new()
	surface.add_model(Transform3D.IDENTITY,prop)
	for side in 2:
		var p:PackedVector3Array=both[side][Mesh.ARRAY_VERTEX]
		for d in 5:
			for k in 15:
				var idx:=(side*5+d)*16+k
				var origin:=centers[idx]
				var radius:=widths[idx]
				var first:=FIRST+STRIDE*d+16*k
				for other in 10:
					if other==side*5+d:continue
					var near:=Vector3.INF
					var best:=26.*26.
					var thick:=0.
					for m in range(16*other,16*other+15):
						var edge:=centers[m+1]-centers[m]
						var t:=clampf(edge.dot(origin-centers[m])/edge.length_squared(),0.,1.)
						var q:=centers[m]+edge*t
						var dd:=q.distance_squared_to(origin)
						if dd<best:
							near=q
							best=dd
							thick=lerpf(widths[m],widths[m+1],t)
					if not near.is_finite():continue
					var axis:=origin.direction_to(near)
					var limit:=(sqrt(best)-.8)*radius/(radius+thick)
					for j in 16:
						var x:=first+j
						var depth:=axis.dot(p[x]-origin)-limit
						if depth>0.:p[x]-=axis*depth
				var at_grip:Vector3=surface.nearest(origin,radius+4.)
				if not at_grip.is_finite():continue
				var normal:=origin.direction_to(at_grip)
				for j in 16:
					var v:=first+j
					var travel:=(p[v]-at_grip).dot(normal)+.73
					if travel>0.:p[v]-=travel*normal
			# Restore lost arc length at the soft end of the pad. Retain the
			# crease, nail orientation and opposite pad chord as a unit.
			var drift:=0.
			var prev:=Vector3.ZERO
			for k in 16:
				var count:=1 if k==15 else 16
				var c:=Vector3.ZERO
				for j in count:c+=p[FIRST+STRIDE*d+16*k+j]/count
				var entry:=(side*5+d)*16+k
				if k:drift+=centers[entry-1].distance_to(centers[entry])-prev.distance_to(c)
				prev=c
			var tip:=FIRST+STRIDE*d+240
			var axis:=centers[(side*5+d)*16+12].direction_to(centers[(side*5+d)*16+15])
			for j in range(192,241):
				p[tip-240+j]+=axis*drift*clampf((j/16-11.)/4.,0.,1.)
		both[side][Mesh.ARRAY_VERTEX]=p
const Sculpt=preload("res://authoring/hand_rig/hand_detail.gd")
const FIRST:=921
const STRIDE:=241
const PATHS:=[
	# Right. Base ring, proximal joint, last joint and tip guide.
	[Vector3(24,3,-2),Vector3(23,10,-32),Vector3(22,12,-56),Vector3(21,9,-79)],
	[Vector3(23,-19,-9),Vector3(19,-28,-28),Vector3(-16,-29,-29),Vector3(-26,-27,-6)],
	[Vector3(24,-39,-5),Vector3(19,-46,-22),Vector3(-13,-46,-25),Vector3(-26,-45,-6)],
	[Vector3(21,-58,-11),Vector3(16,-65,-27),Vector3(-10,-64,-28),Vector3(-26,-62,-10)],
	[Vector3(-9,-1,35),Vector3(-24,6,23),Vector3(-27,11,4),Vector3(-28,23,-15)],
	# Left. Finger ends climb across the opposite hand in a diagonal.
	[Vector3(-10,-29,-48),Vector3(8,-30,-49),Vector3(31,-29,-41),Vector3(39,-20,-16)],
	[Vector3(-7,-48,-43),Vector3(12,-49,-46),Vector3(35,-45,-34),Vector3(42,-33,-3)],
	[Vector3(-6,-65,-41),Vector3(12,-66,-42),Vector3(37,-62,-30),Vector3(46,-49,2)],
	[Vector3(-5,-82,-32),Vector3(10,-82,-36),Vector3(31,-77,-26),Vector3(44,-61,2)],
	[Vector3(-41,-8,8),Vector3(-34,-3,-16),Vector3(-26,4,-35),Vector3(-22,14,-56)]
]
const WRIST:=[Vector3(2,-28,78),Vector3(-40,-43,58)]
const RADIUS:=[10.2,10.45,9.95,8.52,12.]
const SHAPE:=[1.,.945,.937,.982,.966,.9,.834,.854,.817,.774,.749,.74,.663,.496,.29]
const K:=[0.,.135,.268,.354,.422,.49,.575,.652,.714,.774,.812,.867,.922,.963,.988,1.]

static func frame(left:bool)->Basis:
	var rear:=Vector3(.115,-.045,1.) if not left else Vector3(-.39,-.27,1.)
	var up:=Vector3.UP.slide(rear.normalized()).normalized()
	if not left:up=-up
	return Basis(up,-rear.normalized(),up.cross(-rear.normalized()))

static func at(p:Array,t:float)->Vector3:
	var j:=clampi(floori(t),0,p.size()-2)
	var a:Vector3=p[j]
	var b:Vector3=p[j+1]
	var prev:Vector3=p[j-1] if j else 2.*a-b
	var next:Vector3=p[j+2] if j+2<p.size() else 2.*b-a
	return a.cubic_interpolate(b,prev,next,t-j)

# Arc-length sample the guides. Root and link lengths come from the source,
# so a short finger cannot be pulled through space to close an unwanted gap.
static func line(rest:PackedVector3Array,d:int,left:bool)->PackedVector3Array:
	var length:=0.
	var old:=Vector3.ZERO
	for k in 16:
		var v:=Vector3.ZERO
		var n:=1 if k==15 else 16
		for j in n:v+=rest[FIRST+d*STRIDE+k*16+j]*1000./n
		if k:length+=old.distance_to(v)
		old=v
	var guide:Array=PATHS[d+(5 if left else 0)]
	var curve:=PackedVector3Array()
	var run:=[0.]
	for j in 121:
		curve.append(at(guide,j/40.))
		if j:run.append(run[-1]+curve[j].distance_to(curve[j-1]))
	var nodes:=PackedVector3Array()
	var step:=1
	var total:=0.
	for k in 16:
		var s:float=K[k]*run[-1]
		while step<120 and run[step]<s:step+=1
		nodes.append(curve[step-1].lerp(curve[step],inverse_lerp(run[step-1],run[step],s)))
		if k:total+=nodes[k].distance_to(nodes[k-1])
	for k in range(1,16):nodes[k]=nodes[0]+(nodes[k]-nodes[0])*length/total
	return nodes

static func finger(p:PackedVector3Array,d:int,left:bool,line_points:PackedVector3Array)->void:
	var o:=FIRST+d*STRIDE
	var side:= -1. if left else 1.
	for k in 15:
		var t:float=K[k]
		var along:=(line_points[k+1]-line_points[maxi(0,k-1)]).normalized()
		var lateral:=Vector3.DOWN.slide(along).normalized()
		var back:=lateral.cross(along)*side
		if d==4:
			var face:=Vector3(-.70,.69,.1) if left else Vector3(-.75,.65,.05)
			back=face.slide(along).normalized()
		elif left:
			back=back.rotated(along,lerpf(.0,-.17,smoothstep(.35,.8,t)))
		var across:=along.cross(back)*side
		var radius:float=SHAPE[k]*RADIUS[d]
		if k==11:radius=Sculpt.PADS[d]*.5
		var center:=line_points[k]
		var mean:=Vector3.ZERO
		for j in 16:
			var a:=(j-2)*PI/8.
			var u:=sin(a)
			var v:=-cos(a)
			var broad:=signf(u)*pow(absf(u),.88)
			var depth:=signf(v)*pow(absf(v),.88 if v<0 else lerpf(.86,.56,smoothstep(.73,.87,t)))
			var knuckle:=1.23*exp(-pow((t-.395)/.084,2))+.85*exp(-pow((t-.674)/.063,2))
			var thickness:=depth*radius+knuckle*maxf(0.,v)+.8*minf(0.,v)*smoothstep(.72,.85,t)
			if k>11:thickness*=.92
			# Ease the upper pad into the trimmed edge while keeping its centre.
			if k in [10,12,13] and v>.35:
				thickness+=.22*(1.-absf(u))-.24*absf(u)
			var pt:=across*broad*radius+back*thickness
			p[o+16*k+j]=center+pt
			mean+=pt/16.
		for j in 16:p[o+16*k+j]-=mean
	p[o+240]=line_points[-1]

# Across the hand from the index edge to the little edge. Each station
# describes the inside and the back separately so the palm can cup in 3D.
const CAGE:=[
	[
		[Vector3(-7,-3,41),Vector3(-11,-15,38),Vector3(-13,-31,39),Vector3(-11,-49,43),Vector3(-7,-62,43)],
		[Vector3(16,6,54),Vector3(37,-12,51),Vector3(40,-29,52),Vector3(37,-48,55),Vector3(27,-59,55)],
		[Vector3(13,5,24),Vector3(13,-9,25),Vector3(12,-29,29),Vector3(11,-48,34),Vector3(12,-64,34)],
		[Vector3(25,11,25),Vector3(41,-6,25),Vector3(43,-27,25),Vector3(40,-48,28),Vector3(30,-62,31)]
	],[
		[Vector3(-29,-4,8),Vector3(-30,-35,15),Vector3(-29,-50,16),Vector3(-20,-69,14),Vector3(-17,-80,15)],
		[Vector3(-54,2,16),Vector3(-64,-21,14),Vector3(-62,-49,21),Vector3(-52,-68,26),Vector3(-37,-83,31)],
		[Vector3(-33,-7,-24),Vector3(-39,-39,-27),Vector3(-36,-54,-22),Vector3(-26,-69,-13),Vector3(-18,-82,-10)],
		[Vector3(-47,-8,-26),Vector3(-56,-25,-36),Vector3(-55,-50,-28),Vector3(-47,-69,-13),Vector3(-32,-84,-3)]
	]
]

static func palm(p:PackedVector3Array,side:int)->void:
	var cage:Array=CAGE[side]
	var s:=1. if side==0 else -1.
	for row in range(14,23):
		var off:=row*40-3*clampi(row-16,0,3)
		for j in (37 if row in [16,17,18] else 40):
			var lane:=clampf(minf(j,36-j)*.25,0.,4.)
			var mix:=clampf((j-16.)*.25,0.,1.) if j<=36 else (40.-j)*.25
			var a:=at(cage[0],lane).lerp(at(cage[1],lane),mix)
			var b:=at(cage[2],lane).lerp(at(cage[3],lane),mix)
			var column:=mini(3,int(lane))
			var root:Vector3=PATHS[side*5+column][0]
			var last:Vector3=root+Vector3(0.,0.,6.)
			if lane>=.5 and lane<=3.5:
				var controls:=[]
				for i in 4:controls.append(PATHS[side*5+i][0])
				last=at(controls,lane-.5)+Vector3(0.,0.,6.)
			else:last.y+=10. if lane<.5 else -8.
			var h:=cos(lane*TAU+PI)
			last.x+=s*lerpf(-9.,10.5+h,mix)
			if side:
				last.x-=7.+4.*mix
				last.z-=lerpf(5.,16.,mix)-.36*lane*lane
				last.z-=maxf(0.,h)*1.25+3.9*(1.-mix)*exp(-pow((lane-2.6)/.98,2))
				last.x-=3.5*(1.-mix)*maxf(0.,2.6-lane)/2.6
			if j in [17,18,19,37,38,39]:last.y+=(2. if j>36 else -2.)
			var base:Vector3=WRIST[side]+frame(side!=0)*Vector3((lane-2.)*14.*s,3.,lerpf(-18.,19.,mix))
			var pos:=at([base,a,b,last],[.25,.54,1.,1.43,1.8,2.1,2.43,2.74,3.][row-14])
			if not side and row in [17,18,19] and j<=15:
				pos.z+=1.75
			if side and row in [20,21] and j<12:
				pos.z-=4.75*(1.-smoothstep(9.,14.,j))
			if side and row in [18,19,20,21] and j>20 and j<36:
				pos.z+=1.85*(lane-1.6)+2.5*h
			var ridge:=maxf(0.,h)*exp(-pow((row-20.65)/1.07,2))
			pos.x+=s*mix*(3.*ridge+.72*h)
			if not side and row in [21,22] and j<17:pos.x=maxf(pos.x,15.55)
			p[off+j]=pos
	# Follow the curved back of the frame with the heel and centre of
	# the palm. Five sections describe the transition onto the flat side.
	if not side:
		for row in range(16,21):
			var first:=row*40-3*clampi(row-16,0,3)
			for j in 17:
				var point:=p[first+j]
				var height:=clampf((-point.y-8.)/53.,0.,1.)
				var back:=23.+12.*smoothstep(-.15,.85,height)
				var arc:Vector2=[Vector2(-26,back+8.),Vector2(-11,back+3.1),Vector2(5,back+2.2),Vector2(14.2,back+.44),Vector2(16.2,back-8.)][row-16]
				var w:=smoothstep(0.,3.5,j)*(1.-smoothstep(14.,17.,j))
				p[first+j]=point.lerp(Vector3(arc.x,point.y,arc.y),w)
	for i in 3:
		for j in 3:
			p[912+i*3+j]=p[875+i*4].lerp(p[903-i*4],(j+1)*.25)+(Vector3(2.,0,0) if side else Vector3(0,0,-1.7))

static func smooth_web(p:PackedVector3Array,idx:PackedInt32Array,layout:RefCounted)->void:
	var nn:={}
	for j in idx.size():
		if idx[j]>=layout.vertex_count:idx[j]=layout.duplicates[idx[j]-layout.vertex_count]
	for i in range(0,idx.size(),3):
		for j in 3:
			var a:=idx[i+j]
			if a<520 or (a>=FIRST and (a<1885 or a>=1901)):continue
			if not nn.has(a):nn[a]=[]
			nn[a].append(idx[i+(j+1)%3])
	for pass_id in 5:
		var old:=p.duplicate()
		var drift:=Vector3.ZERO
		for a:int in nn:
			var avg:=Vector3.ZERO
			for b:int in nn[a]:avg+=old[b]
			var weight:=.31
			if a in [600,636,637,638,639,640,676,677,713,714,750,751,787,788,789,790]:weight=.62
			if a>=751 and a<=767:weight=.05
			if a>=791 and a<=807:weight=.07
			if a>=831 and a<=847:weight=.20
			if a>=871:weight=.24
			if a>=1885:weight=.39
			p[a]=old[a].lerp(avg/nn[a].size(),weight)
			if a>=1885:drift+=(p[a]-old[a])/16.
		for j in 16:p[1885+j]-=drift

# Blend the forearm and palm in continuous longitudinal strips. The inner
# heel already follows the backstrap, so leave it and the thumb seam fixed.
static func wrist(p:PackedVector3Array)->void:
	for iteration in 10:
		var old:=p.duplicate()
		for row in range(7,17):
			for j in (37 if row==16 else 40):
				if row>=15 and (j<17 or j>=36):continue
				var v:=40*row+j
				var amount:=smoothstep(6.,10.,row)*(1.-smoothstep(14.,17.,row))
				var across:=(old[row*40+(j+39)%40]+old[row*40+(j+1)%40])*.5
				var flow:=(old[v-40]+old[v+40])*.5
				p[v]=old[v].lerp(flow,.46*amount).lerp(across,.105*amount)
	# Carry the extensor ridges from the hand through the dorsal wrist.
	# Feather the edges lengthwise so no transverse seam forms.
	for row in range(8,17):
		var mid:=(p[row*40+8]+p[row*40+28])*.5
		var strength:=smoothstep(7.,13.,row)*(1.-smoothstep(13.,17.,row))
		for j in range(20,36):
			var lane:=float(j)-.25*(row-12)
			var profile:=.80*exp(-pow((lane-26.)/1.6,2))+.68*exp(-pow((lane-30.5)/1.4,2))
			var v:=row*40+j
			p[v]+=mid.direction_to(p[v])*profile*strength

# The shared normal helper blends with the *straight* arm up to row 16.
# Recompute the curved part using the actual seam-welded triangles.
static func wrist_normals(p:PackedVector3Array,n:PackedVector3Array,idx:PackedInt32Array,layout:RefCounted)->void:
	var sums:=PackedVector3Array()
	sums.resize(640)
	for j in idx.size():
		if idx[j]>=layout.vertex_count:idx[j]=layout.duplicates[idx[j]-layout.vertex_count]
	for k in range(0,idx.size(),3):
		for j in 3:
			var a:=idx[k+j]
			if a<240 or a>=640:continue
			var u:=p[idx[k+(j+1)%3]]-p[a]
			var v:=p[idx[k+(j+2)%3]]-p[a]
			sums[a]+=v.cross(u).normalized()*u.angle_to(v)
	for i in range(240,640):
		n[i]=n[i].lerp(sums[i].normalized(),smoothstep(240.,400.,i)).normalized()

# Assign the plate a digit-specific longitudinal origin and width. Keep
# both atlas charts, split points and existing pressure weights untouched.
static func nail_coordinates(a:Array,layout:RefCounted)->void:
	var uv:PackedFloat32Array=a[Mesh.ARRAY_CUSTOM0]
	for i in range(320,680):
		uv[4*i+1]=smoothstep(7.,12.,i/40)*(1.-smoothstep(12.,17.,i/40))
	for d in 5:
		for i in STRIDE:
			var off:=(FIRST+d*STRIDE+i)*4
			uv[off]=maxf(.025,K[i/16])
			uv[off+3]=.5 if d==4 else 1.+.125*d
	for j in layout.duplicates.size():
		var a0:int=(layout.vertex_count+j)*4
		var b0:int=layout.duplicates[j]*4
		for c in 4:uv[a0+c]=uv[b0+c]
	a[Mesh.ARRAY_CUSTOM0]=uv

static func build(template:Mesh,open:Mesh,layout:RefCounted,left:bool)->Array:
	var rest:PackedVector3Array=open.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var arrays:=template.surface_get_arrays(0)
	var pos:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var side:=int(left)
	var bases:=frame(left)
	for i in FIRST:
		var v:=rest[i]*1000.
		v.x*=1.+.073*smoothstep(-92.,-10.,v.y)+.076*smoothstep(-28.,13.,v.y)
		if not left:v.z+=.255*maxf(0.,-v.y)*smoothstep(0.,100.,-v.y)
		if left:v.x*=-1.
		pos[i]=WRIST[side]+bases*v
	for d in 5:
		var axis:=line(rest,d,left)
		finger(pos,d,left,axis)
	palm(pos,side)
	smooth_web(pos,arrays[Mesh.ARRAY_INDEX].duplicate(),layout)
	wrist(pos)
	arrays[Mesh.ARRAY_VERTEX]=pos
	Sculpt.coordinates(arrays,layout)
	nail_coordinates(arrays,layout)
	return arrays

static func publish(a:Array,layout:RefCounted,mat:Material,left:bool)->ArrayMesh:
	var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var f:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	for i in layout.vertex_count:
		p[i]*=.001
		n[i]=frame(left)*n[i]
	Sculpt.normals_for_pose(p,n,f.duplicate(),layout)
	wrist_normals(p,n,f.duplicate(),layout)
	for j in layout.duplicates.size():
		p[layout.vertex_count+j]=p[layout.duplicates[j]]
		n[layout.vertex_count+j]=n[layout.duplicates[j]]
	a[Mesh.ARRAY_VERTEX]=p
	a[Mesh.ARRAY_NORMAL]=n
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0,mat)
	return mesh
