# SPDX-License-Identifier: 0BSD
extends SceneTree
const Wire=preload("res://addons/addon_network_peer/wire.gd")
const Command=preload("res://addons/tf_runtime/api/command.gd")
var checks:=0
var failures:=0

func check(value:bool,message:String)->void:
	checks+=1
	if not value:failures+=1
	print("PASS " if value else "FAIL ",message)

func _initialize()->void:run.call_deferred()

func run()->void:
	var values:Array=[null,false,true,-9223372036854775807-1,9223372036854775807,0,1.25,
		"", "shore — Привіт 🌊", &"document.edit",Vector3i(-2147483648,0,2147483647),Vector3(-1.5,2.25,4),
		Transform3D(Basis(Vector3(0,1,0),0.25),Vector3(32,64,-128)),AABB(Vector3(-2,3,4),Vector3(5,6,7)),
		PackedByteArray([0,1,127,255]),PackedInt32Array([-2147483648,0,2147483647]),[],{},
		{3:["source",{&"material":7}],"bounds":AABB(Vector3.ZERO,Vector3.ONE)}]
	var exact:=true
	var truncated:=true
	for value:Variant in values:
		var encoded:=Wire.encode_value(value)
		var decoded:=Wire.decode_value(encoded)
		exact=exact and decoded.ok and typeof(decoded.value)==typeof(value) and decoded.value==value
		for size:int in encoded.size():
			truncated=truncated and not Wire.decode_value(encoded.slice(0,size)).ok
	check(exact,"all supported argument types and Unicode roundtrip with exact values and types")
	check(truncated,"every truncation of each representative value is rejected before use")
	var integer:=Wire.encode_value(2);integer.append(0)
	check(not Wire.decode_value(integer).ok,"trailing values cannot be smuggled into one value")
	check(not Wire.decode_value(PackedByteArray([255])).ok,"unknown and object tags are refused")
	check(Wire.encode_value(self).is_empty() and Wire.encode_value(INF).is_empty(),"live objects and nonfinite values cannot be encoded")
	var number:=PackedByteArray();number.resize(9);number[0]=4;number.encode_double(1,NAN)
	check(not Wire.decode_value(number).ok,"received nonfinite scalar is rejected")
	var vector:=Wire.encode_value(Vector3.ZERO);vector.encode_double(1,1e300)
	check(not Wire.decode_value(vector).ok,"finite double overflow into a nonfinite engine vector is rejected")
	var utf8_bad:=true
	for bytes:PackedByteArray in [PackedByteArray([0xc0,0x80]),PackedByteArray([0xed,0xa0,0x80]),PackedByteArray([0xf4,0x90,0x80,0x80]),PackedByteArray([0xe2,0x82]),PackedByteArray([0x80])]:
		var encoded:=PackedByteArray([5,bytes.size(),0]);encoded.append_array(bytes)
		utf8_bad=utf8_bad and not Wire.decode_value(encoded).ok
	check(utf8_bad,"invalid UTF-8 is refused without calling the engine decoder")
	var duplicate:=PackedByteArray([14,2,0]);duplicate.append_array(Wire.encode_value("key"));duplicate.append(0)
	duplicate.append_array(Wire.encode_value("key"));duplicate.append(0)
	check(not Wire.decode_value(duplicate).ok,"duplicate dictionary keys are refused instead of overwritten")
	check(not Wire.decode_value(PackedByteArray([14,1,0,2,0])).ok,"non-identity dictionary keys are refused")
	var deep:=PackedByteArray()
	for index:int in 10:deep.append_array(PackedByteArray([13,1,0]))
	deep.append(0)
	check(not Wire.decode_value(deep).ok,"recursive depth is bounded before recursive allocation")
	var wide:=PackedByteArray([13,0,1]);wide.resize(259)
	check(not Wire.decode_value(wide).ok,"container node budget includes the root")
	var invalid_lengths:=true
	for tag:int in [5,6,11,12,13,14]:
		invalid_lengths=invalid_lengths and not Wire.decode_value(PackedByteArray([tag,255,255])).ok
	check(invalid_lengths,"hostile lengths and counts are refused before allocations")
	var oversized:=PackedByteArray();oversized.resize(Wire.MAX_VALUE_BYTES+1)
	check(not Wire.decode_value(oversized).ok,"aggregate value byte cap is enforced")
	var request:=Command.new(17,&"building.edit",[Vector3(3,5,7),2],4)
	var packet:=Wire.encode_command(request,1234)
	var decoded_command:=Wire.decode_command(Wire.unframe(packet))
	check(decoded_command!=null and decoded_command.snapshot().encoded==request.snapshot().encoded,"transport roundtrip retains the actual immutable command identity")
	var bad_header:=true
	for size:int in packet.size():bad_header=bad_header and not Wire.unframe(packet.slice(0,size)).ok
	for offset:int in [0,4,6,7,20]:
		var corrupt:=packet.duplicate();corrupt[offset]=255
		bad_header=bad_header and not Wire.unframe(corrupt).ok
	check(bad_header,"all frame truncations and invalid magic/version/kind/flags/size are refused")
	var wrong_id:=packet.duplicate();wrong_id.encode_u32(16,18)
	check(Wire.decode_command(Wire.unframe(wrong_id))==null,"header sequence must equal the actual request ID")
	var actor_field:=Wire.encode_value([1,17,&"building.edit",4,[Vector3.ZERO,1],99])
	check(Wire.decode_command(Wire.unframe(Wire.frame(Wire.Kind.COMMAND,1234,17,actor_field)))==null,"command payload cannot introduce an actor identity")
	check(Wire.encode_command(request,0).is_empty() and Wire.decode_command({"ok":true,"kind":Wire.Kind.COMMAND})==null,"missing or invalid command envelope is rejected without engine errors")
	var zero_epoch:=packet.duplicate();zero_epoch.encode_s64(8,0)
	check(Wire.decode_command(Wire.unframe(zero_epoch))==null,"commands require a nonzero authority epoch")
	var chunk:=PackedByteArray();chunk.resize(Wire.MAX_CHUNK_BYTES)
	check(Wire.unframe(Wire.frame(Wire.Kind.SNAPSHOT_CHUNK,1,0,chunk)).ok and Wire.frame(Wire.Kind.CHANGE,1,0,chunk).is_empty(),"snapshot chunk bound cannot bypass normal message limits")
	chunk.append(0)
	check(Wire.frame(Wire.Kind.SNAPSHOT_CHUNK,1,0,chunk).is_empty(),"snapshot chunks cannot exceed their declared bound")
	var random:=RandomNumberGenerator.new();random.seed=1703
	var bounded:=true
	for trial:int in 1000:
		var bytes:=PackedByteArray();bytes.resize(random.randi_range(0,256))
		for index:int in bytes.size():bytes[index]=random.randi_range(0,255)
		var result:=Wire.decode_value(bytes)
		bounded=bounded and (not result.ok or Command.valid_argument(result.value))
		Wire.unframe(bytes)
	check(bounded,"deterministic malformed input corpus returns bounded results without engine errors")
	print("NETWORK_WIRE checks=",checks," failures=",failures)
	quit(int(failures>0))
