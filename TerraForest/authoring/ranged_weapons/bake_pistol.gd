# SPDX-License-Identifier: 0BSD
# Derive only the fitted assembly and two silent manual performances.
extends SceneTree

const Assembly=preload("weapon_hand_assembly.gd")
const Take=preload("voran_action.gd")
const Reload=preload("reload_action.gd")
const Writer=preload("korven_bake.gd")

var rifle:=false

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var output:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
	rifle="--weapon=korven" in OS.get_cmdline_user_args()
	var data:=Assembly.catalog()
	var spec:Dictionary=data.weapons.korven if rifle else data.weapons.voran
	if output.is_empty() or FileAccess.get_sha256(Assembly.HOME+data.source.file)!=data.source.sha256:
		quit(1)
		return
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	var file_name:String=spec.variants.iron if rifle else Take.FILE
	var stage:Node3D=load(Assembly.HOME+file_name).instantiate()
	root.add_child(stage)
	var ok:bool=stage.get_meta("survivor_sha256","")==data.source.sha256 and bake(stage,spec,data,output)
	stage.free()
	await process_frame
	if ok:
		var file:=load(output) as PackedScene
		ok=file!=null and ResourceLoader.get_dependencies(output).is_empty()
		if ok:
			var copy:=file.instantiate()
			var player:AnimationPlayer=copy.get_node("AnimationPlayer")
			ok=player.has_animation("Reload") and player.has_animation("Motion") and copy.find_child("FreshMagazine",true,false)!=null
			print("WEAPON runtime clips=",player.get_animation_list()," camera=",copy.get_meta("lens")," meshes=",copy.find_children("*","MeshInstance3D",true,false).size())
			copy.free()
	if ok:
		for script in ["selection.gd","weapon_view.gd"]:
			var identity:String="res://addons/addon_clyoan_weapons/"+script+".uid"
			if FileAccess.file_exists(identity):continue
			var file:=FileAccess.open(identity,FileAccess.WRITE)
			if not file:
				quit(1)
				return
			file.store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
			file.close()
	print("WEAPON ",("PASS" if ok else "FAIL")," bake")
	quit(0 if ok else 1)

func bake(stage:Node3D,spec:Dictionary,data:Dictionary,output:String)->bool:
	var reload:=Reload.new()
	if not reload.build(stage,rifle,true):return false
	var player:=reload.player
	player.stop()
	var clip:=player.get_animation(reload.title)
	clip.loop_mode=Animation.LOOP_NONE
	for i in range(clip.get_track_count()-1,-1,-1):
		if clip.track_get_path(i).get_name(0)!=reload.base.name:clip.remove_track(i)
	stage.name="KORVEN" if rifle else "VORAN"
	stage.set_meta("lens",reload.lens)
	stage.set_meta("eye",reload.cam.transform.affine_inverse())
	if rifle:
		var nozzle:=reload.base.find_child("Flash",true,false) as Node3D
		if not nozzle:return false
		stage.set_meta("muzzle",reload.base.to_local(nozzle.global_position))
		stage.set_meta("sights",PackedVector3Array([Vector3(0.,.135,.161),Vector3(0.,.14005,-.329)]))
		for id in ["Flash","SpentCase","SpentCaseB","SpareMagazine"]:
			var extra:=reload.base.find_child(id,true,false)
			if extra:extra.free()
	else:
		stage.set_meta("muzzle",Take.NOZZLE)
		stage.set_meta("sights",PackedVector3Array([Take.REAR,Take.FRONT]))
	if not Assembly._strip_stage(stage,spec,data.hand_nodes_relative_to_assembly):return false
	var library:=player.get_animation_library("")
	library.rename_animation(spec.animation,"Motion")
	if library.add_animation("Reload",clip)!=OK:return false
	var writer:=Writer.new()
	writer.stage.free()
	writer.player.free()
	writer.sound.free()
	writer.stage=stage
	var body:Node3D=reload.base.find_child("Housing",true,false) if rifle else reload.base.get_node("Pistol/Body")
	if not body or not batch_rigid(body):return false
	for motion:Animation in [player.get_animation("Motion"),clip]:
		for track in motion.get_track_count():
			var path:=motion.track_get_path(track)
			if not stage.has_node(NodePath(path.get_concatenated_names())):return false
	writer.set_owners(stage)
	for mesh:MeshInstance3D in stage.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.layers=1<<19
		if not mesh.mesh:continue
		for surface in mesh.mesh.get_surface_count():
			var material:=mesh.get_active_material(surface) as ShaderMaterial
			if not material or "first_person_depth_scale" in material.shader.code:continue
			var shader:=Shader.new()
			shader.code=material.shader.code.replace("void vertex() {","instance uniform float first_person_depth_scale = 1.0;\nvoid vertex() {\n    Z_CLIP_SCALE = first_person_depth_scale;")
			# Skip procedural folds and hair where their authored mask is zero.
			# Keep derivatives and all texture samples outside divergent branches.
			var code:=shader.code
			code=code.replace("float h = relief(p) * region * 1.08;",
				"float h = 0.; if (region > 0.) h = relief(p) * region * 1.08;")
			code=code.replace("float h = .83*knuckle(pos)*thumb*(1.-nail);",
				"float h = 0.; if (thumb > 0. && nail < 1.) h = .83*knuckle(pos)*thumb*(1.-nail);")
			code=code.replace("h = mix(h,thumb_lines(p),joint);",
				"if (joint > 0.) h = mix(h,thumb_lines(p),joint);")
			code=code.replace("h+=wrist(pad)*(1.-smoothstep(17.,29.,abs(dot(offset,cross(a,b)))));",
				"float weight_wrist = 1.-smoothstep(17.,29.,abs(dot(offset,cross(a,b)))); if (weight_wrist>0.) h+=wrist(pad)*weight_wrist;")
			code=code.replace("float hair = strand(", "if (arm>0.) { float hair = strand(")
			code=code.replace("float detail = dot(atlas,", "} float detail = dot(atlas,")
			shader.code=code
			material.shader=shader
	var packed:=PackedScene.new()
	return packed.pack(stage)==OK and ResourceSaver.save(packed,output,ResourceSaver.FLAG_COMPRESS)==OK

# Rigid children can share one surface per material and moving part. Keep
# every keyed node, both independent magazines and all skeletons intact.
func batch_rigid(body:Node3D)->bool:
	var moving:Array[Node3D]=[body,body.find_child("Slide",true,false),
		body.find_child("Control" if rifle else "Trigger",true,false),
		body.find_child("Magazine",true,false),body.find_child("FreshMagazine",true,false)]
	if not rifle:moving.append(body.get_node("Slide/Bridge"))
	if null in moving:return false
	var groups:={}
	var pieces:=body.find_children("*","MeshInstance3D",true,false)
	if body is MeshInstance3D:pieces.append(body)
	for mesh:MeshInstance3D in pieces:
		var parent:Node3D=mesh
		while parent and parent not in moving:parent=parent.get_parent_node_3d()
		if not parent or mesh.skin:return false
		if not groups.has(parent):groups[parent]={}
		var local:=parent.global_transform.affine_inverse()*mesh.global_transform
		for surface in mesh.mesh.get_surface_count():
			var material:=mesh.get_active_material(surface)
			if not groups[parent].has(material):
				var builder:=SurfaceTool.new()
				builder.begin(Mesh.PRIMITIVE_TRIANGLES)
				builder.set_material(material)
				groups[parent][material]=builder
			groups[parent][material].append_from(mesh.mesh,surface,local)
	for mesh:MeshInstance3D in pieces:
		mesh.mesh=null
		mesh.material_override=null
	for parent:Node3D in groups:
		var combined:=ArrayMesh.new()
		for builder:SurfaceTool in groups[parent].values():
			if builder.commit(combined)==null:return false
		var draw:=parent as MeshInstance3D
		if not draw:
			draw=MeshInstance3D.new()
			parent.add_child(draw)
		draw.mesh=combined
	for i in range(pieces.size()-1,-1,-1):
		var part:=pieces[i] as MeshInstance3D
		if part.mesh==null and not part.get_child_count():part.free()
	print("WEAPON rigid islands=",groups.size()," original meshes=",pieces.size())
	return true
