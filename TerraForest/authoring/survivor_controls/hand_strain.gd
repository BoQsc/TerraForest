# SPDX-License-Identifier: 0BSD
# Read-only diagnostic for static poses. Always start at the actual GLB
# input to this hand. Incremental tests can miss a pinch in an earlier step.
extends RefCounted

const Layout=preload("../hand_rig/fitted_layout.gd")
const Trial=preload("palm_opposition.gd")

static func _region()->Dictionary:
	return {"faces":0,"edge_min":INF,"edge_max":0.,"area_min":INF,"area_max":0.,
		"shortest":Vector2i(-1,-1),"longest":Vector2i(-1,-1),
		"compressed":Vector3i(-1,-1,-1),"expanded":Vector3i(-1,-1,-1)}

# Relative rotation of a marked spoke after parallel transport between
# adjacent thumb sections. This removes the turn of the section normal.
# The terminal point has no area and cannot provide an axial angle.
static func _turns(layout:Layout,p:PackedVector3Array)->PackedFloat32Array:
	var centres:=layout.centers(p,4)
	var angles:=PackedFloat32Array()
	var previous:=Vector3.ZERO
	var spoke:=Vector3.ZERO
	for i in range(centres.size()-1):
		var r:PackedInt32Array=layout.rings[4][i]
		var normal:=Vector3.ZERO
		for j in r.size():
			normal+=(p[r[j]]-centres[i]).cross(p[r[(j+1)%r.size()]]-centres[i])
		if normal.dot(centres[i+1]-centres[i])<0:normal=-normal
		normal=normal.normalized()
		if not normal.is_normalized():return PackedFloat32Array()
		var marker:=(p[r[0]]-centres[i]).slide(normal).normalized()
		if not marker.is_normalized():return PackedFloat32Array()
		if i:
			if previous.dot(normal)<=-.9999:return PackedFloat32Array()
			var transported:=Quaternion(previous,normal)*spoke
			angles.append(transported.signed_angle_to(marker,normal))
		previous=normal
		spoke=marker
	return angles

static func measure(layout:Layout,original:Array,q:PackedVector3Array)->Dictionary:
	if not layout or original.size()!=Mesh.ARRAY_MAX:return {}
	var p:PackedVector3Array=original[Mesh.ARRAY_VERTEX]
	var index:PackedInt32Array=original[Mesh.ARRAY_INDEX]
	if p.size()!=q.size() or p.size()!=layout.digit.size() or index.size()%3:return {}
	for i in q.size():
		if not q[i].is_finite() or not p[i].is_finite():return {}
	for i in layout.seams:
		if q[i]!=q[layout.seams[i]]:return {}
	var groups:={"palm":_region(),"socket":_region(),"thumb":_region(),
		"knuckles":_region(),"fingers":_region()}
	for k in range(0,index.size(),3):
		var f:=Vector3i.ZERO
		var lo:=5
		var hi:=-1
		for j in 3:
			var id:=index[k+j]
			if id<0 or id>=q.size():return {}
			f[j]=layout.seams.get(id,id)
			lo=mini(lo,layout.digit[f[j]])
			hi=maxi(hi,layout.digit[f[j]])
		var key:="palm"
		if hi==4:key="socket" if lo<0 else "thumb"
		elif hi>=0:key="knuckles" if lo<0 else "fingers"
		var s:Dictionary=groups[key]
		var before:=(p[f.y]-p[f.x]).cross(p[f.z]-p[f.x]).length()
		var after:=(q[f.y]-q[f.x]).cross(q[f.z]-q[f.x]).length()
		if before<1.0e-12 or not is_finite(after):return {}
		var area:=after/before
		s.faces+=1
		if area<s.area_min:
			s.area_min=area
			s.compressed=f
		if area>s.area_max:
			s.area_max=area
			s.expanded=f
		for j in 3:
			var a:=f[j]
			var b:=f[(j+1)%3]
			var ratio:=q[a].distance_to(q[b])/p[a].distance_to(p[b])
			if ratio<s.edge_min:
				s.edge_min=ratio
				s.shortest=Vector2i(a,b)
			if ratio>s.edge_max:
				s.edge_max=ratio
				s.longest=Vector2i(a,b)
	var bind_turns:=_turns(layout,p)
	var posed_turns:=_turns(layout,q)
	if bind_turns.is_empty() or bind_turns.size()!=posed_turns.size():return {}
	var net:=0.
	var peak:=0.
	for i in bind_turns.size():
		var change:=rad_to_deg(wrapf(posed_turns[i]-bind_turns[i],-PI,PI))
		net+=change
		peak=maxf(peak,absf(change))
	# Existing trial strain limits are review flags on the whole pose.
	# They are not medical joint ranges or a reason to deform a digit.
	var review:=PackedStringArray()
	for key in groups:
		var s:Dictionary=groups[key]
		if s.faces==0:return {}
		if s.edge_min<Trial.EDGE_MIN or s.edge_max>Trial.EDGE_MAX or s.area_min<Trial.AREA_MIN:
			review.append(key)
	return {"regions":groups,"thumb_turn_deg":net,"thumb_peak_step_deg":peak,"review":review}
