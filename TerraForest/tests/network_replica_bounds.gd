# SPDX-License-Identifier: 0BSD
extends "res://tests/network_document.gd"
## Deterministic packet faults against the real native document. Socket delivery
## is independently covered by network_replication's three real processes.
const Replica=preload("res://addons/addon_network_peer/document_replica.gd")
const Wire=preload("res://addons/addon_network_peer/wire.gd")
var link:RefCounted
class Probe:
	extends "res://addons/addon_network_peer/network_peer.gd"
	var rejected:=false
	var sent:Array=[]
	func connected()->bool:return true
	func send_document(peer:int,kind:int,sequence:int,body:PackedByteArray)->bool:
		sent.append([peer,kind,sequence,body.duplicate()]);return true
	func _reject(_peer:int)->void:rejected=true
func _initialize()->void:run_bounds.call_deferred()
func deliver(kind:int,id:int,body:PackedByteArray,session:int=7)->void:
	adapter.document_packet.emit(1,Wire.unframe(Wire.frame(kind,session,id,body)))
func begin(id:int,bytes:PackedByteArray,revision:int=10)->void:
	deliver(Wire.Kind.SNAPSHOT_BEGIN,id,Wire.encode_value([revision,2,bytes.size(),Replica.digest(bytes),&"building.edit"]))
func chunk(id:int,offset:int,bytes:PackedByteArray)->void:
	var body:=PackedByteArray();body.resize(4);body.encode_u32(0,offset);body.append_array(bytes)
	deliver(Wire.Kind.SNAPSHOT_CHUNK,id,body)
func snapshot(id:int,bytes:PackedByteArray,revision:int=10)->void:
	begin(id,bytes,revision)
	for offset:int in range(0,bytes.size(),Replica.CHUNK_BYTES):chunk(id,offset,bytes.slice(offset,mini(offset+Replica.CHUNK_BYTES,bytes.size())))
	deliver(Wire.Kind.SNAPSHOT_END,id,PackedByteArray())
func run_bounds()->void:
	role="bounds";var context:=create_context("server")
	check(context!=null,"packet fault fixture owns the actual native provider")
	if context==null:finish();return
	var document:RefCounted=context.packages.entries("editor.tool")[0].value
	check(document.open_asset(1,load("res://addons/structures/prefabs/brick_cottage.tres"),{"id":"brick_cottage"}).ok,"existing complete prefab supplies native snapshot validation")
	var source:PackedByteArray=document.capture_state()
	check(document.new_scene(1,true).ok,"receiver begins with a different preserved native document")
	var before:PackedByteArray=document.capture_state()
	adapter=Probe.new();adapter.epoch=7;adapter.actor=1
	link=Replica.new();check(link.configure(adapter,document,document.edit,&"building",false),"packet harness uses the production replica and reflected native edit")
	adapter.admitted.emit(1,1,0)
	deliver(Wire.Kind.SNAPSHOT_BEGIN,1,Wire.encode_value([10,2,source.size(),Replica.digest(source),&"building.edit"]),6)
	check(document.capture_state()==before and link.stats().snapshot_bytes_peak==0,"wrong authority epoch cannot begin a transfer or mutate native state")
	begin(1,source);chunk(1,0,source.slice(0,64))
	check(not link.ready and document.capture_state()==before,"partial valid chunks never publish a partial native document")
	deliver(Wire.Kind.SNAPSHOT_END,1,PackedByteArray())
	check(not link.ready and document.capture_state()==before,"truncated snapshot end preserves the exact prior document")
	deliver(Wire.Kind.SNAPSHOT_BEGIN,2,Wire.encode_value([10,2,Replica.MAX_BYTES+1,Replica.digest(source),&"building.edit"]))
	check(document.capture_state()==before and link.stats().snapshot_bytes_peak==source.size(),"oversized candidate is refused before allocating its declared size")
	begin(3,source);chunk(3,1,source.slice(0,64))
	check(link._buffer.is_empty() and document.capture_state()==before,"out-of-order chunk clears the candidate without changing native state")
	begin(4,source);var corrupt:=source.duplicate();corrupt[corrupt.size()-1]^=1;chunk(4,0,corrupt)
	deliver(Wire.Kind.SNAPSHOT_END,4,PackedByteArray())
	check(not link.ready and document.capture_state()==before,"complete hash-mismatched packet cannot publish")
	var invalid:=PackedByteArray([1,2,3,4]);snapshot(5,invalid)
	check(not link.ready and document.capture_state()==before,"matching transport hash cannot bypass native snapshot validation")
	snapshot(6,source)
	check(link.ready and link.revision==10 and document.capture_state()==source,"later complete validated transfer publishes exact native state")
	var change:=Wire.encode_value([10,11,&"building.edit",[Vector3(20,0,20),1]])
	deliver(Wire.Kind.CHANGE,6,change)
	var edited:PackedByteArray=document.capture_state();var local_revision:int=document.revision()
	check(link.ready and link.revision==11 and edited!=source,"committed change projects through the actual native operation")
	deliver(Wire.Kind.CHANGE,6,change)
	check(document.revision()==local_revision and document.capture_state()==edited,"duplicate committed delivery has no native mutation or revision churn")
	deliver(Wire.Kind.CHANGE,5,Wire.encode_value([11,12,&"building.edit",[Vector3(21,0,20),1]]))
	check(link.ready and document.capture_state()==edited,"stale transfer change cannot modify a newer document")
	deliver(Wire.Kind.CHANGE,6,Wire.encode_value([12,13,&"building.edit",[Vector3(21,0,20),1]]))
	check(not link.ready and document.capture_state()==edited,"revision gap refuses the edit and preserves the last valid native state")
	adapter.polled.emit()
	check(adapter.sent[-1][1]==Wire.Kind.RESYNC,"revision gap requests a fresh authority snapshot")
	snapshot(7,edited,11)
	check(link.ready and link.revision==11 and document.capture_state()==edited,"resynchronization converges without replaying the missing or duplicate edit")
	deliver(Wire.Kind.CHANGE,7,Wire.encode_value([11,12,&"building.edit",[Vector3(21,0,20),1]]),6)
	check(link.ready and document.capture_state()==edited,"old-epoch change cannot mutate a recovered document")
	begin(8,edited);link._deadline=Time.get_ticks_msec()-1;adapter.polled.emit()
	check(adapter.rejected and document.capture_state()==edited,"incomplete transfer expires without deleting native state")
	link.close();link=null;adapter=null;context.close();await process_frame;finish()
