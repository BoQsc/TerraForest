extends RefCounted

signal changed
signal edited
# Only explicit edits are shared. Zero invalidates a previous world’s pins.
signal marker_edited(identity:int,created:bool)
const LIMIT=64
const MAGIC=0x4b4d4654
const STYLE_MAGIC=0x324d4654
# Stable indices in archives and party updates. 64 fully styled markers
# occupy at most 3984 bytes, leaving space in the 4096-byte control value.
const ICONS:=["Flag","Home","Camp","Water","Tree","Danger","Star"]
const NAME_LENGTH:=24
const NAME_BYTES:=48
var markers:Array[Dictionary]=[]
var active_id:=0
var next_id:=1

static func valid_point(point:Vector2)->bool:
	return point.is_finite() and point.x>=0 and point.x<=2000 and point.y>=0 and point.y<=2000

func prepare(persistence:RefCounted)->bool:
	return persistence.register_component("map_markers_v1",capture_snapshot,restore_snapshot,self,PackedByteArray())

func find(identity:int)->Dictionary:
	for marker in markers:
		if marker.id==identity:return marker
	return {}

func describe(identity:int)->Dictionary:
	var marker:=find(identity)
	return {} if marker.is_empty() else {"marker_id":identity,"title":title(marker),"icon":marker.icon,"position":Vector3(marker.point.x,0,marker.point.y)}

static func title(marker:Dictionary)->String:
	return marker.label if not marker.label.is_empty() else "Marker %d"%marker.id

static func clean_label(value:String)->String:
	if value.is_empty():return ""
	var pattern:=RegEx.create_from_string("[\\p{C}\\p{Zl}\\p{Zp}]")
	var result:=pattern.sub(value.left(NAME_LENGTH)," ",true).strip_edges()
	while result.to_utf8_buffer().size()>NAME_BYTES:result=result.left(-1)
	return result.strip_edges()

func mark(point:Vector2,label:String="",icon:int=0)->int:
	if not valid_point(point) or markers.size()>=LIMIT or next_id>=0x7fffffff or icon<0 or icon>=ICONS.size():return 0
	var identity:=next_id;next_id+=1
	markers.append({"id":identity,"point":point,"label":clean_label(label),"icon":icon});active_id=identity
	changed.emit();edited.emit();marker_edited.emit(identity,true);return identity

func customize(identity:int,label:String,icon:int)->bool:
	var marker:=find(identity)
	if marker.is_empty() or icon<0 or icon>=ICONS.size():return false
	label=clean_label(label)
	if marker.label==label and marker.icon==icon:return true
	marker.label=label;marker.icon=icon
	changed.emit();edited.emit();marker_edited.emit(identity,false)
	return true

func activate(identity:int)->bool:
	if identity!=0 and find(identity).is_empty():return false
	if active_id!=identity:active_id=identity;changed.emit();edited.emit()
	return true

func unmark(identity:int)->bool:
	for index in markers.size():
		if markers[index].id==identity:
			markers.remove_at(index)
			if active_id==identity:active_id=0
			changed.emit();edited.emit();marker_edited.emit(identity,false);return true
	return false

func capture_snapshot()->PackedByteArray:
	var data:=PackedByteArray();data.resize(16+markers.size()*12)
	var styled:=markers.any(func(marker:Dictionary):return marker.icon!=0 or not marker.label.is_empty())
	data.encode_u32(0,STYLE_MAGIC if styled else MAGIC);data.encode_u32(4,next_id);data.encode_u32(8,active_id);data.encode_u32(12,markers.size())
	for index in markers.size():
		var offset:=16+index*12;var marker:Dictionary=markers[index]
		data.encode_u32(offset,marker.id);data.encode_float(offset+4,marker.point.x);data.encode_float(offset+8,marker.point.y)
		if styled:
			var text:PackedByteArray=marker.label.to_utf8_buffer()
			data.append(marker.icon);data.append(text.size());data.append_array(text)
	return data

static func decode(data:PackedByteArray)->Dictionary:
	if data.is_empty():return {"next":1,"active":0,"markers":[]}
	if data.size()<16 or data.decode_u32(0) not in [MAGIC,STYLE_MAGIC]:return {}
	var styled:=data.decode_u32(0)==STYLE_MAGIC
	var count:=data.decode_u32(12);var following:=data.decode_u32(4);var selected:=data.decode_u32(8)
	var cursor:=16+count*12
	if count>LIMIT or data.size()<cursor or following<1 or following>0x7fffffff:return {}
	var decoded:Array[Dictionary]=[];var identities:Dictionary={}
	for index in count:
		var offset:=16+index*12;var identity:=data.decode_u32(offset)
		var point:=Vector2(data.decode_float(offset+4),data.decode_float(offset+8))
		if identity<1 or identity>=following or identities.has(identity) or not valid_point(point):return {}
		var icon:=0;var label:=""
		if styled:
			if cursor+2>data.size():return {}
			icon=data[cursor];var length:=data[cursor+1];cursor+=2
			if icon>=ICONS.size() or length>NAME_BYTES or cursor+length>data.size():return {}
			var bytes:=data.slice(cursor,cursor+length);cursor+=length
			label=bytes.get_string_from_utf8()
			if label.to_utf8_buffer()!=bytes or clean_label(label)!=label:return {}
		identities[identity]=true;decoded.append({"id":identity,"point":point,"label":label,"icon":icon})
	if cursor!=data.size() or (selected!=0 and not identities.has(selected)):return {}
	return {"next":following,"active":selected,"markers":decoded}

func validate_snapshot(data:PackedByteArray)->bool:
	return not decode(data).is_empty()

func restore_snapshot(data:PackedByteArray)->bool:
	var decoded:=decode(data)
	if decoded.is_empty():return false
	markers.assign(decoded.markers);next_id=decoded.next;active_id=decoded.active;changed.emit();marker_edited.emit(0,false);return true
