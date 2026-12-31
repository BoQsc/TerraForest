# SPDX-License-Identifier: 0BSD
# Use the same GLB reader, lossless hand bake and parity checks as authoring.
extends "hand_parity.gd"

const Packet=preload("../lab_survivor/construction.gd")
const PACKAGE="res://addons/addon_character_calibration/anatomy/presentation.res"

func run()->void:
	var args:=OS.get_cmdline_user_args()
	var directory:=""
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):directory=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--presentation-stage="):stage=arg.trim_prefix("--presentation-stage=")
	if directory.is_empty() or not "--temporary" in args or (not stage.is_empty() and stage!="res://.build/survivor_player/presentation.res"):
		quit(2)
		return
	var path:=stage if not stage.is_empty() else PACKAGE
	results=FileAccess.open(directory.path_join("surface.csv"),FileAccess.WRITE)
	results.store_csv_line(["surface","vertices","max_normal_difference","mismatches"])
	var sha:=FileAccess.get_sha256(source)
	var construction:=Packet.extract(FileAccess.get_file_as_bytes(source))
	var base:=load(path) as MeshLibrary
	if not base or not base.has_meta("hands"):
		body.free()
		quit(1)
		return
	loaded=base.get_meta("hands")
	var body_sha:=Packet.digest(construction)
	expect(not construction.is_empty() and body_sha==base.get_meta("source_sha256",""),"regenerate body with existing bake_survivor when construction changes")
	var lab:=source.get_base_dir()
	for key:String in ["joint","neck","eye","lower","face","detail"]:
		var attr:=("shader" if key=="joint" else key)+"_sha256"
		var suffix:=".png" if key in ["face","detail"] else ".gdshader"
		expect(base.get_meta(attr,"")==FileAccess.get_sha256(lab.path_join(key+suffix)),key+" body input")
	var joint:Shader=base.get_item_mesh(base.find_item_by_name("UpperArmR")).surface_get_material(0).shader
	expect(joint.code==load(Body.STUDY_JOINT).code,"production joint is already baked")
	expect(base.get_meta("exact_head",false) and base.get_meta("relaxed_hands",false) and base.get_meta("fitted_trousers",false),"clothes and portrait")
	var baker:=Bake.new()
	var direct:=baker.build()
	if direct==null or failures:
		body.free()
		quit(1)
		return
	var skin:Mesh=base.get_item_mesh(base.find_item_by_name("HandR"))
	print("AUDIT glb ",sha," body ",body_sha)
	expect(loaded.get_meta("source_sha256","")==sha,"current GLB")
	expect(loaded.get_meta("construction_sha256","")==body_sha,"construction")
	var lower:Shader=base.get_item_mesh(base.find_item_by_name("Pelvis")).surface_get_material(0).shader
	expect(lower.code==load(Body.STUDY_TROUSERS).code,"production trousers are baked")
	for slot in loaded.get_item_list():
		var mesh:=loaded.get_item_mesh(slot)
		expect(mesh.get_meta("survivor_slot","")==loaded.get_item_name(slot),"slot identity")
		expect(mesh.surface_get_material(0).get_shader_parameter("cloth_or_skin")==skin.surface_get_material(0).get_shader_parameter("cloth_or_skin"),"shared skin")
	var control:=load("res://addons/addon_character_calibration/anatomy/survivor.res") as MeshLibrary
	if control.get_meta("source_sha256","")==body_sha:
		for i in base.get_item_list():
			var a:=base.get_item_mesh(i)
			var b:=control.get_item_mesh(control.find_item_by_name(base.get_item_name(i)))
			for surface in a.get_surface_count():
				expect(a.surface_get_arrays(surface)==b.surface_get_arrays(surface),base.get_item_name(i)+" body geometry")
	expect(loaded.get_meta("bake_sha256","")==FileAccess.get_sha256("res://authoring/survivor_controls/hand_bake.gd"),"generator identity")
	expect(loaded.get_meta("reader_sha256","")==FileAccess.get_sha256("res://authoring/lab_survivor/fitted.gd"),"reader identity")
	var slots:Dictionary=loaded.get_meta("slots")
	var items:Dictionary=loaded.get_meta("items")
	expect(slots.size()==38 and slots==direct.get_meta("slots"),"GLB slots")
	expect(items.size()==34 and items==direct.get_meta("items"),"inventory aliases")
	body._survivor.HandR=skin
	var canonical:=surfaces(direct)
	var exported:=surfaces(loaded)
	for key:String in canonical:
		verify_mesh(key,canonical[key],exported[key])
	expect(morphs==8,"all gestures and feed")
	# The comparison fixture never touches the selected gameplay meshes.
	var historical:=from_runtime()
	for key:String in canonical:
		var old:Mesh=historical[key]
		var fit:Mesh=canonical[key]
		expect(old.surface_get_arrays(0)[Mesh.ARRAY_INDEX]==fit.surface_get_arrays(0)[Mesh.ARRAY_INDEX],key+" topology from comparison rig")
		expect(old.get_blend_shape_count()==fit.get_blend_shape_count(),key+" retains live channels")
	if stage.is_empty():verify_player()
	body.free()
	results.close()
	print("AUDIT surfaces ",slots.size()," items ",items.size()," endpoints ",morphs," vertices ",count," largest normal ",largest_normal)
	print("CONTROL ","FAIL" if failures else "PASS"," checks=",checks)
	quit(1 if failures else 0)

func verify_player()->void:
	const Package=preload(LAB+"survivor_package.gd")
	var figure:=Body.new()
	root.add_child(figure)
	figure.construct()
	figure.survivor_library=Body.CURRENT
	expect(figure.use_survivor(true),"current survivor")
	var linked:=Hands.new(figure)
	expect(linked._layout==null and linked.current==Package.pose("RelaxedR"),"no refit")
	expect(figure.open_left_hand()==Package.pose("RelaxedL"),"left")
	expect(linked.shaft_guide()==Package.pose("PowerGripL"),"closed")
	expect(linked.sliding_grip().left==Package.pose("SlideL"),"feed")
	var standard:=linked.right_hand()
	for id:int in Package.items:
		expect(standard.posed(Standard.Form.CUP,id)==Package.library.get_item_mesh(Package.items[id]),"item "+str(id))
	for label:String in ["Fist","Point","Support","Pinch","Cradle","LeftPoint"]:
		var left:bool=label not in ["Fist","Point"]
		var kind:int=Straight.Shape.SUPPORT if label=="Cradle" else Straight.Shape.POINT if label=="LeftPoint" else Straight.Shape[label.to_upper()]
		var actual:=Straight.make_gesture(linked.rest.left if left else linked.rest.right,0,kind,label=="Cradle")
		expect(actual==Package.pose(label),label)
	figure.free()
