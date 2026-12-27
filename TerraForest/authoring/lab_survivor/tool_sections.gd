# SPDX-License-Identifier: 0BSD
# Headless authoring aid. Read the actual rack geometry and print sections
# through the handles in pickup mesh space. No bakes, scenes or captures.
extends SceneTree

const Items=preload("res://addons/player_runtime/item_models.gd")

func _initialize()->void:
	var humanoid=load("res://addons/characters/runtime/human_view.gd")
	for item in [1,2,3,4,5,6,401]:
		var mesh:Mesh=Items.model(item)
		if not mesh:
			quit(1)
			return
		var bounds:=mesh.get_aabb()
		var profile:Dictionary=humanoid.authored_swing_profile(item,humanoid.authored_swing_clip(item))
		print("ITEM ",item," ",bounds," source_size=",mesh.get_meta("authored_size",Vector3.ZERO)," ",profile)
		for j in mesh.get_surface_count():
			var a:=mesh.surface_get_arrays(j)
			var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var index:=PackedInt32Array()
			if a[Mesh.ARRAY_INDEX]!=null:index=a[Mesh.ARRAY_INDEX]
			var rows:=[]
			for k in [1,3,5,7,9,13,16,18,19]:
				var y:float=bounds.position.y+bounds.size.y*k*.05
				var lo:=Vector2.INF
				var hi:=-Vector2.INF
				for f in range(0,index.size() if index.size() else points.size(),3):
					for e in 3:
						var m:=f+(e+1)%3
						var p:=points[index[f+e] if index.size() else f+e]
						var q:=points[index[m] if index.size() else m]
						if (p.y<y)==(q.y<y):continue
						var mid:=p.lerp(q,(y-p.y)/(q.y-p.y))
						lo=lo.min(Vector2(mid.x,mid.z))
						hi=hi.max(Vector2(mid.x,mid.z))
				if lo.is_finite():rows.append([roundi(y*1000),roundi((lo.x+hi.x)*500),roundi((lo.y+hi.y)*500),roundi((hi.x-lo.x)*1000),roundi((hi.y-lo.y)*1000)])
			print("mm y,x,z,w,d ",rows)
	quit()
