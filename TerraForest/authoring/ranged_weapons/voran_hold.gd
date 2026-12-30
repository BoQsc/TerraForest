# SPDX-License-Identifier: 0BSD
# Pose data CC0-1.0. Shape the palm under load, before closing the digits.
extends RefCounted

const FIRST:=921
const SIZE:=241
const THUMB:=FIRST+4*SIZE

# Raise the outer edge progressively from the middle knuckle through the
# little knuckle. Carry each complete digit by its root displacement.
static func cup(points:PackedVector3Array,origin:Vector3,to_wrist:Basis,support:bool)->void:
	var axes:=to_wrist.transposed()
	for i in range(520,FIRST+4):
		var digit:=i-FIRST
		var point:=points[i] if digit<0 else Vector3.ZERO
		if digit>=0:
			for k in 16:point+=points[FIRST+SIZE*digit+k]/16.
		var mm:=axes*(point-origin)*1000.
		var load:=smoothstep(545.,775.,i)
		var dy:=0.
		var dx:=0.
		if support:
			dy=10.4*clampf((-mm.y+26.)/68.,0.,1.)
			dx=1.*smoothstep(-3.,39.,-mm.z)
		else:
			dy=5.8*clampf((-mm.y-4.)/37.,0.,1.)
			dx=3.45*smoothstep(25.,39.,-mm.y)
		var shift:=to_wrist*Vector3(dx,dy,0.)*.001*load
		if not support:
			# Round the outer knuckle into the new base ring. Fade this
			# ridge into the two preceding dorsal palm rows.
			for row in range(20,23):
				var lane:=i-(row*40-9+22)
				if absi(lane)<4:
					shift+=to_wrist*Vector3(.004,0.,0.)*smoothstep(19.,22.,row)*(1.-smoothstep(0.,4.,absf(lane)))
			if digit==3:shift+=to_wrist*Vector3(.0072,0.,-.005)
		if digit<0:points[i]+=shift
		else:
			for j in SIZE:points[FIRST+SIZE*digit+j]+=shift

	# Compression against adjacent fingers is strongest at the web.
	# Flatten the lateral flank there without changing joint centres or pads.
	for digit in range(0 if support else 1,4):
		var start:=FIRST+SIZE*digit
		for k in 3:
			var center:=Vector3.ZERO
			for i in 16:center+=points[start+k*16+i]/16.
			var narrow:float=[.17,.085,.025][k]
			var up:=to_wrist*Vector3.UP
			for i in 16:
				var j:=start+k*16+i
				points[j]-=up*up.dot(points[j]-center)*narrow

# Follow the thumb seam by connectivity. Row offsets alone leave a hard
# corner on the diagonal between the thenar pad and the index metacarpal.
# Pin the centre of the first free ring, leaving all link lengths intact.
static func web(p:PackedVector3Array,triangles:PackedInt32Array,layout:RefCounted,target:RefCounted,support:bool,to_wrist:Basis)->void:
	var neighbors:={}
	var source:=p.duplicate()
	for j in triangles.size():
		if triangles[j]>=layout.vertex_count:triangles[j]=layout.duplicates[triangles[j]-layout.vertex_count]
	for j in range(0,triangles.size(),3):
		for k in 3:
			var a:=triangles[j+k]
			if a<520 or (a>=FIRST and (a<THUMB or a>=THUMB+16)):continue
			if not neighbors.has(a):neighbors[a]=[]
			neighbors[a].append(triangles[j+(k+1)%3])
	var weights:={}
	var ring:=[]
	for i in range(THUMB,THUMB+16):
		ring.append(i)
		weights[i]=.35
	for weight in [.65,.55,.31,.12]:
		var next:=[]
		for i in ring:
			for v in neighbors[i]:
				if v>=FIRST or not neighbors.has(v) or weights.has(v):continue
				weights[v]=weight
				next.append(v)
		ring=next
	if not support:
		# The inner rim rests under the frame tang. Keep the highest
		# point and taper the fairing into its two adjacent vertices.
		for i in range(787,792):
			if weights.has(i):weights[i]*=smoothstep(0.,2.,absf(i-789.))
	for step in 5:
		var old:=p.duplicate()
		var drift:=Vector3.ZERO
		for i in weights:
			var average:=Vector3.ZERO
			for v in neighbors[i]:average+=old[v]
			p[i]=old[i].lerp(average/neighbors[i].size(),weights[i])
			if i>=THUMB:drift+=(p[i]-old[i])/16.
		for i in range(THUMB,THUMB+16):p[i]-=drift

	# Keep the smoothed web on the same side of each nearby grip face
	# as the contact-free palm we started with.
	if target:
		for i in weights:
			if i>=THUMB:continue
			var from:=source[i]*1000.
			var q:Vector3=target.nearest(from,18.)
			if not q.is_finite():continue
			var toward:=from.direction_to(q)
			var delta:=p[i]*1000.-from
			var depth:=delta.dot(toward)-maxf(0.,q.distance_to(from)-.45)
			if depth>0.:p[i]-=toward*depth*.001

	if not support:
		# Seat the free edge along the curve under the slide.
		p[789]+=to_wrist*Vector3(.003,-.005,.004)

# The inherited little knuckle faces into the palm on the narrow grip.
# Anchor the dorsal edge to the back of the hand. A rolled first ring
# otherwise twists the first two sections through each other.
static func little_root(points:PackedVector3Array,chain:PackedVector3Array,to_wrist:Basis)->void:
	var tangent:=chain[0].direction_to(chain[1])
	var dorsal:=(to_wrist*Vector3.RIGHT).slide(tangent).normalized()
	var along:=tangent.cross(dorsal)
	for j in 16:
		var phi:=(j-2)*PI/8.
		points[FIRST+3*SIZE+j]=chain[0]+along*.00755*sin(phi)-dorsal*.0081*cos(phi)
