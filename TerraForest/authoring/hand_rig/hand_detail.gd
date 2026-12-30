# SPDX-License-Identifier: 0BSD
# Weapon-study hand sculpt and anatomical landmarks CC0-1.0.
extends RefCounted

const Hand = preload("res://addons/addon_character_calibration/anatomy/hand_rest.gd")
const FIRST:=921
const WIDTH:=[10.45,10.65,9.95,8.49,13.32]
# Independent volumes for the first joint, middle segment, distal joint,
# cuticle, nail and fingertip. Ring 11 retains the source pad diameter.
const PROFILE:=[.96,.882,.845,.951,.915,.817,.768,.836,.778,.751,.738,.732,.662,.49,.26]
const PADS:=[15.30,15.59,14.57,12.43,19.50]

static func ridge(x:float,span:float)->float:
	return exp(-x*x/(span*span))

static func knuckles(points:PackedVector3Array,support:bool) -> void:
	# The dorsal half of each ring runs from the little edge to the index.
	# Pick out the four metacarpal heads and the tendons that lead to them.
	for row in range(14,23):
		var y:=float(row)
		for j in range(20,37):
			var i:=row*40+j-3*clampi(row-17,0,3)
			var x:=float(36-j)
			var relief:=0.
			for n in 4:
				var lane:=2.+4.*n
				var offset:=x-lerpf(8.+(lane-8.)*.68,lane,smoothstep(14.,21.,y))
				var crown:=ridge(offset,1.28)*ridge(y-20.55+n*.13,1.05)
				var tendon:=ridge(offset,.61)*ridge(y-18.8,2.7)
				relief+=2.95*crown+1.12*tendon
			relief-=1.1*ridge(y-21.,1.4)
			var ramp:=smoothstep(14.,17.,y)*(1.-smoothstep(21.,23.,y))
			var sign_x:=-1. if support else 1.
			points[i]+=Vector3(sign_x*(x-8.)*.04,0.,relief)*.001*ramp

static func section(points:PackedVector3Array,dst:PackedVector3Array,start:int,d:int,support:bool,nail:Vector3)->void:
	var sign_x:=-1. if support else 1.
	# Transport a dorsal frame from the web. Turn the thumb pad in opposition
	# so that the nail lies on the outside of its particular grip.
	var prev:=Vector3.ZERO
	var up:=Vector3.ZERO
	for k in 15:
		var tangent:=(dst[k+1]-dst[maxi(k-1,0)]).normalized()
		if k==0:
			up=(points[start+10]-points[start+2]).slide(tangent).normalized()
			if up.is_zero_approx():up=Vector3.BACK.slide(tangent).normalized()
		else:up=Quaternion(prev,tangent)*up
		prev=tangent
		var face:=up
		if not nail.is_zero_approx():
			var outside:=nail.slide(tangent).normalized()
			if not outside.is_zero_approx():
				face=up.rotated(tangent,up.signed_angle_to(outside,tangent)*smoothstep(0.,6.,k))
		var across:=tangent.cross(face)*sign_x
		var radius:float=WIDTH[d]*PROFILE[k]*.001
		if k==11:radius=PADS[d]*.0005
		var root:=start+k*16
		var sum:=Vector3.ZERO
		for j in 16:
			var phi:=(j-2)*PI/8.
			var u:=sin(phi)
			var v:=-cos(phi)
			var lateral:=signf(u)*pow(absf(u),.91)
			var depth:=signf(v)*pow(absf(v),.88 if v<0. else .71)
			var high:=maxf(0.,v)
			var joint:=ridge(k-3.1,1.02)+.71*ridge(k-7.,.85)
			var extensor:=.00128*joint*high*high
			var pad:=.0011*minf(0.,v)*ridge(k-10.9,1.95)
			var p:=dst[k]+across*lateral*radius+face*(depth*radius+extensor+pad)
			# Preserve the broad opening of the thumb web where it joins the
			# palm. The first free ring shares motion with the surrounding skin.
			var mix:=smoothstep(-1.35 if d==4 else -.4,2.4 if d==4 else 1.65,k)
			points[root+j]=points[root+j].lerp(p,mix)
			sum+=points[root+j]/16.
		for j in 16:points[root+j]+=dst[k]-sum
	# Length and pad measurements use the actual posed mesh.
	var chord:=INF
	for j in 8:
		chord=minf(chord,points[start+176+j].distance_to(points[start+184+j]))
	assert(absf(chord*1000.-PADS[d])<.3)

static func finish(points:PackedVector3Array,normals:PackedVector3Array,indices:PackedInt32Array,layout:RefCounted)->void:
	var size:int=layout.vertex_count
	for i in indices.size():
		if indices[i]>=size:indices[i]=layout.duplicates[indices[i]-size]
	# Fair the thumb opening as one surface across the former tool seam.
	# Hold the finger rings and distal thumb entirely fixed.
	var thumb:=FIRST+4*Hand.DIGIT
	var sum:=PackedVector3Array()
	var counts:=PackedInt32Array()
	sum.resize(size)
	counts.resize(size)
	var around:=PackedFloat32Array()
	around.resize(size)
	for row in range(14,22):
		for j in 40:
			if j>3 and j<32:continue
			if row>=19 and (j<=3 or j>33):continue
			if j>36 and row in [17,18,19]:continue
			var v:=row*40+j-3*clampi(row-17,0,3)
			around[v]=.72*minf(1.,smoothstep(13.,16.,row)*(1.-smoothstep(20.,22.,row)))
	for j in 16:around[thumb+j]=.64
	var seat:=Vector3.ZERO
	for j in 16:seat+=points[thumb+j]/16.
	for iteration in 4:
		sum.fill(Vector3.ZERO)
		counts.fill(0)
		for j in range(0,indices.size(),3):
			var a:=indices[j]
			var b:=indices[j+1]
			var c:=indices[j+2]
			sum[a]+=points[b]
			sum[b]+=points[c]
			sum[c]+=points[a]
			counts[a]+=1
			counts[b]+=1
			counts[c]+=1
		for i in range(560,size):
			if around[i]>0. and counts[i]>0:
				points[i]=points[i].lerp(sum[i]/counts[i],around[i])
	for j in 16:seat-=points[thumb+j]/16.
	for j in range(16,Hand.DIGIT):points[thumb+j]-=seat

static func normals_for_pose(points:PackedVector3Array,normals:PackedVector3Array,indices:PackedInt32Array,layout:RefCounted)->void:
	var size:int=layout.vertex_count
	for i in indices.size():
		if indices[i]>=size:indices[i]=layout.duplicates[indices[i]-size]
	# Rebuild the normals from the bent surface. Weight each corner by
	# its angle so that the long triangles at the web do not flatten digits.
	var total:=PackedVector3Array()
	total.resize(size)
	for i in range(0,indices.size(),3):
		var a:=indices[i]
		var b:=indices[i+1]
		var c:=indices[i+2]
		var ab:=points[b]-points[a]
		var ac:=points[c]-points[a]
		var n:=ac.cross(ab).normalized()
		var wa:=ab.angle_to(ac)
		var wb:=(-ab).angle_to(points[c]-points[b])
		total[a]+=n*wa
		total[b]+=n*wb
		total[c]+=n*(PI-wa-wb)
	for i in range(520,size):
		if not total[i].is_zero_approx():
			var n:=total[i].normalized()
			var w:=smoothstep(520.,640.,i)
			normals[i]=normals[i].lerp(n,w).normalized()

# Continuous section coordinates for cuticles, nail beds and flexion folds.
# Keep both imported UVs, the mirrored albedo and all shader weights.
static func coordinates(base:Array,layout:RefCounted)->void:
	var data:=PackedFloat32Array()
	data.resize(4*base[Mesh.ARRAY_VERTEX].size())
	for i in range(480,FIRST):data[4*i+3]=-smoothstep(11.,16.,i/40)
	for d in 5:
		for i in Hand.DIGIT:
			var first:=(FIRST+d*Hand.DIGIT+i)*4
			var phi:=(i%16-2)*PI/8.
			data[first]=Hand.SECTIONS[i/16]
			data[first+1]=sin(phi) if i<240 else 0.
			data[first+2]=-cos(phi) if i<240 else 0.
			data[first+3]=.5 if d==4 else 1.
	for j in layout.duplicates.size():
		var a:int=(layout.vertex_count+j)*4
		var b:int=layout.duplicates[j]*4
		for c in 4:data[a+c]=data[b+c]
	base[Mesh.ARRAY_CUSTOM0]=data

const DETAIL:="""
	// Detail belongs to the moving phalanges. It never slides over the
	// palm atlas when a finger curls or the wrist turns.
	float t = section_uv.x;
	float x = section_uv.y;
	float back = section_uv.z;
	float digit = smoothstep(0.0,0.055,t);
	float thumb = 1.0-smoothstep(0.60,0.85,section_uv.w);
	float side = abs(x);
	float edge = smoothstep(.36,.96,side);
	float dorsal = smoothstep(.05,.81,back);
	float palm_side = smoothstep(.08,.72,-back);
	float joint = mix(.432,.51,thumb);
	float fold = exp(-pow(abs(t-joint+.020*x*x)*60.0,2.0));
	fold += .47*exp(-pow(abs(t-joint-.041+.024*x*x)*78.0,2.0));
	fold += (1.0-thumb)*.75*exp(-pow(abs(t-.717+.019*x*x)*75.0,2.0));
	float crown = exp(-pow(abs(t-joint)*12.0,2.0))+.5*exp(-pow(abs(t-.70)*16.0,2.0));
	float web = (1.0-smoothstep(.04,.31,t))*edge;
	ALBEDO *= 1.0-digit*(.095*edge+.225*web+.17*fold+.13*palm_side*fold);
	ALBEDO *= mix(vec3(1.), vec3(1.02,.92,.89),crown*dorsal*digit);
	float length_axis = (t-.856)/.109;
	float bed = length(vec2(x/.675,length_axis));
	float rim = max(.058,min(.38,fwidth(bed)*.52));
	float nail = dorsal*(1.0-smoothstep(.98-rim,.98+rim,bed));
	float cuticle = dorsal*(1.0-smoothstep(.91,1.22,bed));
	float edge_tip = smoothstep(.916,.950,t);
	ALBEDO *= 1.0-.17*cuticle;
	vec3 keratin = mix(vec3(.54,.257,.16),vec3(.68,.46,.30),edge_tip);
	ALBEDO = mix(ALBEDO,keratin,nail*.48);
	ROUGHNESS = mix(.64,.50,nail);
"""
static func material(original:ShaderMaterial)->ShaderMaterial:
	var mat:=original.duplicate() as ShaderMaterial
	var shader:=Shader.new()
	var code:=original.shader.code
	assert(code.contains("void vertex() {") and code.contains("void fragment() {"))
	code=code.replace("void vertex() {","varying vec4 section_uv;\nvoid vertex() {\n    section_uv = CUSTOM0;")
	# A bent thumb can cross the wrist plane. Limit sleeve motion to
	# anatomical forearm rings even when the thumb is folded back.
	code=code.replace("VERTEX.y < .024", "VERTEX.y < .024 && section_uv.w <= 0.")
	code=code.replace("smoothstep(-.047, .024, VERTEX.y)", "max(-section_uv.w,smoothstep(-.047, .024, VERTEX.y))")
	shader.code=code.substr(0,code.rfind("}"))+DETAIL+"\n}"
	mat.shader=shader
	for sampler in ["cloth_or_skin","palm"]:
		mat.set_shader_parameter(sampler,original.get_shader_parameter(sampler))
	return mat
