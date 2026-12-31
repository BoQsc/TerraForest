# SPDX-License-Identifier: 0BSD
# CPU reconstruction from the imported skin, including inverse bind matrices.
# Ratios compare visible edges at each key with the GLB bind mesh.
extends RefCounted
var parts:=[]
var file:FileAccess
var peak:=0.
var total:=0
var worst:=0.
var seen:=0

func setup(actor,directory:String)->void:
	file=FileAccess.open(directory.path_join("skin.csv"),FileAccess.WRITE)
	file.store_csv_line(["item","phase","surface","edges","shortest_ratio","longest_ratio","p95_abs_change","p99_abs_change","over_50_percent"])
	for part in actor.skeleton.get_parent().find_children("*","MeshInstance3D",true,false):
		if not part.visible or not part.skin or not part.mesh:continue
		if not str(part.name) in ["SkinTorso","SkinUpperArmL","SkinUpperArmR","SkinPelvis","SkinBootL","SkinBootR"]:continue
		var bones:=[]
		var skin:Skin=part.skin
		for i in skin.get_bind_count():
			var index:=skin.get_bind_bone(i)
			if index<0:index=actor.skeleton.find_bone(skin.get_bind_name(i))
			bones.append([index,skin.get_bind_pose(i)])
		var pieces:=[]
		for surf in part.mesh.get_surface_count():
			var arr:Array=part.mesh.surface_get_arrays(surf)
			var pts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			var ind:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
			var edges:=PackedInt32Array()
			var sizes:=PackedFloat32Array()
			var done:={}
			for i in ind.size():
				var a:=ind[i]
				var b:=ind[i-2 if i%3==2 else i+1]
				var edge:=Vector2i(mini(a,b),maxi(a,b))
				if done.has(edge):continue
				done[edge]=true
				var distance:=pts[a].distance_to(pts[b])
				if distance<.005:continue
				edges.append(a)
				edges.append(b)
				sizes.append(distance)
			pieces.append({"src":pts,"index":arr[Mesh.ARRAY_BONES],"weight":arr[Mesh.ARRAY_WEIGHTS],"edges":edges,"rest":sizes})
		parts.append({"name":str(part.name),"bind":bones,"pieces":pieces})

func measure(actor,item:String,title:String)->bool:
	for part in parts:
		var bind:Array[Transform3D]=[]
		for entry in part.bind:
			if entry[0]<0:return false
			bind.append(actor.skeleton.get_bone_global_pose(entry[0])*entry[1])
		var strains:=PackedFloat32Array()
		var lo:=INF
		var hi:=0.
		var count:=0
		for piece in part.pieces:
			var pts:PackedVector3Array=piece.src
			var indices:PackedInt32Array=piece.index
			var weights:PackedFloat32Array=piece.weight
			var n:=indices.size()/pts.size()
			if n not in [4,8]:return false
			var posed:=PackedVector3Array()
			for i in pts.size():
				var v:=Vector3.ZERO
				for j in n:
					var offset:=i*n+j
					if weights[offset]>0.:v+=(bind[indices[offset]]*pts[i])*weights[offset]
				posed.append(v)
			var edges:PackedInt32Array=piece.edges
			var rest:PackedFloat32Array=piece.rest
			for i in rest.size():
				var r:=posed[edges[2*i]].distance_to(posed[edges[2*i+1]])/rest[i]
				if not is_finite(r):return false
				lo=minf(r,lo)
				hi=maxf(r,hi)
				if absf(1.-r)>.50:count+=1
				strains.append(absf(1.-r))
		if strains.is_empty():return false
		strains.sort()
		var p95:=strains[floori(.95*strains.size())]
		var p99:=strains[floori(.99*strains.size())]
		peak=maxf(peak,p99)
		total+=strains.size()
		worst=maxf(worst,hi)
		seen+=count
		file.store_csv_line(PackedStringArray([item,title,part.name,strains.size(),snappedf(lo,.0001),snappedf(hi,.0001),snappedf(p95,.0001),snappedf(p99,.0001),count]))
	return parts.size()==6
