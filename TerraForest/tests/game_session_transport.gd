# SPDX-License-Identifier: 0BSD
extends SceneTree
class SnapshotProbe extends "res://addons/addon_network_peer/state_transfer.gd":
	var captures:=0
	func _capture_snapshot(document:RefCounted)->PackedByteArray:
		captures+=1;return super._capture_snapshot(document)
class SnapshotSink extends RefCounted:
	signal document_packet(peer:int,packet:Dictionary)
	signal admitted(peer:int,actor:int,last:int)
	signal peer_left(peer:int)
	signal stopped(reason:String)
	signal command_applied(peer:int,command:RefCounted,result:Dictionary)
	signal polled
	var after_send:Callable
	var sent:Array=[]
	func acquire_document(_owner:Object)->bool:return true
	func release_document(_owner:Object)->bool:return true
	func _reject(_peer:int)->void:pass
	func send_document(peer:int,kind:int,_id:int,_bytes:PackedByteArray)->bool:
		sent.append([peer,kind])
		if after_send.is_valid():after_send.call(peer)
		return true
class RetiringSource extends RefCounted:
	var owner:RefCounted
	var registry:RefCounted
	func replication_description()->Dictionary:return owner.replication_description()
	func drain_records()->PackedByteArray:
		registry.unregister_source(7)
		return owner.drain_records()
	func apply_records(bytes:PackedByteArray)->bool:return owner.apply_records(bytes)
## Framing/scheduling only; actual ENet/domain integration has separate proofs.
var failures:=0
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func constant(name:String)->int:return ClassDB.class_get_integer_constant("NativeReplication",name)
func codec()->RefCounted:return ClassDB.instantiate("NativeReplication")
func _initialize()->void:run.call_deferred()
func run()->void:
	if "--credit-lab" in OS.get_cmdline_user_args():
		credit_lab()
		return
	var loader:=preload("res://addons/world_runtime/world_session.gd")
	var progress:Dictionary={"manifest_bytes":1048576,"manifest_received":524288,"received_bytes":1048576,"verified_bytes":524288}
	check("world index" in loader.transfer_caption(progress),"join progress identifies the world index")
	progress.checking_cache=true
	check("local world files" in loader.transfer_caption(progress),"local verification has a distinct progress message")
	progress.checking_cache=false;progress.manifest_received=1048576;progress.reused_bytes=524288
	var caption:String=loader.transfer_caption(progress)
	check("1.0 MiB received" in caption and "0.5 MiB verified" in caption and "0.5 MiB reused" in caption,"join progress distinguishes verified local content from network traffic")
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	var core:=codec();var control:=constant("CONTROL");var input:=constant("INPUT");var motion:=constant("MOTION");var bulk:=constant("BULK")
	var session:=constant("SESSION");var intent:=constant("INTENT");var state:=constant("STATE");var domain:=constant("DOMAIN")
	var header:=constant("HEADER");var maximum:=constant("MOTION_BYTES")
	var packet:PackedByteArray=core.frame(session,control,0,42,3,PackedByteArray([1,2,3]))
	var decoded:Dictionary=core.unframe(packet)
	check(decoded.ok and decoded.epoch==42 and decoded.sequence==3 and decoded.body==PackedByteArray([1,2,3]),"native session envelope round trips exact bounded bytes")
	check(core.frame(intent,input,1,42,0xffffffff,PackedByteArray()).size()==header,"unsigned sequence wrap boundary remains representable")
	for fields in [[session,bulk,0,42,0],[intent,input,0,42,0],[state,control,1,42,0],[domain,bulk,0,42,0],[99,input,1,42,0],[intent,input,1,0,0],[intent,input,-1,42,0],[intent,input,65536,42,0],[intent,input,1,42,-1],[intent,input,1,42,0x100000000]]:
		check(core.frame(fields[0],fields[1],fields[2],fields[3],fields[4],PackedByteArray()).is_empty(),"invalid lane/kind/identity/window is refused: "+str(fields))
	for cut in packet.size():check(not core.unframe(packet.slice(0,cut)).ok,"truncated envelope refused at byte"+str(cut))
	var bad:=packet.duplicate();bad[22]=1;check(not core.unframe(bad).ok,"reserved header bits cannot change protocol meaning")
	bad=packet.duplicate();bad.append(0);check(not core.unframe(bad).ok,"trailing bytes cannot bypass declared payload length")
	bad=packet.duplicate();bad[4]^=1;check(not core.unframe(bad).ok,"different session envelope version fails closed")
	var body:=PackedByteArray();body.resize(maximum-header)
	check(core.frame(state,motion,1,42,0,body).size()==maximum,"maximum motion envelope includes its application header")
	body.append(0);check(core.frame(state,motion,1,42,0,body).is_empty(),"motion exceeding the datagram budget is refused")
	check(not core.enqueue(1,control,packet),"unconfigured native queue creates no active transport state")
	check(core.configure(2) and not core.configure(2),"session scheduling capacity is configured once before use")
	check(not codec().configure(129) and not codec().configure(2,1),"unsupported capacity/bandwidth is explicit refusal")
	for sequence in 3:check(core.enqueue(1,input,core.frame(intent,input,1,42,sequence,PackedByteArray([sequence])),7),"latest input packet admits bounded coalescing")
	check(core.stats().coalesced==2 and core.stats().queued_bytes==header+1,"superseded unsent input keeps one bounded payload")
	check(core.enqueue(1,input,core.frame(intent,input,2,42,0,PackedByteArray()),7),"same coalescing key cannot erase another component family")
	var sent:Array=core.drain(1)
	check(sent.size()==2 and core.unframe(sent[0].bytes).sequence==2,"native drain sends newest input and preserves independent domains")
	var bulk_body:=PackedByteArray();bulk_body.resize(3000)
	for peer in [1,2]:
		for i in 12:check(core.enqueue(peer,bulk,core.frame(domain,bulk,3,42,i,bulk_body)),"bounded bulk queued for peer"+str(peer))
	check(core.enqueue(1,input,core.frame(intent,input,1,42,8,body.slice(0,32)),8),"input progresses while bulk is queued")
	check(core.enqueue(1,control,packet),"control progresses while bulk is queued")
	check(core.enqueue(2,motion,core.frame(state,motion,1,42,8,body.slice(0,64)),8),"motion progresses on another peer")
	sent=core.drain(2)
	var lanes:Dictionary={};var peers:Dictionary={}
	for value:Dictionary in sent:lanes[value.lane]=true;peers[value.peer]=true
	check(lanes.has(input) and lanes.has(control) and lanes.has(motion) and peers.size()==2,"native weighted fairness serves fast lanes and both peers during bulk")
	check(core.stats().queued_bytes>0,"bulk is paced rather than dumped into an unbounded reliable engine queue")
	check(core.drain(1).is_empty(),"monotonic scheduling rejects a backwards clock")
	core.remove_peer(1);check(core.stats().peers==1,"disconnect releases exactly one peer queue")
	core.clear();check(core.stats().queued_bytes==0 and core.stats().peers==0,"session close releases all queued payloads")
	var limiter:=codec();limiter.configure(1)
	var bytes_sent:=0;var peak:=0
	for step in range(1001):
		limiter.enqueue(1,bulk,limiter.frame(domain,bulk,1,42,step,bulk_body))
		for value:Dictionary in limiter.drain(step*1000):bytes_sent+=value.bytes.size()
		peak=maxi(peak,limiter.stats().queued_bytes)
	check(bytes_sent<=constant("BANDWIDTH")+24576,"aggregate scheduling bounds one-second application output including finite startup credit")
	check(peak<=constant("MAX_PEER_BYTES") and limiter.stats().rejected>0,"backpressure preserves the declared per-peer queue bound")
	check(not limiter.enqueue(2,control,packet),"outbound peer capacity is enforced without a two-player wire format")
	check(not limiter.enqueue(1,bulk,packet),"header lane cannot be relabelled to evade scheduling")
	limiter.clear()
	record_sources()
	snapshot_fanout()
	await enet_domains()
	quit(1 if failures else 0)
# Offline only. Drive the real credit scheduler with a deterministic 60 Hz
# clock, 20 Hz full-family state, and the same two production credit profiles.
class CreditProbe:
	const STEPS:=240
	const DRAIN:=180
	var queue:RefCounted=ClassDB.instantiate("NativeReplication")
	var codec_owner:RefCounted=ClassDB.instantiate("NativeReplicatedValues")
	var peers:int
	var families:int
	var records:int
	var immediate:bool
	var latest:=PackedInt32Array()
	var last_delivery:=PackedInt32Array()
	var valid:=true
	var state_count:=0
	var control_count:=0
	var control_lag:=0
	var largest_gap:=0
	var greatest_age:=0
	var duplicates:=0
	var offered:=0
	var first_empty:=-1
	var prepared:Array[PackedByteArray]=[]
	var motion:=ClassDB.class_get_integer_constant("NativeReplication","MOTION")
	var state:=ClassDB.class_get_integer_constant("NativeReplication","STATE")
	var control:=ClassDB.class_get_integer_constant("NativeReplication","CONTROL")
	var session_kind:=ClassDB.class_get_integer_constant("NativeReplication","SESSION")
	func drain(tick:int)->void:
		for item:Dictionary in queue.drain(1000000+tick*1000000/60):
			var decoded:Dictionary=queue.unframe(item.bytes)
			if not decoded.ok:valid=false;return
			if item.lane==control:
				control_count+=1
				control_lag=maxi(control_lag,tick-int(decoded.sequence))
				continue
			var index:int=(int(item.peer)-1)*families+int(decoded.domain)-1
			var revision:int=int(decoded.sequence)/latest.size()
			valid=valid and item.lane==motion and decoded.body.size()==56*records and int(decoded.sequence)%latest.size()==index
			if not prepared.is_empty():
				var start:=(index%families)*records*56
				valid=prepared[revision].slice(start,start+records*56)==decoded.body and valid
			if latest[index]>=revision:duplicates+=1
			if tick<STEPS:
				largest_gap=maxi(largest_gap,tick-last_delivery[index])
			last_delivery[index]=tick
			latest[index]=revision
			state_count+=1
	func run(spec:Array,expanded:bool,flush:bool,recovery:bool)->Array:
		peers=spec[0];families=spec[1];records=spec[2];immediate=flush
		latest.resize(peers*families);latest.fill(-1)
		last_delivery.resize(latest.size())
		valid=queue.configure(peers,4*1024*1024 if expanded else 128*1024)
		if expanded:valid=queue.configure_credit_window(65536,131072) and valid
		for tick in STEPS:
			if tick%60==0:
				for p in peers:
					valid=queue.enqueue(p+1,control,queue.frame(session_kind,control,0,1,tick,PackedByteArray([1]))) and valid
			if tick%3==0:
				var revision:=tick/3
				var packet_data:Array[PackedByteArray]=[]
				if prepared.is_empty():
					for i in records:
						valid=codec_owner.set_value(i+1,1,Vector3.ZERO,revision) and valid
					var data:PackedByteArray=codec_owner.drain_records()
					valid=data.size()==56*records and valid
					for f in families:packet_data.append(data)
				else:
					for f in families:packet_data.append(prepared[revision].slice(f*records*56,(f+1)*records*56))
				for i in latest.size():
					var family:=1+i%families
					var bytes:PackedByteArray=queue.frame(state,motion,family,1,revision*latest.size()+i,packet_data[family-1])
					offered+=1
					valid=queue.enqueue(1+i/families,motion,bytes,family) and valid
					if immediate:drain(tick)
			drain(tick)
			for i in latest.size():
				var age:=tick-(latest[i]*3 if latest[i]>=0 else 0)
				greatest_age=maxi(greatest_age,age)
		var before:Dictionary=queue.stats()
		var behind:=0
		for i in latest.size():
			if latest[i]!=STEPS/3-1:behind+=1
			largest_gap=maxi(largest_gap,STEPS-last_delivery[i])
		# Optional observation continues after the original three-second miss.
		# The extra interval has no new offered load and earns no service credit.
		var observation:=2*DRAIN if recovery else DRAIN
		for extra in observation+1:
			if queue.stats().queued_bytes==0:first_empty=extra;break
			if extra==observation:break
			drain(STEPS+extra)
		var final:Dictionary=queue.stats()
		valid=valid and first_empty>=0 and final.rejected==0 and duplicates==0 and control_count==peers*4
		valid=valid and state_count+final.coalesced==offered and final.drained_packets==state_count+control_count
		for revision in latest:valid=valid and revision==STEPS/3-1
		return [spec,expanded,flush,offered,state_count,final.coalesced,before.queued_bytes,final.peak_bytes,
			behind,greatest_age,largest_gap,first_empty,control_lag,valid]
func credit_lab()->void:
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	if "--credit-grouping" in OS.get_cmdline_user_args():
		credit_grouping()
		return
	var cases:=0
	var recovery:="--credit-recovery" in OS.get_cmdline_user_args()
	var overdue:=0
	for spec in [[3,4,1],[3,4,2],[3,4,4],[3,4,8],[3,4,16],[16,4,4],[16,16,4],[16,32,4],[16,32,16]]:
		for expanded in [false,true]:
			for flush in [true,false]:
				var row:=CreditProbe.new().run(spec,expanded,flush,recovery)
				print("CREDIT_CASE ",JSON.stringify(row))
				if row[11]<0 or row[11]>CreditProbe.DRAIN:overdue+=1
				if not row[-1]:failures+=1
				cases+=1
	if recovery:print("CREDIT_RECOVERY cases=",cases," incomplete_at_3s=",overdue," errors=",failures)
	else:print("CREDIT_PROOF cases=",cases," failures=",failures)
	quit(1 if failures else 0)
func credit_grouping()->void:
	# All 64 values have identical visibility, ownership, cadence and codec.
	# Keep every original native body, changing only the packet boundaries.
	var owner:RefCounted=ClassDB.instantiate("NativeReplicatedValues")
	var changes:Array[PackedByteArray]=[]
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256)
	for revision in 80:
		for i in 64:
			if not owner.set_value(i+1,1,Vector3.ZERO,revision*64+i):failures+=1
		var data:PackedByteArray=owner.drain_records()
		if data.size()!=64*56:failures+=1
		changes.append(data);hash.update(data)
	var cases:=0
	for peers in [3,16]:
		for families in [16,8,4]:
			for expanded in [false,true]:
				for flush in [true,false]:
					var probe:=CreditProbe.new()
					probe.prepared=changes
					var row:=probe.run([peers,families,64/families],expanded,flush,false)
					print("GROUP_CASE ",JSON.stringify(row))
					if not row[-1]:failures+=1
					cases+=1
	print("GROUP_PROOF cases=",cases," failures=",failures," data_sha256=",hash.finish().hex_encode())
	quit(1 if failures else 0)
func snapshot_fanout()->void:
	var context:RefCounted=load("res://addons/tf_runtime/engine/world_context.gd").new("server")
	for path:String in ["tf_runtime","tf_authoring","addon_scene_workshop"]:context.packages.stage("res://addons/"+path+"/module.json",true)
	check(context.packages.activate("example.scene_workshop").ok,"snapshot fan-out activates the actual authoring facade and native codec")
	var document:RefCounted=context.packages.entries("editor.tool")[0].value
	check(document.new_scene(1).ok and document.edit(1,Vector3.ZERO,97).ok,"snapshot fan-out uses a real canonical native authoring document")
	var sink:=SnapshotSink.new();var transfer:=SnapshotProbe.new()
	check(transfer._configure_transfer(sink,document,true),"snapshot fan-out configures the common production transfer owner")
	for peer in [1,2]:transfer._outgoing[peer]={"bytes":PackedByteArray(),"queue":[]}
	transfer.refresh()
	check(transfer.captures==1 and transfer._outgoing[1].bytes==transfer._outgoing[2].bytes,"two recipients share one complete native generation and one serialization")
	var old:int=document.revision()
	sink.after_send=func(peer:int)->void:
		if peer==1:document.edit(1,Vector3(1,0,0),97)
	transfer.refresh()
	check(transfer.captures==3 and transfer._outgoing[1].revision==old and transfer._outgoing[2].revision==document.revision(),"a source edit during send cannot reuse the preceding generation for another recipient")
	sink.sent.clear();sink.after_send=func(peer:int)->void:
		if peer==1:transfer._left(2)
	transfer.refresh()
	check(sink.sent.size()==1 and not transfer._outgoing.has(2),"peer retirement during fan-out cannot resurrect its transfer")
	sink.after_send=Callable();transfer.close();context.close()

func record_sources()->void:
	var canonical:RefCounted=ClassDB.instantiate("NativeReplicatedValues");var projection:RefCounted=ClassDB.instantiate("NativeReplicatedValues")
	var notices:={"owned":0,"view":0}
	canonical.changed.connect(func():notices.owned+=1);projection.changed.connect(func():notices.view+=1)
	check(canonical.set_value(1,1,Vector3.ZERO,17) and notices.owned==1,"public canonical native mutation emits the save-owner change signal without a script shadow setter")
	var initial:PackedByteArray=canonical.drain_records()
	check(projection.apply_records(initial) and projection.apply_records(initial) and notices.view==1,"received canonical values notify once and duplicate records do not repeatedly dirty a view")
	check(not canonical.set_value(2,1,Vector3.ZERO,NAN) and notices.owned==1,"rejected canonical mutation cannot dirty saved addon state")
	var fresh:RefCounted=ClassDB.instantiate("NativeReplicationRegistry")
	check(canonical.drain_records().is_empty() and fresh.register_source(1,canonical) and fresh.set_interest(3,Vector3.ZERO,64) and not fresh.collect(3,1).is_empty() and notices.owned==1,"a fresh registry obtains complete canonical state after earlier dirty drains without rewriting or dirtying the save owner")
	var retiring:RefCounted=ClassDB.instantiate("NativeReplicationRegistry");var retiring_view:RefCounted=ClassDB.instantiate("NativeReplicatedValues")
	retiring.register_source(7,retiring_view)
	retiring_view.changed.connect(func():retiring.unregister_source(7))
	check(not retiring.receive(7,initial,1) and retiring.stats().families==0,"optional source retirement from its canonical change callback cannot commit a receipt to a removed family")
	var publishing:RefCounted=ClassDB.instantiate("NativeReplicationRegistry");var callback:=RetiringSource.new()
	callback.owner=ClassDB.instantiate("NativeReplicatedValues");callback.registry=publishing
	var survivor:RefCounted=ClassDB.instantiate("NativeReplicatedValues")
	callback.owner.set_value(1,1,Vector3.ZERO,1);survivor.set_value(2,1,Vector3.ZERO,2)
	check(publishing.register_source(7,callback) and publishing.register_source(9,survivor) and publishing.refresh_sources() and publishing.stats().families==1 and publishing.stats().records==1,"source retirement during bounded collection preserves iteration and independent families")
	var host:RefCounted=ClassDB.instantiate("NativeReplicationRegistry");var client:RefCounted=ClassDB.instantiate("NativeReplicationRegistry")
	var source:RefCounted=ClassDB.instantiate("NativeReplicatedValues");var view:RefCounted=ClassDB.instantiate("NativeReplicatedValues");var other:RefCounted=ClassDB.instantiate("NativeReplicatedValues")
	check(host.register_source(7,source) and client.register_source(7,view) and host.register_source(9,other),"generic registry discovers actual native codec owners for independent families")
	check(not host.register_source(7,source) and not host.register_source(10,RefCounted.new()),"duplicate families and owners without native record contracts are refused")
	check(source.set_value(1,1,Vector3.ZERO,Color(.2,.4,.6,1)) and source.set_value(2,1,Vector3(10000,0,0),17),"second source owns canonical typed values without player/router changes")
	check(not source.set_value(3,1,Vector3.ZERO,RefCounted.new()) and not source.set_value(3,1,Vector3.ZERO,NAN),"typed value codec never admits objects or nonfinite values")
	var sparse:=true
	for i in range(10,1034):sparse=source.set_value(i,1,Vector3(10000+i*64,0,0),i) and sparse
	check(sparse and other.set_value(1,1,Vector3.ZERO,true) and host.refresh_sources(),"native source publication accepts sparse batches and overlapping IDs in different families")
	check(host.set_interest(42,Vector3.ZERO,64),"native interest binds a stable numeric peer and bounded spatial window")
	var bytes:PackedByteArray=host.collect(42,7);var original:=bytes.duplicate()
	check(bytes.size()==source.replication_description().record_bytes and host.stats().candidates<10,"sparse interest inspects nearby membership instead of scanning all1026 source records")
	check(client.receive(7,bytes,1) and view.get_value(1).value==Color(.2,.4,.6,1) and not view.get_value(2).ok,"opaque native component records apply only relevant canonical values")
	check(host.acknowledge(42,7,client.receipt(7,bytes)) and host.collect(42,7).is_empty(),"acknowledged stationary state leaves no dirty resend")
	check(source.set_value(1,1,Vector3.ZERO,5) and host.refresh_sources(),"canonical owner edit automatically enters the shared dirty stream")
	bytes=host.collect(42,7)
	check(client.receive(7,bytes,2) and host.collect(42,7)==bytes,"lost final acknowledgement keeps the full latest record pending")
	check(client.receive(7,bytes,3) and not client.receive(7,original,2) and view.get_value(1).value==5,"stream sequence refuses reordered state while current retries remain idempotent")
	host.acknowledge(42,7,client.receipt(7,bytes))
	host.set_interest(42,Vector3(10000,0,0),64);bytes=host.collect(42,7)
	check(client.receive(7,bytes,4) and not view.get_value(1).ok and view.get_value(2).ok,"leaving relevance hides a view and admits another without deleting owner data")
	host.acknowledge(42,7,client.receipt(7,bytes));host.set_interest(42,Vector3.ZERO,64);bytes=host.collect(42,7)
	check(client.receive(7,bytes,5) and view.get_value(1).value==5,"reentering relevance restores an unchanged acknowledged generation")
	host.acknowledge(42,7,client.receipt(7,bytes));check(source.erase_value(1,1) and host.refresh_sources(),"source retirement produces a native tombstone")
	bytes=host.collect(42,7);check(client.receive(7,bytes,6) and not view.get_value(1).ok,"retirement removes the client view")
	check(client.receive(7,original,7) and not view.get_value(1).ok,"late old generation cannot resurrect retired canonical state even in a newer envelope")
	check(not source.set_value(1,1,Vector3.ZERO,9) and source.set_value(1,2,Vector3.ZERO,9) and host.refresh_sources(),"reusing an entity requires a newer spawn generation")
	bytes=host.collect(42,7);check(client.receive(7,bytes,8) and view.get_value(1).generation==2,"new generation admits fresh state after retirement")
	check(host.unregister_source(7) and not host.register_source(7,source) and not host.collect(42,9).is_empty() and source.get_value(1).value==9,"addon removal preserves canonical data and independent families; retired family IDs stay retired")
	var saved:PackedByteArray=source.capture_storage_snapshot();var restored:RefCounted=ClassDB.instantiate("NativeReplicatedValues")
	check(source.validate_storage_snapshot(saved) and restored.restore_storage_snapshot(saved) and restored.get_value(1)==source.get_value(1),"canonical typed owner saves and restores its actual native records without a second serializer")
	if saved.is_empty():return
	var corrupt:=saved.duplicate();corrupt[-1]^=1
	check(not restored.restore_storage_snapshot(corrupt) and restored.get_value(1)==source.get_value(1),"corrupt saved typed data refuses before replacing live state")
	check(restored.drain_records().size()>1168,"restored canonical records publish through bounded registry batches rather than the motion packet size")
	host.remove_peer(42);check(host.stats().peers==0,"disconnect releases acknowledged relevance history")

const Adapter=preload("res://addons/addon_network_peer/network_peer.gd")
const Dispatch=preload("res://addons/tf_runtime/engine/command_dispatch.gd")
const Command=preload("res://addons/tf_runtime/api/command.gd")
const Wire=preload("res://addons/addon_network_peer/wire.gd")
class Counter:
	extends RefCounted
	var value:=0
	func revision()->int:return value
	func bump(actor:int,amount:int)->bool:
		if actor!=2:return false
		value+=amount;return true
func until(predicate:Callable,publish:Callable=Callable())->bool:
	var deadline:=Time.get_ticks_msec()+5000
	while not predicate.call() and Time.get_ticks_msec()<deadline:
		if publish.is_valid():
			publish.call()
			await physics_frame
		else:await process_frame
	return predicate.call()
class ActivitySink extends RefCounted:
	var trip:Array=[]
	var arrival:=Vector3.ZERO
	func arrived(point:Vector3)->void:arrival=point
	const VEHICLES:=65535
	const CREATURES:=65534
	const EFFECTS:=65533
	const PARTY:=65532
	var creatures:RefCounted
	var private_events:Array=[]
	var actions:Array=[]
	func action_in_range(_id:int,point:Vector3)->bool:return point.length()<96
	func present_action(event:Array)->void:actions.append(event)
	func receive_private(fields:Array)->void:private_events.append(fields)
	var principal:=0
	var transitions:Array=[]
	var frames:Dictionary={}
	func request(id:int,fields:Array)->void:
		if fields==["seat_request",7]:principal=id
		if fields[0]=="travel_request":trip=[id,fields[1]]
	func ride(fields:Array)->void:transitions.append(fields)
	func receive(domain:int,tick:int,data:PackedByteArray)->void:frames[domain]=[tick,data]

class PartyBridge extends RefCounted:
	var bodies:Dictionary={}
	func authoritative_body(id:int)->CharacterBody3D:return bodies.get(id)

class MarkerRoute extends "res://addons/addon_game_session/session_service.gd":
	var busy:=false
	var deliveries:Array=[]
	func _control(peer:int,fields:Array)->bool:
		if fields[0]!="party_marks":return true
		if busy:return false
		deliveries.append([peer,fields])
		return true

func marker_routing()->void:
	var host:=MarkerRoute.new()
	host._server=true;host.mode="hosting";host.principal=1
	var social:RefCounted=host.social
	social.admitted(1,1,1)
	for id:int in [42,43,44]:
		host._peers[id+10]={"state":"active","principal":id}
		social.admitted(id,id,1)
	social._change_party(42,"invite",43)
	social._change_party(43,"accept",42)
	var pin:=preload("res://addons/player_runtime/map_markers.gd").new()
	pin.mark(Vector2(50,90));pin.activate(0)
	host._server_control(54,["party_marks",42,pin.capture_snapshot()])
	social.flush_markers()
	check(host.deliveries.is_empty() and social._marks.is_empty(),"an outsider cannot place a pin for another party")
	host.busy=true
	host._server_control(53,["party_marks",42,pin.capture_snapshot()])
	social.flush_markers()
	pin.mark(Vector2(200,150));pin.activate(0)
	host._server_control(53,["party_marks",42,pin.capture_snapshot()])
	host.busy=false;social.flush_markers();social.flush_markers()
	check(host.deliveries==[[52,["party_marks",43,pin.capture_snapshot()]]] and social.party_markers.is_empty(),"a refused send retries only the newest set for the other guest and excludes the host")
	social._change_party(42,"invite",44)
	social._change_party(44,"accept",42)
	social._change_party(42,"leave",0)
	social.flush_markers()
	check(host.deliveries.size()==2 and host.deliveries[-1][0]==54 and social.party(44)==43,"a late member still receives the remaining author's pins after leadership transfers")
	host._server_control(53,["party_marks",43,PackedByteArray()])
	social._change_party(43,"kick",44)
	social.flush_markers()
	check(host.deliveries.size()==2 and social._pending_marks.is_empty(),"kicking a member cancels their pending delivery")
	social.departed(43)
	check(social._marks.is_empty(),"disconnect removes the author's shared set")

func party_motion(host:RefCounted,guest:RefCounted,motion:RefCounted)->void:
	var bridge:=PartyBridge.new()
	motion._bridge=weakref(bridge)
	for id:int in [1,42]:
		var body:=CharacterBody3D.new()
		root.add_child(body)
		bridge.bodies[id]=body
		motion.creatures._players[id]={"life":ClassDB.instantiate("NativePlayerLife")}
	bridge.bodies[1].position=Vector3(1200,12,300)
	bridge.bodies[42].position=Vector3(40,20,500)
	motion.creatures._players[1].life.damage(17.25)
	guest.activity=preload("res://addons/addon_game_session/world_activity.gd").new()
	guest.activity._session=weakref(guest)
	motion._publish_party(42)
	var team:Array=host.social.teammates()
	check(team.size()==1 and team[0].name=="Spruce" and team[0].number==2 and team[0].health==100 and team[0].position==bridge.bodies[42].position,"host sees only the remote teammate")
	check(await until(func():return guest.social.teammates().size()==1 and guest.social.teammates()[0].health==83 and guest.social.teammates()[0].number==1 and guest.social.teammates()[0].position==bridge.bodies[1].position),"ENet delivers party health and position beyond avatar range")
	bridge.bodies[1].position.x+=20
	motion.creatures._players[1].life.damage(83)
	motion._publish_party(54)
	check(await until(func():return guest.social.teammates()[0].health==0 and guest.social.teammates()[0].position==bridge.bodies[1].position),"party motion updates movement and defeat")
	guest.activity.receive(motion.PARTY,42,Wire.encode_value([1,[[1,1,1,Vector3.ZERO,100]]]))
	check(guest.social.teammates()[0].health==0,"older party samples cannot overwrite a newer frame")
	for sample:Array in [[43,3,1,Vector3.ZERO,10],[42,2,2,Vector3.ZERO,10],[42,2,1,Vector3.INF,10],[42,2,1,Vector3.ZERO,101]]:
		check(not host.social.update_team([1,[sample]]) and team[0].health==100,"outsiders, stale identities and invalid samples leave the last frame intact")
	host.social._sample_time=Time.get_ticks_msec()-4000
	check(host.social.teammates()[0].health==-1 and not team[0].position.is_finite(),"stale party readings expire without losing membership")
	for body:CharacterBody3D in bridge.bodies.values():body.free()

func server_messages(server:RefCounted,client:RefCounted,peer:int)->void:
	marker_routing()
	var host:=preload("res://addons/addon_game_session/session_service.gd").new()
	var guest:=preload("res://addons/addon_game_session/session_service.gd").new()
	host._transport=weakref(server);host._server=true;host.mode="hosting";host.principal=1
	guest._transport=weakref(client);guest.mode="joined";guest.principal=42
	server.session_packet.connect(host._packet)
	client.session_packet.connect(guest._packet)
	host.social.admitted(1,1,1)
	host._peers[peer]={"state":"active","principal":42}
	host.social.admitted(42,2,1)
	guest._control(1,["nickname","Spruce"])
	check(await until(func():return guest.social.players.get(42,{}).get("name")=="Spruce"),"ENet delivers the authoritative roster and guest name")
	check(await until(func():return guest.social.messages==PackedStringArray(["Spruce joined the server."])),"ENet delivers one named join after the roster")
	host.social.sample_links(host._adapter())
	check(await until(func():return guest.social._links.has(42)) and "ms" in guest.social._links[42],"ENet ping and connection quality reach the guest list")
	check(guest.social.send("Hello from the forest").is_empty() and await until(func():return guest.social.messages.size()==2 and host.social.messages==guest.social.messages),"ENet echoes one guest message to its server")
	host.social.admin("add","42")
	check(await until(guest.social.can_develop),"ENet delivers the owner grant")
	host.publish_spawn("z7","zombie",Transform3D(Basis.IDENTITY,Vector3(1,2,3)))
	host.social.admin("remove","42")
	check(await until(func():return guest._spawn_poses.has("z7") and not guest.social.can_develop()),"ENet delivers spawn pose and revocation without another connection")
	host.activity=ActivitySink.new();guest.activity=ActivitySink.new()
	guest._control(1,["travel_request",Vector3(300,0,500)])
	check(await until(func():return host.activity.trip==[42,Vector3(300,0,500)]),"travel request uses the admitted connection identity")
	host._control(peer,["travel_arrived",Vector3(300,48,500)])
	check(await until(func():return guest.activity.arrival==Vector3(300,48,500)),"reliable travel confirmation carries the host landing point")
	var cue:=["tool",1,0,Vector3.UP,{"kind":"block","material_id":1,"normal":Vector3.UP}]
	var firing:=["shot",42,9,Vector3.UP,Vector3.FORWARD]
	var reload_cue:=["reload",1,9,Vector3.UP,true]
	var shot:=["shot",1,9,Vector3.UP,Vector3.FORWARD]
	host.publish_action_effect(cue)
	host.publish_action_effect(firing)
	host.publish_action_effect(["shot",1,9,Vector3.UP*200,Vector3.FORWARD])
	host.publish_action_effect(reload_cue)
	for i in 6:host.publish_action_effect(shot)
	check(await until(func():return guest.activity.actions.size()>=8) and guest.activity.actions==[cue,reload_cue,shot,shot,shot,shot,shot,shot] and host.activity.actions==[firing],"nearby observers receive ordered impacts, reloads and every shot without self echo")
	var ground:=["impact",0,0,Vector3.UP,{"kind":"terrain","material":"soil","normal":Vector3.UP,"mark":true}]
	var block:=["impact",0,0,Vector3.RIGHT,{"kind":"block","material":"brick","normal":Vector3.LEFT,"mark":true}]
	host.publish_action_effect(firing)
	host.publish_action_effect(ground)
	host.publish_action_effect(shot)
	host.publish_action_effect(block)
	check(await until(func():return guest.activity.actions.size()>=11) and guest.activity.actions.slice(8)==[ground,shot,block] and host.activity.actions==[firing,firing],"guest receives its own contact and the host shot and contact, without replay on the host")
	var creature_cues:=[["groan",0,0,Vector3.UP,true],["groan",0,0,Vector3.UP,false],["zombie",0,9,Vector3.UP,Vector3.RIGHT]]
	for event:Array in creature_cues:host.publish_action_effect(event)
	check(await until(func():return guest.activity.actions.size()>=14) and guest.activity.actions.slice(11)==creature_cues and host.activity.actions==[firing,firing],"nearby guests receive zombie voice, interruption and hit style in order without host echo")
	guest._control(1,["seat_request",7])
	check(await until(func():return host.activity.principal==42),"seat request derives its actor from the active connection")
	var motion:=preload("res://addons/addon_game_session/world_activity.gd").new()
	motion._session=weakref(host)
	var car:=RigidBody3D.new();car.freeze=true;root.add_child(car)
	var row:Dictionary={"id":7,"kind":"ranger","revision":4,"car":car,"seat":0,"start":Vector3.ZERO,"look":[301,302,303]}
	motion._rides[42]=row
	motion._announce(row,Vector3.ZERO)
	check(await until(func():return guest.activity.transitions.size()==1) and guest.activity.transitions[0][2]==42,"reliable seat transition reaches the guest")
	var rider:=row.duplicate()
	rider.seat=1;rider.revision=5;rider.look=[304,305,306]
	motion._rides[1]=rider
	motion._announce(rider,Vector3.ZERO)
	motion.replay(peer)
	check(await until(func():return guest.activity.transitions.size()>=3) and row.revision==5 and guest.activity.transitions[1]==guest.activity.transitions[2] and guest.activity.transitions[1].slice(5)==[5,"ranger",[1],[[301,302,303],[304,305,306]]],"ENet broadcasts and replays one complete vehicle roster with the same motion revision")
	motion._rides.erase(42);row.revision=6
	motion._announce(row,Vector3.RIGHT)
	check(await until(func():return guest.activity.transitions.size()>=4) and guest.activity.transitions.size()==4 and guest.activity.transitions[3][2]==0 and guest.activity.transitions[3].slice(7)==[[1],[[0,0,0],[304,305,306]]],"driver departure parks the vehicle without ejecting its passenger")
	motion._rides.clear()
	var creatures:=PackedByteArray();creatures.resize(1+16*motion.creatures.STRIDE);creatures[0]=16
	var cars:Array=[]
	var wheels:=PackedByteArray();wheels.resize(12)
	for id in 8:cars.append([id+1,4,Transform3D.IDENTITY,wheels])
	var data:=motion.Wire.encode_value(cars)
	motion._broadcast(motion.VEHICLES,30,data);motion._broadcast(motion.CREATURES,32,creatures)
	check(await until(func():return guest.activity.frames.size()==2) and guest.activity.frames[motion.VEHICLES]==[30,data] and guest.activity.frames[motion.CREATURES]==[32,creatures],"full vehicle and creature streams fit distinct ENet motion frames")
	var events:Array=[]
	for i in 6:events.append(["shot",42,9,Vector3(10,11,12),Vector3.FORWARD])
	var effects:PackedByteArray=motion.Wire.encode_value(events)
	motion._broadcast(motion.EFFECTS,33,effects)
	check(not effects.is_empty() and await until(func():return guest.activity.frames.has(motion.EFFECTS)) and guest.activity.frames[motion.EFFECTS]==[33,effects],"confirmed effects fit a separate bounded ENet frame")
	guest.activity.creatures=ActivitySink.new()
	host._leases[42]={"state":"active","peer":peer}
	motion.creatures._session=weakref(host)
	var vitals:=["vitals",76,Vector3(11,10,9),false]
	check(motion.creatures._private(42,vitals) and await until(func():return guest.activity.creatures.private_events==[vitals]),"private health reaches the affected guest on the reliable control channel")
	host.social.admitted(43,3,1)
	host.social.players[43].named=true
	host.social._presence(43,true)
	host.social.departed(43)
	check(await until(func():return guest.social.messages.slice(2)==PackedStringArray(["Player 43 joined the server.","Player 43 left the server."]) and not guest.social.players.has(43)),"ENet keeps join and leave in roster order")
	var saved:=preload("res://addons/player_runtime/map_markers.gd").new()
	var personal:=preload("res://addons/player_runtime/map_markers.gd").new()
	host.social.bind_markers(saved);guest.social.bind_markers(personal)
	saved.mark(Vector2(50,90));personal.mark(Vector2(120,20))
	var private_save:=personal.capture_snapshot()
	host.social.party_action("invite",42)
	var camp:=saved.mark(Vector2(166.5,72),"Ridge camp",2)
	saved.customize(1,"Private",1)
	check(await until(func():return guest.social.invitation(42)==1),"ENet delivers the host party invitation")
	check(guest.social.party_markers.is_empty() and host.social.party_markers.size()==1,"invitation alone shares no markers or older private pins")
	guest.social.party_action("accept",1)
	check(await until(func():return guest.social.members(42)==[1,42] and host.social.party(42)==1),"server confirms the guest joined the party")
	var server_log:PackedStringArray=guest.social.messages.duplicate()
	host.social._last.erase(42)
	check(guest.social.send("By the river",true).is_empty() and await until(func():return guest.social.party_messages==PackedStringArray(["Spruce   By the river"]) and host.social.party_messages==guest.social.party_messages),"ENet delivers one party reply to the host and guest")
	check(host.social.send("On my way",true).is_empty() and await until(func():return guest.social.party_messages.size()==2 and guest.social.party_messages==host.social.party_messages) and guest.social.messages==server_log,"ENet returns host party chat without changing server history")
	check(await until(func():return guest.social.party_markers.size()==1,host.social.flush_markers) and guest.social.party_markers[0].position==Vector3(166.5,0,72) and personal.capture_snapshot()==private_save,"late join receives the existing party marker and keeps personal navigation")
	check(guest.social.party_markers[0].title=="Ridge camp" and guest.social.party_markers[0].icon==2,"late join receives the exact marker name and icon without exposing private edits")
	var lake:=personal.mark(Vector2(0,2000),"Lake",3)
	check(lake==camp and await until(func():return host.social.party_markers.size()==2,guest.social.flush_markers) and host.social.party_markers[1].owner==42 and host.social.party_markers[1].position==Vector3(0,0,2000),"equal personal marker IDs from both peers stay distinct")
	personal.customize(lake,"Озеро",6)
	check(await until(func():return host.social.party_markers.size()==2 and host.social.party_markers[1].title=="Озеро",guest.social.flush_markers) and host.social.party_markers[1].icon==6 and host.social.party_markers[0].title=="Ridge camp","guest edits replace exactly one pin on the host")
	var damaged:=personal.capture_snapshot()
	damaged.encode_u32(8,0);damaged.encode_float(20,NAN)
	host.social.request(peer,["party_marks",1,damaged])
	host.social.request(peer,["party_marks",42,PackedByteArray()])
	check(host.social.party_markers.size()==2,"invalid positions and mismatched party IDs preserve the guest markers")
	saved.unmark(camp)
	check(await until(func():return guest.social.party_markers.size()==1,host.social.flush_markers) and guest.social.party_markers[0].owner==42 and personal.active_id==lake,"removal clears only the owner's marker across ENet")
	personal.unmark(lake)
	check(await until(func():return host.social.party_markers.is_empty(),guest.social.flush_markers),"the last guest marker can be removed")
	saved.unmark(1)
	for i in saved.LIMIT:saved.mark(Vector2(i,100),"Я".repeat(24),i%7)
	check(await until(func():return guest.social.party_markers.size()==64,host.social.flush_markers) and personal.markers.size()==1 and guest.social.party_markers[-1].title=="Я".repeat(24),"one bounded party update carries all 64 fully named markers without copying them to the guest save")
	saved.customize(saved.markers[0].id,"First",5)
	check(await until(func():return guest.social.party_markers[0].title=="First",host.social.flush_markers) and guest.social.party_markers.size()==64 and guest.social.party_markers[0].icon==5,"editing an earlier marker preserves later IDs in the full party set")
	await party_motion(host,guest,motion)
	host.social.reserve(42,1234567890123,false)
	check(await until(func():return guest.social.reservation(42).get("key")==1234567890123),"ENet delivers the same 64-bit quest key to the party")
	guest.social.party_action("leave")
	check(await until(func():return guest.social.party(42)==0 and guest.social.reservation(42).is_empty() and host.social.reservation(1).get("owner")==1),"leaving releases the guest and transfers the job to the remaining member")
	check(host.social.teammates().is_empty() and guest.social.teammates().is_empty(),"leaving clears party markers on both peers")
	check(guest.social.party_messages.is_empty() and host.social.party_messages.size()==2 and guest.social.messages==server_log,"ENet leave clears only the departing member's party chat")
	check(guest.social.party_markers.is_empty() and host.social.party_markers.size()==64 and saved.markers.size()==64,"leaving drops shared pins while preserving the owner's markers")
	car.free();host.activity=null;guest.activity=null
	server.session_packet.disconnect(host._packet)
	client.session_packet.disconnect(guest._packet)

class ReturnBrowser extends "res://addons/world_runtime/world_session.gd":
	var requests:Array=[]
	func _enter_tree()->void:pass
	func _ready()->void:pass
	func _cancel_public_join(_reason:String)->void:
		_joining_service=null
		_join_pending=false
	func begin_public_join(address:String,port:int,token:String,provider_id:String="example.game_session",listed:bool=false,retrying:bool=false)->Dictionary:
		requests.append([address,port,token,provider_id,listed,retrying])
		return {"ok":true}

func reconnect_dialog()->void:
	var browser:=ReturnBrowser.new()
	root.add_child(browser)
	var service:=preload("res://addons/addon_game_session/session_service.gd").new()
	service.mode="joined"
	service._client_control(["resume_offer","2".repeat(64)])
	browser._joining_service=service
	browser._destination={"address":"127.0.0.1","port":29872,"provider":"example.game_session","listing":""}
	browser._public_join_failed("Transport disconnected")
	await create_timer(1.3).timeout
	check(browser.requests==[["127.0.0.1",29872,service.resume_offer,"example.game_session",false,true]],"a lost world starts a fresh browser join after teardown and delay")
	browser._joining_service=service;browser._join_failure_mode=""
	browser._public_join_failed("Transport timeout")
	await create_timer(.15).timeout
	browser.cancel_public_join()
	await create_timer(2.1).timeout
	check(browser.requests.size()==1 and not browser._join_pending,"cancelling during backoff prevents the queued browser join")
	browser.free()

func enet_domains()->void:
	await reconnect_dialog()
	var probe:=PacketPeerUDP.new();probe.bind(0,"127.0.0.1");var port_number:=probe.get_local_port();probe.close()
	var server:RefCounted=Adapter.new();var client:RefCounted=Adapter.new()
	var host_owner:=preload("res://addons/addon_game_session/session_service.gd").new();var client_owner:=RefCounted.new();var provider:=Counter.new()
	var host_control:=Dispatch.new();var client_control:=Dispatch.new();var commands:=Dispatch.new()
	check(commands.register(provider.bump,provider.revision,&"counter"),"domain registers its actual callable once without a duplicate RPC schema")
	server.activate();client.activate()
	check(server.acquire_session(host_owner,host_control,2) and client.acquire_session(client_owner,client_control,2),"one explicit native session lease per physical adapter")
	check(server.start_server(root,port_number),"real ENet authority opens negotiated four-channel session")
	var token:String=server.grant(42)
	check(not token.is_empty() and client.start_client(root,port_number,token),"existing bounded invitation admits a distinct session principal")
	check(await until(func()->bool:return client.connected()),"real ENet session admission completes")
	if not client.connected():client.stop();server.stop();return
	var peer:=0
	for identity:int in server._peers:
		if server._peers[identity].actor==42:peer=identity
	await server_messages(server,client,peer)
	var constants:Dictionary=server.session_constants();var incoming:Array=[];var remote:Array=[]
	server.session_packet.connect(func(_peer:int,packet:Dictionary):incoming.append(packet))
	client.session_packet.connect(func(_peer:int,packet:Dictionary):remote.append(packet))
	check(client.send_session(1,constants.INTENT,constants.INPUT,9,1,PackedByteArray([55]),9),"unreliable input enqueues and flushes from the current input phase")
	check(server.send_session(peer,constants.STATE,constants.MOTION,9,1,PackedByteArray([99]),9),"independent latest-motion lane publishes without a command receipt")
	check(await until(func()->bool:return not incoming.is_empty() and not remote.is_empty(),func():
		client.send_session(1,constants.INTENT,constants.INPUT,9,1,PackedByteArray([55]),9)
		server.send_session(peer,constants.STATE,constants.MOTION,9,1,PackedByteArray([99]),9)),"real ENet input and motion lanes deliver exact independent frames")
	if not incoming.is_empty() and not remote.is_empty():check(incoming[0].body==PackedByteArray([55]) and remote[0].body==PackedByteArray([99]),"native bodies cross the physical session unchanged")
	# Cross several ENet bandwidth epochs: eventual receipt of one retried
	# datagram cannot detect a server that accidentally advertises bytes/sec.
	incoming.clear();remote.clear()
	var sustained:=PackedByteArray();sustained.resize(32)
	for tick in 180:
		await physics_frame
		client.send_session(1,constants.INTENT,constants.INPUT,9,100+tick,sustained,9)
		server.send_session(peer,constants.STATE,constants.MOTION,9,100+tick,sustained,9)
	for tick in 10:await physics_frame
	check(incoming.size()>=162 and remote.size()>=162,"sustained loopback input and motion retain at least90percent delivery across bandwidth epochs")
	print("SESSION_DELIVERY_DIAGNOSTIC ",JSON.stringify({"sent_each":180,"inputs":incoming.size(),"states":remote.size(),"client_throttle_limit":client._socket.get_peer(1).get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE_LIMIT),"host_throttle_limit":server._socket.get_peer(peer).get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE_LIMIT)}))
	var host_port:RefCounted=server.create_domain_port(host_owner,provider,7)
	var client_port:RefCounted=client.create_domain_port(client_owner,provider,7)
	check(host_port!=null and client_port!=null and host_port.attach(commands),"logical domain receives an isolated actual dispatcher")
	check(host_port.start_server(root,port_number) and client_port.start_client(root,port_number,token),"logical ports reuse the admitted physical connection without opening sockets")
	check(host_port._socket==null and client_port._socket==null and host_port._pump==null and client_port._pump==null,"domain ports allocate no second socket or recurring pump")
	check(not host_port.admit_domain_actor(client_owner,peer,2) and host_port.admit_domain_actor(host_owner,peer,2),"only the session owner binds a principal to an explicit scoped role")
	check(await until(func()->bool:return client_port.connected()),"scoped role admission uses the shared existing receipt implementation")
	check(client.actor==42 and client_port.actor==2,"principal42 and saved-domain role2 remain separate identities")
	check(client_port.submit(Command.new(1,&"counter.bump",[5],0),client_port.epoch),"scoped native command uses the single command/receipt path")
	check(await until(func()->bool:return client_port.last_request==1),"scoped mutation receives its original authoritative receipt")
	check(provider.value==5 and host_control._actors[42].last==0,"domain mutation changes only its own registered owner")
	check(client_port.submit(Command.new(1,&"counter.bump",[5],0),client_port.epoch),"explicit duplicate keeps its original immutable request")
	check(await until(func()->bool:return client_port._pending.is_empty()) and provider.value==5,"duplicate receipt cannot execute the scoped mutation twice")
	var chunks:Array=[];client_port.document_packet.connect(func(_peer:int,packet:Dictionary):chunks.append(packet))
	var data:=PackedByteArray();data.resize(4096-Wire.HEADER);data.fill(7)
	check(host_port.send_document(peer,Wire.Kind.SNAPSHOT_CHUNK,1,data),"bounded4KiB domain bulk shares the physical peer")
	check(client.send_session(1,constants.INTENT,constants.INPUT,9,2,PackedByteArray([56]),9),"input remains admissible during reliable domain transfer")
	# Motion lanes are intentionally unreliable. Publish the current intent at
	# physics cadence like the real player; require the exact newer body rather
	# than treating one dropped datagram as failed ongoing-stream progress.
	check(await until(func()->bool:return not chunks.is_empty() and incoming.any(func(packet:Dictionary)->bool:return packet.body==PackedByteArray([56])),func():client.send_session(1,constants.INTENT,constants.INPUT,9,2,PackedByteArray([56]),9)),"bulk and live input both progress through independent native credit lanes")
	print("SESSION_LANE_DIAGNOSTIC ",JSON.stringify({"incoming":incoming.size(),"chunks":chunks.size(),"client_actor":client.actor,"client_connected":client.connected(),"server_peers":server._peers.size(),"client":client.session_stats(),"server":server.session_stats()}))
	check(host_port.transfer_chunk_bytes()==4096-Wire.HEADER-4,"game domain chunk size preserves the complete bulk budget")
	check(server.release_domain_port(host_owner,7) and server.connected(),"removing one optional domain preserves the game connection")
	check(server.create_domain_port(host_owner,provider,7)==null,"retired domain IDs cannot be rebound within the same epoch")
	client_port.stop()
	var stale:PackedByteArray=Wire.encode_command(Command.new(2,&"counter.bump",[999],5),client.epoch)
	check(client.send_session(1,constants.DOMAIN,constants.CONTROL,7,2,stale),"owned test sends an in-flight packet for the retired domain")
	check(client.send_session(1,constants.INTENT,constants.INPUT,9,3,PackedByteArray([57]),9),"remaining game source keeps publishing after domain removal")
	check(await until(func()->bool:return incoming.any(func(packet:Dictionary)->bool:return packet.body==PackedByteArray([57])),func():client.send_session(1,constants.INTENT,constants.INPUT,9,3,PackedByteArray([57]),9)) and provider.value==5 and server.connected(),"late retired-domain packets neither respawn state nor disconnect the game")
	print("SESSION_RETIRE_DIAGNOSTIC ",JSON.stringify({"incoming":incoming.size(),"client_actor":client.actor,"client_connected":client.connected(),"server_peers":server._peers.size(),"client":client.session_stats(),"server":server.session_stats()}))
	var browser:=preload("res://addons/world_runtime/world_session.gd").new()
	browser._destination={"listing":""};browser._join_failure_mode="joined"
	var offer:=Crypto.new().generate_random_bytes(32).hex_encode()
	browser._return_offer=offer
	check(browser._can_reconnect("Transport disconnected") and not browser._can_reconnect("Left shared world"),"only a lost connection triggers automatic return")
	browser._retry_number=3
	check(not browser._can_reconnect("Transport timeout"),"automatic reconnect has a bounded retry count")
	browser._retry_wait=true;browser.cancel_public_join()
	check(browser._destination.is_empty() and browser._return_offer.is_empty(),"cancel drops a pending retry")
	browser.free()
	host_owner.mode="hosting";host_owner._server=true;host_owner._transport=weakref(server)
	host_owner._leases[42]={"state":"active","entity":2,"generation":1,"return_offer":offer,"expires":0}
	host_owner._peers[peer]={"state":"active","principal":42}
	check(host_owner.grant_returning_player(offer).is_empty(),"the return invitation cannot replace a connected player")
	server.peer_left.connect(host_owner._peer_left)
	client.stop()
	server.disconnect_session_peer(host_owner,peer)
	check(host_owner._leases[42].state=="retained" and client.start_client(root,port_number,offer),"a disconnected player can request their retained body")
	check(await until(func()->bool:return client.connected()) and client.actor==42 and host_owner.grant_returning_player(offer).is_empty(),"ENet consumes the return offer once for the same principal")
	client.stop();server.stop()
	check(client.release_session(client_owner) and server.release_session(host_owner),"session close releases native queues and returns transport ownership")
	commands.close();host_control.close();client_control.close()
	await process_frame
