# SPDX-License-Identifier: 0BSD
# Diagnostic only. Sample inside points by ray parity on each visible part.
extends RefCounted

static func count_inside(pts:PackedVector3Array,mesh:MeshInstance3D,hits:PackedByteArray) -> void:
	var box:=mesh.mesh.get_aabb()
	var local:=mesh.global_transform.affine_inverse()*pts
	var faces:=PackedVector3Array()
	for i in range(0,2126):
		if not box.has_point(local[i]):continue
		if faces.is_empty():
			# Test in millimetres. A small triangle on a bevel can be below
			# the ray routine's determinant epsilon in metre coordinates.
			faces=mesh.mesh.get_faces()
			for j in faces.size():faces[j]*=1000.
		var p:=local[i]*1000.
		var forward:=0
		var back:=0
		for j in range(0,faces.size(),3):
			var a:=faces[j]
			var b:=faces[j+1]
			var c:=faces[j+2]
			if p.y<minf(a.y,minf(b.y,c.y)) or p.y>maxf(a.y,maxf(b.y,c.y)):continue
			if p.z<minf(a.z,minf(b.z,c.z)) or p.z>maxf(a.z,maxf(b.z,c.z)):continue
			if Geometry3D.ray_intersects_triangle(p,Vector3.RIGHT,a,b,c)!=null:forward+=1
			if Geometry3D.ray_intersects_triangle(p,Vector3.LEFT,a,b,c)!=null:back+=1
		# A vertex in a closed solid has odd parity in both directions.
		if forward%2 and back%2:hits[i]=1
		elif forward%2!=back%2 and not hits[i]:hits[i]=2

# A narrow grid keeps the hand-to-hand check local to the fingers that
# share space. Use the actual posed skin including the wrist deformation.
static func crossed(a:PackedVector3Array,b:PackedVector3Array,index:PackedInt32Array) -> Array:
	var bins:={}
	for j in range(0,index.size(),3):
		var p:=b[index[j]]
		var q:=b[index[j+1]]
		var r:=b[index[j+2]]
		var lo:=p.min(q).min(r)
		var hi:=p.max(q).max(r)
		for y in range(floori(lo.y/8.),floori(hi.y/8.)+1):
			for z in range(floori(lo.z/8.),floori(hi.z/8.)+1):
				var key:=Vector2i(y,z)
				if not bins.has(key):bins[key]=[]
				bins[key].append(j)
	var tally:=[0,0,0,0,0,0]
	for i in range(520,2126):
		var p:=a[i]
		var key:=Vector2i(floori(p.y/8.),floori(p.z/8.))
		if not bins.has(key):continue
		var n:=0
		for j in bins[key]:
			if Geometry3D.ray_intersects_triangle(p,Vector3.RIGHT,b[index[j]],b[index[j+1]],b[index[j+2]])!=null:n+=1
		if n%2:tally[0 if i<921 else 1+(i-921)/241]+=1
	return tally

# Preserve representative failing contacts without flooding both engine logs.
static var details:=0
static var finger_test:RefCounted
static func inspect(motion:RefCounted,model:Node3D,time:float,verbose:=true) -> int:
	var violations:=0
	var boxes:Array[AABB]=[]
	motion.update(time)
	var samples:Array[PackedVector3Array]=[]
	var triangles:Array[PackedInt32Array]=[]
	for side in 2:
		var hand:MeshInstance3D=motion.left if side==0 else motion.right
		var src:PackedVector3Array=hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		if not finger_test:
			finger_test=preload("res://authoring/hand_rig/finger_clearance.gd").new(hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX],motion.get("reference").grip_skin)
		var points:=src.duplicate()
		var shapes:=hand.mesh.surface_get_blend_shape_arrays(0)
		var blended:=false
		for j in shapes.size():
			var weight:=hand.get_blend_shape_value(j)
			if weight==0.:continue
			if weight<1.:blended=true
			var to:PackedVector3Array=shapes[j][Mesh.ARRAY_VERTEX]
			for i in src.size():points[i]+=(to[i]-src[i])*weight
		# The key bank already checks each unblended shape. Also check the
		# precise non-key weights played during the action.
		if blended:
			var clashes:Dictionary=finger_test.pairs(points)
			if not clashes.is_empty():
				if details<20:print("SELF ",time," ",side," ",clashes)
				details+=1
				violations+=clashes.size()
		# Match grip.gdshader with the two sleeve rotations identical.
		var q:Quaternion=motion.cuffs[side]
		for i in range(640):
			var p:=points[i]
			if p.y<-.14:points[i]=q*p
			elif p.y<.024:
				var k:=maxf(smoothstep(11.,16.,i/40),smoothstep(-.047,.024,p.y))
				points[i]=(q*(1.-k)+Quaternion.IDENTITY*k).normalized()*p
		var world:=hand.transform*points
		var bounds:=AABB(world[0],Vector3.ZERO)
		var skin:=AABB(world[520],Vector3.ZERO)
		for i in world.size():
			points[i]=world[i]*1000.
			bounds=bounds.expand(world[i])
			if i>=520:skin=skin.expand(world[i])
		boxes.append(skin)
		samples.append(points)
		triangles.append(hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX])
		var hits:=PackedByteArray()
		hits.resize(points.size())
		var parts:=[]
		for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			if not part.visible or absf(part.global_transform.basis.determinant())<.1:continue
			if not bounds.intersects(part.global_transform*part.mesh.get_aabb()):continue
			var prev:=hits.count(1)
			count_inside(world,part,hits)
			if prev<hits.count(1):parts.append(part.name+"="+str(hits.count(1)-prev))
		var split:=[hits.slice(0,921).count(1)]
		for d in 5:split.append(hits.slice(921+d*241,921+(d+1)*241).count(1))
		if verbose or ((hits.has(1) or hits.has(2)) and details<20):print("CONTACT ",int(motion.rifle)," ",time," ",side," ",split," ",parts," ambiguous=",hits.count(2))
		violations+=hits.count(1)+hits.count(2)
		if hits.has(1) and details<20:
			details+=1
			var overlap:=[]
			var local:PackedVector3Array=motion.frame.global_transform.affine_inverse()*world
			for i in 2126:
				if hits[i]==1 and overlap.size()<2:overlap.append([i,(local[i]*1000.).round()])
			print("SKIN ",side," ",overlap)
	if boxes[0].intersects(boxes[1]):
		var left:=crossed(samples[0],samples[1],triangles[1])
		var right:=crossed(samples[1],samples[0],triangles[0])
		if verbose or left.max() or right.max():print("HANDS ",time," left ",left," right ",right)
		for i in left.size():violations+=left[i]+right[i]
	return violations
