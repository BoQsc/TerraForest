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

func check_standard(id:int)->void:
	var opened:Mesh=c.study_hands.current
	var fitted:Mesh=c.study_hands.hatchet.grip_mesh(opened,null)
	var hand:Mesh=right.mesh
	var rig=c.study_hands.right_hand()
	var pose:int=c.action_presenter().supplies.carry.form
	_labels[id]=pose
	test.check(rig.posed(Standard.Form.EMPTY)==opened and rig.posed(Standard.Form.AXE)==fitted,"exact 05B and axe references")
	test.check(item.mesh==c._held_source,"stock mesh "+str(id))
	test.check(hand==rig.posed(pose),"cached pose "+str(id))
	if id in [230,205,210]:
		test.check(hand==fitted,"identical axe grip "+str(id))
		return
	if _seen.has(pose):
		test.check(hand==_seen[pose],"reuse pose "+str(id))
		return
	_seen[pose]=hand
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
	else:
		await compare_grips()
		await capture()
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

func _tile(dst:Image,row:int,col:int,focus:Vector3,observer:bool,offset:=Vector3(-.26,.092,.29),size:=TILE)->void:
	var camera:=side if observer else eye
	if observer:
		side.global_position=focus+eye.global_basis*offset
		side.look_at(focus)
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
	if not clock:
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
