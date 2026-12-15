# SPDX-License-Identifier: 0BSD
extends RefCounted
## A separate Forge room is the live master list. Only the server-assigned
## sender can replace its row. No player grant or save identifier travels here.
const Realtime=preload("realtime.gd")
const Build=preload("res://addons/world_runtime/build_identity.gd")
const ROOM:="tf/servers/v1"
const ANNOUNCE:="tf.server"
const QUERY:="tf.servers"
const WITHDRAW:="tf.unlist"
const HEARTBEAT_MS:=10000
const STALE_MS:=30000
const MAX_ROWS:=128
signal changed
var rows:Dictionary={}
var listing:Dictionary={}
var online:=false
var published:=false
var status:="Offline"
var _net:Realtime
var _next_send:=0
var _next_scan:=0
var _dirty:=false
var _expires:Dictionary={}

static func public_ipv4(address:String)->bool:
	# Never direct a browser to local, reserved, shared, or multicast ranges.
	if address.length()>15 or not address.is_valid_ip_address():return false
	var parts:=address.split(".")
	if parts.size()!=4:return false
	for part:String in parts:
		if str(int(part))!=part or int(part)<0 or int(part)>255:return false
	var a:=int(parts[0])
	var b:=int(parts[1])
	var c:=int(parts[2])
	if a in [0,10,127] or a>=224:return false
	if a==100 and b>=64 and b<=127:return false
	if a==169 and b==254 or a==172 and b>=16 and b<=31:return false
	if a==192 and (b==168 or b==0 and c in [0,2] or b==88 and c==99):return false
	if a==198 and (b in [18,19] or b==51 and c==100):return false
	return not (a==203 and b==0 and c==113)

static func _integer(value:Variant,low:int,high:int)->bool:
	return (value is int or value is float) and value>=low and value<=high and value==int(value)

static func valid_name(value:String)->bool:
	if value.is_empty() or value.length()>40 or value!=value.strip_edges():return false
	for character:String in value:
		var code:=character.unicode_at(0)
		if code<32 or (code>=127 and code<=159) or code in [0x2028,0x2029] or (code>=0x202a and code<=0x202e) or (code>=0x2066 and code<=0x2069):return false
	return true

static func valid(data:Dictionary)->bool:
	if not _integer(data.get("v"),1,1) or not _integer(data.get("port"),1024,65535):return false
	if not _integer(data.get("capacity"),1,8) or not _integer(data.get("used"),0,int(data.capacity)):return false
	if not data.get("ip") is String or not public_ipv4(data.ip):return false
	if not data.get("id") is String or data.id.length()!=64:return false
	for digit:String in data.id:
		if digit not in "0123456789abcdef":return false
	return data.get("name") is String and valid_name(data.name)

func start(advert:Dictionary={},room:String=ROOM)->void:
	if _net!=null:return
	listing=advert.duplicate()
	_net=Realtime.new(room,"browser" if listing.is_empty() else "host")
	_net.on_message=_receive
	_net.on_status=_state
	_net.connect_now()

func stop()->void:
	if _net!=null:
		if published:_send(WITHDRAW,{})
		_net.close()
		_net=null
	_clear()
	listing.clear()

func _clear()->void:
	online=false
	published=false
	rows.clear()
	_expires.clear()
	_next_send=0
	_dirty=false

func _state(state:int)->void:
	_clear()
	status="Offline · retrying…" if state==Realtime.State.CLOSED else "Connecting…"
	changed.emit()

func refresh()->void:
	if online and listing.is_empty():_send(QUERY,{})

func set_used(count:int)->void:
	if listing.is_empty() or listing.used==count:return
	listing.used=count
	_dirty=true

func tick(delta:float)->void:
	if _net==null:return
	_net.poll(delta,8)
	var now:=Time.get_ticks_msec()
	if not online:return
	if not listing.is_empty():
		if now>=_next_send or (_dirty and now>=_next_send-HEARTBEAT_MS+1000):
			_next_send=now+HEARTBEAT_MS
			_dirty=false
			var sent:=valid(listing) and _send(ANNOUNCE,listing)
			if published!=sent or not sent:
				published=sent
				status="Listed" if sent else "Listing failed · retrying…"
				changed.emit()
	elif now>=_next_scan:
		_next_scan=now+500
		_expire(now)

func _expire(now:int)->void:
	for sender:String in _expires.keys():
		if now>=_expires[sender]:_remove(sender)

func _remove(sender:String)->void:
	_expires.erase(sender)
	if rows.erase(sender):changed.emit()

func _send(event:String,data:Dictionary)->bool:
	return _net!=null and _net.send({"type":"event","event":event,"data":data})

func _receive(frame:Dictionary)->void:
	match frame.get("type"):
		"ready":
			online=true
			status="Online"
			refresh()
			changed.emit()
		"presence":
			if rows.is_empty() or not frame.get("peers") is Array:return
			var present:Dictionary={}
			for peer:Variant in frame.peers:
				if peer is Dictionary and peer.get("peer_id") is String:present[peer.peer_id]=true
			for sender:String in rows.keys():
				if not present.has(sender):_remove(sender)
		"event":
			if not frame.get("event") is String:return
			if not online or not frame.get("peer_id") is String or frame.peer_id.is_empty() or frame.peer_id.length()>128:return
			var sender:String=frame.peer_id
			if not listing.is_empty():
				if frame.get("event")==QUERY:_dirty=true
				return
			if frame.get("event")==WITHDRAW:
				_remove(sender)
				return
			if frame.get("event")!=ANNOUNCE or not frame.get("data") is Dictionary:return
			if rows.size()>=MAX_ROWS and not rows.has(sender):return
			var data:Dictionary=frame.data
			if not valid(data):return
			_expires[sender]=Time.get_ticks_msec()+STALE_MS
			var row:={"v":1,"name":data.name,"ip":data.ip,"port":int(data.port),"id":data.id,"capacity":int(data.capacity),"used":int(data.used)}
			if Build.valid_tag(data.get("build")):row.build=data.build
			if rows.get(sender,{})!=row:
				rows[sender]=row
				changed.emit()
