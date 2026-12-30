# SPDX-License-Identifier: 0BSD
# Decode the two wrist-local charts shipped in the survivor checkpoint.
# A section holds the physical vertices once. Welded copies keep their own
# signed UVs and colors and get exactly the same motion as their source.
extends RefCounted

const REGULAR:=16
const DENSE:=32
var rings:Array=[]
var at:Array[PackedFloat32Array]=[]
var palm:=PackedInt32Array()
var digit:=PackedInt32Array()
var row:=PackedInt32Array()
var seams:={}
var shaft:=false

func decode(h:Dictionary,raw:Array,closed:bool)->bool:
	shaft=closed
	var points:PackedVector3Array=raw[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=raw[Mesh.ARRAY_NORMAL]
	var section:=PackedFloat32Array(h.sections)
	var profile:=PackedFloat32Array(h.profile)
	var length:=(section.size()-1)*REGULAR+1
	var start:=int(h.original)-5*length
	if section.size()!=16 or start<=0 or profile.is_empty():return false
	var count:int=int(h.original)+h.thumb.size()
	if not shaft:
		count+=REGULAR+1+(profile.size()-1)*(DENSE+1)+1+h.nail.size()-(length-REGULAR)
	if count!=points.size() or normals.size()!=count:return false
	digit.resize(count)
	row.resize(count)
	digit.fill(-1)
	row.fill(-1)
	for i in start:palm.append(i)
	var cursor:=start
	# On the open chart only the root of the index remains beside the palm.
	# Its other sections follow the thumb, along with a split side and nail.
	for d in 5:
		var list:Array[PackedInt32Array]=[]
		var times:=section
		if d==0 and not shaft:
			list.append(sequence(cursor,REGULAR))
			cursor+=REGULAR
			var rebuilt:=cursor+4*length+REGULAR+1
			for i in range(1,profile.size()):
				list.append(sequence(rebuilt,DENSE))
				rebuilt+=DENSE+1
			list.append(PackedInt32Array([rebuilt]))
			times=profile.duplicate()
			times.append(1.)
			if rebuilt+1+h.nail.size()+h.thumb.size()!=count:return false
		else:
			for i in section.size()-1:
				list.append(sequence(cursor,REGULAR))
				cursor+=REGULAR
			list.append(PackedInt32Array([cursor]))
			cursor+=1
		for k in list.size():
			if k and times[k]<=times[k-1]:return false
			for id in list[k]:
				digit[id]=d
				row[id]=k
		rings.append(list)
		at.append(times)
	# Positions are losslessly stored. Reject a changed chart instead of
	# guessing which nail, index seam or thumb copies to transport.
	var canonical:={}
	for i in count:
		if i>=start and digit[i]<0:continue
		if canonical.has(points[i]):return false
		canonical[points[i]]=i
	for i in range(start,count):
		if digit[i]>=0:continue
		if not canonical.has(points[i]):return false
		var j:int=canonical[points[i]]
		if normals[j]!=normals[i]:return false
		seams[i]=j
		digit[i]=digit[j]
		row[i]=row[j]
	var split:int=count-h.thumb.size()
	for i in h.thumb.size():
		var id:=int(h.thumb[i])
		if not shaft and id>=start:id-=length-REGULAR
		if seams.get(split+i,-1)!=id:return false
	if not shaft:
		split-=h.nail.size()
		for i in h.nail.size():
			if seams.get(split+i,-1)!=int(h.nail[i]):return false
	return true

static func sequence(first:int,count:int)->PackedInt32Array:
	var ids:=PackedInt32Array()
	for i in count:ids.append(first+i)
	return ids

func centers(p:PackedVector3Array,d:int)->PackedVector3Array:
	var chain:=PackedVector3Array()
	for ids:PackedInt32Array in rings[d]:
		var sum:=Vector3.ZERO
		for i in ids:sum+=p[i]
		chain.append(sum/ids.size())
	return chain

func landmark(d:int,t:float)->int:
	var closest:=0
	for k in at[d].size():
		if absf(at[d][k]-t)<absf(at[d][closest]-t):closest=k
	return closest

func profile(p:PackedVector3Array,d:int)->Vector2:
	var c:=centers(p,d)
	var length:=0.
	for i in c.size()-1:length+=c[i].distance_to(c[i+1])
	var axis:=c[landmark(d,.835)].direction_to(c[landmark(d,.945)])
	var pad:PackedInt32Array=rings[d][landmark(d,.90)]
	var width:=INF
	var half:=pad.size()/2
	for i in half:width=minf(width,(p[pad[i]]-p[pad[i+half]]).slide(axis).length())
	return Vector2(length,width)*1000.

func sealed(arrays:Array)->bool:
	for i in seams:
		for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
			if arrays[slot][i]!=arrays[slot][seams[i]]:return false
	return true
