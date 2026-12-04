# SPDX-License-Identifier: 0BSD
extends "res://tests/network_document.gd"
## Native-only synthetic fan-out, not a dedicated-server capacity claim.
func percentile(values:Array,p:float)->float:
	values.sort();return values[mini(values.size()-1,int(ceil(values.size()*p))-1)]
func run()->void:
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	var rows:Array=[]
	for dense:bool in [false,true]:
		for peers:int in [3,16,64,128]:
			var registry:RefCounted=ClassDB.instantiate("NativeReplicationRegistry")
			var owner:RefCounted=ClassDB.instantiate("NativeReplicatedValues")
			check(registry.register_source(1,owner),"native scaling binds its actual canonical codec")
			var valid:=true
			for i in 2048:valid=owner.set_value(i+1,1,Vector3.ZERO if dense else Vector3(i*256,0,0),i) and valid
			check(valid and registry.refresh_sources(),"native scaling publishes2048 canonical records")
			for peer in peers:valid=registry.set_interest(peer+1,Vector3.ZERO if dense else Vector3(peer*256,0,0),64) and valid
			var times:Array=[];var bytes:=0;var packets:=0
			var before:Dictionary=registry.stats()
			# Dense delivery requires103 bounded rounds; sparse delivery is one.
			for round_index in 110:
				var started:=Time.get_ticks_usec()
				for peer in peers:
					var packet:PackedByteArray=registry.collect(peer+1,1,1168)
					valid=packet.size()<=1168 and valid
					if not packet.is_empty():
						bytes+=packet.size();packets+=1
						valid=registry.acknowledge(peer+1,1,registry.receipt(1,packet)) and valid
				times.append((Time.get_ticks_usec()-started)/1000.0)
			var after:Dictionary=registry.stats()
			check(valid and bytes==peers*(2048 if dense else 1)*56,"every relevant record is delivered once under the datagram budget")
			check(dense or int(after.candidates)-int(before.candidates)<=peers*110,"sparse work follows local membership instead of2048-record scans")
			for peer in peers:valid=registry.collect(peer+1,1,1168).is_empty() and valid
			check(valid,"acknowledged stationary populations do not keep sending")
			rows.append({"dense":dense,"peers":peers,"records":2048,"bytes":bytes,"packets":packets,"fanout_p95_ms":percentile(times.duplicate(),.95),"fanout_p99_ms":percentile(times.duplicate(),.99),"stats":after})
	write("scaling_result",{"rows":rows,"scope":"Synthetic canonical records and interest/fan-out only; dense visible relationships remain proportional, no100-player game claim"})
	print("SCALING ",JSON.stringify(rows));finish()
