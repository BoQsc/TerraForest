# SPDX-License-Identifier: 0BSD
extends Node
## Outlives the Multiplayer menu. Discovery and gateway calls are synchronous
## in Godot, so only the worker touches the gateway until it has finished.
const Directory=preload("server_directory.gd")
const Identity=preload("identity.gd")
const LEASE_SECONDS:=300
const RENEW_MS:=180000
const RETRY_MS:=30000
signal status_changed
var directory:=Directory.new()
var status:="Finding public IPv4…"
var _server_name:=""
var _port:=0
var _used:=0
var _capacity:=0
var _route:=""
var _mapping:Gateway
var _worker:Thread
var _lookup:HTTPRequest
var _renew_at:=0
var _closing:=false
static var _mapping_ports:Dictionary={}

class Gateway extends RefCounted:
	var upnp:RefCounted=UPNP.new()
	var owned:=false
	var mapped:=false
	var address:=""
	var _expires:=0
	func open(port:int)->void:
		mapped=false
		address=""
		if Time.get_ticks_msec()>=_expires:owned=false
		if not owned:
			if upnp.discover(2000)!=UPNP.UPNP_RESULT_SUCCESS:return
			var gateway:RefCounted=upnp.get_gateway()
			if gateway==null or not gateway.is_valid_gateway():return
		address=upnp.query_external_address()
		if not Directory.public_ipv4(address):return
		# Never fall back to a permanent rule or remove a refused mapping.
		var result:int=upnp.add_port_mapping(port,port,"TerraForest","UDP",LEASE_SECONDS)
		mapped=result==UPNP.UPNP_RESULT_SUCCESS
		if mapped:
			owned=true
			_expires=Time.get_ticks_msec()+LEASE_SECONDS*1000
	func close(port:int)->void:
		if owned and Time.get_ticks_msec()<_expires:upnp.delete_port_mapping(port,"UDP")
		owned=false

func start(port:int,capacity:int,used:int,options:Dictionary)->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	_port=port
	_capacity=capacity
	_used=used
	_server_name=options.get("name","").strip_edges().left(40)
	if _server_name.is_empty():_server_name=Identity.display(Identity.load_or_create())+"'s world"
	if not Directory.valid_name(_server_name):_server_name="TerraForest server"
	directory.changed.connect(_report)
	if options.get("upnp",true) and _mapping==null:_mapping=Gateway.new()
	_resolve()

func _resolve()->void:
	if _mapping!=null:
		if _mapping_ports.has(_port) and _mapping_ports[_port]!=get_instance_id():
			_renew_at=Time.get_ticks_msec()+500
			return
		_mapping_ports[_port]=get_instance_id()
		if _run(_mapping.open.bind(_port)):return
	_lookup_ipv4()

func _run(task:Callable)->bool:
	_worker=Thread.new()
	if _worker.start(task)==OK:return true
	_worker=null
	return false

func _lookup_ipv4()->void:
	_lookup=HTTPRequest.new()
	_lookup.timeout=6.0
	_lookup.body_size_limit=64
	_lookup.max_redirects=0
	add_child(_lookup)
	_lookup.request_completed.connect(_resolved)
	if _lookup.request("https://api.ipify.org")!=OK:_resolved(FAILED,0,[],PackedByteArray())

func _resolved(result:int,code:int,_headers:PackedStringArray,body:PackedByteArray)->void:
	_lookup.queue_free()
	_lookup=null
	if _closing:return
	var ip:=body.get_string_from_ascii().strip_edges() if result==HTTPRequest.RESULT_SUCCESS and code==200 else ""
	_register(ip,false)

func _register(ip:String,mapped:bool)->void:
	_renew_at=Time.get_ticks_msec()+(RENEW_MS if mapped or _mapping==null else RETRY_MS)
	if not Directory.public_ipv4(ip):
		directory.stop()
		_renew_at=Time.get_ticks_msec()+RETRY_MS
		_set_status("Public IPv4 unavailable · retrying. You can still invite players on your LAN.")
		return
	_route="UPnP mapped UDP %d"%_port if mapped else "Manual UDP %d forwarding required"%_port
	if directory.listing.get("ip","")!=ip:
		directory.stop()
		var advert:={"v":1,"id":Crypto.new().generate_random_bytes(32).hex_encode(),"ip":ip,
			"port":_port,"name":_server_name,"capacity":_capacity,"used":_used}
		var tag:=Directory.Build.local_tag()
		if not tag.is_empty():advert.build=tag
		directory.start(advert)
	_report()

func set_used(count:int)->void:
	_used=count
	directory.set_used(count)

func accepts(listing_id:String)->bool:
	return not _closing and directory.published and directory.listing.get("id","")==listing_id

func _report()->void:
	_set_status("%s · %s"%[directory.status,_route])

func _set_status(value:String)->void:
	if status==value:return
	status=value
	status_changed.emit()

func _process(delta:float)->void:
	if _worker!=null and not _worker.is_alive():
		_worker.wait_to_finish()
		_worker=null
		if _closing:
			_finish()
			return
		if Directory.public_ipv4(_mapping.address):_register(_mapping.address,_mapping.mapped)
		else:_lookup_ipv4()
	if _closing:return
	if _worker==null and _lookup==null and Time.get_ticks_msec()>=_renew_at:_resolve()
	directory.tick(delta)

func stop()->void:
	if _closing:return
	_closing=true
	directory.stop()
	if _lookup!=null:_lookup.cancel_request()
	if _worker==null:_finish()

func _finish()->void:
	if _mapping!=null and _mapping.owned and _run(_mapping.close.bind(_port)):return
	queue_free()

func _exit_tree()->void:
	directory.stop()
	if _worker!=null:_worker.wait_to_finish()
	if _mapping!=null:_mapping.close(_port)
	if _mapping_ports.get(_port)==get_instance_id():_mapping_ports.erase(_port)
