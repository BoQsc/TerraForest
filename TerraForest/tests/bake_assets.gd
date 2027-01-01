# SPDX-License-Identifier: 0BSD
extends SceneTree

const Pipeline=preload("res://tools/asset_pipeline.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if "--publish" in OS.get_cmdline_user_args():
		for source in ["tests/bake_assets.gd","tests/asset_presentations.gd","tests/clyoan_saved.gd","tools/asset_pipeline.gd","tools/pickup_meshes.gd","addons/tf_content/asset_library.gd","addons/addon_clyoan_weapons/world_model.gd"]:
			var uid:String="res://"+source+".uid"
			if not FileAccess.file_exists(uid):
				FileAccess.open(uid,FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	var pipeline:=Pipeline.new()
	var state:=pipeline.snapshot()
	var ok:=pipeline.current(state)
	if not ok and not state.is_empty() and "--publish" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		ok=await pipeline.publish(self,state)
	if not ok:
		printerr("STALE ASSET PUBLICATION ",pipeline.error)
		quit(1)
		return
	print("ASSET PUBLICATION current ",state.outputs.size())
	quit(0)
