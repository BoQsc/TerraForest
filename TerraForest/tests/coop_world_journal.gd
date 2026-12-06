# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
var assertions:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func sha(bytes:PackedByteArray)->PackedByteArray:
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(bytes);return hash.finish()
func change(key:String,expected:int,revision:int,payload:PackedByteArray=PackedByteArray([31]),removed:bool=false)->Dictionary:
	return {"key":key,"codec":"fixture.owner","version":1,"expected":expected,"revision":revision,"payload":payload,"removed":removed}
func journal()->RefCounted:return ClassDB.instantiate("NativeSessionJournal")
func resign(bytes:PackedByteArray)->PackedByteArray:
	var size:=bytes.size()-32
	var checksum:=sha(bytes.slice(0,size))
	for i in 32:bytes[size+i]=checksum[i]
	return bytes
func run()->void:
	GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	if not ClassDB.class_exists("NativeSessionJournal"):check(false,"native committed-world journal registers");quit(1);return
	var world:=sha("actual component boundary fixture".to_utf8_buffer())
	var host:=journal();var client:=journal()
	check(not host.configure(PackedByteArray([1]),1) and not host.configure(world,0),"invalid lineage/epoch cannot configure history")
	check(host.configure(world,7) and client.configure(world,7) and not host.configure(world,7),"authority and decoder bind exactly one world/epoch")
	check(host.state().sequence==0 and host.state().bytes==0,"initial source watermark represents no world commits")
	var empty:Dictionary=host.encode_after(0)
	check(empty.ok and empty.complete and empty.through==0 and client.decode_batch(empty.bytes,0).commits.is_empty(),"empty catch-up is a valid identity-bound fence")
	check(not host.publish([]).ok and not host.publish([17]).ok,"empty or non-record commits reject before mutation")
	var payload:=PackedByteArray([10,20,30]);var entry:=change("terrain/region0",0,11,payload)
	check(host.publish([entry]).sequence==1,"one successful owner publication advances one world sequence")
	payload[0]=99;entry.payload[1]=99;entry.key="changed"
	var first:Dictionary=host.encode_after(0);var decoded:Dictionary=client.decode_batch(first.bytes,0)
	check(decoded.ok and decoded.through==1 and decoded.commits[0].changes[0].key=="terrain/region0" and decoded.commits[0].changes[0].payload==PackedByteArray([10,20,30]),"retained owner products remain immutable after caller mutations")
	decoded.commits[0].changes[0].payload[0]=88
	check(client.decode_batch(host.encode_after(0).bytes,0).commits[0].changes[0].payload[0]==10,"returned decoder records cannot mutate authoritative history")
	check(not client.decode_batch(first.bytes,1).ok,"duplicate or stale sequence cannot be applied as the next batch")
	check(not client.decode_batch(first.bytes,2).ok,"reordered batch cannot skip the expected sequence")
	check(not host.publish([change("terrain/region0",0,12)]).ok and host.state().sequence==1,"stale component revision leaves both sequence and retained products unchanged")
	check(not host.publish([change("other/region",0,1),change("terrain/region0",0,12)]).ok and host.state().keys==1,"bad later member rolls back the complete compound publication")
	check(not host.publish([change("other/region",0,1),change("other/region",0,2)]).ok,"same component cannot appear twice in a commit")
	var revised:=change("terrain/region0",11,12);revised.codec="other.codec"
	check(not host.publish([revised]).ok,"codec substitution requires a fresh compatible baseline")
	revised=change("terrain/region0",11,12);revised.version=2
	check(not host.publish([revised]).ok,"codec version substitution cannot enter existing owner history")
	check(host.publish([change("terrain/region0",11,12),change("water/region0",0,70)]).sequence==2,"terrain and water consequences share one committed sequence")
	check(host.publish([change("terrain/region0",12,13,PackedByteArray(),true)]).sequence==3,"removal is retained as a versioned tombstone")
	check(host.publish([change("terrain/region0",13,14,PackedByteArray([41]))]).sequence==4,"reinstallation follows the tombstone revision instead of creating a new identity")
	var all:Dictionary=client.decode_batch(host.encode_after(0).bytes,0)
	check(all.ok and all.commits.size()==4 and all.commits[1].changes.size()==2 and all.commits[2].changes[0].removed and all.commits[2].changes[0].payload.is_empty(),"ordered catch-up retains compound boundaries, tombstones and restoration payloads")
	var partial:Dictionary=host.encode_after(1,1)
	check(partial.ok and not partial.complete and partial.after==1 and partial.through==2 and client.decode_batch(partial.bytes,1).commits.size()==1,"bounded batches continue from the exact prior commit without repeating it")
	check(not host.encode_after(-1).ok and not host.encode_after(5).ok and not host.encode_after(0,0).ok and not host.encode_after(0,257).ok,"invalid cursors and batch limits reject without clipping")
	check(not host.encode_after(0,16,112).ok,"undersized capacity does not split a compound publication")
	var bad:PackedByteArray=first.bytes.duplicate();bad[bad.size()-1]^=1
	check(not client.decode_batch(bad,0).ok,"corrupted committed data fails its native digest")
	var stranger:=journal();stranger.configure(sha("other world".to_utf8_buffer()),7)
	check(not stranger.decode_batch(first.bytes,0).ok,"another world cannot consume valid foreign products")
	stranger.close();stranger.configure(world,8)
	check(not stranger.decode_batch(first.bytes,0).ok,"restarted authority epoch cannot consume old commits")
	for offset in [0,4,40,48,56,64,68,72,80,88,92,96,100,108,112,128]:
		bad=first.bytes.duplicate();bad[offset]^=128;bad=resign(bad)
		check(not client.decode_batch(bad,0).ok,"valid digest cannot bypass malformed framing at byte%d"%offset)
	bad=first.bytes.duplicate();bad.encode_u64(120,0);bad=resign(bad)
	check(not client.decode_batch(bad,0).ok,"native decoder refuses a nonadvancing owner revision even with a valid digest")
	for cut in [0,1,79,80,111,first.bytes.size()-1]:
		check(not client.decode_batch(first.bytes.slice(0,cut),0).ok,"truncated batch refuses at byte%d"%cut)
	for key in ["", "/absolute", "../private", "owner//part", "upperCase", "owner/", "a".repeat(129)]:
		check(not host.publish([change(key,0,1)]).ok,"noncanonical or path-like owner key is refused: "+key.left(24))
	var extra:=change("extra",0,1);extra.private_inventory=PackedByteArray([1])
	check(not host.publish([extra]).ok,"unrecognized record fields cannot be silently forwarded as public metadata")
	check(not host.publish([change("empty",0,1,PackedByteArray())]).ok and not host.publish([change("delete",0,1,PackedByteArray([1]),true)]).ok,"replacement and tombstone have disjoint payload contracts")
	var too_many:Array=[]
	for i in 65:too_many.append(change("owner/%d"%i,0,1))
	check(not host.publish(too_many).ok and host.state().sequence==4,"compound member cap rejects the whole oversized operation")
	var oversized:=PackedByteArray();oversized.resize(1024*1024+1)
	check(not host.publish([change("oversized",0,1,oversized)]).ok,"one product cannot exceed the declared native payload budget")
	var bounded:=journal();bounded.configure(world,7)
	for i in 260:
		check(bounded.publish([change("owner/repeated",i,i+1)]).ok,"host gameplay advances independently of slow subscriber %d"%i)
	check(bounded.state().sequence==260 and bounded.state().floor==4 and bounded.state().commits==256 and bounded.state().keys==1,"commit-count retention is exact and bounded")
	check(not bounded.encode_after(3).ok and bounded.encode_after(3).reason=="baseline_required","lagging subscriber explicitly requires a fresh baseline rather than silently skipping history")
	check(bounded.encode_after(4,256).through==260 and client.decode_batch(bounded.encode_after(4,256).bytes,4).ok,"subscriber at retained boundary receives every remaining commit")
	bounded.close();bounded.configure(world,7)
	var big:=PackedByteArray();big.resize(1024*1024);big.fill(37)
	for i in 20:check(bounded.publish([change("owner/large",i,i+1,big)]).ok,"native byte retention accepts committed owner publication%d"%i)
	check(bounded.state().bytes<=16*1024*1024 and bounded.state().floor>0 and bounded.state().sequence==20,"byte retention expires old history without blocking gameplay or exceeding its bound")
	var limited:Dictionary=bounded.encode_after(bounded.state().floor,16,2*1024*1024)
	check(limited.ok and not limited.complete and client.decode_batch(limited.bytes,bounded.state().floor).commits.size()==1,"payload budget chooses whole commits with no unbounded output")
	host.close();client.close();bounded.close();stranger.close()
	check(not host.encode_after(0).ok and not host.publish([change("closed",0,1)]).ok,"closing releases history and refuses stale ownership")
	print("COOP_WORLD_JOURNAL assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)
