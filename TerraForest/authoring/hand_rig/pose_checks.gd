# SPDX-License-Identifier: 0BSD
extends RefCounted
const Session=preload("pose_session.gd")
const C=preload("hand_controls.gd")

const Surface=preload("grasp_surface.gd")
const Rig=preload("pose_rig.gd")
var failures:=PackedStringArray()
var tests:=0
var worst:=Vector2.ZERO

func expect(ok:bool,what:String)->void:
	tests+=1
	if not ok:failures.append(what)

func audit(pair:Session,title:String)->void:
	var left:=pair.hands[0]
	var right:=pair.hands[1]
	var mirror:=0.
	for i in left.displayed.size():
		mirror=maxf(mirror,left.displayed[i].distance_to(right.displayed[i]*Vector3(-1,1,1)))
	expect(mirror<.00001,title+" mirror")
	for rig in pair.hands:
		var mesh:=rig.skin.mesh
		var arrays:=mesh.surface_get_arrays(0)
		var src:=rig.original
		expect(rig.get_bone_count()==20,title+" skeleton")
		expect(mesh.surface_get_material(0)==rig.source.surface_get_material(0),title+" material")
		for i in [Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
			expect(arrays[i]==src[i],title+" surface "+str(i))
		var p:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var drawn:=rig.guard.passive(p) if mesh==rig.source else p
		if rig==right:
			print("RIG web mm ",title," ",rig.guard.stretch(p))
		expect(rig.layout.sealed(arrays),title+" seams")
		expect(rig.skin.material_override==(null if mesh==rig.source else rig.frozen),title+" idle flex")
		expect(rig.frozen.get_shader_parameter("cloth_or_skin")==mesh.surface_get_material(0).get_shader_parameter("cloth_or_skin"),title+" texture")
		expect(rig.guard.self_contact(drawn)=="",title+" displayed skin")
		if pair.bar:expect(rig.guard.bar_contact(drawn)=="",title+" displayed handle")
		for d in 5:
			var error:Vector2=(rig.layout.profile(p,d)-rig.guard.dimensions[d]).abs()
			worst=worst.max(error)
			expect(error.x<.30 and error.y<.30,title+" digit "+str(d))

func unchanged(pair:Session,trial:Array,name:String)->void:
	var before:=pair.serialize()
	var meshes:=[pair.hands[0].skin.mesh,pair.hands[1].skin.mesh]
	var history:=pair.history.size()
	var bone:=pair.hands[1].get_bone_pose_rotation(2)
	expect(not pair.apply_pair([C.REST,trial],pair.bar),name+" accepted")
	expect(pair.serialize()==before and pair.history.size()==history and not pair.reason.is_empty(),name+" state")
	expect(pair.hands[0].skin.mesh==meshes[0] and pair.hands[1].skin.mesh==meshes[1] and
			pair.hands[1].get_bone_pose_rotation(2)==bone,name+" mesh or joint")

# Measure thumb-to-index proximity in both directions. Use just triangles
# of the target digit, with a bounding-box rejection before the point test.
func brace_gap(rig:Rig)->float:
	var guard:=rig.guard
	var p:=guard.MM*rig.displayed
	var gap:=INF
	for i in guard.patches.size():
		var d:=guard.owner[i]
		if d!=0 and d!=4:continue
		var faces:=guard.patches[i]
		var box:=guard.bounds(p,faces)
		for ring in rig.layout.rings[4-d]:
			for id in ring:
				var v:=p[id]
				if not box.grow(minf(gap,3.)).has_point(v):continue
				for j in range(0,faces.size(),3):
					var q:=Surface.closest(v,p[faces[j]],p[faces[j+1]],p[faces[j+2]])
					gap=minf(gap,v.distance_to(q))
	return gap

func references(pair:Session)->void:
	for side in 2:
		var right:=side==1
		var ready:=pair.reader.grip_reference("FP_Ready",0,right)
		var slide:=pair.references[side]
		expect(ready.pose=="Relaxed" and slide.pose=="Slide","captured poses")
		expect(slide.wrist.is_finite() and slide.mount.is_finite() and slide.joint_turn.is_finite() and slide.joint_end.is_finite(),"capture")
		expect(slide.mesh.get_blend_shape_count()==1 and slide.mesh.get_blend_shape_name(0)=="Feed","slide")
		for shaft in [false,true]:
			var rig:=pair.closed[side] if shaft else pair.opened[side]
			var model:Mesh=slide.mesh if shaft else ready.mesh
			var reference:=model.surface_get_arrays(0)
			var original:=rig.original
			for i in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
				expect(original[i]==reference[i],"GLB reference "+str(i))
			for uniform in ["palm","cloth_or_skin","free_fingers"]:
				expect(rig.source.surface_get_material(0).get_shader_parameter(uniform)==model.surface_get_material(0).get_shader_parameter(uniform),"GLB "+uniform)
			expect(rig.layout.sealed(original),"bind seam")
			expect(rig.layout.digit.size()==(2170 if shaft else 3087),"GLB vertex count")
			expect(rig.layout.seams.size()==(44 if shaft else 161),"GLB seams")
			var neutral:=rig.build(rig.rest_angles)
			expect(neutral.arrays[Mesh.ARRAY_VERTEX]==reference[Mesh.ARRAY_VERTEX],"rest vertices")
			if shaft:
				expect(rig.layout.sealed(model.surface_get_blend_shape_arrays(0)[0]),"feed seams")
				expect(rig.guard.inherited.is_empty(),"closed chart intersections")
			print("RIG ",side," ",model.get_surface_count()," surfaces, ",rig.layout.digit.size()," vertices, ",rig.layout.seams.size()," seams, inherited ",rig.guard.inherited.size())

func check(pair:Session)->bool:
	references(pair)
	for rig in pair.hands:
		expect(rig.skin.mesh==rig.source,"original object")
		expect(rig.get_bone_global_rest(2).origin.is_equal_approx(rig.chains[0][0]),"bind pivot")

	for name in C.PRESETS:
		expect(pair.edit(1,C.preset(name),true),name+" "+pair.reason)
		audit(pair,name)
	for i in 24:
		for value in [C.limits(i).x-1.,C.limits(i).y+1.,NAN,INF]:
			var bad:=C.REST.duplicate()
			bad[i]=value
			unchanged(pair,bad,C.label(i))
	for change in [{5:1,6:61},{4:88,7:17},{4:12,8:14,7:-14,11:14}]:
		var a:=C.REST.duplicate()
		for key in change:a[key]=change[key]
		unchanged(pair,a,"coupling or contact")
		print("RIG rejected ",pair.reason)
	var over:=C.preset("Curl")
	for d in 4:C.curl(over,d,1.)
	unchanged(pair,over,"palm")
	print("RIG rejected ",pair.reason)
	var twist:=C.preset("Curl")
	twist[20]=56
	twist[21]=50
	unchanged(pair,twist,"web")
	print("RIG web limit ",pair.reason)
	var hand:=pair.hands[1]
	var fixed:=pair.hands[0].skin.mesh
	var wrist:=C.preset("Relaxed")
	wrist[0]=14
	wrist[1]=-5
	wrist[2]=9
	expect(pair.edit(1,wrist,false),"wrist "+pair.reason)
	expect(pair.hands[0].skin.mesh==fixed,"independent hands")
	expect(pair.undo() and pair.state()[1]==C.preset("Point"),"undo")
	var offset:=hand.position
	hand.position.x=-.088
	unchanged(pair,C.preset("Relaxed"),"opposite hand")
	expect(pair.reason=="Hands intersect","interhand check")
	hand.position=offset
	var t:=Time.get_ticks_usec()
	var memory:=OS.get_static_memory_usage()
	expect(pair.grasp(),"handle "+pair.reason)
	print("RIG grasp evaluations ",pair.evaluations," us ",Time.get_ticks_usec()-t," retained bytes ",OS.get_static_memory_usage()-memory,
		" static peak ",OS.get_static_memory_peak_usage())
	audit(pair,"grasp")
	for rig in pair.hands:
		var g:=rig.guard.gaps(rig.displayed)
		var brace:=brace_gap(rig)
		print("RIG palm and fingers mm ",g.slice(0,5)," thumb against index mm ",brace)
		for d in 5:expect(g[d]>=0. and g[d]<.10,"bar contact "+str(d))
		expect(brace<.30,"thumb brace")
	var saved:=pair.serialize()
	hand=pair.hands[1]
	var inside:=hand.controls.duplicate()
	inside[4]=C.SHAFT[4]
	var before:=pair.state()
	expect(not pair.edit(1,inside,false) and pair.reason=="Handle contact" and before==pair.state(),"handle rollback")
	expect(pair.apply_pair([C.REST,C.REST],false),"reset")
	expect(pair.hands==pair.opened and pair.hands[1].skin.mesh==pair.opened[1].source,"reset exact")
	expect(not pair.restore('{"format":"survivor-pair-1","bar":false,"degrees":[[],[]]}'),"invalid file")
	expect(not pair.restore(saved.replace("survivor-fitted-pair-2","survivor-pair-1")),"old chart import")
	expect(pair.restore(saved) and pair.bar,"pose round trip "+pair.reason)
	for side in 2:
		for i in 24:expect(absf(pair.hands[side].controls[i]-before[side][i])<.000001,"degree round trip "+str(i))
	print("RIG tests ",tests," worst length/pad mm ",worst," failures ",failures)
	return failures.is_empty()
