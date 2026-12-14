extends Control

var heading:=0.0
var bearing:=0.0
var has_marker:=false
var contacts:=PackedVector2Array()
var pulse:=false
var party_bearings:=PackedVector2Array()
var party_markers:Array=[]
var _marker_origin:=Vector3.ZERO
var _pin_widths:=PackedFloat32Array()
var _total_width:=0.0
var _tracked:Dictionary={}
const PARTY_COLORS:=[Color("84dcff"),Color("bbacff"),Color("6fe8cf"),Color("ffb682"),Color("f6aadc"),Color("bce982"),Color("9fbfff"),Color("f8e589")]

static func badge(canvas:Control,at:Vector2,number:int)->void:
	var font:=ThemeDB.fallback_font
	var text:=str(number)
	var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
	var ink:=Color("0c2027")
	canvas.draw_circle(at,11,ink,true,-1,true)
	canvas.draw_circle(at,9.5,PARTY_COLORS[number-1],true,-1,true)
	canvas.draw_string(font,at+Vector2(-width*.5,5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,ink)

static func heading_for(facing:Vector3)->float:
	return atan2(facing.x,-facing.z)

static func relative_bearing(at:Vector3,facing:Vector3,target:Vector3)->float:
	return wrapf(heading_for(target-at)-heading_for(facing),-PI,PI)

func update_view(at:Vector3,facing:Vector3,destination:Dictionary,targets:Array=[],team:Array=[],pins:Array=[])->void:
	var next_heading:=heading_for(facing) if Vector2(facing.x,facing.z).length_squared()>.00001 else heading
	var next_marker:bool=not destination.is_empty() and not destination.get("area",false)
	var next_bearing:=wrapf(heading_for(destination.position-at)-next_heading,-PI,PI) if next_marker else 0.0
	var next_contacts:=PackedVector2Array()
	next_contacts.resize(mini(targets.size(),32))
	for index in next_contacts.size():
		var target:Dictionary=targets[index]
		next_contacts[index]=Vector2(wrapf(heading_for(target.position-at)-next_heading,-PI,PI),1 if target.sleeping else 0)
	var next_pulse:=int(Time.get_ticks_msec()/450)%2==0
	var bearings:=PackedVector2Array()
	for member:Dictionary in team:
		if not member.position.is_finite():continue
		var offset:Vector3=member.position-at
		var angle:=wrapf(heading_for(offset)-next_heading,-PI,PI) if offset.x*offset.x+offset.z*offset.z>.001 else 0.0
		bearings.append(Vector2(angle,member.number))
	var moved:=not pins.is_empty() and _marker_origin.distance_squared_to(at)>.01
	var changed:=not is_same(pins,party_markers)
	if not moved and not changed and is_same(destination,_tracked) and absf(wrapf(next_heading-heading,-PI,PI))<.001 and next_marker==has_marker and absf(wrapf(next_bearing-bearing,-PI,PI))<.001 and next_contacts==contacts and bearings==party_bearings and (contacts.is_empty() or next_pulse==pulse):return
	if changed:
		_total_width=0.0
		_pin_widths.resize(pins.size())
		for i in pins.size():
			_pin_widths[i]=ceilf(ThemeDB.fallback_font.get_string_size(pins[i].title,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+38
			_total_width+=_pin_widths[i]
	_tracked=destination
	party_markers=pins;_marker_origin=at
	party_bearings=bearings
	contacts=next_contacts;pulse=next_pulse
	heading=next_heading;bearing=next_bearing;has_marker=next_marker;queue_redraw()

func marker_offset()->float:
	return clampf(bearing/(PI*.5),-1,1)*(size.x*.5-18)

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE

static func pin_icon(canvas:Control,at:Vector2,icon:int,color:Color)->void:
	var ink:=Color("0c2027")
	canvas.draw_circle(at,11,ink,true,-1,true)
	var shape:=PackedVector2Array()
	match icon:
		0: # Flag
			canvas.draw_line(at+Vector2(-4,7),at+Vector2(-4,-7),color,2,true)
			shape=PackedVector2Array([Vector2(-4,-7),Vector2(8,-3),Vector2(-4,1)])
		1: # Home
			shape=PackedVector2Array([Vector2(-8,0),Vector2(0,-7),Vector2(8,0),Vector2(6,0),Vector2(6,6),Vector2(2,6),Vector2(2,1),Vector2(-2,1),Vector2(-2,6),Vector2(-6,6),Vector2(-6,0)])
		2: # Camp
			canvas.draw_line(at+Vector2(-4,-7),at+Vector2(6,5),color,1.8,true)
			canvas.draw_line(at+Vector2(4,-7),at+Vector2(-6,5),color,1.8,true)
			shape=PackedVector2Array([Vector2(-8,6),Vector2(0,-4),Vector2(8,6),Vector2(3,6),Vector2(0,0),Vector2(-3,6)])
		3: # Water
			canvas.draw_circle(at+Vector2(0,2),5.5,color,true,-1,true)
			shape=PackedVector2Array([Vector2(-5,0),Vector2(0,-8),Vector2(5,0)])
		4: # Tree
			canvas.draw_line(at+Vector2(0,7),at,color,3)
			shape=PackedVector2Array([Vector2(-7,4),Vector2(-3,-1),Vector2(-5,-1),Vector2(0,-8),Vector2(5,-1),Vector2(3,-1),Vector2(7,4)])
		5: # Danger
			shape=PackedVector2Array([Vector2(-8,6),Vector2(0,-8),Vector2(8,6)])
		6: # Star
			for i in 10:shape.append(Vector2.UP.rotated(i*PI/5)*(8 if i%2==0 else 4))
	for i in shape.size():shape[i]+=at
	if not shape.is_empty():canvas.draw_colored_polygon(shape,color)
	if icon==5:
		canvas.draw_line(at+Vector2(0,-3),at+Vector2(0,1),ink,2)
		canvas.draw_circle(at+Vector2(0,3.5),1,ink)

func _draw_pins(middle:float,reach:float)->void:
	# Pack labels independently of the precise bearing ticks. Only cluster
	# when the combined names would exceed the available width.
	var font:=ThemeDB.fallback_font
	var available:=size.x-16
	var groups:Dictionary={}
	var columns:=maxi(1,floori(available/148))
	var crowded:=_total_width>available
	var active:int=_tracked.get("pin_id",_tracked.get("marker_id",0))
	for i in party_markers.size():
		var pin:Dictionary=party_markers[i]
		var offset:Vector3=pin.position-_marker_origin
		var angle:=wrapf(heading_for(offset)-heading,-PI,PI) if offset.x*offset.x+offset.z*offset.z>.001 else 0.0
		var x:=middle+clampf(angle/(PI*.5),-1,1)*reach
		var color:Color=PARTY_COLORS[pin.number-1] if pin.has("number") else Color("f5ca78")
		draw_line(Vector2(x,-4),Vector2(x,2),color,2)
		var slot:=clampi(floori(x/size.x*columns),0,columns-1) if crowded else i
		var count:=1
		if groups.has(slot):
			groups[slot].count+=1
			var selected:bool=pin.get("owner")==_tracked.pin_owner if _tracked.has("pin_owner") else pin.get("mine",true)
			if not selected or pin.get("id",pin.get("marker_id"))!=active:continue
			count=groups[slot].count
		groups[slot]={"pin":pin,"color":color,"width":_pin_widths[i],"x":x,"side":signf(angle) if absf(angle)>PI*.5 else 0.0,"count":count}
	var entries:=groups.values()
	var total:=_total_width
	if crowded:
		total=0.0
		for entry:Dictionary in entries:
			entry.width=minf(available/columns,entry.width+(34 if entry.count>1 else 0))
			total+=entry.width
	entries.sort_custom(func(a:Dictionary,b:Dictionary):return a.x<b.x)
	var left:=8.0
	for group:Dictionary in entries:
		var w:float=group.width
		var x:=clampf(group.x-w*.5,left,size.x-8-total)
		total-=w;left=x+w
		var color:Color=group.color
		var label:String=group.pin.title if group.count==1 else "+%d  %s"%[group.count-1,group.pin.title]
		draw_line(Vector2(x+w*.5,-6),Vector2(group.x,-3),color,1.5,true)
		draw_rect(Rect2(x+2,-26,w-4,22),Color(.025,.055,.06,.94))
		pin_icon(self,Vector2(x+15,-15),group.pin.icon,color)
		draw_string(font,Vector2(x+28,-10),label,HORIZONTAL_ALIGNMENT_LEFT,w-34,14,color)
		if group.side!=0:
			var edge:=Vector2(x+w-2 if group.side>0 else x+2,-15)
			draw_colored_polygon(PackedVector2Array([edge+Vector2(0,-5),edge+Vector2(group.side*6,0),edge+Vector2(0,5)]),color)

func _draw_party(middle:float,reach:float)->void:
	# Keep coincident bearings legible and connect displaced badges to their
	# precise bearing. Leave the existing quest and contact row clear.
	var ordered:=Array(party_bearings)
	ordered.sort()
	var previous:=-12.0
	for index in ordered.size():
		var member:Vector2=ordered[index]
		var anchor:=middle+clampf(member.x/(PI*.5),-1,1)*reach
		var x:=clampf(anchor,previous+24,size.x-18-24*(ordered.size()-index-1))
		previous=x
		var point:=Vector2(x,64)
		var color:Color=PARTY_COLORS[int(member.y)-1]
		if absf(x-anchor)>1:draw_line(Vector2(anchor,53),point,color,1.5,true)
		if absf(member.x)>PI*.5:
			var tail:=point+Vector2(signf(member.x)*11,0)
			draw_colored_polygon(PackedVector2Array([tail+Vector2(0,-4),tail+Vector2(signf(member.x)*6,0),tail+Vector2(0,4)]),color)
		badge(self,point,int(member.y))

func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.025,.045,.05,.72))
	var middle:=size.x*.5;var reach:=middle-18;var font:=ThemeDB.fallback_font
	if not party_markers.is_empty():_draw_pins(middle,reach)
	var names:=["N","NE","E","SE","S","SW","W","NW"]
	for degree in range(0,360,15):
		var angle:=wrapf(deg_to_rad(degree)-heading,-PI,PI)
		if absf(angle)>PI*.5:continue
		var horizontal:=middle+angle/(PI*.5)*reach
		var major:=degree%45==0
		draw_line(Vector2(horizontal,28),Vector2(horizontal,38 if major else 33),Color(.82,.9,.87,.8),1,true)
		if major:
			var title:String=names[int(degree/45.0)];var width:=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
			draw_string(font,Vector2(horizontal-width*.5,22),title,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("9cffe0") if degree%90==0 else Color("ced9d5"))
	draw_colored_polygon(PackedVector2Array([Vector2(middle-4,0),Vector2(middle+4,0),Vector2(middle,6)]),Color("eff6ef"))
	for contact:Vector2 in contacts:
		var center:=Vector2(middle+clampf(contact.x/(PI*.5),-1,1)*reach,47)
		var color:=Color("f2c95e") if contact.y>0 else Color("f2514f")
		if contact.y==0 and not pulse:color.a=.35
		draw_circle(center,6,Color(.04,.02,.02,.85));draw_circle(center,4.5,color)
		draw_circle(center+Vector2(-1.2,-1.3),1.6,Color(1,.94,.85,color.a*.7))
		if absf(contact.x)>PI*.5:draw_line(center+Vector2(7*signf(contact.x),-3),center+Vector2(10*signf(contact.x),0),color,1.5,true)
	if not party_bearings.is_empty():_draw_party(middle,reach)
	if not has_marker:return
	var marker:=Vector2(middle+marker_offset(),47);var color:=Color("f5ca78")
	if absf(bearing)>PI*.5:
		var direction:=1.0 if bearing>0 else -1.0
		draw_colored_polygon(PackedVector2Array([marker+Vector2(6*direction,0),marker+Vector2(-4*direction,-5),marker+Vector2(-4*direction,5)]),color)
	else:draw_colored_polygon(PackedVector2Array([marker+Vector2(0,-5),marker+Vector2(5,0),marker+Vector2(0,5),marker+Vector2(-5,0)]),color)
