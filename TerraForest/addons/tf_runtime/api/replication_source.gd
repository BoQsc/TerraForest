# SPDX-License-Identifier: 0BSD
extends RefCounted
## One trusted component-family binding. The actual native owner supplies its
## codec and records. Policies belong here; no field/RPC schema is copied here.
var identity:=""
var native_owner:RefCounted
var _description:Dictionary={}
var _scope:WeakRef
var authority_only:=true
var required:=false
var interest_radius:=128.0
var input_limit:=0
var frequency_hz:=20
var world_view_required:=false

func register_source(context:RefCounted,source_id:String)->bool:
	if _scope!=null or context==null or context.cancelled or not valid_policy() or not preload("../engine/package_manifest.gd").valid_id(source_id):return false
	_scope=weakref(context);identity=source_id
	return context.provide("replication.source",identity,self)
func bind_owner(owner:RefCounted)->bool:
	if native_owner!=null or owner==null or owner.get_script()!=null or not valid_policy():return false
	for method:StringName in [&"replication_description",&"drain_records",&"apply_records"]:
		if not owner.has_method(method):return false
	var value:Variant=owner.replication_description()
	if not value is Dictionary or not value.get("codec") is String or not value.get("version") is int or not value.get("record_bytes") is int:return false
	if value.codec.is_empty() or value.version<1 or value.record_bytes<32 or value.record_bytes>544:return false
	native_owner=owner;_description=value.duplicate(true);return true
func description()->Dictionary:return _description.duplicate(true)
func valid_policy()->bool:return authority_only and frequency_hz>=1 and frequency_hz<=20 and is_finite(interest_radius) and interest_radius>0 and input_limit>=0 and input_limit<=1200
func policy()->Dictionary:return {"required":required,"authority_only":authority_only,"interest_radius":interest_radius,"input_limit":input_limit,"frequency_hz":frequency_hz,"world_view_required":world_view_required}
func begin(_scene:Node,_authority:bool)->bool:return native_owner!=null
func stop()->void:native_owner=null;_description.clear()
func admit_actor(_principal:int,_entity:int,_generation:int,_local:bool)->bool:return true
func suspend_actor(_principal:int)->void:pass
func resume_actor(_principal:int)->bool:return true
func retire_actor(_principal:int,_entity:int,_generation:int)->void:pass
func accept_intent(_principal:int,_bytes:PackedByteArray)->bool:return false
func capture_intent()->PackedByteArray:return PackedByteArray()
func predict_intent(_bytes:PackedByteArray,_view:int)->bool:return false
func intent_packet()->PackedByteArray:return PackedByteArray()
func received()->void:pass
func max_players()->int:return 128
func simulate(_tick:int,_view:int)->bool:return true
func present(_tick:float)->void:pass
func interest_position(_principal:int)->Vector3:return Vector3.INF
func simulation_ready()->bool:return true
func establish_view(_view:int)->bool:return true
func resync_required()->bool:return false
