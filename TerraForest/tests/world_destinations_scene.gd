# SPDX-License-Identifier: 0BSD
extends SceneTree
func _initialize()->void:run.call_deferred()
func capture(name:String)->void:
 if DisplayServer.get_name()=="headless":return
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--check-evidence-dir="):
   await RenderingServer.frame_post_draw
   var path:=arg.trim_prefix("--check-evidence-dir=").path_join(name+".png")
   if root.get_texture().get_image().save_png(path)!=OK:push_error("Cannot save "+path)
   return
func run()->void:
 var game=load("res://demo/world.tscn").instantiate();game.temporary_world=true;game.max_fps=60;game.background_fps=60;root.add_child(game)
 var deadline:=Time.get_ticks_msec()+90000
 while game.loading_active and Time.get_ticks_msec()<deadline:await process_frame
 if game.loading_active:quit(1);return
 var menu=game.session_menu
 menu.show_page("World")
 for frame in 3:await process_frame
 var view=menu.pages.World.get_child(0)
 var buttons=view.find_children("*","Button",true,false)
 var ok:bool=view.destinations.size()==10 and not menu.developer and buttons.size()==10 and buttons.all(func(button):return button.text=="Track")
 var original:Vector3=game.player.position
 buttons[1].pressed.emit()
 ok=ok and game.destination_guide.destination.title==view.destinations[1].title and not game.loading_active and game.player.position==original and not menu.visible_ui()
 game.destination_guide.refresh()
 ok=ok and game.destination_guide.panel.visible and not game.destination_guide.timer.is_stopped()
 await capture("world_destination_guide")
 menu.show_page("World");game.destination_guide.refresh()
 ok=ok and not game.destination_guide.panel.visible
 for control:Button in view.find_children("*","Button",true,false):
  if control.text.begins_with("Stop tracking:"):control.pressed.emit();break
 ok=ok and game.destination_guide.destination.is_empty() and game.destination_guide.timer.is_stopped()
 menu.toggle_developer();menu.show_page("Session");menu.show_page("World")
 for frame in 3:await process_frame
 buttons=view.find_children("*","Button",true,false)
 ok=ok and menu.developer and buttons.size()==2*view.destinations.size()
 for i in view.destinations.size():
  if 2*i+1>=buttons.size():break
  var teleport:Button=buttons[2*i]
  var track:Button=buttons[2*i+1]
  ok=ok and teleport.text=="Teleport" and not teleport.disabled and track.text=="Track"
  ok=ok and teleport.get_parent()==track.get_parent() and teleport.get_rect().end.x<=track.position.x
 await capture("world_destinations_menu")
 var target:Vector3=view.destinations[1].position
 if buttons.size()>2:
  var center:Vector2=buttons[2].get_global_rect().get_center()
  for pressed in [true,false]:
   var click:=InputEventMouseButton.new()
   click.position=center;click.global_position=center;click.button_index=MOUSE_BUTTON_LEFT;click.pressed=pressed
   root.push_input(click,true)
 ok=ok and game.loading_active and not menu.visible_ui()
 deadline=Time.get_ticks_msec()+60000
 while game.loading_active and Time.get_ticks_msec()<deadline:await process_frame
 ok=ok and not game.loading_active and Vector2(game.player.position.x-target.x,game.player.position.z-target.z).length()<2
 print("WORLD_DESTINATIONS_SCENE failures=",0 if ok else 1," arrived=",game.player.position," expected=",target)
 game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();await process_frame;quit(0 if ok else 1)
