# SPDX-License-Identifier: 0BSD
## Offline build from the pinned CC0 sources. Never import the authoring tree at startup.
extends SceneTree
const OUT := "res://addons/structures/props/"
const LIB := "res://authoring/clyoan/"
const SUV := "res://addons/tf_ranger/assets/SUV.scn"
var nodes := {}
var state: GLTFState
var model: Node3D
var materials := {}
var outputs := {}

func _initialize() -> void:
	if not "--publish" in OS.get_cmdline_user_args() or not "--isolated-render" in OS.get_cmdline_user_args():
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	furniture("table","Walnut-Table-05",Vector3(1.6,.8,.9))
	furniture("chair","Walnut-Chair-01B",Vector3(.48,.98,.48))
	furniture("shelf","Library-Bookcase-04",Vector3(1.2,1.8,.4))
	door()
	chest()
	vehicle()
	model.free()
	if outputs.size()!=12:
		push_error("Incomplete runtime art")
		quit(1)
		return
	FileAccess.open(OUT+"manifest.json",FileAccess.WRITE).store_string(JSON.stringify({
		"builder":FileAccess.get_sha256(get_script().resource_path),
		"hinge":FileAccess.get_sha256(OUT+"hinge.json"),
		"catalog":FileAccess.get_sha256(LIB+"catalog.json"),
		"outputs":outputs},"  ")+"\n")
	print("WORLD_ART baked ",outputs.size())
	quit()

func save(asset: Resource, path: String) -> void:
	if ResourceSaver.save(asset,path,ResourceSaver.FLAG_COMPRESS)!=OK:
		push_error("Cannot publish "+path)
		quit(1)
		return
	outputs[path] = FileAccess.get_sha256(path)
	asset.take_over_path(path)

func scene(rig: Node3D, path: String, curves := {}) -> void:
	var packed := PackedScene.new()
	for child: Node in rig.find_children("*","",true,false):
		child.owner = rig
	if packed.pack(rig)!=OK:
		push_error("packing "+path)
		quit(1)
		return
	for key in curves:
		packed.set_meta(key,PackedFloat32Array(curves[key]))
	save(packed,path)
	rig.free()

func source(id: String, animated := false, car := false) -> void:
	if is_instance_valid(model):
		model.free()
	materials.clear()
	var path := LIB+("vehicles/Vehicles/" if car else "props/Assets/")+id+"/"+id+("-Animated" if animated else "")+".glb"
	var doc := GLTFDocument.new()
	state = GLTFState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	if doc.append_from_file(path,state)!=OK:
		push_error("Cannot read "+path)
		quit(1)
		return
	model = doc.generate_scene(state,60,false,false)
	root.add_child(model)
	print("Import ",id)
	var clean := RegEx.create_from_string("[^a-zA-Z0-9]")
	nodes.clear()
	var indexed := {}
	for node: Node in model.find_children("*","Node3D",true,false):
		indexed[clean.sub(node.name,"",true)] = node
	for i in state.json.nodes.size():
		var key := clean.sub(state.json.nodes[i].name,"",true)
		if indexed.has(key):
			nodes[i] = indexed[key]
		else:
			print("Unresolved ",i," ",key," among ",indexed.keys().slice(0,5))

func part(i: int) -> Node3D:
	return nodes.get(i)

func surface(m: StandardMaterial3D) -> StandardMaterial3D:
	# Both SUV paint shaders reference the same base/normal/ORM atlas.
	var glass := m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var key := "glass" if glass else "solid"
	if materials.has(key):
		return materials[key]
	var result := m.duplicate() as StandardMaterial3D
	if glass:
		result.albedo_color = Color(.22,.31,.36,.48)
		result.roughness = .17
		result.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		var images := {}
		for channel: String in ["albedo_texture","normal_texture","metallic_texture","roughness_texture","ao_texture"]:
			var tex: Texture2D = result.get(channel)
			if not tex:
				continue
			if not images.has(tex):
				var image := tex.get_image()
				if image.is_compressed():
					image.decompress()
				var size := mini(image.get_width(),1024)
				image.convert(Image.FORMAT_RGB8)
				image.resize(size,size,Image.INTERPOLATE_LANCZOS)
				image.generate_mipmaps(channel=="normal_texture")
				image.compress(Image.COMPRESS_S3TC)
				images[tex] = ImageTexture.create_from_image(image)
			result.set(channel,images[tex])
	materials[key] = result
	return result

func merged(parts: Array, fit: Transform3D) -> ArrayMesh:
	var builders := {}
	for p: MeshInstance3D in parts:
		for i in p.mesh.get_surface_count():
			var m := surface(p.mesh.surface_get_material(i))
			if not builders.has(m):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_material(m)
				builders[m] = st
			builders[m].append_from(p.mesh,i,fit*p.global_transform)
	var combined := ArrayMesh.new()
	for st: SurfaceTool in builders.values():
		st.index()
		st.optimize_indices_for_cache()
		st.commit(combined)
	return lods(combined)

func lods(combined: ArrayMesh) -> ArrayMesh:
	var imported := ImporterMesh.from_mesh(combined)
	imported.generate_lods(60,60,[])
	return imported.get_mesh()

func bounds(node: MeshInstance3D, fit := Transform3D.IDENTITY) -> AABB:
	return (fit*node.global_transform)*node.get_aabb()

func mapping(box: AABB, target: AABB, turn: bool) -> Transform3D:
	var scale := target.size / box.size
	if turn:
		scale *= Vector3(-1,1,-1)
	return Transform3D(Basis.from_scale(scale),target.get_center()-box.get_center()*scale)

func furniture(key: String, id: String, size: Vector3) -> void:
	source(id)
	var parts := model.find_children("*","MeshInstance3D",true,false)
	var box := bounds(parts[0])
	for p in parts:
		box = box.merge(bounds(p))
	var fit := mapping(box,AABB(-size*Vector3(.5,0,.5),size),key!="table")
	var mesh := merged(parts,fit)
	var boxes: Array[AABB] = []
	match key:
		"table":
			for i in [8,0,1,2,3]:
				boxes.append(bounds(part(i),fit))
		"chair":
			var seat := bounds(part(16),fit)
			var back := bounds(part(4),fit)
			for i in range(5,12):
				back = back.merge(bounds(part(i),fit))
			for i in range(12,16):
				var leg := bounds(part(i),fit)
				if i>=14:
					back = back.merge(AABB(Vector3(leg.position.x,seat.end.y,leg.position.z),Vector3(leg.size.x,leg.end.y-seat.end.y,leg.size.z)))
					leg.size.y = seat.position.y-leg.position.y
					leg.size.z = .065
					leg.position.z = seat.end.z-.065
				boxes.append(leg)
			boxes.append_array([seat,back])
		"shelf":
			for i in [0,1,6,7,8,9,10,11,12]:
				boxes.append(bounds(part(i),fit))
			for i in [2,3]:
				boxes.append(bounds(part(i),fit).merge(bounds(part(i+2),fit)))
	mesh.set_meta("collision_boxes",boxes)
	save(mesh,OUT+key+".res")

func visual(rig: Node3D, label: String, mesh: Mesh, position := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position = position
	rig.add_child(node)
	return node

func door() -> void:
	source("Walnut-Door-03",true)
	var src := model.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	src.assigned_animation = src.get_animation_list()[0]
	src.seek(0,true)
	var leaf := bounds(part(3))
	var fit := mapping(leaf,AABB(Vector3(0,0,-.038),Vector3(1,2.2,.076)),true)
	var fixed := [part(3),part(4),part(7)]
	var mesh := merged(fixed+[part(6),part(8)],fit)
	var rig := Node3D.new()
	rig.name = "DoorMotion"
	visual(rig,"Leaf",merged(fixed,fit))
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	rig.add_child(player)
	var lib := AnimationLibrary.new()
	var curves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT+"hinge.json"))
	var lever := part(2)
	var latch := part(5)
	var handle_origin := fit*lever.global_position
	var latch_origin := fit*latch.global_position
	var lever_start := lever.quaternion
	var latch_start := latch.position
	visual(rig,"BothLevers",merged([part(6)],Transform3D(Basis.IDENTITY,-handle_origin)*fit),handle_origin)
	visual(rig,"Latch",merged([part(8)],Transform3D(Basis.IDENTITY,-latch_origin)*fit),latch_origin)
	for clip: String in ["Open","Close"]:
		var animation := Animation.new()
		animation.length = curves[clip.to_lower()+"_curve"][-2]
		var handle_track := animation.add_track(Animation.TYPE_ROTATION_3D)
		var latch_track := animation.add_track(Animation.TYPE_POSITION_3D)
		animation.track_set_path(handle_track,"BothLevers")
		animation.track_set_path(latch_track,"Latch")
		# Sample in hinge space. The native hinge is the only owner of leaf yaw.
		for frame in 61:
			var u := frame/60.0
			src.seek(4.0*u+(0 if clip=="Open" else 4),true)
			var delta := lever.quaternion*lever_start.inverse()
			var turn := Quaternion(Vector3.UP,PI)
			animation.rotation_track_insert_key(handle_track,u*animation.length,turn*delta*turn.inverse())
			animation.position_track_insert_key(latch_track,u*animation.length,latch_origin+fit.basis*(latch.position-latch_start))
		lib.add_animation(clip,animation)
	player.add_animation_library("",lib)
	save(materials.solid,OUT+"walnut.res")
	save(mesh,OUT+"door.res")
	scene(rig,OUT+"door_motion.scn",curves)

# Hand-built cedar coffer. Closed and articulated forms come from the same
# boards. Faces use the length of each board as the grain direction.
var wood := StandardMaterial3D.new()
var boards := SurfaceTool.new()
var cedar := Color("bd7646")
var iron := Color("39414b")
var brass := Color("edb36b")
var hinge := Vector3(0,.686,-.30)

func board(center: Vector3, size: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	var upright := size.y>maxf(size.x,size.z)
	var along_z := size.z>size.x and not upright
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		var v: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		var uv := Vector2(v.z if along_z else v.x,v.y+center.y)
		if upright:
			uv = Vector2(v.y,v.x+v.z)
		elif absf(arrays[Mesh.ARRAY_NORMAL][i].y)>.5:
			uv.y = v.x if along_z else v.z
		boards.set_normal(arrays[Mesh.ARRAY_NORMAL][i])
		boards.set_color(color.srgb_to_linear())
		boards.set_uv(uv+Vector2(center.y,center.x))
		boards.add_vertex(center+v)

func finish_boards() -> ArrayMesh:
	boards.index()
	boards.set_material(wood)
	var result := boards.commit()
	boards.clear()
	boards.begin(Mesh.PRIMITIVE_TRIANGLES)
	return lods(result)

func chest() -> void:
	var grain := FastNoiseLite.new()
	grain.seed = 380
	grain.frequency = .06
	var pixels := Image.create_empty(256,256,false,Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var warp := grain.get_noise_2d(x*.9,y*.15)*3.0
			var shade := .88+.10*grain.get_noise_2d(x*.22,(y+warp)*8)+.035*sin((y+warp)*1.3)
			pixels.set_pixel(x,y,Color(shade,shade,shade))
	pixels.generate_mipmaps()
	wood.albedo_texture = ImageTexture.create_from_image(pixels)
	wood.vertex_color_use_as_albedo = true
	wood.roughness = .58
	boards.begin(Mesh.PRIMITIVE_TRIANGLES)
	board(Vector3(0,.065,.02),Vector3(1.17,.08,.742),cedar.darkened(.24))
	for side in [-1,1]:
		for row in 4:
			var y := .156+.133*row
			var stain := cedar.darkened([.09,.025,.13,.06][row])
			board(Vector3(0,y,.02+side*.348),Vector3(1.16,.13,.045),stain)
			board(Vector3(side*.556,y,.02),Vector3(.048,.13,.65),stain)
		for edge in [-1,1]:
			board(Vector3(side*.536,.31,.02+edge*.332),Vector3(.097,.62,.086),cedar.darkened(.28))
			board(Vector3(side*.378,.342,.02+edge*.377),Vector3(.063,.56,.014),iron)
			for y in [.115,.55]:
				board(Vector3(side*.378,y,.02+edge*.388),Vector3(.021,.021,.012),brass)
		# End grips, bottom shoe and front lock plate.
		board(Vector3(side*.594,.402,.02),Vector3(.032,.036,.238),iron)
		for end in [-1,1]:
			board(Vector3(side*.585,.39,.02+end*.107),Vector3(.021,.085,.043),brass)
	board(Vector3(0,.06,.02),Vector3(1.194,.047,.769),iron)
	board(Vector3(0,.53,.398),Vector3(.146,.145,.018),iron)
	board(Vector3(0,.513,.411),Vector3(.065,.068,.017),brass)
	board(Vector3(0,.511,.42),Vector3(.012,.036,.002),iron)
	var base := finish_boards()
	for row in 6:
		board(Vector3(0,.673,-.305+.13*row),Vector3(1.19,.095,.128),cedar.darkened(.035*(row%3)))
	for s in [-1,1]:
		board(Vector3(.378*s,.733,.02),Vector3(.063,.031,.79),iron)
		board(Vector3(0,.663,.02+s*.389),Vector3(1.2,.082,.018),cedar.darkened(.25))
		board(Vector3(.575*s,.672,.02),Vector3(.054,.115,.777),cedar.darkened(.16))
		for edge in [-1,1]:
			board(Vector3(.378*s,.68,.02+edge*.394),Vector3(.063,.119,.012),iron)
			board(Vector3(.378*s,.682,.02+edge*.4),Vector3(.022,.022,.005),brass)
	board(Vector3(0,.62,.407),Vector3(.074,.131,.021),brass)
	var lid := finish_boards()
	boards.append_from(base,0,Transform3D.IDENTITY)
	boards.append_from(lid,0,Transform3D.IDENTITY)
	var mesh := finish_boards()
	var rig := Node3D.new()
	rig.name = "Chest"
	visual(rig,"Base",base)
	var pivot := Node3D.new()
	pivot.position = hinge
	pivot.name = "Hinge"
	rig.add_child(pivot)
	visual(pivot,"Lid",lid,-hinge)
	save(wood,OUT+"cedar.res")
	save(mesh,OUT+"chest.res")
	scene(rig,OUT+"chest_motion.scn")

# Bind SUV 06 to the existing axle, suspension and damage routines. The
# authoring roll and steering tracks are replaced by physical wheel motion.
func vehicle() -> void:
	source("SUV-06",true,true)
	var rig := Node3D.new()
	rig.name = "SUV"
	var front := part(12).global_position
	var rear := part(37).global_position
	var sx := 2.726/(front.x-rear.x)
	var sy := .466/.416
	var fit := Transform3D(Basis.from_scale(Vector3(sx,sy,1)/4.5),
		Vector3(1.4279-sx*front.x,-.25-sy*front.y-.575865385,0)/4.5)
	print("SUV hubs ",front," ",rear," fitted hinge ",fit*part(7).global_position)
	var wheels := {12:"Wheel_Front_Left",14:"Wheel_Front_Right",37:"Wheel_Rear_Left",39:"Wheel_Rear_Right"}
	for i: int in wheels:
		var wheel := part(i)
		var center := wheel.global_position
		var scale := Basis.from_scale(Vector3(sy,sy,1)/4.5)
		visual(rig,wheels[i],merged([wheel],Transform3D(scale,-(scale*center))))
	var groups := {
		"Door_Front_Left":[13,16,33],
		"Door_Front_Right":[15,34],
		"Door_Rear_Left":[38],
		"Door_Rear_Right":[40],
		"Hood":[24],
		"Front_fascia_and_lights":[22,31,32],
		"Front_bumper_winch_and_guard":[4],
		"Rear_bumper_and_spare_carrier":[41],
		"Body_shell":[1,2,3,29,35,36,42,47],
		"Cabin":[5,6,11,48],
		"Glass":[17,18,19,20,21,27,28,30,49]}
	var used := wheels.keys()
	for group: String in groups:
		var nodes := []
		for i: int in groups[group]:
			nodes.append(part(i))
			used.append(i)
		var offset := -(fit*part(7).global_position) if group=="Door_Front_Left" else Vector3.ZERO
		visual(rig,group,merged(nodes,Transform3D(Basis.IDENTITY,offset)*fit))
	for i in state.get_nodes().size():
		if nodes.get(i) is MeshInstance3D and i not in used:
			push_error("Unbound SUV mesh "+str(part(i).name))
	save(materials.solid,SUV.get_base_dir()+"/paint.res")
	save(materials.glass,SUV.get_base_dir()+"/glass.res")
	scene(rig,SUV)
