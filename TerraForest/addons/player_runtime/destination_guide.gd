# SPDX-License-Identifier: 0BSD
extends CanvasLayer
const Compass=preload("res://addons/player_runtime/compass.gd")
class PartyPanel extends Control:
 const ROW_HEIGHT:=51
 var rows:Array=[]
 var ranges:=PackedStringArray()
 var elapsed:=0.0
 var background:=StyleBoxFlat.new()
 func _ready()->void:
  mouse_filter=Control.MOUSE_FILTER_IGNORE
  background.bg_color=Color(.025,.055,.06,.88)
  background.set_corner_radius_all(8)
  hide()
 func update_members(team:Array,at:Vector3,delta:float)->void:
  elapsed-=delta
  if elapsed>0 and is_same(team,rows):return
  rows=team
  elapsed=.2
  size.y=33+rows.size()*ROW_HEIGHT
  ranges.resize(rows.size())
  for i in rows.size():
   var row:Dictionary=rows[i]
   if not row.position.is_finite():ranges[i]="—";continue
   var distance:=at.distance_to(row.position)
   ranges[i]="%.2f km"%(distance/1000.0) if distance>=1000 else "%.0f m"%distance
  queue_redraw()
 func _draw()->void:
  if rows.is_empty():return
  var font:=ThemeDB.fallback_font
  draw_style_box(background,Rect2(Vector2.ZERO,size))
  draw_string(font,Vector2(15,22),"PARTY",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("98e7ce"))
  for i in rows.size():
   var row:Dictionary=rows[i]
   var y:=32.0+ROW_HEIGHT*i
   var color:Color=Compass.PARTY_COLORS[row.number-1]
   Compass.badge(self,Vector2(25,y+18),row.number)
   draw_string(font,Vector2(47,y+16),row.name,HORIZONTAL_ALIGNMENT_LEFT,size.x-150,17,Color("effaf8"))
   draw_string(font,Vector2(size.x-104,y+16),ranges[i],HORIZONTAL_ALIGNMENT_RIGHT,88,16,color)
   var bar:=Rect2(47,y+27,size.x-134,6)
   draw_rect(bar,Color("31464b"))
   var health:int=row.health
   var tint:=Color("ff988a") if health<=25 else Color("8ce6b8")
   if health>0:draw_rect(Rect2(bar.position,Vector2(bar.size.x*health/100.0,bar.size.y)),tint)
   draw_string(font,Vector2(size.x-82,y+35),"%d HP"%health if health>=0 else "— HP",HORIZONTAL_ALIGNMENT_RIGHT,66,14,tint if health>=0 else Color("bdc9cc"))

var game:Node
var destination:Dictionary={}
var panel:PanelContainer
var caption:Label
var detail:Label
var objective:Label
var timer:Timer
var compass:Control
var party_panel:PartyPanel
var team:Array=[]
var party_markers:Array=[]
var _compass_pins:Array=[]
var show_compass := true
var show_objectives := true
func _ready()->void:
 layer=24
 compass=Compass.new();add_child(compass)
 party_panel=PartyPanel.new();add_child(party_panel)
 panel=PanelContainer.new();panel.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(panel)
 var style:=StyleBoxFlat.new();style.bg_color=Color(0.025,0.05,0.05,0.86)
 for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:style.set_content_margin(side,10)
 panel.add_theme_stylebox_override("panel",style)
 var column:=VBoxContainer.new();column.mouse_filter=Control.MOUSE_FILTER_IGNORE;panel.add_child(column)
 caption=Label.new();caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;caption.mouse_filter=Control.MOUSE_FILTER_IGNORE;caption.add_theme_font_size_override("font_size",18);column.add_child(caption)
 detail=Label.new();detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;detail.mouse_filter=Control.MOUSE_FILTER_IGNORE;detail.add_theme_font_size_override("font_size",14);detail.add_theme_color_override("font_color",Color("b2c8bf"));column.add_child(detail)
 objective=Label.new();objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;objective.mouse_filter=Control.MOUSE_FILTER_IGNORE
 objective.add_theme_color_override("font_color",Color("f7ce89"));column.add_child(objective);objective.hide()
 timer=Timer.new();timer.wait_time=0.2;timer.timeout.connect(refresh);add_child(timer)
 game.map_markers.changed.connect(sync_marker);get_viewport().size_changed.connect(layout)
 layout();sync_marker();panel.hide();compass.hide()
func layout()->void:
 var dimensions:=get_viewport().get_visible_rect().size
 compass.size=Vector2(minf(620,dimensions.x-36),58);compass.position=Vector2((dimensions.x-compass.size.x)*.5,28)
 panel.custom_minimum_size.x=minf(380,dimensions.x*.34);panel.size.x=panel.custom_minimum_size.x
 panel.position=Vector2(dimensions.x-panel.size.x-28,190)
 party_panel.size.x=panel.size.x
 party_panel.position.x=panel.position.x
func _process(_delta:float)->void:
 var showing:bool=not game.loading_active and not game.shutdown_requested and not game.session_menu.visible_ui() and not game.player_hud.inventory_open
 compass.visible=showing and show_compass;panel.visible=showing and show_objectives and (objective.visible or not destination.is_empty()) and not bool(game.player_hud.get("developer_belt"))
 var social:RefCounted=game.player_hud.get("social")
 if social!=null:
  team=social.teammates()
  if not is_same(party_markers,social.party_markers):_set_party_markers(social.party_markers)
 else:
  if not team.is_empty():team=[]
  if not party_markers.is_empty():_set_party_markers([])
 party_panel.visible=showing and not team.is_empty()
 if party_panel.visible:
  party_panel.position.y=panel.position.y+(panel.size.y+10 if panel.visible else 0)
  party_panel.update_members(team,game.player.global_position,_delta)
 if compass.visible:compass.update_view(game.player.global_position,-game.camera.global_basis.z,destination,game.quests.contacts,team,_compass_pins)
func _sync_compass_pins()->void:
 _compass_pins=party_markers
 var active:int=game.map_markers.active_id
 if active==0 or party_markers.any(func(pin:Dictionary):return pin.mine and pin.id==active):return
 _compass_pins=party_markers+[game.map_markers.describe(active)]
func _set_party_markers(pins:Array)->void:
 party_markers=pins
 _sync_compass_pins()
 if not destination.has("pin_owner"):return
 for pin:Dictionary in pins:
  if pin.owner==destination.pin_owner and pin.id==destination.pin_id:
   destination.position=pin.position;destination.title="%s · %s"%[pin.name,pin.title];destination.icon=pin.icon
   refresh()
   return
 destination.clear();refresh()
func track_party_marker(pin:Dictionary)->bool:
 if not party_markers.has(pin):return false
 if pin.mine:return track(game.map_markers.describe(pin.id))
 return track({"pin_owner":pin.owner,"pin_id":pin.id,"position":pin.position,"icon":pin.icon,"title":"%s · %s"%[pin.name,pin.title]})
func sync_marker()->void:
 _sync_compass_pins()
 if game.map_markers.active_id>0:destination=game.map_markers.describe(game.map_markers.active_id)
 elif destination.has("marker_id"):destination.clear()
 refresh()
func track(place:Dictionary)->bool:
 if not place.has("position") or not place.position is Vector3 or not place.position.is_finite() or str(place.get("title","")).is_empty():return false
 var identity:int=place.get("marker_id",0)
 if identity!=0 and game.map_markers.find(identity).is_empty():return false
 destination=place.duplicate(true);destination.title=str(place.title)
 game.map_markers.activate(identity);refresh();return true
func clear()->void:
 destination.clear();game.map_markers.activate(0);timer.stop();panel.hide()
static func guidance(at:Vector3,facing:Vector3,target:Vector3)->Dictionary:
 var delta:=target-at
 var distance:=Vector2(delta.x,delta.z).length()
 var angle:=wrapf(atan2(delta.x,-delta.z)-atan2(facing.x,-facing.z),-PI,PI)
 var direction:="Ahead"
 if absf(angle)>PI*0.75:direction="Behind you"
 elif angle>PI/8:direction="Turn right"
 elif angle< -PI/8:direction="Turn left"
 var arrived:bool=distance<=12 and absf(delta.y)<=8
 return {"distance":distance,"direction":direction,"arrived":arrived,"height":delta.y}
func refresh()->void:
 # Party teardown can arrive after the player and camera have left the world.
 if not is_inside_tree() or not is_instance_valid(game) or not is_instance_valid(game.player) or not game.player.is_inside_tree() or not is_instance_valid(game.camera) or not game.camera.is_inside_tree():return
 var roster:RefCounted=game.player_hud.get("social")
 var job:Dictionary=roster.objective(roster.local_id()) if roster!=null else {}
 objective.visible=not job.is_empty()
 if objective.visible:
  var status:String="Return to the trader" if job.left==0 else "%d of %d remaining"%[job.left,job.total]
  objective.text="Party · %s\n%s"%[job.title,status]
 if destination.is_empty() or destination.get("quest",false):destination=game.quests.marker()
 caption.visible=not destination.is_empty();detail.visible=caption.visible
 if destination.is_empty() and not objective.visible:timer.stop();panel.hide();return
 if timer.is_stopped():timer.start()
 panel.visible=show_objectives and not game.loading_active and not game.session_menu.visible_ui() and not game.player_hud.inventory_open
 if not panel.visible or destination.is_empty():return
 if destination.get("area",false):
  caption.text=destination.title;caption.tooltip_text="Red: awakened quest zombies · yellow: remaining sleepers after a minute without another kill"
  detail.text="Clear the area. Red contacts are awake.\nYellow contacts reveal remaining sleepers."
  return
 var target:Vector3=destination.position
 if destination.has("marker_id") or destination.has("pin_owner"):target.y=game.player.global_position.y
 var result:=guidance(game.player.global_position,-game.camera.global_basis.z,target)
 var status:="At destination" if result.arrived else "%s · %.0f m"%[result.direction,result.distance]
 if not result.arrived and absf(result.height)>8:status+=" · %.0f m %s"%[absf(result.height),"above" if result.height>0 else "below"]
 caption.text=destination.title;detail.text=status
 caption.tooltip_text="Direct bearing only · follow roads and entrances"
