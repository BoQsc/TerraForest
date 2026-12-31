# SPDX-License-Identifier: 0BSD
# Finish the existing construction bake before its textures are compressed
# and released. One ResourceSaver operation, one dependency graph.
extends "res://tests/character_calibration.gd"
const Bake=preload("hand_bake.gd")
const STAGE:="res://.build/survivor_player/presentation.res"

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not ("--temporary" in args and "--player-bake" in args and "--presentation-stage="+STAGE in args):
		quit(2)
		return
	if "--study-survivor" in args or "--refresh-neck" in args or "--refresh-knees" in args:
		quit(2)
		return
	if not FileAccess.file_exists(STAGE) or "--rebuild-player-stage" in args:
		bake_survivor(STAGE,finish_player)
	var package:=load(STAGE) as MeshLibrary if FileAccess.file_exists(STAGE) else null
	var hands:MeshLibrary=package.get_meta("hands",null) if package else null
	check(hands!=null and hands.get_meta("source_sha256","")==FileAccess.get_sha256(SURVIVOR_SOURCE),"reopen complete package")
	if failures==0:
		for arg in args:
			if not arg.begins_with("--check-evidence-dir="):continue
			var file:=FileAccess.open(arg.trim_prefix("--check-evidence-dir=").path_join("surface.csv"),FileAccess.WRITE)
			file.store_csv_line(["body","fitted"])
			file.store_csv_line([package.get_meta("source_sha256"),hands.get_meta("source_sha256")])
			file.close()
		print("CONTROL PASS body=",package.get_item_list().size()," hands=",hands.get_item_list().size())
	quit(int(failures!=0))

func finish_player(package:MeshLibrary)->bool:
	var hands:=Bake.new().build()
	check(hands!=null,"GLB hand chart")
	if failures:return false
	hands.set_meta("construction_sha256",package.get_meta("source_sha256"))
	hands.set_meta("bake_sha256",FileAccess.get_sha256("res://authoring/survivor_controls/hand_bake.gd"))
	hands.set_meta("reader_sha256",FileAccess.get_sha256("res://authoring/lab_survivor/fitted.gd"))
	var material:ShaderMaterial=package.get_item_mesh(package.find_item_by_name("HandR")).surface_get_material(0)
	var skin:Texture2D=material.get_shader_parameter("cloth_or_skin")
	# Bundle one local shader. A file-backed shader inside a nested library
	# otherwise serializes as an unresolved external reference when bundled.
	var shader:=Shader.new()
	shader.code=Bake.Reader.ShaderSource.code
	for i in hands.get_item_list():
		var mesh:=hands.get_item_mesh(i)
		mesh.surface_get_material(0).shader=shader
		mesh.surface_get_material(0).set_shader_parameter("cloth_or_skin",skin)
		mesh.set_meta(&"survivor_slot",hands.get_item_name(i))
	package.set_meta("hands",hands)
	return true
