# SPDX-License-Identifier: 0BSD
# In-memory millimetre geometry of visible mesh parts only.
extends RefCounted

const Surface=preload("res://authoring/hand_rig/grasp_surface.gd")
const MM:=Transform3D(Basis(Vector3(1000,0,0),Vector3(0,1000,0),Vector3(0,0,1000)),Vector3.ZERO)
var vertices:=PackedVector3Array()
var boxes:Array[AABB]=[]
var labels:=PackedStringArray()
var bins:={}
var tests:=0
var comparisons:=0

func capture(root:Node3D)->void:
	for child:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if not child.mesh or not child.is_visible_in_tree() or absf(child.global_basis.determinant())<.01:continue
		add_faces((MM*child.global_transform)*child.mesh.get_faces(),str(child.name))

func add_faces(faces:PackedVector3Array,label:String)->void:
	for j in range(0,faces.size(),3):
		var a:=faces[j]
		var b:=faces[j+1]
		var c:=faces[j+2]
		if (b-a).cross(c-a).length_squared()<.000001:continue
		var box:=AABB(a,Vector3.ZERO).expand(b).expand(c).grow(.001)
		var lo:=Vector3i((box.position/12.).floor())
		var hi:=Vector3i((box.end/12.).floor())
		var id:=boxes.size()
		boxes.append(box)
		labels.append(label)
		vertices.append_array(faces.slice(j,j+3))
		for y in range(lo.y,hi.y+1):
			for z in range(lo.z,hi.z+1):
				var key:=Vector2i(y,z)
				if not bins.has(key):bins[key]=[]
				bins[key].append(id)

static func crosses(a:Vector3,b:Vector3,c:Vector3,x:Vector3,y:Vector3,z:Vector3)->bool:
	return Geometry3D.segment_intersects_triangle(a,b,x,y,z)!=null or \
		Geometry3D.segment_intersects_triangle(b,c,x,y,z)!=null or \
		Geometry3D.segment_intersects_triangle(c,a,x,y,z)!=null

# Test edges from both meshes. Endpoints alone miss the thin guard and
# the space between folded fingers. Distances are sampled in both directions.
func inspect(p:PackedVector3Array,rig,tag:String)->Dictionary:
	var hits:=0
	var first:=""
	var gaps:=PackedFloat32Array([INF,INF,INF,INF,INF,INF])
	var ids:PackedInt32Array=rig.guard.index
	for j in range(0,ids.size(),3):
		var a:=p[ids[j]]
		var b:=p[ids[j+1]]
		var c:=p[ids[j+2]]
		var slot:=1+mini(rig.layout.digit[ids[j]],mini(rig.layout.digit[ids[j+1]],rig.layout.digit[ids[j+2]]))
		var box:=AABB(a,Vector3.ZERO).expand(b).expand(c)
		var around:=box.grow(4.)
		var lo:=Vector3i((around.position/12.).floor())
		var hi:=Vector3i((around.end/12.).floor())
		var seen:={}
		for v in range(lo.y,hi.y+1):
			for w in range(lo.z,hi.z+1):
				for k in bins.get(Vector2i(v,w),[]):
					if not boxes[k].intersects(around) or seen.has(k):continue
					seen[k]=true
					var x:=vertices[k*3]
					var y:=vertices[k*3+1]
					var z:=vertices[k*3+2]
					comparisons+=1
					if boxes[k].intersects(box):
						tests+=1
						if crosses(a,b,c,x,y,z) or crosses(x,y,z,a,b,c):
							if hits==0:first="%s region %d triangle %d (vertex %d) at %s" % [labels[k],slot,j/3,ids[j],a]
							hits+=1
							gaps[slot]=0.
					if not boxes[k].intersects(box.grow(gaps[slot] if gaps[slot]<4. else 4.)):continue
					for q:Vector3 in [a,b,c]:gaps[slot]=minf(gaps[slot],q.distance_to(Surface.closest(q,x,y,z)))
					for q:Vector3 in [x,y,z]:gaps[slot]=minf(gaps[slot],q.distance_to(Surface.closest(q,a,b,c)))
	var distances:=[]
	for g in gaps:distances.append(snappedf(g,.01) if g<=4. else "far")
	print("FIT ",tag," crossings=",hits," ",first," gaps_mm=",distances)
	return {"gaps":gaps,"hits":hits}

# Sweep checks need triangle intersections only. The static review separately
# measures proximity. AABB bins are shared across rigidly moving samples.
func intersection(p:PackedVector3Array,rig)->String:
	var ids:PackedInt32Array=rig.guard.index
	for j in range(0,ids.size(),3):
		var a:=p[ids[j]]
		var b:=p[ids[j+1]]
		var c:=p[ids[j+2]]
		var box:=AABB(a,Vector3.ZERO).expand(b).expand(c)
		var lo:=Vector3i((box.position/12.).floor())
		var hi:=Vector3i((box.end/12.).floor())
		for v in range(lo.y,hi.y+1):
			for w in range(lo.z,hi.z+1):
				for k in bins.get(Vector2i(v,w),[]):
					if not boxes[k].intersects(box):continue
					tests+=1
					var x:=vertices[k*3]
					var y:=vertices[k*3+1]
					var z:=vertices[k*3+2]
					if crosses(a,b,c,x,y,z) or crosses(x,y,z,a,b,c):
						return "%s digit %d vertex %d at %s" % [labels[k],rig.layout.digit[ids[j]],ids[j],a]
	return ""

# Measure the entire ring against actual visible faces. Clip the search
# at two 12 mm bins, beyond the largest allowed joint clearance.
func section_gap(p:PackedVector3Array,rig,d:int,u:float,parts:Array=[])->float:
	var ring:int=rig.layout.landmark(d,u)
	var gap:=24.
	for i in rig.layout.rings[d][ring]:
		var v:=p[i]
		var key:=Vector2i(floori(v.y/12.),floori(v.z/12.))
		for y in range(key.x-2,key.x+3):
			for z in range(key.y-2,key.y+3):
				for k in bins.get(Vector2i(y,z),[]):
					if not boxes[k].grow(gap).has_point(v):continue
					if not parts.is_empty() and not labels[k] in parts:continue
					var t:int=k*3
					comparisons+=1
					gap=minf(gap,v.distance_to(Surface.closest(v,vertices[t],vertices[t+1],vertices[t+2])))
	return gap

# Diagnostic only. Scan every section vertex against the actual faces,
# retaining long clearances outside the limited contact search above.
func section_report(p:PackedVector3Array,rig,d:int,rows:Array)->Array:
	var values:=[]
	for r in rows:
		var ring:PackedInt32Array=rig.layout.rings[d][r]
		var bounds:=AABB(p[ring[0]],Vector3.ZERO)
		for i in ring:bounds=bounds.expand(p[i])
		var best:=INF
		for k in boxes.size():
			if is_finite(best) and not boxes[k].grow(best).intersects(bounds):continue
			var j:=3*k
			var a:=vertices[j]
			var b:=vertices[j+1]
			var c:=vertices[j+2]
			for i in ring:
				var v:=p[i]
				if is_finite(best) and not boxes[k].grow(best).has_point(v):continue
				best=minf(best,v.distance_to(Surface.closest(v,a,b,c)))
		values.append(snappedf(best,.01))
	return values

# Independent static inspection. The broad region minimum can be on the
# trigger even when the index is far from the outside of the frame.
func resting_index(p:PackedVector3Array,rig,rifle:bool)->bool:
	var chart=rig.layout
	var chain:PackedVector3Array=chart.centers(p,0)
	var pip:int=chart.landmark(0,.409)
	var dip:int=chart.landmark(0,.704)
	var first:=chain[pip]-chain[0]
	var second:=chain[dip]-chain[pip]
	var third:=chain[-1]-chain[dip]
	var bends:=Vector2(rad_to_deg(first.angle_to(second)),rad_to_deg(second.angle_to(third)))
	if not bends.is_finite():return false
	print("INDEX centreline PIP_DIP_deg=",bends," chord_mm=",chain[0].distance_to(chain[-1]))
	var receiver:=["Housing","Well","Flank","Upper","LowerLip"] if rifle else ["Body","Foreframe"]
	var trigger:="Control" if rifle else "Trigger"
	var rows:=[chart.landmark(0,.9),chart.landmark(0,.976),chain.size()-1]
	for row in rows:
		var ring:PackedInt32Array=chart.rings[0][row]
		var centre:=chain[row]
		var box:=AABB(centre,Vector3.ZERO)
		for i in ring:box=box.expand(p[i])
		var nearest:=""
		var model:=INF
		var outside:=INF
		var frame:=""
		var guard_gap:=INF
		var control:=INF
		var underside:=INF
		var outer_x:=-INF
		for k in boxes.size():
			var part:=labels[k]
			var plate:=part in receiver
			var limit:=model
			if plate:limit=maxf(limit,outside)
			if part=="Guard":limit=maxf(limit,guard_gap)
			if part==trigger:limit=maxf(limit,control)
			if not plate and is_finite(limit) and not boxes[k].intersects(box.grow(limit)):continue
			var a:=vertices[k*3]
			var b:=vertices[k*3+1]
			var c:=vertices[k*3+2]
			if plate:
				# A missing horizontal intersection means this section
				# centre does not project onto the frame from the right.
				var wall=Geometry3D.segment_intersects_triangle(Vector3(500,centre.y,centre.z),
					Vector3(-500,centre.y,centre.z),a,b,c)
				if wall!=null:outer_x=maxf(outer_x,wall.x)
				var floor_hit=Geometry3D.segment_intersects_triangle(Vector3(0,-500,centre.z),
					Vector3(0,500,centre.z),a,b,c)
				if floor_hit!=null:underside=minf(underside,floor_hit.y)
			for i in ring:
				var q:=Surface.closest(p[i],a,b,c)
				var gap:=p[i].distance_to(q)
				if gap<model:
					model=gap
					nearest=part
				if plate and q.x>0. and gap<outside:
					outside=gap
					frame=part
				if part=="Guard":guard_gap=minf(guard_gap,gap)
				if part==trigger:control=minf(control,gap)
		if not is_finite(model+outside+guard_gap+control):return false
		print("INDEX row=",row," mm centre=",centre," nearest=",nearest," ",snappedf(model,.01),
			" frame=",frame," ",snappedf(outside,.01)," Guard=",snappedf(guard_gap,.01),
			" ",trigger,"=",snappedf(control,.01),
			" centre_above_underside=",str(snappedf(centre.y-underside,.01)) if is_finite(underside) else "none",
			" centre_outside_x=",str(snappedf(centre.x-outer_x,.01)) if outer_x>0. else "none")
	return true

# A whole-palm minimum can come from the side of the grip even with
# daylight along the entire back. Sample the centre of its rear surface
# from web to heel, independently of the fingers and removable magazine.
func primary_wrap(p:PackedVector3Array,rig,rifle:bool)->bool:
	var part:="Grip" if rifle else "BackPad"
	var levels:=[0,-12,-24,-36,-48,-60] if rifle else [-5,-15,-25,-35,-45,-55,-60]
	var clear:=true
	var top:=INF
	var bottom:=INF
	var distances:=[]
	for y in levels:
		var rear:=-INF
		for k in boxes.size():
			if labels[k]!=part:continue
			var t:=k*3
			var hit=Geometry3D.segment_intersects_triangle(Vector3(0,y,500),Vector3(0,y,-500),
				vertices[t],vertices[t+1],vertices[t+2])
			if hit!=null:rear=maxf(rear,hit.z)
		if not is_finite(rear):
			print("FIT missing rear surface ",part," y_mm=",y)
			return false
		var mark:=Vector3(0,y,rear)
		var gap:=INF
		for face in rig.guard.palm:
			for i in range(0,face.size(),3):
				var q:=Surface.closest(mark,p[face[i]],p[face[i+1]],p[face[i+2]])
				gap=minf(gap,mark.distance_to(q))
				comparisons+=1
		distances.append(snappedf(gap,.01))
		if gap>8.:clear=false
		if y>=-25:top=minf(top,gap)
		if y<=-35:bottom=minf(bottom,gap)
	print("FIT ",part," y_mm=",levels," rear_to_palm_mm=",distances)
	if top>4. or bottom>4.:clear=false
	var parts:=["Grip","PalmPad","PalmBack","GripHeel"] if rifle else ["Body","GripLeft","GripRight","BackPad","FrontPad"]
	for d in range(1,4):
		var pip:=section_gap(p,rig,d,.409,parts)
		var dip:=section_gap(p,rig,d,.704,parts)
		print("FIT primary digit=",d," PIP_DIP_mm=",[snappedf(pip,.01),snappedf(dip,.01)])
		if pip>12. or dip>6.:clear=false
	if not clear:print("FIT primary grip lacks contact")
	return clear

# Check the support wrap at the middle and distal joints independently.
# A fingertip touching a rib must not conceal a finger bowed away from it.
func support_wrap(p:PackedVector3Array,rig)->bool:
	var clear:=true
	for d in 5:
		var readings:=[]
		# Include the thumb as a separate diagnostic. Its socket and pad
		# follow the side of the guard instead of the underside ribs.
		for u in ([.064,.26,.409,.56,.704,.85] if d==4 else [.409,.704]):
			var gap:=section_gap(p,rig,d,u)
			readings.append(snappedf(gap,.01))
			if d<4 and gap>(12. if u<.5 else 6.):clear=false
		if d==4:print("FIT fore-end thumb base_to_pad_mm=",readings)
		else:print("FIT fore-end digit=",d," PIP_DIP_mm=",readings)
	return clear
