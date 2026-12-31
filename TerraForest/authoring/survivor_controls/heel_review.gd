# SPDX-License-Identifier: 0BSD
# Compare the actual assembled hand with one offline bind-space trial.
extends "../ranged_weapons/fitted_review.gd"

const Edge=preload("palm_edge.gd")
const Names:=["KORVEN   /   support","Outer palm   /   loaded","Cup   /   before wrist bend","Empty   /   relaxed","Loaded   /   untextured"]
var header:=Label.new()
var warning:=Label.new()
var sheet:=Image.create_empty(1600,2500,false,Image.FORMAT_RGB8)
var original:={}
var okay:=true
var staged:=""
var measured:=false

func _initialize()->void:
	call_deferred("inspect_edge")

func label_for(node:Label,size:int,tint:Color)->void:
	root.add_child(node)
	node.add_theme_font_size_override("font_size",size)
	node.add_theme_color_override("font_color",tint)
	node.add_theme_color_override("font_outline_color",Color("131b23"))
	node.add_theme_constant_override("outline_size",6)

func take(which:int,trial:bool)->void:
	var focus:=Vector3(0,.038,-.16)
	var axis:=Vector3(.314,-.007,-.045)
	if which>0:
		focus=hands[0].transform*Vector3(-.04048,.04299,-.02509)
		axis*=.67 if which!=3 else 1.24
		if measured and which in [1,4]:
			focus=hands[0].transform*Vector3(-.037,.076,-.015)
			axis*=.77
	if which==4:
		var clay:=StandardMaterial3D.new()
		clay.albedo_color=Color(.5,.46,.41)
		clay.roughness=.8
		hands[0].skin.material_override=clay
	else:hands[0].skin.material_override=null
	if which in [2,3]:
		prop.hide()
		hands[1].hide()
		hands[0].skin.mesh=reader.hand(false,"Cup" if which==2 else "Relaxed")
	camera.fov=27.
	camera.look_at_from_position(focus+axis,focus,Vector3.UP)
	var corner:=Vector2i(138,190) if which==0 else Vector2i(240,110)
	var scale_factor:=root.get_visible_rect().size/Vector2(1280,720)
	header.scale=scale_factor
	warning.scale=scale_factor
	header.text=(("BAKED   " if staged else "TRIAL     ") if trial else "SAVED    ")+Names[which]
	header.position=(Vector2(corner)+Vector2(12,6))*scale_factor
	warning.position=(Vector2(corner)+Vector2(12,465))*scale_factor
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(img,Rect2i(corner,Vector2i(800,500)),Vector2i(800*int(trial),500*which))

func inspect_edge()->void:
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--hand-glb="):staged=arg.trim_prefix("--hand-glb=")
	measured="--contour" in args or "--proof" in args
	if measured:
		if ("--proof" in args)!=(staged!="") or not "--shaft-preview" in args:
			quit(2)
			return
		contact_static=true
		var constants:Script=Profiles
		registered=constants.get_script_constant_map()
	if output.is_empty() or not "--temporary" in args or not (measured or "--heel" in args) or not reader.read_current():
		quit(2)
		return
	root.add_child(stage)
	stage.add_child(camera)
	studio()
	label_for(header,22,Color.WHITE)
	label_for(warning,16,Color("ffd974"))
	warning.text="WARNING    NO REFERENCE OUTLINE   /   geometry study only"
	for run_id in 3:
		var trial:=run_id==2
		if trial and staged:
			if not reader.read_current(FileAccess.get_file_as_bytes(staged)):
				print("FAIL opening reviewed GLB")
				quit(1)
				return
			print("ITEM stage ",FileAccess.get_sha256(staged))
		elif trial and not Edge.preview(reader):
			print("FAIL shared palm validation")
			quit(1)
			return
		if trial and measured:
			var base:Dictionary=reader.data.hands.base
			var sample:=PackedByteArray()
			for key in ["v","n","uv","uv2"]:sample.append_array(reader.bytes(base[key]))
			if reader.bytes(base.uv2)!=reader.bytes(reader.data.hands.chart):okay=false
			print("ITEM canonical ",Reader.Packet.digest(sample))
			if not staged:
				var patch:=FileAccess.open(output.path_join("contour.bin"),FileAccess.WRITE)
				if not patch or not patch.store_buffer(sample):okay=false
				if patch:patch.close()
		for model:String in ["korven_holo","voran"]:
			valid=true
			print("ITEM assembly ",model," pass ",run_id)
			if not assemble(model):
				print("FAIL assembly ",model)
				quit(1)
				return
			if not valid:
				print("REVIEW ",model," fit failed pass ",run_id)
				okay=false
			for side in 2:
				var hand:=hands[side]
				var p:PackedVector3Array=hand.skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var key:=model+str(side)
				if not run_id:original[key]=p
				var previous:PackedVector3Array=original[key]
				var drift:=0.
				for i in p.size():
					if hand.layout.digit[i]>=0:
						drift=maxf(drift,previous[i].distance_to(p[i]))
				if drift>.000001 or (run_id==1 and p!=previous):
					print("FAIL changed digit or unstable baseline ",key," mm ",drift*1000.)
					okay=false
				if model=="korven_holo" and not side:
					print("ITEM loaded degrees ",Edge.angles(p)," digit drift mm ",drift*1000.)
					if trial and Edge.angles(p).y>=Edge.angles(previous).y:okay=false
			if model=="korven_holo" and run_id>0:
				for which in [0,1,4,2,3]:await take(which,trial)
			for hand in hands:hand.free()
			hands.clear()
			prop.free()
	var bytes:=sheet.save_jpg_to_buffer(.94)
	if bytes.size()>1152*1024:bytes=sheet.save_jpg_to_buffer(.82)
	var file:=FileAccess.open(output.path_join("heel.jpg"),FileAccess.WRITE)
	if not file or bytes.size()>1152*1024 or not file.store_buffer(bytes):okay=false
	if file:file.close()
	if okay:print("CONTROL PASS")
	quit(0 if okay else 1)
