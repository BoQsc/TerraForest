# SPDX-License-Identifier: 0BSD
# Pose values are original CC0-1.0 authoring data. Degrees in hand-local space.
extends RefCounted

const DIGITS:=["Index","Middle","Ring","Little","Thumb"]
const CHANNELS:=["Wrist flex","Deviation","Forearm roll","Palm cup"]
const FINGER:=["Knuckle","Middle joint","Tip joint","Spread"]
const THUMB:=["Lift","Opposition","Base joint","Tip joint"]
const WRIST:=[Vector2(-50,55),Vector2(-22,25),Vector2(-65,65),Vector2(0,14)]
const SADDLE:=[Vector2(-24,56),Vector2(-24,50),Vector2(-10,62),Vector2(-12,64)]
# Nominal joint readings for the two distinct GLB binds. Only their
# differences drive rotations. No construction-pose offsets are reused.
const REST:=[0,0,0,0, 20,28,12,0, 30,46,19,0, 37,47,24,0, 42,51,25,0, 0,0,0,0]
const SHAFT:=[0,0,0,0, 78,86,54,0, 80,88,56,0, 82,90,58,0, 84,92,60,0, 42,29,38,26]
const PRESETS:=["Source","Open","Relaxed","Curl","Point"]

static func limits(i:int)->Vector2:
	if i<4:return WRIST[i]
	if i>=20:return SADDLE[i-20]
	return [Vector2(-8,90),Vector2(0,106),Vector2(0,75),Vector2(-18,18)][i%4]

static func label(i:int)->String:
	if i<4:return CHANNELS[i]
	return DIGITS[i/4-1]+" "+(THUMB[i%4] if i>=20 else FINGER[i%4])

static func reject(a:Array)->String:
	if a.size()!=REST.size():return "Expected 24 controls"
	for i in a.size():
		if typeof(a[i]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(a[i]):return label(i)+" must be finite"
		var span:=limits(i)
		if a[i]<span.x or a[i]>span.y:return label(i)+" outside joint limits"
	for d in 4:
		var j:=4+d*4
		if a[j+2]>.8*a[j+1]+12:return DIGITS[d]+" tip needs more middle bend"
		if absf(a[j+3])>18.-14.*smoothstep(15.,90.,a[j]):return DIGITS[d]+" spread too wide for curl"
	return ""

# One linked curl per digit. Authors can trim each hinge afterwards.
static func curl(a:Array,d:int,t:float)->void:
	var j:=4+d*4
	var end:Array=[77,98,63,0] if d<4 else [41,22,44,28]
	for k in 4:
		a[j+k]=lerpf(REST[j+k],end[k],t)

static func preset(name:String)->Array:
	var a:=REST.duplicate()
	if name=="Source":return a
	if name=="Open":
		for d in 4:
			for k in 3:a[4+d*4+k]=[4,8,4][k]
			a[7+d*4]=[6,1,-3,-9][d]
		a[20]=10
		return a
	a[3]=3 if name=="Relaxed" else 6
	for d in 5:
		if name=="Point" and d==0:
			a[4]=5
			a[5]=7
			a[6]=3
			continue
		curl(a,d,(.12+.025*d) if name=="Relaxed" else (.48 if d<4 else .46))
	a[20]=22 if name=="Relaxed" else 29
	return a
