# SPDX-License-Identifier: 0BSD
# Directed Euclidean distance on native mask pixels. Evaluate each camera
# separately so a fingertip in another panel cannot reduce the distance.
extends RefCounted

# Exact squared horizontal distance followed by the lower envelope of
# parabolas through the finite rows of each mismatching column.
static func peak(src:PackedByteArray,dst:PackedByteArray,w:int,area:Rect2i)->Vector3:
	var d:=PackedInt32Array()
	d.resize(area.size.x*area.size.y)
	var active:=PackedByteArray()
	active.resize(area.size.x)
	var width:=area.size.x
	var height:=area.size.y
	for y in height:
		var first:=(area.position.y+y)*w+area.position.x
		var row:=y*width
		var nearest:=-1
		for x in width:
			if dst[first+x]:nearest=x
			elif src[first+x]:active[x]=1
			d[row+x]=-1 if nearest<0 else (x-nearest)*(x-nearest)
		nearest=-1
		for x in range(width-1,-1,-1):
			if dst[first+x]:nearest=x
			elif nearest>=0:
				var v:=(nearest-x)*(nearest-x)
				if d[row+x]<0 or d[row+x]>v:d[row+x]=v
	var centres:=PackedInt32Array()
	var edges:=PackedFloat64Array()
	centres.resize(height)
	edges.resize(height)
	var winner:=Vector3(-1,-1,0)
	var max_sq:=0
	for x in width:
		if not active[x]:continue
		var k:=-1
		for y in height:
			var base:=d[y*width+x]
			if base<0:continue
			var edge:=-INF
			while k>=0:
				var p:=centres[k]
				edge=(base+y*y-d[p*width+x]-p*p)/(2.*(y-p))
				if edge>edges[k]:break
				k-=1
			k+=1
			centres[k]=y
			edges[k]=-INF if k==0 else edge
		if k<0:return Vector3(-1,-1,INF)
		var cursor:=0
		for y in height:
			var index:=(y+area.position.y)*w+area.position.x+x
			if not src[index] or dst[index]:continue
			while cursor<k and edges[cursor+1]<=y:cursor+=1
			var p:=centres[cursor]
			var sq:=d[p*width+x]+(y-p)*(y-p)
			if sq>max_sq:
				max_sq=sq
				winner=Vector3(area.position.x+x,area.position.y+y,sqrt(sq))
	return winner

static func verify()->bool:
	var a:=PackedByteArray()
	a.resize(42)
	var b:=a.duplicate()
	a[5*7+4]=1
	b[1*7+1]=1
	var area:=Rect2i(1,1,6,5)
	if peak(a,b,7,area)!=Vector3(4,5,5):return false
	b[3*7+4]=1
	b[4*7+2]=1
	if peak(a,b,7,area)!=Vector3(4,5,2):return false
	if peak(b,a,7,area)!=Vector3(1,1,5):return false
	return peak(a,a,7,area).z==0.
