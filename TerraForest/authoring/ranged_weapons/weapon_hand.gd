# SPDX-License-Identifier: 0BSD
# Pose calibrations CC0-1.0. Only the weapon study uses this subclass.
extends "res://authoring/hand_rig/pose_rig.gd"

var fore_end:=false
var voran_primary:=false
var measured_primary:=false
var native_static:=false
var pickup_blend:=0.
var thumb_roll:=0.
var saddle_degrees:=31.
var wrist_degrees:=Vector3.ZERO
# Cumulative axial twist by fitted thumb section. Give short, tightly
# folded links less travel so the nail can face out without pulling
# neighbouring sections apart. Both ends are fixed in the GLB chart.
const CUP_ROLL:=[0.,.10,.23,.28,.30,.35,.44,.49,.56,.63,.71,.81,.89,.95,1.,1.]
const Contact=preload("res://authoring/hand_rig/finger_clearance.gd")
const Thumb=preload("res://authoring/survivor_controls/thumb_fit.gd")
var cup_hinges:Array[Vector4]=[]
var rigid_thumb:Script
# Reversible static articulation trial. Apply axial motion about the
# fitted first metacarpal before the measured hinge rotations. Section
# and link midpoint frames use the same curve. The distal pad is rigid.
var proximal_turn:=0.
var saddle_swing:=Vector2.ZERO
const PROXIMAL:=[0.,.13,.31,.43,.50,.61,.77,.91,.96,1.,1.,1.,1.,1.,1.,1.]
# These landmarks belong to the approved open chart only. Validate each
# face when binding since the left chart reverses the entire index buffer.
const NAIL_POINTS:=[1815,1816,1817,1831,1832,1833,1848,1849]
const NAIL_FACES:=[3630,3631,3632,3633,3664,3665]
const NAIL_LOCAL:=[[0,1,3],[1,4,3],[1,2,4],[2,5,4],[4,5,6],[5,7,6]]
var shaft_socket_y:=INF
var opposition
var palm_trial
var socket_faces:Array[PackedInt32Array]=[]
var socket_pairs:Array[Vector2i]=[]
var palm_faces:Array[PackedInt32Array]=[]

func bind_survivor(h:Dictionary,mesh:Mesh,left:bool,shaft:bool)->bool:
	if not super.bind_survivor(h,mesh,left,shaft):return false
	if layout.shaft:
		# The closed chart attaches the thumb much closer to the wrist.
		# Read both ends of each attachment edge from this GLB bind.
		shaft_socket_y=INF
		for i in range(0,guard.web_edges.size(),2):
			var palm:=guard.web_edges[i]
			var digit:=guard.web_edges[i+1]
			if layout.digit[digit]!=4:continue
			shaft_socket_y=minf(shaft_socket_y,minf(guard.bind[palm].y,guard.bind[digit].y))
		if not is_finite(shaft_socket_y):return false
	if fore_end or voran_primary or measured_primary or rigid_thumb!=null:
		cup_hinges=Thumb.hinges(layout,original[Mesh.ARRAY_VERTEX])
		if cup_hinges.size()!=2:return false
	if rigid_thumb!=null:
		if shaft or thumb_roll!=0. or pickup_blend!=0. or layout.rings[4].size()!=16:return false
		if not is_finite(proximal_turn) or absf(proximal_turn)>45.:return false
		var faces:PackedInt32Array=original[Mesh.ARRAY_INDEX]
		for f in NAIL_FACES.size():
			for j in 3:
				var k:int=NAIL_FACES[f]*3+j
				if k>=faces.size() or faces[-1-k if left else k]!=NAIL_POINTS[NAIL_LOCAL[f][j]]:return false
		for i in NAIL_POINTS:
			if layout.digit[i]!=4 or layout.row[i]<9:return false
	return true

func rotations(a:Array)->Array[Basis]:
	var out:=super.rotations(a)
	if fore_end or voran_primary or measured_primary or rigid_thumb!=null:
		# Apply only the difference from the mirrored Cup's measured
		# rest bend. Retain the handoff's existing axial alignment.
		for i in 2:
			var hinge:=cup_hinges[i]
			var axis:=Vector3(hinge.x,hinge.y,hinge.z)
			if fore_end:axis=axis.slerp(Vector3.RIGHT,pickup_blend)
			out[18+i]=Basis(axis,deg_to_rad(a[22+i])-hinge.w)
	return out

# Pose.build calls this for both a section and the midpoint of the
# preceding chord. The original weights continue to drive all fingers.
func frame(r:Array[Basis],base:int,k:float)->Basis:
	if rigid_thumb!=null and base==17:
		var turn:Basis=rigid_thumb.call("frame",r,k)
		if proximal_turn==0.:return turn
		var lo:=floori(k)
		var hi:=ceili(k)
		var root:=Basis.IDENTITY.slerp(r[17],lerpf(WEIGHTS[0][lo],WEIGHTS[0][hi],k-lo))
		var axis:Vector3=root*(chains[4][3]-chains[4][0]).normalized()
		return Basis(axis.normalized(),deg_to_rad(handed*proximal_turn*lerpf(PROXIMAL[lo],PROXIMAL[hi],k-lo)))*turn
	return super.frame(r,base,k)

# Compare the final thumb with the original GLB in the same local space.
# Ring 9 is the shared start of the rigid distal pad. Every link before
# that may turn but must retain its own length.
func rigid_check(key:String,pose:Dictionary,points:PackedVector3Array)->bool:
	var before:PackedVector3Array=chains[4]
	var after:=layout.centers(points,4)
	var src:PackedVector3Array=original[Mesh.ARRAY_VERTEX]
	var normal:PackedVector3Array=original[Mesh.ARRAY_NORMAL]
	var turned:PackedVector3Array=pose.arrays[Mesh.ARRAY_NORMAL]
	var r:Array=pose.basis
	var axial:=Basis((before[3]-before[0]).normalized(),deg_to_rad(handed*proximal_turn))
	var distal:Basis=saddle(NAIL_POINTS[0]).basis*r[0]*r[17]*axial*r[18]*r[19]
	if opposition!=null:distal=opposition.thumb.basis*distal
	if palm_trial!=null:distal=palm_trial.thumb.basis*distal
	var peak_mm:=0.
	var link_mm:=0.
	var normal_error:=0.
	var count:=0
	var nail_mm:=PackedFloat32Array()
	for k in range(1,16):
		var delta:=absf(before[k].distance_to(before[k-1])-after[k].distance_to(after[k-1]))
		link_mm=maxf(link_mm,1000.*delta)
		if k<9:continue
		for i in layout.rings[4][k]:
			var expected:=after[9]+distal*(src[i]-before[9])
			var offset:=1000.*expected.distance_to(points[i])
			var angular:=turned[i].distance_to(distal*normal[i])
			if not is_finite(offset) or not is_finite(angular):return false
			peak_mm=maxf(peak_mm,offset)
			normal_error=maxf(normal_error,angular)
			count+=1
			if i in NAIL_POINTS:nail_mm.append(offset)
	var ok:=count==97 and nail_mm.size()==8 and peak_mm<.001 and link_mm<.001 and normal_error<.00001
	print("FIT rigid ",key," nail_mm=",nail_mm," distal97_mm=",peak_mm," link15_mm=",link_mm,
		" normal_error=",normal_error," pass=",ok)
	return ok

# The fore-end grip opposes the first metacarpal before the two thumb
# hinges flex. The virtual pivot across the palm lets the thumb pad travel
# with the first metacarpal. The socket supplies the blend centre.
# Distances are in the unposed hand so the weights never jump in motion.
func saddle(index:int)->Transform3D:
	if not fore_end or pickup_blend>=1.:return Transform3D.IDENTITY
	var anchor:=Vector3(.009*handed,.032,-.013)
	var influence:=1.
	if layout.digit[index]<0:
		var bind:Vector3=original[Mesh.ARRAY_VERTEX][index]
		influence=1.-smoothstep(.025,.070,bind.distance_to(chains[4][0]))
	var rotation:=spread(-saddle_degrees*(1.-pickup_blend)*influence)
	# Swing the entire first metacarpal and its existing palm attachment
	# about the same pivot. The trial never moves an isolated nail or pad.
	if saddle_swing!=Vector2.ZERO:
		rotation=flex(saddle_swing.x*influence)*yaw(-saddle_swing.y*influence)*rotation
	return Transform3D(rotation,anchor-rotation*anchor)

# The static trial only runs on a fresh, wrist-neutral local pose.
# Resolve it on demand so the earlier profiles require no trial script.
func apply_opposition(pose:Dictionary,angles:Vector3)->String:
	if opposition!=null:return "Palm trial already applied"
	if not angles.is_finite():return "Non-finite palm trial"
	var helper:Script=load("res://authoring/survivor_controls/palm_opposition.gd")
	if helper==null or not helper.can_instantiate():return "No shared palm trial"
	var trial=helper.new()
	if not trial.bind(layout,original,handed<0.):return "Palm trial bind failed "+str(trial.reason)
	var before:Array=pose.arrays
	if "--grip_check" in OS.get_cmdline_user_args():
		var identity:Array=trial.apply(before.duplicate(true),Vector3.ZERO)
		if identity.is_empty() or var_to_bytes(identity)!=var_to_bytes(before):
			return "Zero palm trial changed the input "+str(trial.reason)
		print("FIT zero opposition identity=true")
	var after:Array=trial.apply(before,angles)
	if after.is_empty():return "Palm trial failed "+str(trial.reason)+" "+str(trial.metrics)
	if after.size()!=before.size():return "Palm trial changed the mesh format"
	if angles==Vector3.ZERO:
		if after!=before:return "Non-identity zero palm trial"
		print("FIT opposition_deg=",angles," identity=true")
		return ""
	for slot in before.size():
		if slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:continue
		if before[slot]!=after[slot]:return "Palm trial changed a protected mesh channel"
	var points:PackedVector3Array=after[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=after[Mesh.ARRAY_NORMAL]
	if points.size()!=guard.bind.size() or normals.size()!=points.size():return "Palm trial changed the chart"
	for i in points.size():
		if not points[i].is_finite() or not normals[i].is_finite():return "Non-finite palm result"
	var marks:PackedVector3Array=pose.marks.duplicate()
	for d in 5:
		var joint:Transform3D=trial.thumb if d==4 else trial.fingers
		var chain:=layout.centers(points,d)
		var k:=1+d*4
		for row in [0,layout.landmark(d,.409),layout.landmark(d,.704),chain.size()-1]:
			marks[k]=joint*marks[k]
			if marks[k].distance_to(chain[row])>.000001:return "Palm trial landmark drift"
			k+=1
	if layout.shaft:
		shaft_socket_y=trial.metrics.socket_min_y_mm*.001
		if not is_finite(shaft_socket_y):return "Invalid trial thumb socket"
	pose.arrays=after
	pose.screen=points
	pose.marks=marks
	pose.neutral=false
	opposition=trial
	return ""

func expected_palm(i:int)->Vector3:
	# Reconstruct the accepted workbench cup from the bind point before
	# measuring drift. Wrist controls must remain zero in this profile.
	var p:Vector3=original[Mesh.ARRAY_VERTEX][i]
	var bend:=cup(controls[3]*smoothstep(.028,.090,p.y),p.x*handed)
	var q:=saddle(i)*(CUP_PIVOT+bend*(p-CUP_PIVOT))
	if opposition!=null:q=opposition.frame(i)*q
	if palm_trial!=null:q=palm_trial.expected(i,q)
	return q

func shape_wrist(arm:Vector3)->Vector3:
	# Invert the workbench wrist frame before the axial forearm roll.
	# The raw arm target is in prop space and can exceed wrist limits
	# even with neutral authoring channels. Project it in the palm frame.
	var flexion:=ControlSet.limits(0)
	var lateral:=ControlSet.limits(1)
	var pitch:=clampf(rad_to_deg(-atan2(arm.z,-arm.y)),flexion.x,flexion.y)
	var deviation:=clampf(-handed*rad_to_deg(asin(clampf(arm.x,-1.,1.))),lateral.x,lateral.y)
	return (spread(deviation)*flex(pitch)).inverse()*Vector3.DOWN

# Pronation is applied about the posed thumb centreline. Carry every
# cross-section with its original normals, UVs and nail. Neither the web
# attachment nor the link centres move. Fade the roll for the magazine.
func build(a:Array)->Dictionary:
	var pose:=super.build(a)
	if native_static and pose.neutral:
		# A named, posed GLB has no passive Relaxed animation. Keep this
		# exact surface and its own material with the idle trail disabled.
		pose.screen=pose.arrays[Mesh.ARRAY_VERTEX]
		pose.neutral=false
		if thumb_roll==0. and (not fore_end or saddle_degrees==0.):return pose
	if pose.neutral:return pose
	var p:PackedVector3Array=pose.arrays[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=pose.arrays[Mesh.ARRAY_NORMAL]
	if fore_end:
		for i in layout.palm:
			var joint:=saddle(i)
			p[i]=joint*p[i]
			n[i]=joint.basis*n[i]
		var thumb:=saddle(layout.rings[4][0][0])
		var marks:PackedVector3Array=pose.marks
		# The final four workbench landmarks belong to the thumb.
		for i in range(marks.size()-4,marks.size()):
			marks[i]=thumb*marks[i]
		pose.marks=marks
		for ring in layout.rings[4]:
			for i in ring:
				p[i]=thumb*p[i]
				n[i]=thumb.basis*n[i]
	var chain:=layout.centers(p,4)
	for k in range(1,chain.size()-1):
		# The GLB sections are oblique, especially through the web.
		# Rotate in each section's plane to keep neighbouring loops apart.
		var ring:PackedInt32Array=layout.rings[4][k]
		var area:=Vector3.ZERO
		for j in ring.size():
			area+=(p[ring[j]]-chain[k]).cross(p[ring[(j+1)%ring.size()]]-chain[k])
		if area.dot(chain[k+1]-chain[k-1])<0.:area=-area
		var axis:=area.normalized()
		var rot:=Basis(axis,deg_to_rad(thumb_roll)*CUP_ROLL[k])
		for i in layout.rings[4][k]:
			p[i]=chain[k]+rot*(p[i]-chain[k])
			n[i]=rot*n[i]
	for i in layout.seams:
		p[i]=p[layout.seams[i]]
		n[i]=n[layout.seams[i]]
	pose.screen=p
	return pose

# The workbench excludes the first strip against its own attachment.
# Compare disjoint faces there as well, welding the atlas copies first.
# Preserve only exact face pairs already intersecting in the GLB bind.
func socket_overlap(p:PackedVector3Array,a:PackedInt32Array,b:PackedInt32Array)->bool:
	return Contact.crosses(p,a,b) or Contact.crosses(p,b,a)

func index_socket()->void:
	var original_mm:=Guard.MM*guard.bind
	var ids:=guard.index
	for i in range(0,ids.size(),3):
		var tri:=ids.slice(i,i+3)
		var root:=false
		var palm:=false
		for k in 3:
			tri[k]=layout.seams.get(tri[k],tri[k])
			if layout.digit[tri[k]]==4 and layout.row[tri[k]]==0:root=true
			if layout.digit[tri[k]]<0:palm=true
		if not root:
			if palm:palm_faces.append(tri)
			continue
		for j in socket_faces.size():
			var other:=socket_faces[j]
			if tri[0] in other or tri[1] in other or tri[2] in other:continue
			if not socket_overlap(original_mm,tri,other):
				socket_pairs.append(Vector2i(socket_faces.size(),j))
		socket_faces.append(tri)

func wrist_check(p:PackedVector3Array)->String:
	if guard.stretch(p)>Guard.WEB_ALLOWANCE:return "Web stretched too far after wrist bend"
	if socket_faces.is_empty():index_socket()
	if socket_pairs.is_empty():return "Missing thumb attachment"
	var mm:=Guard.MM*p
	for pair in socket_pairs:
		var a:=socket_faces[pair.x]
		var b:=socket_faces[pair.y]
		if socket_overlap(mm,a,b):return "Thumb attachment %s x %s" % [a,b]
	# A folded first strip can also enter the palm outside its own web.
	# Cull in the moving frame to keep the check valid through pickup.
	var boxes:Array[AABB]=[]
	var span:=AABB(mm[socket_faces[0][0]],Vector3.ZERO)
	for tri in socket_faces:
		var box:=Guard.bounds(mm,tri)
		span=span.merge(box)
		boxes.append(box)
	var original_mm:=Guard.MM*guard.bind
	for face in palm_faces:
		var region:=Guard.bounds(mm,face)
		if not region.intersects(span):continue
		for i in boxes.size():
			if not region.intersects(boxes[i]):continue
			var tri:=socket_faces[i]
			if tri[0] in face or tri[1] in face or tri[2] in face:continue
			if socket_overlap(mm,tri,face) and not socket_overlap(original_mm,tri,face):
				return "Thumb base into palm %s x %s" % [tri,face]
	return guard.self_contact(p)

# Transport the existing cross-sections along an arc instead of swinging
# every vertex about one point. Arc length along the centre stays constant.
# The same mesh feeds rendering and the intersection checks.
func wrist_arc(candidate:Dictionary,direction:Vector3,roll:=0.)->PackedVector3Array:
	var start:=.020 if roll else .028
	var finish:=-.056 if roll else -.076
	if layout.shaft:
		# Keep the entire socket outside the bend. Translate the existing
		# arc along the bind wrist, preserving its span and signed angles.
		var span_m:=start-finish
		start=minf(start,floorf(shaft_socket_y*1000.)*.001)
		finish=start-span_m
		print("FIT shaft_socket_y_mm=",shaft_socket_y*1000.," arc_mm=",Vector2(start,finish)*1000.)
	var span:=ControlSet.limits(2)
	roll=clampf(roll,span.x,span.y)
	var arm:=shape_wrist((basis.inverse()*direction).normalized())
	# Read back the bend from the final direction, after mirroring and
	# limiting. The third channel rotates a cross-section about that axis.
	wrist_degrees=Vector3(rad_to_deg(-atan2(arm.z,-arm.y)),
		-handed*rad_to_deg(asin(clampf(arm.x,-1.,1.))),roll)
	var angle:=Vector3.DOWN.angle_to(arm)
	var straight:=angle<.0001
	if straight and is_zero_approx(roll):return displayed
	var axis:=Vector3.RIGHT if straight else Vector3.DOWN.cross(arm).normalized()
	var normal:=axis.cross(Vector3.DOWN)
	var radius:=0. if straight else (start-finish)/angle
	var view:Array=candidate.arrays.duplicate(true)
	var points:PackedVector3Array=view[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=view[Mesh.ARRAY_NORMAL]
	for i in layout.palm:
		var v:=points[i]
		if v.y>=start:continue
		var theta:=0. if straight else minf((start-v.y)/radius,angle)
		var rot:=Basis(axis,theta)*Basis(Vector3.DOWN,deg_to_rad(roll)*smoothstep(finish,start,start+finish-v.y))
		var centre:=Vector3.UP*v.y
		if not straight:
			centre=Vector3.UP*(start-radius*sin(theta))+normal*radius*(1.-cos(theta))
			centre+=arm*maxf(0.,finish-v.y)
		points[i]=centre+rot*Vector3(v.x,0.,v.z)
		normals[i]=rot*normals[i]
	for i in layout.seams:
		points[i]=points[layout.seams[i]]
		normals[i]=normals[layout.seams[i]]
	var bent:=ArrayMesh.new()
	bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,view)
	bent.surface_set_material(0,source.surface_get_material(0))
	skin.mesh=bent
	return points
