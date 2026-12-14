# SPDX-License-Identifier: 0BSD
extends Control
const Compass=preload("res://addons/player_runtime/compass.gd")
# Bounded vector overlays over one cached texture. UI only; no world queries.
var atlas:Node
var center:=Vector2(1000,1000)
var zoom:=1.0
var dragging:=false
var teleport_click:=false
var drag_distance:=0.0
var label_boxes:Array[Rect2]=[]
var party_labels:Array[Rect2]=[]
var pin_labels:Array[Dictionary]=[]
var trader_label:=Rect2()
func _ready()->void:
 clip_contents=true;mouse_filter=Control.MOUSE_FILTER_STOP;texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 resized.connect(queue_redraw)
func pixels_per_metre()->float:return minf(size.x,size.y)/2000.0*zoom
func world_to_map(point:Vector3)->Vector2:return size*0.5+(Vector2(point.x,point.z)-center)*pixels_per_metre()
func map_to_world(point:Vector2)->Vector2:return center+(point-size*0.5)/pixels_per_metre()
func set_zoom(value:float,anchor:Vector2)->void:
 var at:=map_to_world(anchor);zoom=clampf(value,1,12)
 center+=(at-map_to_world(anchor));bound_center();queue_redraw()
func bound_center()->void:center=center.clamp(Vector2.ZERO,Vector2.ONE*2000)
func overview()->void:center=Vector2(1000,1000);zoom=1;queue_redraw()
func follow_player()->void:
 var at:Vector3=atlas.game.player.global_position;center=Vector2(at.x,at.z);zoom=4;bound_center();queue_redraw()
func visible_destinations(entries:Array,enabled:bool)->Array:
 if enabled:return entries
 var selected:Dictionary=atlas.game.destination_guide.destination
 return entries.filter(func(entry:Dictionary):return entry.get("title","")==selected.get("title","") and entry.get("position")==selected.get("position"))
func marker_at(point:Vector2)->int:
 for label:Dictionary in pin_labels:
  if label.pin.mine and label.rect.has_point(point):return label.pin.id
 var identity:=0;var nearest:=14.0
 for marker:Dictionary in atlas.game.map_markers.markers:
  var distance:=world_to_map(Vector3(marker.point.x,0,marker.point.y)).distance_to(point)
  if distance<nearest:identity=marker.id;nearest=distance
 return identity
func _gui_input(event:InputEvent)->void:
 if event is InputEventMouseButton:
  if event.button_index==MOUSE_BUTTON_LEFT:
   if event.pressed:dragging=true;drag_distance=0;teleport_click=event.ctrl_pressed
   else:
    var clicked:=dragging and drag_distance<5
    dragging=false
    if clicked:
     if teleport_click:
      if event.ctrl_pressed and Rect2(Vector2.ZERO,size).has_point(event.position):atlas.teleport_to(map_to_world(event.position))
     else:
      var identity:=marker_at(event.position)
      if identity!=0:atlas.game.destination_guide.track(atlas.game.map_markers.describe(identity));queue_redraw()
      elif _select_pin(event.position):queue_redraw();accept_event();return
      for place:Dictionary in (atlas.places if atlas.show_places else [])+(atlas.deposits if atlas.show_deposits else []):
       if identity==0 and world_to_map(place.position).distance_to(event.position)<14:atlas.game.destination_guide.track(place);queue_redraw();break
    teleport_click=false
   accept_event()
  elif event.button_index==MOUSE_BUTTON_RIGHT:
   if event.pressed:dragging=false;teleport_click=false;atlas.open_context(event.position)
   accept_event()
  elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
   set_zoom(zoom*(1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.8),event.position);accept_event()
 elif event is InputEventMouseMotion and dragging:
  drag_distance+=event.relative.length()
  center-=event.relative/pixels_per_metre();bound_center();queue_redraw();accept_event()
func _party_label(at:Vector2,width:float,player:Vector2)->Rect2:
 var extent:=Vector2(width,28)
 var fallback:=Rect2()
 for step in range(15):
  var offset:=ceili(step*.5)*31*(1 if step%2==1 else -1)
  for right in [at.x<size.x*.5,at.x>=size.x*.5]:
   var x:float=at.x+19 if right else at.x-19-width
   var origin:=Vector2(clampf(x,4,size.x-width-4),clampf(at.y-14+offset,4,size.y-32))
   var rect:=Rect2(origin,extent)
   if rect.grow(16).has_point(player) or rect.grow(6).has_point(at):continue
   if party_labels.any(func(other:Rect2):return rect.grow(2).intersects(other)):continue
   if fallback.size==Vector2.ZERO:fallback=rect
   if not label_boxes.any(func(other:Rect2):return rect.intersects(other)):return rect
 return fallback

func _draw_party(team:Array,player:Vector2)->void:
 var font:=ThemeDB.fallback_font
 var bounds:=Rect2(Vector2.ZERO,size).grow(-12)
 var ink:=Color("0c2027")
 for member:Dictionary in team:
  if not member.position.is_finite():continue
  var exact:=world_to_map(member.position)
  var at:=exact.clamp(bounds.position,bounds.end)
  var color:Color=Compass.PARTY_COLORS[member.number-1]
  var width:=minf(font.get_string_size(member.name,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+43,size.x*.46)
  var rect:=_party_label(at,width,player)
  if rect.size!=Vector2.ZERO:
   party_labels.append(rect)
   var badge:=Vector2(rect.position.x+15,rect.position.y+14)
   draw_line(at,badge,ink,3.5,true);draw_line(at,badge,color,1.5,true)
   draw_rect(rect,ink)
   Compass.badge(self,badge,member.number)
   draw_string(font,rect.position+Vector2(31,20),member.name,HORIZONTAL_ALIGNMENT_LEFT,width-35,16,Color("effaf8"))
  draw_circle(at,7,ink);draw_circle(at,5,color)
  if not at.is_equal_approx(exact):
   var out:=at.direction_to(exact)
   var tip:=at+out*11
   draw_colored_polygon(PackedVector2Array([tip,at+out*3+out.orthogonal()*5,at+out*3-out.orthogonal()*5]),color)

func _pin_anchor(exact:Vector2)->Vector2:
 if Rect2(Vector2.ZERO,size).has_point(exact):return exact
 var delta:=exact-size*.5
 var reach:=size*.5-Vector2(22,28)
 return size*.5+delta/maxf(absf(delta.x)/reach.x,absf(delta.y)/reach.y)

func _follow_pin(pin:Dictionary)->bool:
 if not atlas.game.destination_guide.track_party_marker(pin):return false
 if not Rect2(Vector2.ZERO,size).has_point(world_to_map(pin.position)):
  center=Vector2(pin.position.x,pin.position.z);queue_redraw()
 return true

func _select_pin(point:Vector2)->bool:
 for label:Dictionary in pin_labels:
  if label.rect.has_point(point):return _follow_pin(label.pin)
 var pins:Variant=atlas.game.destination_guide.get("party_markers")
 if pins is Array:
  for pin:Dictionary in pins:
   if _pin_anchor(world_to_map(pin.position)).distance_to(point)<14:
    return _follow_pin(pin)
 return false

func _draw_pins(pins:Array,player:Vector2)->void:
 var font:=ThemeDB.fallback_font
 var ink:=Color("0c2027")
 for pin:Dictionary in pins:
  var exact:=world_to_map(pin.position)
  var at:=_pin_anchor(exact)
  var color:Color=Compass.PARTY_COLORS[pin.number-1]
  # Keep flags visible even if a crowded map has no more room for names.
  Compass.pin_icon(self,at,pin.icon,color)
  if not at.is_equal_approx(exact):
   var out:=at.direction_to(exact)
   var edge:=at+out*12
   draw_colored_polygon(PackedVector2Array([at+out*20,edge+out.orthogonal()*5,edge-out.orthogonal()*5]),color)
  if pin_labels.size()>=24:continue
  var title:="%s  ·  %s"%[pin.title,"You" if pin.mine else pin.name]
  var width:=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+18
  var rect:=_party_label(at,width,player)
  if rect.size==Vector2.ZERO or pin_labels.any(func(other:Dictionary):return rect.intersects(other.rect)):continue
  pin_labels.append({"rect":rect,"pin":pin})
  label_boxes.append(rect.grow(2))
  var end:=at.clamp(rect.position,rect.end)
  draw_line(at+at.direction_to(end)*10,end,color,1.5,true)
  draw_rect(rect,ink)
  draw_string(font,rect.position+Vector2(9,19),title,HORIZONTAL_ALIGNMENT_LEFT,-1,15,color)

func _draw_trader(point:Vector3,title:String)->void:
 var exact:=world_to_map(point)
 var at:=_pin_anchor(exact).clamp(Vector2(15,15),size-Vector2(15,15))
 var font:=ThemeDB.fallback_font
 var width:=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+18
 var ink:=Color("10252b");var gold:=Color("f5ca78")
 var left:=at.x+18 if at.x+width+22<size.x else at.x-width-18
 trader_label=Rect2(Vector2(left,clampf(at.y-14,4,size.y-32)),Vector2(width,28))
 label_boxes.append(trader_label)
 draw_rect(trader_label,ink)
 draw_string(font,trader_label.position+Vector2(9,20),title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,gold)
 draw_circle(at,12,ink)
 draw_string(font,at+Vector2(-6,6),"T",HORIZONTAL_ALIGNMENT_LEFT,-1,18,gold)
 if not at.is_equal_approx(exact):
  var out:=at.direction_to(exact)
  draw_colored_polygon(PackedVector2Array([at+out*14,at+out*8+out.orthogonal()*5,at+out*8-out.orthogonal()*5]),gold)

func _draw()->void:
 draw_rect(Rect2(Vector2.ZERO,size),Color("101e23"))
 var low:=world_to_map(Vector3.ZERO);var edge:=Vector2.ONE*2000*pixels_per_metre()
 if atlas.texture!=null:draw_texture_rect(atlas.texture,Rect2(low,edge),false)
 if atlas.water_survey.texture!=null:draw_texture_rect(atlas.water_survey.texture,Rect2(low,edge),false)
 if atlas.model_survey.texture!=null:draw_texture_rect(atlas.model_survey.drawing_texture,Rect2(low,edge),false)
 if atlas.block_survey.texture!=null:draw_texture_rect(atlas.block_survey.drawing_texture,Rect2(low,edge),false)
 var step:=250 if zoom<4 else 100
 for n in range(0,2001,step) if atlas.show_grid else []:
  var x:=world_to_map(Vector3(n,0,0));var z:=world_to_map(Vector3(0,0,n))
  draw_line(x,x+Vector2(0,edge.y),Color(0.9,0.95,0.8,0.12))
  draw_line(z,z+Vector2(edge.x,0),Color(0.9,0.95,0.8,0.12))
 for road:Dictionary in atlas.roads if atlas.show_roads else []:
  var a:=world_to_map(road.a);var b:=world_to_map(road.b)
  draw_line(a,b,Color("283439"),maxf(5,road.width*pixels_per_metre()+2),true)
  draw_line(a,b,Color("e7c78c"),maxf(2,road.width*pixels_per_metre()),true)
 label_boxes.clear()
 var font:=ThemeDB.fallback_font
 for deposit:Dictionary in visible_destinations(atlas.deposits,atlas.show_deposits):
  var at:=world_to_map(deposit.position)
  if not Rect2(Vector2.ZERO,size).grow(-8).has_point(at):continue
  var color:=Color("a9bfd4") if deposit.title.begins_with("Iron") else Color("e5a269")
  draw_circle(at,7,Color("10252b"))
  draw_colored_polygon(PackedVector2Array([at+Vector2(0,-5),at+Vector2(5,0),at+Vector2(0,5),at+Vector2(-5,0)]),color)
  if zoom>=3:
   var title:String=deposit.title.get_slice(" ",0)+" vein"
   var extent:=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,14)
   var box:=Rect2(at+Vector2(7,-19),extent+Vector2(8,5))
   if Rect2(Vector2.ZERO,size).encloses(box) and not label_boxes.any(func(other):return other.grow(2).intersects(box)):
    label_boxes.append(box);draw_rect(box,Color(.02,.06,.07,.85));draw_string(font,at+Vector2(11,-4),title,HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
 for place:Dictionary in visible_destinations(atlas.places,atlas.show_places):
  var at:=world_to_map(place.position)
  if not Rect2(Vector2.ZERO,size).grow(-8).has_point(at):continue
  var selected:bool=atlas.game.destination_guide.destination.get("title","")==place.title
  var color:=Color("94e7d0") if selected else Color("e7eee7")
  draw_circle(at,7 if selected else 5,Color("10252b"));draw_circle(at,4 if selected else 3,color)
  var text_size:=font.get_string_size(place.title,HORIZONTAL_ALIGNMENT_LEFT,-1,16)
  for offset:Vector2 in [Vector2(10,-8),Vector2(10,24),Vector2(-text_size.x-10,-8),Vector2(-text_size.x-10,24),Vector2(10,-40),Vector2(10,56)]:
   var text_at:=Vector2(clampf(at.x+offset.x,8,size.x-text_size.x-8),clampf(at.y+offset.y,24,size.y-8))
   var box:=Rect2(text_at+Vector2(-4,-17),text_size+Vector2(8,6))
   if label_boxes.any(func(other):return other.grow(2).intersects(box)):continue
   if atlas.places.any(func(other):return box.grow(5).has_point(world_to_map(other.position))):continue
   label_boxes.append(box);draw_rect(box,Color(0.02,0.06,0.07,0.85))
   draw_string(font,text_at,place.title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,color);break
 var pins:Variant=atlas.game.destination_guide.get("party_markers")
 var shared:Dictionary={}
 if pins is Array:
  for pin:Dictionary in pins:
   if pin.mine:shared[pin.id]=true
 for marker:Dictionary in atlas.game.map_markers.markers:
  if shared.has(marker.id):continue
  var at:=world_to_map(Vector3(marker.point.x,0,marker.point.y))
  if not Rect2(Vector2.ZERO,size).grow(-10).has_point(at):continue
  var selected:bool=atlas.game.map_markers.active_id==marker.id
  var color:=Color("f5ca78") if selected else Color("b4cac2")
  Compass.pin_icon(self,at,marker.icon,color)
  var label:String=atlas.game.map_markers.title(marker)
  var width:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+14
  var box:=Rect2(Vector2(at.x+14 if at.x+width+14<size.x else at.x-width-14,clampf(at.y-12,0,size.y-24)),Vector2(width,24))
  draw_rect(box,Color("0c2027"))
  draw_string(font,box.position+Vector2(7,17),label,HORIZONTAL_ALIGNMENT_LEFT,-1,15,color)
  label_boxes.append(box.grow(2))
 var quest:Dictionary=atlas.game.quests.marker()
 trader_label=Rect2()
 var merchant:Vector3=atlas.trader_position() if atlas.has_method("trader_position") else Vector3.INF
 var at_trader:bool=merchant.is_finite() and quest.get("position",Vector3.INF)==merchant
 if merchant.is_finite():_draw_trader(merchant,quest.title if at_trader else "Trader")
 if not quest.is_empty() and not at_trader:
  var at:=world_to_map(quest.position)
  if Rect2(Vector2.ZERO,size).grow(-10).has_point(at):
   var width:=font.get_string_size(quest.title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
   label_boxes.append(Rect2(at-Vector2(13,30),Vector2(width+32,44)))
  if quest.get("area",false):
   var radius:float=quest.radius*pixels_per_metre()
   draw_circle(at,radius,Color(.95,.65,.2,.1))
   draw_arc(at,radius,0,TAU,96,Color(.95,.73,.33,.9),2,true)
   if Rect2(Vector2.ZERO,size).grow(-10).has_point(at):draw_string(font,at+Vector2(15,-12),quest.title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("f5ca78"))
  elif Rect2(Vector2.ZERO,size).grow(-10).has_point(at):
   draw_circle(at,12,Color("10252b"));draw_string(font,at+Vector2(-4,6),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Color("f5ca78"))
   draw_string(font,at+Vector2(15,-12),quest.title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("f5ca78"))
 var player:Vector3=atlas.game.player.global_position;var p:=world_to_map(player)
 party_labels.clear()
 var team:Variant=atlas.game.destination_guide.get("team")
 if team is Array and not team.is_empty():_draw_party(team,p)
 pin_labels.clear()
 if pins is Array and not pins.is_empty():_draw_pins(pins,p)
 var forward:Vector3=-atlas.game.camera.global_basis.z
 var angle:=atan2(forward.x,-forward.z)
 var triangle:=PackedVector2Array()
 for v:Vector2 in [Vector2(0,-13),Vector2(8,9),Vector2(0,5),Vector2(-8,9)]:triangle.append(p+v.rotated(angle))
 draw_circle(p,16,Color(0.02,0.06,0.07,0.7));draw_colored_polygon(triangle,Color("9cffe0"))
 draw_string(font,Vector2(18,30),"N ↑",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color.WHITE)
 var bar:float=100 if zoom>=4 else 500
 var end:=Vector2(22+bar*pixels_per_metre(),size.y-24)
 draw_line(Vector2(22,size.y-24),end,Color.WHITE,3)
 draw_string(font,Vector2(22,size.y-36),"%d m"%bar,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
