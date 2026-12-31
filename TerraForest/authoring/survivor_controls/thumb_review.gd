# SPDX-License-Identifier: 0BSD
# Use the weapon team's actual eye and movement. A rejected fit still
# produces evidence. Only the offline, isolated support mesh may change.
extends "hand_identity.gd"
const Thumb=preload("thumb_fit.gd")
var changed:=0

func _initialize()->void:
	call_deferred("review_pad")

func measure_support(rig:Rig,p:PackedVector3Array)->float:
	return prominence(rig.layout,p,false)

func shape(rig:Rig,surface:Array,full:float)->Array:
	var loss:=full-measure_support(rig,surface[Mesh.ARRAY_VERTEX])
	var after:=Thumb.sculpt(rig.layout,surface,false,maxf(0.,loss))
	expect(not after.is_empty(),"positive Jacobian")
	if after.is_empty():return surface
	var points:PackedVector3Array=after[Mesh.ARRAY_VERTEX]
	var old:PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
	var delta:=0.
	for i in points.size():
		if rig.layout.digit[i]>=0:
			expect(points[i]==old[i],"fixed digit")
		else:delta=maxf(delta,points[i].distance_to(old[i]))
	if delta>.000001:changed+=1
	expect(rig.layout.sealed(after),"palm seam")
	var why:=rig.wrist_check(points)
	expect(why.is_empty(),"skin "+why)
	return after

func remesh(source:Mesh,a:Array)->ArrayMesh:
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	result.surface_set_material(0,source.surface_get_material(0))
	return result

func show_frame(i:int)->Image:
	if i==0:motion.view(camera,0)
	if i==1:motion.view(camera,26)
	if i==2 or i==3:
		motion.view(camera,0)
		var focus:=hands[0].transform*Vector3(.021,.036,-.018)
		camera.fov=27.
		camera.look_at_from_position(focus+Vector3(-.235,.072,.126) if i==2 else focus+Vector3(-.114,.206,.15),focus)
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	return img.get_region(Rect2i(135,148,700,460) if i<2 else Rect2i(290,130,700,460))

func review_pad()->void:
	for node in [screen,cam,model,text,body]:node.free()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):directory=arg.trim_prefix("--check-evidence-dir=")
	if directory.is_empty() or not "--temporary" in args or not "--pad" in args or not reader.read_current():
		quit(2)
		return
	root.add_child(stage)
	stage.add_child(camera)
	studio()
	moving=true
	if not assemble("korven_holo"):
		print("FAIL assembling rifle")
		quit(1)
		return
	if not valid:print("REVIEW incoming weapon fit has unresolved contacts")
	var rig:=hands[0]
	var bind:PackedVector3Array=rig.original[Mesh.ARRAY_VERTEX]
	var full:=measure_support(rig,bind)
	var axes:=Thumb.hinges(rig.layout,bind)
	expect(axes.size()==2,"thumb chain")
	for hinge in axes:print("ITEM thumb hinge deg ",rad_to_deg(hinge.w)," axis ",Vector3(hinge.x,hinge.y,hinge.z))
	var source:Mesh=rig.skin.mesh
	var base:=source.surface_get_arrays(0)
	var after:=shape(rig,base,full)
	var p:PackedVector3Array=after[Mesh.ARRAY_VERTEX]
	var before:=measure_support(rig,base[Mesh.ARRAY_VERTEX])
	var relief:=measure_support(rig,p)
	print("ITEM relief mm ",full," ",before," ",relief)
	expect(absf(full-relief)<absf(full-before),"relief improvement")
	var report:=Image.create_empty(1400,1840,false,Image.FORMAT_RGB8)
	for side in 2:
		rig.skin.mesh=source if side==0 else remesh(source,after)
		for i in 4:
			var frame:=await show_frame(i)
			report.blit_rect(frame,Rect2i(0,0,700,460),Vector2i(700*side,460*i))
	var bytes:=report.save_jpg_to_buffer(.94)
	if bytes.size()>1048576:bytes=report.save_jpg_to_buffer(.80)
	if bytes.size()<1048576:
		var file:=FileAccess.open(directory.path_join("support.jpg"),FileAccess.WRITE)
		expect(file.store_buffer(bytes),"pad views")
		file.close()
	else:expect(false,"pad sheet budget")
	rig.skin.mesh=source
	motion.view(camera,0)
	var forms:={}
	for i in Motion.FRAMES:
		motion.pose(i)
		var step:=motion.tick
		if forms.has(step):continue
		var arrays:=rig.skin.mesh.surface_get_arrays(0)
		var blend:=shape(rig,arrays,full)
		var hand:PackedVector3Array=Surface.MM*rig.transform*blend[Mesh.ARRAY_VERTEX]
		var magazine:Transform3D=motion.magazine.global_transform*motion.socket.affine_inverse()
		magazine.origin*=1000.
		for problem in [motion.load_part.intersection(magazine.affine_inverse()*hand,rig),
				motion.fixed.intersection(hand,rig),motion.other.intersection(hand,rig)]:
			expect(problem.is_empty(),"support "+str(step)+" "+problem)
		forms[step]=true
	print("ITEM frames ",Motion.FRAMES," unique ",forms.size()," changed ",changed," incoming failures ",motion.failures)
	if motion.failures:print("REVIEW incoming motion has unresolved contacts")
	print("CONTROL ",checks," checks, ",failures," failures")
	if failures==0:print("CONTROL PASS")
	quit(1 if failures else 0)
