# SPDX-License-Identifier: 0BSD
# Compare the same static grip with the active and proposed survivor skin.
# This is an offline preview, with no shape code on the player or the prop.
extends "skin_review_pose.gd"

var survey:=PackedByteArray()
const VIEWS:=["First person","Thumb and wrist","Unlit skin","Forearm","Thumb side","Other side"]

func _initialize()->void:
	call_deferred("form_check")

func replace_prefix()->bool:
	var packet:=FileAccess.get_file_as_bytes(output.path_join("form.bin"))
	if packet.size()<69 or packet.size()>395*1024:return false
	var count:=packet.decode_u32(0)
	if count!=int(reader.data.palm[0]+reader.data.palm[1]):return false
	var prefix:=reader.blob.slice(0,count)
	if pixel_digest(prefix)!=packet.slice(4,36).hex_encode():return false
	var change:=packet.slice(68).decompress(count,FileAccess.COMPRESSION_DEFLATE)
	if change.size()!=count:return false
	var aligned:=count-count%4
	var words:=prefix.slice(0,aligned).to_int32_array()
	var patch:=change.slice(0,aligned).to_int32_array()
	for i in words.size():words[i]=words[i]^patch[i]
	prefix=words.to_byte_array()
	for i in range(aligned,count):prefix.append(reader.blob[i]^change[i])
	if pixel_digest(prefix)!=packet.slice(36,68).hex_encode():return false
	prefix.append_array(reader.blob.slice(count))
	reader.blob=prefix
	return true

func load_staged(path:String)->bool:
	if path!="res://.build/survivor_hand_release/survivor.glb":return false
	if not reader.read_current(FileAccess.get_file_as_bytes(path)):return false
	var count:=int(reader.data.palm[0]+reader.data.palm[1])
	print("ITEM saved hand ",pixel_digest(reader.blob.slice(0,count)))
	return true

func inspect_hand(rig:Rig,side:int,version:String)->void:
	var surface:=rig.skin.mesh.surface_get_arrays(0)
	verify(rig.layout.sealed(surface),"welded side "+str(side))
	var points:PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
	if side==0:
		var object_surface:=Surface.new()
		object_surface.capture(prop)
		var sampled:=Surface.MM*rig.transform*points
		survey.append_array(sampled.to_byte_array())
		for digit in [4,0]:
			var distances:=object_surface.section_report(sampled,rig,digit,range(rig.layout.rings[digit].size()))
			print("GAP ",version," support digit ",digit," to surface mm ",distances)
	var error:=section_error(rig,rig.original[Mesh.ARRAY_VERTEX],points)
	verify(error.x<.001 and error.y<.001,"digit sections "+str(side))
	for sample_points:PackedVector3Array in [rig.displayed,points]:
		var data:=Strain.measure(rig.layout,rig.original,sample_points)
		verify(not data.is_empty() and data.review.is_empty(),"strain "+version+" "+str(side))
		if data.is_empty():continue
		if not data.review.is_empty():print("REVIEW ",version," ",side," ",data.review," ",data.regions)
	var palm:=Strain.measure(rig.layout,rig.original,points)
	if not palm.is_empty():
		print("ITEM ",version," side=",side," section mm=",error," min palm area=",palm.regions.palm.area_min,
			" max thumb edge=",palm.regions.thumb.edge_max," wrist=",rig.wrist_degrees)

func take_panel(column:int,caption:String)->void:
	separate()
	for side in 2:inspect_hand(hands[side],side,caption)
	for row in VIEWS.size():
		var j:int=[0,1,1,2,3,5][row]
		var material:Material=hands[0].frozen
		if row==2:material=unlit
		hands[0].skin.material_override=material
		var rect:=select_camera(j)
		if row in [1,2]:rect=Rect2i(424,218,600,336)
		if row==3:rect=Rect2i(238,412,760,426)
		await draw_view(j,rect,caption+"   /   "+VIEWS[row],Vector2i(column,row))

func seated()->bool:
	args=initial_args.duplicate()
	var active:=preload("static_grips.gd")
	args.append_array(active.options())
	valid=true
	contact_static=true
	registered=active.registered(Profiles,["KORVEN"])
	strain_reader=Strain
	rigid_reader=preload("rigid_thumb.gd")
	if registered.is_empty():return false
	return assemble("korven_holo") and valid and hands.size()==2

func form_check()->void:
	initial_args=args.duplicate()
	var staged:="--proof" in args
	var path:=""
	for arg in args:
		if arg.begins_with("--hand-glb="):path=arg.trim_prefix("--hand-glb=")
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
	if output.is_empty() or not "--temporary" in args or (not staged and not "--form" in args) or not "--registered-static" in args:
		quit(2)
		return
	setup_stage()
	board_image=Image.create_empty(BASE.x*3,BASE.y*VIEWS.size(),false,Image.FORMAT_RGB8)
	if not reader.read_current():
		verify(false,"active GLB")
	else:
		var count:=0
		for trial in 3:
			if trial==2:
				var available:=load_staged(path) if staged else replace_prefix()
				if not available:
					verify(false,"review hand data")
					break
			var passed:=profile(true) if trial==0 else seated()
			if not passed:
				verify(false,"static contact "+str(trial))
				if hands.size()!=2:break
			await take_panel(trial,["Original grip","New grip","New grip and skin"][trial])
			count+=1
			for hand in hands:hand.free()
			hands.clear()
			prop.free()
		if count==3:
			evidence("form.jpg",690*1024)
			var out:=FileAccess.open(output.path_join("support.bin"),FileAccess.WRITE)
			verify(survey.size()==3*3087*12 and out!=null and out.store_buffer(survey),"support survey")
			if out:out.close()
		verify(count==3,"complete paired views")
	print("CONTROL ",checks," checks, ",failures," failures")
	if failures==0:print("CONTROL PASS")
	quit(1 if failures else 0)
