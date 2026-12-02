# SPDX-License-Identifier: 0BSD
extends SceneTree
func _initialize()->void:run.call_deferred()
func run()->void:
	var builder=preload("res://tools/compile_render_bake.gd").new()
	if not builder.begin():printerr(builder.error);quit(1);return
	if "--check-only" in OS.get_cmdline_user_args():
		print("RENDER_BAKE current=",builder.reused);quit(0 if builder.reused else 2);return
	if not builder.reused:
		while not builder.advance():await process_frame
	if not builder.publish():printerr(builder.error);quit(1);return
	print("RENDER_BAKE current=true reused=",builder.reused);quit()
