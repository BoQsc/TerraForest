# SPDX-License-Identifier: 0BSD
extends CanvasLayer
const Mouse=preload("res://addons/world_runtime/mouse_ownership.gd")
const Survey=preload("res://addons/world_runtime/survey_cache.gd")
const Layout=preload("res://addons/volumetric_terrain/generated_layout.gd")
const Markers=preload("res://addons/player_runtime/map_markers.gd")
const Compass=preload("res://addons/player_runtime/compass.gd")
const Focus=preload("res://addons/player_runtime/text_input_focus.gd")
class IconChoice extends Button:
 var choice:int
 func _draw()->void:
  var tint:=Color("92ffdc") if button_pressed else Color("d0dfdf")
  if button_pressed:
   draw_rect(Rect2(Vector2.ONE,size-Vector2(2,2)),tint,false,2)
  Compass.pin_icon(self,size*.5,choice,tint)
var game:Node
var opened:=false
var embedded:=false
var close_button:Button
var trader_button:Button
var layout_queued:=false
var warming:=false
var warm_key:=""
var awaiting_pages:=false
var warm_started:=0
var warm_error:=""
var panel:PanelContainer
var view:Control
var status:Label
var position_label:Label
var travel_hint:Label
var destination_list:VBoxContainer
var destination_scroll:ScrollContainer
var destination_picker:OptionButton
var map_help:Label
var texture:ImageTexture
var key:=""
var worker:Thread
var job_key:=""
var last_profile:Dictionary={}
var builds:=0
var roads:Array[Dictionary]=[]
var places:Array[Dictionary]=[]
var deposits:Array[Dictionary]=[]
var show_deposits:=false
var show_roads:=false
var show_places:=false
var show_grid:=false
var timer:Timer
var updates:Node
var water_survey:Node
var model_survey:Node
var block_survey:Node
var context_menu:PanelContainer
var context_content:VBoxContainer
var context_actions:Dictionary={}
var context_point:=Vector2.ZERO
var context_marker:=0
var marker_list:OptionButton
var marker_name:LineEdit
var icon_choices:ButtonGroup
func _ready()->void:
 layer=50
 updates=preload("res://addons/world_runtime/survey_updates.gd").new();updates.atlas=self;add_child(updates)
 water_survey=preload("res://addons/world_runtime/survey_water.gd").new();water_survey.atlas=self;add_child(water_survey)
 block_survey=preload("res://addons/world_runtime/survey_blocks.gd").new();block_survey.atlas=self;add_child(block_survey)
 model_survey=preload("res://addons/world_runtime/survey_models.gd").new();model_survey.atlas=self;add_child(model_survey)
 panel=PanelContainer.new();panel.position=Vector2(100,50);panel.size=Vector2(1720,980);add_child(panel)
 panel.minimum_size_changed.connect(queue_layout)
 var style:=StyleBoxFlat.new();style.bg_color=Color("12262b")
 for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:style.set_content_margin(side,22)
 panel.add_theme_stylebox_override("panel",style)
 var root:=VBoxContainer.new();root.add_theme_constant_override("separation",12);panel.add_child(root)
 var header:=HBoxContainer.new();root.add_child(header)
 var title:=Label.new();title.text="WORLD MAP / REGIONAL SURVEY";title.add_theme_font_size_override("font_size",26);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
 close_button=add_button(header,"Close  ·  M / Esc",func():set_open(false))
 var columns:=HBoxContainer.new();columns.add_theme_constant_override("separation",20);columns.size_flags_vertical=Control.SIZE_EXPAND_FILL;root.add_child(columns)
 view=preload("res://addons/world_runtime/world_map_view.gd").new();view.atlas=self;view.custom_minimum_size=Vector2(1100,790);view.size_flags_horizontal=Control.SIZE_EXPAND_FILL;view.size_flags_vertical=Control.SIZE_EXPAND_FILL;columns.add_child(view)
 var sidebar:=VBoxContainer.new();sidebar.custom_minimum_size.x=340;sidebar.add_theme_constant_override("separation",12);columns.add_child(sidebar)
 position_label=add_label(sidebar,"")
 var buttons:=HBoxContainer.new();sidebar.add_child(buttons)
 add_button(buttons,"Find me",view.follow_player);add_button(buttons,"Whole world",view.overview)
 trader_button=add_button(buttons,"Trader",find_trader)
 trader_button.tooltip_text="Center the map on the trader and start guidance"
 var zoom_row:=HBoxContainer.new();sidebar.add_child(zoom_row)
 add_button(zoom_row,"− Zoom",func():view.set_zoom(view.zoom/1.5,view.size*0.5));add_button(zoom_row,"+ Zoom",func():view.set_zoom(view.zoom*1.5,view.size*0.5))
 map_help=add_label(sidebar,"Drag to pan · Wheel to zoom\nRight-click to place or edit markers\nNorth is up · Mint arrow: you")
 view.tooltip_text=map_help.text
 var overlays:=HBoxContainer.new();sidebar.add_child(overlays)
 for item:Array in [["Roads","show_roads","Overlay planned routes in gold; actual road surfaces remain visible when off"],["Minerals","show_deposits","Overlay mineral location symbols; visible stones keep their natural material colors"],["Places","show_places","Overlay public place names; your tracked destination stays visible"],["Grid","show_grid","Overlay coordinate lines"]]:
  var toggle:=CheckBox.new();toggle.text=item[0];toggle.name=item[1];toggle.tooltip_text=item[2];overlays.add_child(toggle)
  toggle.toggled.connect(func(value:bool):set(item[1],value);view.queue_redraw())
 travel_hint=add_label(sidebar,"");travel_hint.add_theme_color_override("font_color",Color("9cffe0"))
 add_label(sidebar,"MY MARKERS").add_theme_font_size_override("font_size",18)
 marker_list=OptionButton.new();marker_list.custom_minimum_size.y=38;sidebar.add_child(marker_list)
 marker_list.fit_to_longest_item=false;marker_list.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 marker_list.item_selected.connect(func(index:int):
  var identity:=marker_list.get_item_id(index)
  if identity==0:game.destination_guide.clear()
  else:game.destination_guide.track(game.map_markers.describe(identity))
  view.queue_redraw())
 add_label(sidebar,"PUBLIC DESTINATIONS").add_theme_font_size_override("font_size",18)
 var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;sidebar.add_child(scroll);destination_scroll=scroll
 destination_list=VBoxContainer.new();destination_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(destination_list)
 destination_picker=OptionButton.new();destination_picker.custom_minimum_size.y=42;destination_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL;destination_picker.fit_to_longest_item=false;destination_picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;sidebar.add_child(destination_picker);destination_picker.hide()
 destination_picker.item_selected.connect(func(index:int):
  if index>=0 and index<places.size():game.destination_guide.track(places[index]);view.queue_redraw())
 add_button(sidebar,"Stop tracking",func():game.destination_guide.clear();view.queue_redraw())
 status=add_label(root,"Survey preparing…")
 timer=Timer.new();timer.wait_time=0.2;timer.timeout.connect(update_position);add_child(timer)
 context_menu=PanelContainer.new();context_menu.name="MapContextMenu";context_menu.custom_minimum_size.x=270;add_child(context_menu)
 var context_style:=StyleBoxFlat.new();context_style.bg_color=Color("10282c")
 for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:context_style.set_content_margin(side,8)
 context_menu.add_theme_stylebox_override("panel",context_style)
 context_content=VBoxContainer.new();context_content.add_theme_constant_override("separation",6);context_menu.add_child(context_content);context_menu.hide()
 game.map_markers.changed.connect(markers_changed);markers_changed()
 panel.hide();set_process(false)
func markers_changed()->void:
 if marker_list==null:return
 marker_list.clear();marker_list.add_item("No active marker",0)
 for marker:Dictionary in game.map_markers.markers:
  marker_list.add_item("%s  ·  %s"%[Markers.title(marker),Markers.ICONS[marker.icon]],marker.id)
  if marker.id==game.map_markers.active_id:marker_list.select(marker_list.item_count-1)
 context_menu.hide();view.queue_redraw()
func _marker_form()->void:
 var existing:Dictionary=game.map_markers.find(context_marker)
 var selected:int=existing.get("icon",0)
 var heading:=add_label(context_content,"New marker" if existing.is_empty() else "Edit marker")
 heading.autowrap_mode=TextServer.AUTOWRAP_OFF
 heading.add_theme_font_size_override("font_size",19)
 marker_name=LineEdit.new()
 Focus.configure(marker_name)
 marker_name.custom_minimum_size=Vector2(314,40)
 marker_name.placeholder_text="Marker %d"%(game.map_markers.next_id if existing.is_empty() else context_marker)
 marker_name.max_length=Markers.NAME_LENGTH
 marker_name.text=existing.get("label","")
 marker_name.tooltip_text="Optional name · Leave blank for the marker number"
 marker_name.text_changed.connect(func(value:String):
  if value.to_utf8_buffer().size()>Markers.NAME_BYTES:
   marker_name.text=Markers.clean_label(value);marker_name.caret_column=marker_name.text.length())
 marker_name.text_submitted.connect(func(_value:String):context_action("mark" if context_marker==0 else "save"))
 context_content.add_child(marker_name)
 var caption:=add_label(context_content,"Icon  ·  "+Markers.ICONS[selected])
 caption.autowrap_mode=TextServer.AUTOWRAP_OFF
 caption.add_theme_color_override("font_color",Color("9cffe0"))
 var row:=HBoxContainer.new();context_content.add_child(row)
 icon_choices=ButtonGroup.new()
 for index in Markers.ICONS.size():
  var button:=IconChoice.new()
  button.choice=index;button.toggle_mode=true;button.button_group=icon_choices
  button.focus_mode=Control.FOCUS_NONE;button.custom_minimum_size=Vector2(40,40)
  button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  button.tooltip_text=Markers.ICONS[index];button.accessibility_name=button.tooltip_text
  row.add_child(button);button.button_pressed=index==selected
 icon_choices.pressed.connect(func(button:BaseButton):caption.text="Icon  ·  "+button.tooltip_text)
func open_context(point:Vector2)->void:
 context_menu.hide()
 if not opened or not Rect2(Vector2.ZERO,view.size).has_point(point):return
 context_point=view.map_to_world(point)
 if not game.map_markers.valid_point(context_point):return
 context_marker=view.marker_at(point);context_actions.clear()
 for child in context_content.get_children():context_content.remove_child(child);child.queue_free()
 _marker_form()
 if context_marker==0:
  var social:RefCounted=game.player_hud.get("social")
  var sharing:bool=social!=null and social.party(social.local_id())!=0
  context_actions.mark=add_button(context_content,"Place party marker and navigate" if sharing else "Place marker and navigate",context_action.bind("mark"))
  context_actions.mark.disabled=game.map_markers.markers.size()>=game.map_markers.LIMIT
  context_actions.mark.tooltip_text="Up to 64 saved markers per world"
 else:
  context_actions.save=add_button(context_content,"Save changes",context_action.bind("save"))
  var action:="untrack" if game.map_markers.active_id==context_marker else "track"
  context_actions[action]=add_button(context_content,"Stop navigating" if action=="untrack" else "Navigate to marker",context_action.bind(action))
  context_actions.remove=add_button(context_content,"Remove marker",context_action.bind("remove"))
 context_menu.show();context_menu.reset_size()
 context_menu.position=(view.get_global_transform_with_canvas()*point).clamp(Vector2(8,8),get_viewport().get_visible_rect().size-context_menu.size-Vector2(8,8))
func context_action(action:String)->void:
 if not opened or not context_menu.visible or game.loading_active or game.shutdown_requested:return
 match action:
  "mark":
   if context_actions.mark.disabled:return
   game.map_markers.mark(context_point,marker_name.text,icon_choices.get_pressed_button().choice)
  "save":game.map_markers.customize(context_marker,marker_name.text,icon_choices.get_pressed_button().choice)
  "track":game.destination_guide.track(game.map_markers.describe(context_marker))
  "untrack":game.destination_guide.clear()
  "remove":game.map_markers.unmark(context_marker)
 context_menu.hide();view.queue_redraw()
func _input(event:InputEvent)->void:
 if opened and context_menu.visible and event is InputEventMouseButton and event.pressed and not context_menu.get_global_rect().has_point(event.position):context_menu.hide()
func add_label(parent:Node,text:String)->Label:
 var label:=Label.new();label.text=text;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(label);return label
func add_button(parent:Node,text:String,action:Callable)->Button:
 var b:=Button.new();b.text=text;b.custom_minimum_size.y=42;b.focus_mode=Control.FOCUS_NONE;b.pressed.connect(action);parent.add_child(b);return b
func queue_layout()->void:
 if layout_queued:return
 layout_queued=true;fit_layout.call_deferred()
func fit_layout()->void:
 layout_queued=false
 panel.size=Vector2(1480,650) if embedded else Vector2(1720,980)
func set_open(value:bool,from_inventory:bool=false)->void:
 if value and (game.loading_active or game.shutdown_requested or not game.terrain.world_ready or not game.app_focused or game.benchmark_enabled):return
 var was_embedded:=embedded
 embedded=value and from_inventory
 if value and not embedded:
  game.session_menu.set_open(false);game.storage.close();game.pack_storage.close();game.player_hud.set_open(false)
  game.session_menu.developer_hud.mouse_access=false
 opened=value;panel.visible=value;context_menu.hide();view.dragging=false;view.teleport_click=false;set_survey_processing(value or warming)
 panel.position=Vector2(220,200) if embedded else Vector2(100,50)
 view.custom_minimum_size=Vector2(1000,480) if embedded else Vector2(1100,790)
 panel.size=Vector2(1480,650) if embedded else Vector2(1720,980)
 close_button.visible=not embedded
 map_help.visible=not embedded;destination_scroll.visible=not embedded;destination_picker.visible=embedded
 queue_layout()
 if not embedded and not was_embedded:
  game.player_hud.inventory_open=false;game.player_hud.enabled=not value and not game.world_vehicle.driving
  Mouse.set_mode(game,Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED)
 game._cancel_edit_input()
 game.session_menu.refresh();game.session_menu.sync_panels()
 if value:
  travel_hint.visible=game.session_menu.developer or (game.get("motion_driver")!=null and game.session_menu.server_admin())
  travel_hint.text="Ctrl + click to teleport" if embedded else "ADMIN TRAVEL\nCtrl + click to request safe placement." if game.get("motion_driver")!=null else "DEVELOPMENT\nHold Ctrl + left-click to teleport.\nLoads terrain before resuming play."
  for survey:Node in [water_survey,block_survey,model_survey]:
   if survey.failed:survey.stamp=""
  refresh_world();updates.recheck_identity();view.follow_player();timer.start();update_position()
 else:
  timer.stop()
  # A guest can close M before the first live overlay is finished.
  # Release pending reads before the player edits or leaves the island.
  if not warming and game.get_meta("session_view",false):
   for survey:Node in [water_survey,block_survey,model_survey]:survey.pause()
  if was_embedded and game.player_hud.inventory_open and game.player_hud.active_tab=="Map":game.player_hud.show_side("Backpack")
func set_survey_processing(value:bool)->void:
 var cache:RefCounted=game.terrain.backend.public_cache
 awaiting_pages=value and cache!=null and not cache.state().complete
 for survey:Node in [updates,water_survey,block_survey,model_survey]:survey.set_process(value and not awaiting_pages)
func prepare_guest_map()->void:
 # Only the seed survey is independent of page availability. Reading
 # the live terrain before the public cache fills races the download.
 if texture==null and worker==null and key.is_empty():refresh_world()
func prepare_for_play()->bool:
 var identity:="%d/%d"%[game.terrain.epoch,game.generated_region.revision()]
 if warm_key!=identity:
  warm_key=identity;warming=true;warm_started=Time.get_ticks_msec();warm_error="";refresh_world();set_survey_processing(true);updates.in_flight_limit=4
 if not warming:return true
 var ready:bool=texture!=null and updates.identity_checked and updates.dirty.is_empty() and updates.pending.is_empty() and updates.io==null
 for survey:Node in [water_survey,block_survey,model_survey]:ready=ready and survey.complete and survey.io==null
 if Time.get_ticks_msec()-warm_started>120000 or water_survey.failed or block_survey.failed or model_survey.failed or not warm_error.is_empty():
  warm_error="Map preparation incomplete; open M to retry. "+updates.description()
  status.text=warm_error;warming=false;updates.in_flight_limit=1;set_survey_processing(opened)
  return true
 if ready:
  warming=false;updates.in_flight_limit=1;set_survey_processing(opened)
 return ready
func teleport_to(point:Vector2)->bool:
 if not opened:return false
 var shared:bool=game.get("motion_driver")!=null
 if not (game.session_menu.server_admin() if shared else game.session_menu.developer):return false
 if not point.is_finite() or point.x<0 or point.x>2000 or point.y<0 or point.y>2000:
  travel_hint.text="Choose a point inside the world map.\nHold Ctrl + left-click to teleport.";return false
 if game.loading_active or game.shutdown_requested or not game.app_focused or game.benchmark_enabled or not game.terrain.world_ready or game.terrain.stopping:return false
 if game.world_vehicle.driving or game.terrain.pending_edit or game.site_preparation.status=="running" or game.site_survey.busy or not game._foundation_placement.is_empty() or not game.road_palette.pending.is_empty() or not game.road_authoring.phase.is_empty() or game.construction_inventory.busy or not game.construction_inventory.pending_prefab.is_empty():
  travel_hint.text="Finish the current world edit and\nexit the vehicle before teleporting.\nHold Ctrl + left-click to teleport.";return false
 var was_embedded:=embedded
 if shared and (game.motion_driver.activity==null or not game.motion_driver.activity.travel(Vector3(point.x,0,point.y))):
  travel_hint.text="Travel unavailable. Finish your current action first.";return false
 set_open(false)
 if was_embedded:game.player_hud.set_open(false)
 if not shared:game.teleport(Vector3(point.x,0,point.y))
 return true
func refresh_world()->void:
 var seed_value:int=game.terrain.backend.world_seed;var generator:int=game.terrain.backend.world_generator
 var baked:Dictionary=game.generated_region.describe(seed_value,generator)
 var next_key:="%d/%d/%d/%d/%d"%[seed_value,generator,game.terrain.epoch,game.generated_region.revision(),game.material_deposits.store.get_revision()]
 if next_key!=key:
  key=next_key;texture=null;places.clear();updates.reset()
  deposits.assign(game.material_deposits.describe(seed_value,generator))
  var layout:Dictionary=Layout.describe(seed_value,generator)
  if not baked.is_empty():
   for place:Dictionary in baked.places:places.append(place.duplicate())
  elif not layout.is_empty():
   var names:=["Central settlement","West settlement","East settlement","North neighborhood","South settlement"]
   for site:Dictionary in layout.sites:places.append({"title":names[site.id],"position":site.position})
  # Public basin shores only. Underground/secret descriptors are never enumerated.
  var core=ClassDB.instantiate("TerrainCore");core.execute(Survey.Codec.command(6,[seed_value,generator]))
  var data:PackedByteArray=core.execute(Survey.Codec.command(27))
  if generator<17 and Survey.Codec.reply_ok(data) and data.size()==192:
   for i in 4:
    var at:=16+i*44
    places.append({"title":"Large lake" if generator>=12 and i==0 else "Pond %d"%(i+1),"position":Vector3(data.decode_float(at+32)+(72 if generator>=12 and i==0 else 27),data.decode_float(at+28),data.decode_float(at+40))})
  for child in destination_list.get_children():child.queue_free()
  destination_picker.clear()
  for place:Dictionary in places:
   add_button(destination_list,place.title,func():game.destination_guide.track(place);view.queue_redraw());destination_picker.add_item(place.title)
 roads.clear()
 var layout:Dictionary=Layout.describe(seed_value,generator)
 if not baked.is_empty():
  for road:Dictionary in baked.roads:roads.append(road.duplicate())
 elif not layout.is_empty():
  for road:Dictionary in layout.roads:
   var points:PackedVector3Array=road.get("points",PackedVector3Array([layout.sites[road.from].position,layout.sites[road.to].position]))
   for i in range(1,points.size()):roads.append({"a":points[i-1],"b":points[i],"width":road.half_width*2})
 for street:Dictionary in game.road_palette.prepared_streets:
  if street.ends.size()==2:roads.append({"a":street.ends[0],"b":street.ends[1],"width":street.width})
 if texture==null and worker==null:
  job_key=key;worker=Thread.new();builds+=1
  if worker.start(Survey.build.bind(seed_value,generator,"user://cartography",Survey.LIVE_SIZE))==OK:set_process(true)
  else:worker=null;warm_error="Survey unavailable. Close and reopen to retry.";status.text=warm_error
 else:status.text=updates.description()
func _process(_delta:float)->void:
 if worker==null:set_process(false);return
 if worker.is_alive():return
 var result:Dictionary=worker.wait_to_finish();worker=null;set_process(false)
 if job_key!=key:
  if opened or warming:refresh_world()
  return
 if not result.get("ok",false):warm_error="Survey unavailable. Close and reopen to retry.";status.text=warm_error;return
 last_profile=result.duplicate();last_profile.erase("pixels")
 updates.image=Image.create_from_data(Survey.LIVE_SIZE,Survey.LIVE_SIZE,false,Image.FORMAT_RGBA8,result.pixels)
 updates.displayed=Image.create_from_data(Survey.LIVE_SIZE,Survey.LIVE_SIZE,false,Image.FORMAT_RGBA8,surface_pixels(result.pixels))
 texture=ImageTexture.create_from_image(updates.displayed)
 status.text=updates.description()
 view.queue_redraw()
func surface_pixels(pixels:PackedByteArray,origin:Vector2i=Vector2i.ZERO,width:int=Survey.LIVE_SIZE)->PackedByteArray:
 return game.world_recipe.store.render_biomes(pixels,game.terrain.backend.world_seed,game.ecosystem.biome_profile,origin,width,Survey.LIVE_SIZE)
func trader_position()->Vector3:
 var trader:Node=game.get("trader")
 return trader.ride.spawn_position() if trader!=null and trader.get("ride")!=null else Vector3.INF
func find_trader()->void:
 var point:=trader_position()
 if not opened or not point.is_finite():return
 view.center=Vector2(point.x,point.z);view.bound_center()
 game.destination_guide.track({"position":point,"title":"Trader"})
 view.queue_redraw()
func update_position()->void:
 if not opened:return
 if game.loading_active or game.shutdown_requested:set_open(false);return
 trader_button.visible=trader_position().is_finite()
 if awaiting_pages:
  set_survey_processing(true)
  status.text="Regional map ready · Live details downloading" if awaiting_pages else updates.description()
 var at:Vector3=game.player.global_position
 position_label.text=("" if embedded else "YOUR POSITION\n")+"E %.0f m   S %.0f m\nElevation %.0f m"%[at.x,at.z,at.y]
 view.queue_redraw()
func _exit_tree()->void:
 if worker!=null:worker.wait_to_finish();worker=null
