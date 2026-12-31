# SPDX-License-Identifier: 0BSD
# Local 05B grip check. All poses come from the normal yard belt and rig.
extends RefCounted

const Fit=preload("res://addons/addon_character_calibration/anatomy/index_fit.gd")
const Rest=preload("res://addons/addon_character_calibration/anatomy/hand_rest.gd")
const TILE:=Vector2i(516,344)
const SLOT:=[4,3,1,2,5,6,7,0]
var test:SceneTree
var lab:Node
var c:Node
var eye:Camera3D
var side:Camera3D
var right:MeshInstance3D
var item:MeshInstance3D
var cost:RefCounted
var clock:=false

# Verify the actual rendered mesh against the two independent originals.
# The hand rig cannot certify its own output simply by returning a pose ID.
var _seen:={}
var _worst_delta:=0.
var _labels:={}
const Standard=preload("res://addons/addon_character_calibration/anatomy/hand_standard.gd")

# A posed grip can preserve every radius of a damaged rest pose. Check the
# narrow dimension of the pad against the unbent survivor as well. Project
# across the finger so a sheared ring cannot pass by growing lengthwise.
func _pad_width(v:PackedVector3Array,start:int)->float:
	var axis:=Vector3.ZERO
	for j in Fit.ROOT:
		axis+=v[start+Fit.ROOT+j]-v[start-Fit.ROOT+j]
	axis=axis.normalized()
	var width:=INF
	for j in Fit.ROOT/2:
		var chord:=v[start+j]-v[start+j+Fit.ROOT/2]
		width=minf(width,chord.slide(axis).length())
	return width*1000.

func check_outer_hand()->void:
	var source:PackedVector3Array=c.body.open_right_hand().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var empty:PackedVector3Array=c.study_hands.current.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var at:=source.size()-2*Rest.DIGIT+11*Fit.ROOT
	var neutral:=_pad_width(source,at)
	var opened:=_pad_width(empty,at-Fit.FREE)
	# Outermost points at the wrist, palm pad and little knuckle. Expanding
	# the entire wrist or scaling the mesh is not a palm correction.
	var width:=(empty[695].x-empty[538].x)*1000.
	var relief:=(empty[695].x-empty[849].x)*1000.
	print("OUTER_HAND mm neutral=",neutral," 05B=",opened," flare=",width," relief=",relief)
	test.check(neutral>11. and absf(opened-neutral)<.3,"retain little pad across 05B curl")
	test.check(width>13. and width<18. and relief>2. and relief<6.,"round outer palm into the little knuckle")
	test.check(empty[498]==source[498] and empty[849]==source[849],"preserve wrist and web")

func check_book_support(id:int,pts:PackedVector3Array,end:int,shell:Array[Plane])->void:
	# Local +Y is the front cover and -Z is the bottom edge. A finger
	# touching only the back cover used to pass the six contact tests.
	var tip:=pts[end-Rest.DIGIT-1]
	var under:=shell[5].distance_to(tip*1000.)
	var front:=shell[2].distance_to(tip*1000.)
	var local:=item.transform.affine_inverse()
	var eye_local:=local*right.to_local(eye.global_position)
	var clear:=item.mesh.get_aabb().intersects_segment(eye_local,local*tip)==null
	print("BOOK_SUPPORT ",id," mm below=",under," forward=",front," uncovered=",clear)
	test.check(under>3. and under<13. and front>2. and clear,"little finger visible below cover "+str(id))
	var index_tip:=end+Fit.ROOT+1+Fit.STRIDE*(Fit.PROFILE.size()-1)
	for digit in 3:
		var p:=pts[index_tip if digit==0 else end-(4-digit)*Rest.DIGIT-1]
		test.check(shell[3].distance_to(p*1000.)>0. and shell[5].distance_to(p*1000.)<0.,"back cover support %d digit %d"%[id,digit])

func check_standard(id:int)->void:
	var opened:Mesh=c.study_hands.current
	var fitted:Mesh=c.study_hands.hatchet.grip_mesh(opened,null)
	var hand:Mesh=right.mesh
	var rig=c.study_hands.right_hand()
	var pose:int=c.action_presenter().supplies.carry.form
	_labels[id]=pose
	test.check(rig.posed(Standard.Form.EMPTY)==opened and rig.posed(Standard.Form.AXE)==fitted,"exact 05B and axe references")
	test.check(item.mesh==c._held_source,"stock mesh "+str(id))
	test.check(hand==rig.posed(pose,id),"cached pose "+str(id))
	if id in [230,205,210]:
		test.check(hand==fitted,"identical axe grip "+str(id))
		return
	var cache_key:int=pose|(rig.contact_id(id,pose)<<8)
	if _seen.has(cache_key):
		test.check(hand==_seen[cache_key],"reuse pose "+str(id))
		return
	_seen[cache_key]=hand
	var mat:=hand.surface_get_material(0) as ShaderMaterial
	test.check(mat==fitted.surface_get_material(0) and mat.get_shader_parameter("palm")!=null,"axe palm material "+str(id))
	var rest:=opened.surface_get_arrays(0)
	var a:=hand.surface_get_arrays(0)
	test.check(a[Mesh.ARRAY_INDEX]==rest[Mesh.ARRAY_INDEX] and a[Mesh.ARRAY_TEX_UV]==rest[Mesh.ARRAY_TEX_UV],"05B topology and primary UVs "+str(id))
	var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var bind:PackedVector3Array=rest[Mesh.ARRAY_VERTEX]
	if not test.check(points.size()==bind.size(),"05B vertex count "+str(id)):return
	var count:int=c.body.open_right_hand().surface_get_array_len(0)
	var before:PackedVector2Array=fitted.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var now:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
	if not test.check(now.size()==points.size(),"palm chart present "+str(id)):return
	var painted:=0
	var mismatch:=0
	for i in count:
		if i>=count-5*Rest.DIGIT and i<count-Rest.DIGIT:continue
		if i>=count-Rest.DIGIT+5*Fit.ROOT:break
		var uv:=before[i]
		var copy:=now[i if i<count-5*Rest.DIGIT else i-Fit.FREE]
		if uv.y>=1.:painted+=1
		if copy.y!=uv.y or signf(copy.x)!=signf(uv.x) or absf(fposmod(absf(uv.x),1.)-fposmod(absf(copy.x),1.))>.00004:
			mismatch+=1
	test.check(painted>0 and mismatch==0,"shared palm and thumb saddle %d (%d mismatches)"%[id,mismatch])
	var end:=count-Fit.FREE
	if Rest.use_rest:
		var pad:=_pad_width(points,end-2*Rest.DIGIT+11*Fit.ROOT)
		test.check(pad>11. and pad<13.,"little pad thickness %d at %.2f mm"%[id,pad])
	var worst:=0.
	for finger in 5:
		var step:=Fit.STRIDE if finger==0 else Fit.ROOT
		var rings:=Fit.PROFILE.size() if finger==0 else Rest.SECTIONS.size()
		var start:=end+Fit.ROOT+1 if finger==0 else end-(5-finger)*Rest.DIGIT
		var prev:=Vector3.ZERO
		var prev_posed:=Vector3.ZERO
		for ring in rings:
			var first:=start+ring*step
			var sides:=1 if ring==rings-1 else (Fit.SIDES if finger==0 else Fit.ROOT)
			var p:=Vector3.ZERO
			var q:=Vector3.ZERO
			for i in range(first,first+sides):
				p+=bind[i]
				q+=points[i]
			p/=sides
			q/=sides
			if ring:
				worst=maxf(worst,absf(p.distance_to(prev)-q.distance_to(prev_posed)))
			for i in range(first,first+sides):
				worst=maxf(worst,absf(p.distance_to(bind[i])-q.distance_to(points[i])))
				var other:=first+(i-first+sides/2)%sides
				worst=maxf(worst,absf(bind[i].distance_to(bind[other])-points[i].distance_to(points[other])))
			prev=p
			prev_posed=q
	_worst_delta=maxf(_worst_delta,worst)
	test.check(worst<.000002,"preserve 05B segment lengths, diameters and pad radii %d delta %.6f mm"%[id,worst*1000.])


func run(suite:SceneTree,yard:Node)->void:
	test=suite
	lab=yard
	c=lab.character
	lab.set_physics_process(false)
	lab.set_process(false)
	lab.mount_belt()
	if not test.check(lab.belt!=null and c.survivor and c.study_hands!=null,"grip fixture ready"):return
	lab.warp(0)
	lab.interactive=true
	lab.paused=false
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	c.third=false
	c.hands=true
	c.reset_pose()
	test.rack_key(lab,KEY_TAB)
	test.rack_ticks(c,60)
	# Exercise the real rack's lazy binding before checking its presenter.
	if "--addon-defaults" in test.args:test.check_defaults(c)
	lab.hud.hide()
	eye=c.view
	right=c.body.parts.HandR
	item=c.held_visual
	side=Camera3D.new()
	side.fov=31.
	side.near=.012
	lab.add_child(side)
	cost=load("res://tests/study_tool_actions.gd").new()
	cost.suite=test
	cost.measure=true
	cost.viewport=test.root.get_viewport_rid()
	cost.meter=ClassDB.instantiate("NativeResourceUsage")
	clock=test.folder.is_empty()
	RenderingServer.viewport_set_measure_render_time(cost.viewport,true)
	if Rest.use_rest:check_outer_hand()
	var rev:int=lab.belt.inventory.get_revision()
	var skin:Mesh=c.study_hands.current

	for n in SLOT:
		cost.start_cost()
		cost.begin_tick()
		test.rack_key(lab,KEY_1+n)
		cost.end_tick()
		print("GRIP_EQUIP ",c.held_item," elapsed_us=",cost.elapsed," cycles=",cost.cycles,
			" objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-cost.objects," retained=",OS.get_static_memory_usage()-cost.mem)
		test.rack_ticks(c,45)
		check_standard(c.held_item)
		if n!=0:
			contact(c.held_item)
			test.check(right.mesh.surface_get_array_len(0)==skin.surface_get_array_len(0),"same 05B loops")
		test.check(c.study_hands.current==skin,"rest mesh retained")
		test.rack_click(lab)
		var held_hand:=right.mesh
		test.rack_ticks(c,36)
		test.check(item.mesh==c._held_source and right.mesh==held_hand,"action retains hand and host item "+str(c.held_item))
		test.rack_ticks(c,42)
	for frame in 6:await RenderingServer.frame_post_draw
	if clock:await time_supply()
	if Standard.fitted or "--bread-grip" in test.args:
		test.rack_key(lab,KEY_3)
		test.rack_ticks(c,65)
		var prior:=bread_comparison()
		if not clock:
			if "--grip-review" in test.args:await review_grips()
			else:await bread_views(prior)
	elif not clock:
		await compare_grips()
		await capture()
		if Rest.use_rest:await compare_palms()
	if Rest.use_rest:await check_requip()
	await resources()
	test.check(rev==lab.belt.inventory.get_revision(),"no rack debit")
	RenderingServer.viewport_set_measure_render_time(cost.viewport,false)
	side.free()
	if clock and not test.failures:
		# Both models must keep using the same stock mesh.
		test.rack_key(lab,KEY_5)
		var held:=item.mesh
		var stock:Mesh=c._held_source
		test.check(c.change_model(false) and item.mesh==stock,"H01 receives the original packet")
		test.check(c.change_model(true) and item.mesh==held,"same study packet after H01")
		test.rack_key(lab,KEY_1)
		test.rack_key(lab,KEY_TAB)
		lab.hud.show()
		await test.test_rack(lab)
		if not test.failures:test.test_pail_rehearsal(lab)

func time_supply()->void:
	var sig:=0
	var count:=0
	for n in SLOT:
		var action_count:=0
		cost.start_cost()
		cost.begin_tick()
		test.rack_key(lab,KEY_1+n)
		cost.end_tick()
		for j in 108:
			cost.begin_tick()
			if j==30:test.rack_click(lab)
			test.rack_ticks(c,1)
			cost.end_tick()
			if c.action_presenter().active:action_count+=1
			sig=hash(Vector2i(sig,hash(c.view.global_transform)))
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			count+=1
		test.check(action_count==77 and not c.action_presenter().active,"78 tick complete use "+str(c.held_item))
		test.check(c.held_item==lab.belt.SAMPLES[n] and right.is_visible_in_tree(),"correct item and hand")
		test.check_foreground(c,"grip test "+str(c.held_item))
		cost.log_cost("SUPPLY_COST "+str(c.held_item)+" active="+str(action_count))
	print("GRIP_TIMING draws=",count," camera=",sig)

func _sheet()->Image:
	var result:=Image.create_empty((TILE.x+4)*3-4,(TILE.y+4)*4-4,false,Image.FORMAT_RGBA8)
	result.fill(Color("132023"))
	return result

func _tile(dst:Image,row:int,col:int,focus:Vector3,observer:bool,offset:=Vector3(-.26,.092,.29),size:=TILE,up:=Vector3.UP)->void:
	var camera:=side if observer else eye
	if observer:
		side.global_position=focus+eye.global_basis*offset
		side.look_at(focus,up)
		side.make_current()
	for i in 2:await RenderingServer.frame_post_draw
	var screen:=test.root.get_texture().get_image()
	var box:=Vector2i(804,536) if not observer else Vector2i(1320,880)
	box=box.min(screen.get_size())
	var xy:=Vector2i(camera.unproject_position(focus))-box/2
	xy=xy.clampi(0,10000).min(screen.get_size()-box)
	var img:=screen.get_region(Rect2i(xy,box))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
	dst.blit_rect(img,Rect2i(Vector2i.ZERO,size),Vector2i(col,row)*(size+Vector2i(4,4)))
	if observer:eye.make_current()

func _save(image:Image,label:String)->void:
	var data:=image.save_webp_to_buffer(true,.88)
	test.written+=data.size()
	if not test.check(test.written<=test.capture_limit(),"supply grip budget"):return
	var f:=FileAccess.open(test.folder.path_join(label+".webp"),FileAccess.WRITE)
	test.check(f!=null and f.store_buffer(data),"save "+label)

func centre()->Vector3:
	return item.global_transform*item.mesh.get_aabb().get_center()

# Approximate the outside of each held prop with supporting planes. Measure
# each digit separately. This runs on the fixed meshes outside measurement.
func planes(id:int)->Array[Plane]:
	var cloud:=PackedVector3Array()
	var axes:=item.transform.basis.orthonormalized()
	var a:=item.mesh.surface_get_arrays(0)
	var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	for i in pts.size():
		var p:=pts[i]
		# Omit the stem, protruding bookmark, wax seal and the fruit inside
		# the packet from the supporting surface of the corresponding prop.
		if id==229 and p.y>-.078:continue
		if id==218 and i>=292:continue
		if id==219 and i>=72:continue
		if id in [214,216] and i>=48:continue
		if id==215 and i>=24:continue
		cloud.append((item.transform*p)*1000.)
	var result:Array[Plane]=[]
	for i in (6 if id in [214,215,216] else 326):
		var n:Vector3
		if i<6:n=[axes.x,-axes.x,axes.y,-axes.y,axes.z,-axes.z][i]
		else:
			var h:float=float(i-6)/319.*2.-1.
			var ring:=sqrt(maxf(0.,1.-h*h))
			n=Vector3(cos(i*2.399963)*ring,h,sin(i*2.399963)*ring)
		var d:=-INF
		for p in cloud:d=maxf(d,n.dot(p))
		result.append(Plane(n,d))
	return result

func gap(point:Vector3,shell:Array[Plane])->float:
	var depth:=-INF
	for face:Plane in shell:depth=maxf(depth,face.distance_to(point))
	return depth

func contact(id:int)->void:
	var shell:=planes(id)
	var a:=right.mesh.surface_get_arrays(0)
	var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var bind:PackedVector3Array=c.study_hands.current.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var shared:={}
	var split:=0
	for i in bind.size():
		if shared.has(bind[i]) and not pts[i].is_equal_approx(shared[bind[i]]):split+=1
		shared[bind[i]]=pts[i]
	test.check(split==0,"continuous fitted UV seams %d (%d split)"%[id,split])
	var loose:=0
	for tint:Color in a[Mesh.ARRAY_COLOR]:
		if tint.a<1.:loose+=1
	test.check(loose==0,"no additional shader curl "+str(id))
	var end:int=c.body.open_right_hand().surface_get_array_len(0)-Fit.FREE
	if Rest.use_rest and id in [214,216]:check_book_support(id,pts,end,shell)
	var labels:=""
	var tips:=""
	for digit in 6:
		var first:=end+Fit.ROOT+1 if digit==0 else (0 if digit==5 else end-(5-digit)*Rest.DIGIT)
		var count:=Fit.STRIDE*(Fit.PROFILE.size()-1)+1 if digit==0 else (end-4*Rest.DIGIT if digit==5 else Rest.DIGIT)
		var nearest:=INF
		var far_end:=INF
		var where:=0
		for j in count:
			var p:=pts[first+j]*1000.
			if p.y<0.:continue
			var d:=gap(p,shell)
			if d<nearest:nearest=d;where=j
			if j>=count*.57:far_end=minf(far_end,d)
		# A corner grip loads the index, middle and thumb. The last two
		# fingers retain their exact empty curl, clear of the tray.
		if id==219 and digit in [2,3,5]:
			test.check(nearest>1.,"free of tray "+str(digit))
			if digit!=5:test.check(pts.slice(first,first+count)==bind.slice(first,first+count),"05B free finger "+str(digit))
			labels+=" clear:%.1f"%nearest
			continue
		test.check(absf(nearest)<=1.2,"support %d digit %d at %.2f mm"%[id,digit,nearest])
		if digit!=5:test.check(absf(far_end)<=1.3,"pad %d digit %d at %.2f mm"%[id,digit,far_end])
		labels+=" %.1f@%d/%.1f"%[nearest,roundi(where*100./count),far_end]
		if digit!=5:tips+=str(Vector3i((pts[first+count-1]*1000.).round()))+" "
	print("GRIP_PAD ",id," ",labels)
	print("GRIP_TIPS ",id," ",tips)

# The palm UVs duplicate the seam. Weld indices for the diagnostic only
# so neighbouring faces sharing an edge cannot count as a skin crossing.
func _crosses(a:PackedVector3Array,b:PackedVector3Array)->bool:
	for k in 3:
		if Geometry3D.segment_intersects_triangle(a[k],a[(k+1)%3],b[0],b[1],b[2])!=null:return true
		if Geometry3D.segment_intersects_triangle(b[k],b[(k+1)%3],a[0],a[1],a[2])!=null:return true
	return false

# Closest surface point on a triangle in hand-local millimetres.
func on_face(p:Vector3,a:Vector3,b:Vector3,d:Vector3)->Vector3:
	var x:=b-a
	var y:=d-a
	var n:=x.cross(y)
	var q:=p-a
	var z:=n.length_squared()
	if z>1e-8:
		var s:=q.cross(y).dot(n)
		var t:=x.cross(q).dot(n)
		if minf(s,t)>=0. and s+t<=z:return p-n*(n.dot(q)/z)
	var ab:=Geometry3D.get_closest_point_to_segment(p,a,b)
	var bd:=Geometry3D.get_closest_point_to_segment(p,b,d)
	var da:=Geometry3D.get_closest_point_to_segment(p,d,a)
	var pt:=ab if ab.distance_squared_to(p)<bd.distance_squared_to(p) else bd
	return pt if pt.distance_squared_to(p)<da.distance_squared_to(p) else da

func _distance(a:PackedVector3Array,b:PackedVector3Array)->float:
	var best:=INF
	for k in 3:
		best=minf(best,a[k].distance_squared_to(on_face(a[k],b[0],b[1],b[2])))
		best=minf(best,b[k].distance_squared_to(on_face(b[k],a[0],a[1],a[2])))
		for u in 3:
			var e:=Geometry3D.get_closest_points_between_segments(a[k],a[(k+1)%3],b[u],b[(u+1)%3])
			best=minf(best,e[0].distance_squared_to(e[1]))
	return sqrt(best)

func _bounds(p:PackedVector3Array)->AABB:
	return AABB(p[0],Vector3.ZERO).expand(p[1]).expand(p[2])

# Convex support planes include empty space between features. Inspect
# the actual rendered surfaces, including the saddle joining the thumb.
func _thumb_contacts(mesh:Mesh,start:int,surface:Array[PackedVector3Array],bounds:Array[AABB],item_id:=0)->Vector4:
	var a:=mesh.surface_get_arrays(0)
	var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var bind:PackedVector3Array=c.study_hands.current.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var copies:PackedInt32Array=c.study_hands.right_hand()._splits
	var source:={}
	var closed:bool=mesh==c.study_hands.right_hand().axe
	if closed:
		var seams:PackedInt32Array=c.body.grip_skin.duplicates
		for i in seams.size():source[start+Rest.DIGIT+i]=seams[i]
	else:
		for j in range(0,copies.size(),2):source[copies[j]]=copies[j+1]
	var folds:=0
	var finger_clips:=0
	var clips:=0
	var pad:=INF
	var patch:=0
	var cells:Array[PackedVector3Array]=[]
	var boxes:Array[AABB]=[]
	var keys:Array[PackedInt32Array]=[]
	var end:=start+Rest.DIGIT
	var total:=0
	for j in range(0,ids.size(),3):
		var face:=PackedInt32Array()
		var thumb:=false
		var palm:=false
		var finger:=false
		for k in 3:
			var id:int=source.get(ids[j+k],ids[j+k])
			face.append(id)
			if id>=start and id<end:thumb=true
			elif id<c.body.grip_skin.vertex_count-5*Rest.DIGIT and bind[id].x<-.008 and bind[id].y>.005:palm=true
			if not closed and item_id and item_id!=218 and (id>=end+Fit.ROOT+1 or (id>=start-3*Rest.DIGIT and id<start)):
				finger=true
		if not thumb and not palm and not finger:continue
		var p:=PackedVector3Array([pts[face[0]]*1000.,pts[face[1]]*1000.,pts[face[2]]*1000.])
		var box:=_bounds(p)
		if finger:
			for k in bounds.size():
				if box.intersects(bounds[k]) and _crosses(p,surface[k]):
					finger_clips+=1
					break
			if not palm and not thumb:continue
		for k in cells.size():
			if not boxes[k].intersects(box):continue
			if face[0] in keys[k] or face[1] in keys[k] or face[2] in keys[k]:continue
			if _crosses(p,cells[k]):folds+=1
		cells.append(p)
		boxes.append(box)
		keys.append(face)
		if not thumb:continue
		total+=1
		var distal:=face[0]>=start+9*Fit.ROOT and face[1]>=start+9*Fit.ROOT and face[2]>=start+9*Fit.ROOT
		var close:=box.grow(2.) if distal else box
		var nearest:=INF
		for k in bounds.size():
			if not close.intersects(bounds[k]):continue
			if _crosses(p,surface[k]):
				clips+=1
				break
			if distal:nearest=minf(nearest,_distance(p,surface[k]))
		pad=minf(pad,nearest)
		if nearest<1.:patch+=1
	test.check(total==496,"entire thumb and seam examined")
	if not closed and item_id and item_id!=218:
		test.check(finger_clips==0,"four supporting fingers clear %d (%d faces)"%[item_id,finger_clips])
	print("BREAD_CONTACT" if not item_id else "THUMB_CHECK "+str(item_id)," thumb=",total," skin=",cells.size()," surface=",surface.size(),
		" folds=",folds," clips=",clips," pad_mm=",pad," pad_faces=",patch)
	return Vector4(folds,clips,pad,patch)

func bread_comparison()->Mesh:
	var standard=c.study_hands.right_hand()
	var reference:=Standard.new(standard.empty,standard.axe,c.body.grip_skin)
	reference._bread=false
	var prior:=reference.posed(Standard.Form.WIDE)
	var active:=right.mesh
	var bread:=item.mesh.get_faces()
	var loaf:Array[PackedVector3Array]=[]
	var bounds:Array[AABB]=[]
	for i in range(0,bread.size(),3):
		var p:=PackedVector3Array()
		for k in 3:p.append((item.transform*bread[i+k])*1000.)
		loaf.append(p)
		bounds.append(_bounds(p))
	var start:int=c.body.open_right_hand().surface_get_array_len(0)-Fit.FREE-Rest.DIGIT
	var before:=_thumb_contacts(prior,start,loaf,bounds)
	var after:=_thumb_contacts(active,start,loaf,bounds)
	test.check(before.x>0. and before.y>0. and before.z>1. and before.w==0.,"reproduce the old wide-grip fold, penetration and pad gap")
	test.check(after.x==0. and after.y==0. and after.z>0. and after.z<.35 and after.w>=12.,"smooth junction and contact on the pad")
	var a:=active.surface_get_arrays(0)
	var b:=prior.surface_get_arrays(0)
	for stream in [Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
		test.check(a[stream]==b[stream],"retain 05B bread hand stream "+str(stream))
	var excluded:=0
	var end:=start+Rest.DIGIT
	var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var src:PackedVector3Array=b[Mesh.ARRAY_VERTEX]
	# Height of the thumb root as seen from the actual wrist orientation.
	# Use camera-space mm to keep the check independent of render resolution.
	var up:=(right.global_basis.inverse()*eye.global_basis.y).normalized()
	var old_peak:=-INF
	var new_peak:=-INF
	for i in range(start,start+5*Fit.ROOT):
		old_peak=maxf(old_peak,src[i].dot(up))
		new_peak=maxf(new_peak,pts[i].dot(up))
	var drop:=(old_peak-new_peak)*1000.
	# A pad touching the loaf can still point down towards the heel. Check
	# opposition to the index and nail roll independently of contact depth.
	var index_tip:=end+Fit.ROOT+1+Fit.STRIDE*(Fit.PROFILE.size()-1)
	var spread:=pts[end-1].distance_to(pts[index_tip])*1000.
	var old_spread:=src[end-1].distance_to(src[index_tip])*1000.
	var nail:=start+11*Fit.ROOT
	var out:=(pts[nail+12]+pts[nail+13]-pts[nail+4]-pts[nail+5]).normalized()
	print("BREAD_ROOT drop_mm=",drop," before_mm=",old_spread," span_mm=",spread," nail=",out)
	test.check(drop>3. and drop<14.,"retain low thumb base")
	test.check(spread<53. and spread>42. and old_spread-spread>7.,"oppose index across the stock loaf")
	test.check(absf(out.y)<.22 and out.x<-.5 and out.z<-.4,"thumbnail faces out from the crust")
	var splits:PackedInt32Array=standard._splits
	var main:=pts.size()-splits.size()/2
	for k in main:
		if pts[k]==src[k] or (k>=start and k<end):continue
		if k>=start+Fit.FREE-4*Rest.DIGIT or src[k].x>-.008 or src[k].y<.003 or src[k].y>.08:excluded+=1
	test.check(excluded==0,"keep fingertips, wrist and outer palm fixed")
	return prior

# An empty slot has to reach the renderer between equips. Otherwise the
# previous mesh's foreground material can survive unnoticed on the next one.
func check_requip()->void:
	for slot:int in [1,9,6,5]:
		test.rack_key(lab,KEY_1+(slot-1))
		test.rack_ticks(c,65)
		await RenderingServer.frame_post_draw
		if slot==9:
			test.check(c.held_item==0 and not item.visible and c._held_source==null,"empty hand hides attachment")
			continue
		if not test.check(item.visible and item.mesh==c._held_source and c.held_item==lab.belt.SAMPLES[slot-1],"equip after empty "+str(slot)):continue
		var depth=lab._foreground.depth
		for surface in item.mesh.get_surface_count():
			var base:=item.mesh.surface_get_material(surface)
			test.check(depth.active and item.get_active_material(surface)==depth.materials.get(base,base),
				"foreground belongs to slot %d surface %d"%[slot,surface])

# Observe the same live hands from fixed wrist-relative angles. Exclude
# the item in this camera only. Removing it would change the grip.
func compare_palms()->void:
	const LAYER:=1<<17
	var sheet:=_sheet()
	var sky:=Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.background_color=Color("2c3944")
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_energy=.68
	var mask:=side.cull_mask
	side.environment=sky
	side.cull_mask=LAYER
	var key:=DirectionalLight3D.new()
	key.layers=LAYER
	key.light_cull_mask=LAYER
	key.light_energy=.85
	side.add_child(key)
	key.rotation_degrees=Vector3(-48,-34,0)
	var overlay:=CanvasLayer.new()
	overlay.layer=100
	lab.add_child(overlay)
	var label:=Label.new()
	label.position=(Vector2(test.root.get_texture().get_size())-Vector2(1320,880))*.5+Vector2(28,16)
	label.add_theme_font_size_override("font_size",40)
	overlay.add_child(label)
	for row in 4:
		if row!=1:
			test.rack_key(lab,[KEY_9,KEY_9,KEY_6,KEY_5][row])
			test.rack_ticks(c,65)
		lab.belt.strip.hide()
		var node:MeshInstance3D=c.body.parts.HandL if row==1 else right
		test.check(node.visible and c.held_item==[0,0,214,219][row],"live review hand "+str(row))
		var layers:=node.layers
		node.layers|=LAYER
		var focus:=node.to_global(Vector3(0.,.077,-.020))
		var wrist:=node.global_basis
		var little:=1. if row!=1 else -1.
		for view in 3:
			label.text=["Empty R","Empty L","Manual","Berries"][row]+"   /   "+["Palm","Outer side","Back"][view]
			var axis:Vector3=[Vector3.FORWARD,Vector3(little,.04,-.30).normalized(),Vector3.BACK][view]
			var up:=Vector3.FORWARD if view==1 else Vector3.UP
			var offset:=eye.global_basis.inverse()*(wrist*axis*.55)
			await _tile(sheet,row,view,focus,true,offset,TILE,wrist*up)
		node.layers=layers
	lab.belt.strip.show()
	overlay.free()
	key.free()
	side.cull_mask=mask
	side.environment=null
	_save(sheet,"palms")

# Observe one equip without advancing the idle, the item or the wrist.
func bread_views(prior:Mesh)->void:
	c.eye_target=1.65
	c.set_fov_override(77)
	c.look_pitch=deg_to_rad(-21.)
	c.look_yaw=deg_to_rad(-45.)
	c.reset_pose()
	test.rack_key(lab,KEY_3)
	test.rack_ticks(c,65)
	eye.make_current()
	for i in 3:await RenderingServer.frame_post_draw
	if not test.check(c.held_item==218 and item.mesh==c._held_source and right.visible,"equipped trail bread"):return
	var active:=right.mesh
	var standard=c.study_hands.right_hand()
	var screen:=test.root.get_texture().get_image()
	print("BREAD_SCREEN ",screen.get_size()," fov=",eye.fov," height=",c.eye_target," camera=",eye.global_transform)
	_save(screen,"bread-first-person")
	lab.belt.strip.hide()
	lab.hud.get_parent().hide()
	var detail:=Image.create_empty(1446,480,false,Image.FORMAT_RGBA8)
	detail.fill(Color("132023"))
	var aim:=right.to_global(Vector3(-.018,.062,-.035))
	for row in 2:
		right.mesh=prior if row==0 else active
		await _tile(detail,0,row,aim,false,Vector3.ZERO,Vector2i(721,480))
	_save(detail,"bread-match")
	# The observer only changes the camera. The unoccluded view excludes the
	# loaf with a layer mask so no animation or re-equipping is involved.
	const HAND:=1<<17
	const FOOD:=1<<18
	const SIZE:=Vector2i(684,456)
	var sheet:=Image.create_empty(SIZE.x*3+8,SIZE.y*2+4,false,Image.FORMAT_RGBA8)
	var sky:=Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.background_color=Color("31414b")
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color=Color("e4edf9")
	sky.ambient_light_energy=.62
	side.environment=sky
	var key:=DirectionalLight3D.new()
	key.layers=HAND|FOOD
	key.light_cull_mask=HAND|FOOD
	key.light_energy=.94
	side.add_child(key)
	key.rotation_degrees=Vector3(-42,-33,0)
	var layers:=right.layers
	var prop_layers:=item.layers
	var wrist:=right.global_basis
	var axes:=eye.global_basis.inverse()*wrist
	right.layers|=HAND
	item.layers|=FOOD
	var canvas:=CanvasLayer.new()
	canvas.layer=100
	lab.add_child(canvas)
	var label:=Label.new()
	label.position=(Vector2(screen.get_size())-Vector2(1320,880))*.5+Vector2(26,18)
	var plate:=StyleBoxFlat.new()
	plate.bg_color=Color("14232ded")
	plate.content_margin_left=15
	plate.content_margin_right=15
	plate.content_margin_top=5
	plate.content_margin_bottom=5
	label.add_theme_stylebox_override("normal",plate)
	label.add_theme_font_size_override("font_size",33)
	canvas.add_child(label)
	var focus:=right.to_global(Vector3(-.024,.058,-.037))
	for set_id in 2:
		sheet.fill(Color("172329"))
		for row in 2:
			right.mesh=prior if row==0 else active
			for view in 3:
				var slot:=set_id*3+view
				side.cull_mask=HAND|FOOD if slot<4 else HAND
				var axis:Vector3=[Vector3(-.34,-.6,-1.),Vector3(-1.,-.3,-.24),Vector3(.41,-1.,-.44),
					Vector3(-1.,-.08,-.14),Vector3(.23,-.33,-1.),Vector3(-1.,.52,.17)][slot]
				var up:=Vector3.FORWARD if slot==2 else Vector3.UP
				label.text=("Before" if row==0 else "Revised")+"    /    "+["Palm","Thumb side","Wrist","Edge","Palm, uncovered","Web, uncovered"][slot]
				await _tile(sheet,row,view,focus,true,axes*(axis.normalized()*(.339 if slot<3 or slot==4 else .293)),SIZE,wrist*up)
		_save(sheet,"bread-grip" if set_id==0 else "bread-web")
	canvas.free()
	right.mesh=active
	right.layers=layers
	item.layers=prop_layers
	lab.hud.get_parent().show()
	lab.belt.strip.show()
	key.free()
	side.environment=null
	test.check(right.mesh==standard.posed(Standard.Form.WIDE) and item.mesh==c._held_source,"return to live bread grip")

func compare_grips()->void:
	var sheet:=_sheet()
	for i in 8:
		var n:int=SLOT[i]
		var row:=i%4
		test.rack_key(lab,KEY_1+n)
		test.rack_ticks(c,55)
		var focus:=eye.global_transform*Vector3(.15,-.115,-.302)
		var fitted:=right.mesh
		item.hide()
		right.mesh=c.study_hands.current
		await _tile(sheet,row,0,focus,false)
		right.mesh=fitted
		await _tile(sheet,row,1,focus,false)
		item.show()
		await _tile(sheet,row,2,focus,false)
		if row==3:
			_save(sheet,"match" if i==3 else "paper")
			sheet=_sheet()

func capture()->void:
	var sheet:=_sheet()
	var opposite:=_sheet()
	for i in SLOT.size():
		var n:int=SLOT[i]
		var row:=i%4
		test.rack_key(lab,KEY_1+n)
		test.rack_ticks(c,55)
		var focus:=centre().lerp(right.global_position,.25)
		await _tile(sheet,row,0,focus,false)
		lab.belt.strip.hide()
		await _tile(sheet,row,1,focus,true)
		if i<4:
			await _tile(opposite,row,0,focus,true,Vector3(.32,.08,.08))
			await _tile(opposite,row,1,focus,true,Vector3(-.30,-.04,-.26))
			await _tile(opposite,row,2,focus,true,Vector3(.0,.42,.045))
		test.rack_click(lab)
		var at:=24 if n in [3,4,0,1,2] else 38
		test.rack_ticks(c,at)
		test.check(c.action_presenter().active,"action "+str(c.held_item))
		await _tile(sheet,row,2,centre(),false)
		test.rack_ticks(c,78-at)
		lab.belt.strip.show()
		if row==3:
			_save(sheet,"food" if i==3 else "pages")
			sheet=_sheet()
	_save(opposite,"opposite")

# Exercise the stock resource meshes through the same provider as the
# belt. This does not grant items or edit the player's inventory.
func resources()->void:
	var presenter=c.action_presenter()
	const IDS:=[201,202,203,204,205,206,210,211,213,220,221,222,224,225,226,227,228,301,302,306,601,209,212,304,207,208,223,303,305]
	const MINI:=Vector2i(344,230)
	var sheet:Image
	if not clock and not Standard.fitted and "--bread-grip" not in test.args:
		sheet=Image.create_empty(4*(MINI.x+4)-4,6*(MINI.y+4)-4,false,Image.FORMAT_RGBA8)
		sheet.fill(Color("132023"))
	var woodland:=0
	var peak:=0.
	for i in IDS.size():
		var id:int=IDS[i]
		lab.belt.show_item(presenter,id)
		test.rack_ticks(c,35)
		await RenderingServer.frame_post_draw
		check_standard(id)
		test.check_foreground(c,"stock "+str(id))
		test.check(item.is_visible_in_tree() and c.held_item==id and c.body.gripping,"stock equip "+str(id))
		var wrist:Vector3=right.position-c.body.parts.ForearmR.position
		var bend:=rad_to_deg(wrist.angle_to(right.basis.y))
		peak=maxf(peak,bend)
		test.check(bend<52.,"stock wrist "+str(id))
		for surface in item.mesh.get_surface_count():
			var base:=item.mesh.surface_get_material(surface) as ShaderMaterial
			if not base or not base.shader.resource_path.ends_with("/woodland.gdshader"):continue
			woodland+=1
			var mat:=item.get_active_material(surface) as ShaderMaterial
			if not test.check(mat!=null,"retained woodland shader "+str(id)):continue
			test.check(base!=mat and not base.shader.code.contains("first_person_depth_scale"),"unchanged pickup material "+str(id))
			test.check(mat.get_shader_parameter("stone")==base.get_shader_parameter("stone") and
				mat.get_shader_parameter("stone_color")==base.get_shader_parameter("stone_color"),"retain woodland art "+str(id))
			if id==201:
				c.third=true
				c.reset_pose()
				test.rack_ticks(c,30)
				await RenderingServer.frame_post_draw
				test.check(item.get_active_material(surface)==base,"stock material in third person")
				c.third=false
				c.reset_pose()
				test.rack_ticks(c,30)
		if sheet and i<24:
			var focus:=centre().lerp(right.global_position,.25)
			await _tile(sheet,i/4,i%4,focus,false,Vector3.ZERO,MINI)
	if sheet:_save(sheet,"resources")
	test.check(woodland==9,"stone and eight plant types")
	print("HAND_STANDARD items=",_labels.size()," poses=",_seen.size()," max_section_change_mm=",_worst_delta*1000.)
	print("GRIP_RESOURCES count=",IDS.size()," woodland=",woodland," peak=",peak)

# A single equip drives all six projections. The observer changes its mask,
# never the animation, to uncover the thumb and web.
const REVIEW_GROUPS:=[
	[218,229,217,219],[214,215,216,230],[201,202,203,211],
	[204,206,207,208],[209,212,205,210],[213,220,224,225],
	[226,227,301,302],[221,222,223,228],[303,304,305,306],
	[601,1,2,3],[4,5,6,401]]
const ANGLES:=[Vector3(.1,-.28,-1),Vector3(-1,.37,-.13),Vector3(-.08,.12,1),
	Vector3(1,.05,-.2),Vector3(-.15,1,-.31)]
const REVIEW_SIZE:=Vector2i(336,224)

func _grid(cols:int,rows:int,size:Vector2i)->Image:
	var page:=Image.create_empty(cols*(size.x+4)-4,rows*(size.y+4)-4,false,Image.FORMAT_RGBA8)
	page.fill(Color("132023"))
	return page

func _review_equip(id:int)->void:
	if id<=6 or id==401:
		if lab.supplies:lab.switch_rack()
		lab.belt.select_belt_slot(6 if id==401 else id-1)
	else:
		if not lab.supplies:lab.switch_rack()
		if id in lab.belt.SAMPLES:lab.belt.select_belt_slot(lab.belt.SAMPLES.find(id))
		else:lab.belt.show_item(c.action_presenter(),id)
	test.rack_ticks(c,65)
	test.check(c.held_item==id and c.body.gripping and item.visible and item.mesh==c._held_source,"stock attachment "+str(id))

# Verify the real attachment after the wrist has settled. Convex support
# planes cannot distinguish a strap, a stalk and the gap beside it.
func check_thumb(id:int)->void:
	var rig=c.study_hands.right_hand()
	var handle:bool=right.mesh==rig.axe
	var start:int=c.body.grip_skin.vertex_count-Rest.DIGIT
	if not handle:
		start-=Fit.FREE
		test.check(id==218 or rig.contact_id(id)!=0,"registered thumb placement "+str(id))
	var points:PackedVector3Array=right.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var area:=AABB(points[start]*1000.,Vector3.ZERO)
	for i in range(start,start+Rest.DIGIT):area=area.expand(points[i]*1000.)
	area=area.grow(18.)
	if not handle and id!=218:
		for i in range(start-3*Rest.DIGIT,points.size()):area=area.expand(points[i]*1000.)
	var faces:=item.transform*item.mesh.get_faces()
	var surface:Array[PackedVector3Array]=[]
	var boxes:Array[AABB]=[]
	for j in range(0,faces.size(),3):
		var tri:=PackedVector3Array([faces[j]*1000.,faces[j+1]*1000.,faces[j+2]*1000.])
		var box:=_bounds(tri)
		if not area.intersects(box):continue
		surface.append(tri)
		boxes.append(box)
	var contact:=_thumb_contacts(right.mesh,start,surface,boxes,id)
	test.check(contact.x==0. and contact.y==0.,"thumb web and object clear "+str(id))
	if handle:
		# The thumb locks over the fingers, with no direct pad requirement.
		test.check(right.mesh==rig.axe,"retain fitted closed hand "+str(id))
		return
	var pad:=INF
	var nail:=INF
	# Sectors 2–8 carry the pad. Opposite sectors 10–15 face the nail.
	for ring in range(9,15):
		for sector in range(2,16):
			if sector==9:continue
			var p:=points[start+Fit.ROOT*ring+sector]*1000.
			for k in boxes.size():
				if not boxes[k].grow(2.).has_point(p):continue
				var t:=surface[k]
				var d:=p.distance_to(on_face(p,t[0],t[1],t[2]))
				if sector<=8:pad=minf(pad,d)
				else:nail=minf(nail,d)
	print("PAD_SIDE ",id," mm=",pad," nail_clear=",nail>1.5)
	test.check(pad<1. and nail>1.5 and contact.w>0.,"pad, not nail, against "+str(id))

# Recreate the previous pose on the very same wrist and item attachment.
# The observer hides the item for the last two columns.
func compare_opposition(skin:int)->void:
	var rows:=[229,217,219,214,215,201,204,213]
	var rig=c.study_hands.right_hand()
	var page:=_grid(4,4,TILE)
	var layers:=right.layers
	for j in rows.size():
		var id:int=rows[j]
		_review_equip(id)
		var now:=right.mesh
		var form:int=c.action_presenter().supplies.carry.form
		var focus:=right.to_global(Vector3(0,.085,-.033))
		var wrist:=eye.global_basis.inverse()*right.global_basis
		right.layers|=skin
		side.cull_mask=skin
		for col in 2:
			right.mesh=now if col else rig.posed(form)
			await _tile(page,j%4,col,focus,false)
			var offset:=wrist*Vector3(-1.,.46,.13).normalized()*.358
			await _tile(page,j%4,col+2,focus,true,offset,TILE,right.global_basis.y)
		right.layers=layers
		if j%4==3:_save(page,"thumb-match-"+str(1+j/4))

# Use the live click route and the actual player camera. Keep the whole
# viewport so that the supporting hand and near-camera parts stay visible.
func review_actions(skin:int,prop:int)->void:
	const SIZE:=Vector2i(448,252)
	var page:=_grid(4,8,SIZE)
	var open:=_grid(4,8,REVIEW_SIZE)
	var support:=_grid(4,6,REVIEW_SIZE)
	const PAIRED:=[2,3,4,5,14,15]
	var building:bool=lab.bench.enabled
	lab.bench.enabled=false
	for j in 16:
		var id:int=[218,229,217,219,214,215,216,230,1,2,3,4,5,6,401,401][j]
		if j!=15:_review_equip(id)
		var mesh:=right.mesh
		var marks:=[0,18,36,90]
		for col in 4:
			if col==1:
				test.rack_click(lab,MOUSE_BUTTON_RIGHT if j==15 else MOUSE_BUTTON_LEFT)
				if j>=8:
					var peak:=roundi(lab._motion.contact*60.)
					marks=[0,roundi(peak*.6),peak,roundi(lab._motion.duration*60.)+15]
				test.check(c.action_presenter().active if j<8 else lab._motion.active,"action begins "+str(id))
			if col:test.rack_ticks(c,marks[col]-marks[col-1])
			test.check(c.held_item==id and right.mesh==mesh,"same hand through action %d frame %d"%[id,col])
			for frame in 2:await RenderingServer.frame_post_draw
			var screen:=test.root.get_texture().get_image()
			screen.convert(Image.FORMAT_RGBA8)
			screen.resize(SIZE.x,SIZE.y,Image.INTERPOLATE_LANCZOS)
			page.blit_rect(screen,Rect2i(Vector2i.ZERO,SIZE),Vector2i(col,j%8)*(SIZE+Vector2i(4,4)))
			# Look across the web without the item, with the same pose and timing.
			var layers:=right.layers
			right.layers|=skin
			side.cull_mask=skin
			var axis:=eye.global_basis.inverse()*right.global_basis
			await _tile(open,j%8,col,right.to_global(Vector3(0,.085,-.033)),true,
				axis*Vector3(-.25,-.16,-.285),REVIEW_SIZE,right.global_basis.y)
			right.layers=layers
			if col==2 and j in PAIRED:await support_views(support,PAIRED.find(j),skin,prop)
		test.check(not lab._motion.active and not c.action_presenter().active,"return to carry "+str(id))
		if j%8==7:
			_save(page,"supplies-use" if j==7 else "tools-use")
			_save(open,"supplies-hand" if j==7 else "tools-hand")
	_save(support,"support")
	lab.bench.enabled=building

func support_views(page:Image,row:int,skin:int,prop:int)->void:
	var left:MeshInstance3D=c.body.parts.HandL
	var saved:={}
	for part in [left,right,item]+item.find_children("*","MeshInstance3D",true,false)+left.find_children("*","MeshInstance3D",true,false):
		saved[part]=part.layers
		part.layers|=skin if part==left or part==right else prop
	var axis:=eye.global_basis.inverse()*left.global_basis
	var centre_l:=left.to_global(Vector3(0,.085,-.033))
	for col in 4:
		side.cull_mask=skin|prop if col%2==0 else skin
		var offset:=Vector3(.34,-.15,-.26) if col<2 else Vector3(-.36,.1,-.28)
		await _tile(page,row,col,centre_l,true,axis*offset,REVIEW_SIZE,left.global_basis.y)
	for part in saved:part.layers=saved[part]

func review_grips()->void:
	const SKIN:=1<<17
	const PROP:=1<<18
	var sky:=Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.background_color=Color("31414b")
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color=Color("e4edf9")
	sky.ambient_light_energy=.62
	side.environment=sky
	var key:=DirectionalLight3D.new()
	key.layers=SKIN|PROP
	key.light_cull_mask=SKIN|PROP
	key.light_energy=.94
	side.add_child(key)
	key.rotation_degrees=Vector3(-42,-33,0)
	var mask:=side.cull_mask
	var layers:=right.layers
	var prop_layers:=item.layers
	if Standard.fitted:
		var hand=c.study_hands.right_hand()
		for form in Standard.FAMILY_CONTACT.size():
			var base:int=Standard.FAMILY_CONTACT[form]
			if base:test.check(hand.contact_id(100000,form)==base,"family contact "+str(form))
	var hand_meshes:={}
	lab.belt.strip.hide()
	lab.hud.get_parent().hide()
	c.eye_target=1.65
	c.set_fov_override(77)
	c.look_pitch=deg_to_rad(-21.)
	c.look_yaw=deg_to_rad(-45.)
	c.reset_pose()
	eye.make_current()
	var current:=0
	var open:=_grid(5,6,REVIEW_SIZE)
	var views:=_grid(4,REVIEW_GROUPS.size(),REVIEW_SIZE)
	for group in REVIEW_GROUPS.size():
		var sheet:=_grid(5,4,REVIEW_SIZE)
		var names:=PackedStringArray()
		for row in 4:
			var id:int=REVIEW_GROUPS[group][row]
			names.append(str(id))
			_review_equip(id)
			if Standard.fitted:check_thumb(id)
			right.layers|=SKIN
			item.layers|=PROP
			var axis:=eye.global_basis.inverse()*right.global_basis
			var focus:=right.to_global(Vector3(0,.085,-.033))
			await _tile(views,group,row,focus,false,Vector3.ZERO,REVIEW_SIZE)
			var fresh:=not hand_meshes.has(right.mesh)
			for angle in ANGLES.size():
				var up:=right.global_basis*(Vector3.FORWARD if angle==4 else Vector3.UP)
				var offset:Vector3=axis*(ANGLES[angle].normalized()*.398)
				side.cull_mask=SKIN|PROP
				await _tile(sheet,row,angle,focus,true,offset,REVIEW_SIZE,up)
				if fresh:
					side.cull_mask=SKIN
					await _tile(open,current%6,angle,focus,true,offset,REVIEW_SIZE,up)
			if fresh:
				hand_meshes[right.mesh]=id
				print("HAND_ROW ",current," item=",id)
				current+=1
				if current%6==0:
					_save(open,"uncovered-"+str(current/6))
					open.fill(Color("132023"))
			right.layers=layers
			item.layers=prop_layers
		_save(sheet,"held-"+"-".join(names))
	if current%6:_save(open,"uncovered-"+str(1+current/6))
	_save(views,"eye-all")
	if Standard.fitted:await compare_opposition(SKIN)
	await review_actions(SKIN,PROP)
	key.free()
	side.environment=null
	side.cull_mask=mask
	lab.belt.strip.show()
	lab.hud.get_parent().show()
	if not lab.supplies:lab.switch_rack()
	test.rack_key(lab,KEY_9)
	test.rack_ticks(c,65)
	test.check(c.held_item==0 and not item.visible and right.mesh==c.study_hands.current,"restore empty 05B after all grips")
