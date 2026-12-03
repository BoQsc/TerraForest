# SPDX-License-Identifier: 0BSD
extends RefCounted
## Bounded transport values, independent of domain method declarations.
## No object decoder, resource loading, decompression or actor admission here.
const Command=preload("res://addons/tf_runtime/api/command.gd")
const MAGIC:=0x504e4654
const VERSION:=1
const HEADER:=24
const MAX_VALUE_BYTES:=4096
const MAX_CHUNK_BYTES:=16384
const MAX_NODES:=256
const MAX_DEPTH:=8
enum Kind { HELLO=1, ACCEPT, COMMAND, RECEIPT, CHANGE, SNAPSHOT_BEGIN, SNAPSHOT_CHUNK, SNAPSHOT_END, RESYNC, SNAPSHOT_ACK, CLOSE }

static func frame(kind:int,epoch:int,sequence:int,body:PackedByteArray)->PackedByteArray:
	var limit:=MAX_CHUNK_BYTES if kind==Kind.SNAPSHOT_CHUNK else MAX_VALUE_BYTES
	if kind<Kind.HELLO or kind>Kind.CLOSE or epoch<0 or sequence<0 or sequence>0xffffffff or body.size()>limit:return PackedByteArray()
	var result:=PackedByteArray();result.resize(HEADER)
	result.encode_u32(0,MAGIC);result.encode_u16(4,VERSION);result[6]=kind;result[7]=0
	result.encode_s64(8,epoch);result.encode_u32(16,sequence);result.encode_u32(20,body.size())
	result.append_array(body);return result

static func unframe(bytes:PackedByteArray)->Dictionary:
	if bytes.size()<HEADER or bytes.size()>HEADER+MAX_CHUNK_BYTES:return {"ok":false}
	if bytes.decode_u32(0)!=MAGIC or bytes.decode_u16(4)!=VERSION or bytes[7]!=0:return {"ok":false}
	var kind:int=bytes[6];var epoch:int=bytes.decode_s64(8)
	var size:int=bytes.decode_u32(20)
	if kind<Kind.HELLO or kind>Kind.CLOSE or epoch<0 or size!=bytes.size()-HEADER:return {"ok":false}
	if size>(MAX_CHUNK_BYTES if kind==Kind.SNAPSHOT_CHUNK else MAX_VALUE_BYTES):return {"ok":false}
	return {"ok":true,"kind":kind,"epoch":epoch,"sequence":bytes.decode_u32(16),"body":bytes.slice(HEADER)}

static func encode_value(value:Variant)->PackedByteArray:
	if not Command.valid_argument(value):return PackedByteArray()
	var codec:=Values.new();codec.write(value,0)
	return codec.data if codec.ok else PackedByteArray()

static func decode_value(bytes:PackedByteArray)->Dictionary:
	if bytes.is_empty() or bytes.size()>MAX_VALUE_BYTES:return {"ok":false}
	var codec:=Values.new();codec.data=bytes
	var value:Variant=codec.read(0)
	if not codec.ok or codec.offset!=bytes.size() or not Command.valid_argument(value):return {"ok":false}
	return {"ok":true,"value":value}

static func encode_command(request:Command,epoch:int)->PackedByteArray:
	if request==null or epoch<=0:return PackedByteArray()
	var snapshot:Dictionary=request.snapshot()
	if not snapshot.ok:return PackedByteArray()
	var body:=encode_value([Command.VERSION,snapshot.id,snapshot.operation,snapshot.revision,snapshot.arguments])
	return frame(Kind.COMMAND,epoch,snapshot.id,body) if not body.is_empty() else PackedByteArray()

static func decode_command(packet:Dictionary)->Command:
	if packet.get("ok")!=true or packet.get("kind")!=Kind.COMMAND:return null
	if not packet.get("epoch") is int or packet.epoch<=0 or not packet.get("sequence") is int or not packet.get("body") is PackedByteArray:return null
	var decoded:=decode_value(packet.body)
	if not decoded.ok:return null
	var fields:Variant=decoded.value
	if not fields is Array or fields.size()!=5:return null
	if not fields[0] is int or fields[0]!=Command.VERSION or not fields[1] is int or not fields[2] is StringName or not fields[3] is int or not fields[4] is Array:return null
	if fields[1]!=packet.sequence:return null
	var request:=Command.new(fields[1],fields[2],fields[4],fields[3])
	return request if request.snapshot().ok else null

class Values:
	extends RefCounted
	var data:=PackedByteArray()
	var offset:=0
	var nodes:=0
	var ok:=true

	func reserve(count:int)->int:
		if not ok or count<0 or count>MAX_VALUE_BYTES-data.size():ok=false;return -1
		var at:=data.size();data.resize(at+count);return at
	func take(count:int)->int:
		if not ok or count<0 or count>data.size()-offset:ok=false;return -1
		var at:=offset;offset+=count;return at
	func enter(depth:int)->bool:
		nodes+=1
		if depth>MAX_DEPTH or nodes>MAX_NODES:ok=false
		return ok
	func byte(value:int)->void:
		var at:=reserve(1)
		if at>=0:data[at]=value
	func integer(value:int,size:int=8)->void:
		var at:=reserve(size)
		if at<0:return
		if size==2:data.encode_u16(at,value)
		elif size==4:data.encode_s32(at,value)
		else:data.encode_s64(at,value)
	func number(value:float)->void:
		var at:=reserve(8)
		if at>=0:data.encode_double(at,value)
	func vector(value:Vector3)->void:
		for axis:int in 3:number(value[axis])
	func raw(bytes:PackedByteArray)->void:
		integer(bytes.size(),2)
		var at:=reserve(bytes.size())
		if at>=0:
			for index:int in bytes.size():data[at+index]=bytes[index]

	func write(value:Variant,depth:int)->void:
		if not enter(depth):return
		match typeof(value):
			TYPE_NIL:byte(0)
			TYPE_BOOL:byte(2 if value else 1)
			TYPE_INT:byte(3);integer(value)
			TYPE_FLOAT:byte(4);number(value)
			TYPE_STRING,TYPE_STRING_NAME:byte(5 if value is String else 6);raw(str(value).to_utf8_buffer())
			TYPE_VECTOR3I:
				byte(7)
				for axis:int in 3:integer(value[axis],4)
			TYPE_VECTOR3:byte(8);vector(value)
			TYPE_TRANSFORM3D:
				byte(9)
				for axis:int in 3:vector(value.basis[axis])
				vector(value.origin)
			TYPE_AABB:byte(10);vector(value.position);vector(value.size)
			TYPE_PACKED_BYTE_ARRAY:byte(11);raw(value)
			TYPE_PACKED_INT32_ARRAY:
				byte(12);integer(value.size(),2)
				for member:int in value:integer(member,4)
			TYPE_ARRAY:
				byte(13);integer(value.size(),2)
				for member:Variant in value:
					write(member,depth+1)
					if not ok:return
			TYPE_DICTIONARY:
				byte(14);integer(value.size(),2)
				for key:Variant in value:
					write(key,depth+1);write(value[key],depth+1)
					if not ok:return
			_:ok=false

	func get_integer(size:int=8)->int:
		var at:=take(size)
		if at<0:return 0
		return data.decode_u16(at) if size==2 else (data.decode_s32(at) if size==4 else data.decode_s64(at))
	func get_number()->float:
		var at:=take(8)
		if at<0:return 0.0
		var value:=data.decode_double(at)
		if not is_finite(value):ok=false
		return value
	func get_vector()->Vector3:
		var x:=get_number();var y:=get_number();var z:=get_number()
		return Vector3(x,y,z)
	func get_raw()->PackedByteArray:
		var count:=get_integer(2);var at:=take(count)
		return data.slice(at,at+count) if at>=0 else PackedByteArray()

	func read(depth:int)->Variant:
		if not enter(depth):return null
		var at:=take(1)
		if at<0:return null
		match data[at]:
			0:return null
			1:return false
			2:return true
			3:return get_integer()
			4:return get_number()
			5,6:
				var bytes:=get_raw()
				if not valid_utf8(bytes):ok=false;return null
				var text:=bytes.get_string_from_utf8()
				return text if data[at]==5 else StringName(text)
			7:
				var x:=get_integer(4);var y:=get_integer(4);var z:=get_integer(4)
				return Vector3i(x,y,z)
			8:return get_vector()
			9:
				var x:=get_vector();var y:=get_vector();var z:=get_vector();var origin:=get_vector()
				return Transform3D(Basis(x,y,z),origin)
			10:
				var position:=get_vector();var size:=get_vector()
				return AABB(position,size)
			11:return get_raw()
			12:
				var count:=get_integer(2)
				if count>MAX_VALUE_BYTES/4 or count>(data.size()-offset)/4:ok=false;return null
				var result:=PackedInt32Array();result.resize(count)
				for index:int in count:result[index]=get_integer(4)
				return result
			13:
				var count:=get_integer(2)
				if count>MAX_NODES-nodes or count>data.size()-offset:ok=false;return null
				var result:Array=[]
				for index:int in count:
					result.append(read(depth+1))
					if not ok:return null
				return result
			14:
				var count:=get_integer(2)
				if count>(MAX_NODES-nodes)/2 or count>(data.size()-offset)/2:ok=false;return null
				var result:Dictionary={}
				for index:int in count:
					var key:Variant=read(depth+1)
					if not ok or typeof(key) not in [TYPE_INT,TYPE_STRING,TYPE_STRING_NAME] or result.has(key):ok=false;return null
					var value:Variant=read(depth+1)
					if not ok:return null
					result[key]=value
				return result
			_:ok=false;return null

	static func valid_utf8(bytes:PackedByteArray)->bool:
		var at:=0
		while at<bytes.size():
			var first:int=bytes[at];at+=1
			if first<0x80:continue
			var remaining:=0;var low:=0x80;var high:=0xbf
			if first>=0xc2 and first<=0xdf:remaining=1
			elif first>=0xe0 and first<=0xef:
				remaining=2
				if first==0xe0:low=0xa0
				if first==0xed:high=0x9f
			elif first>=0xf0 and first<=0xf4:
				remaining=3
				if first==0xf0:low=0x90
				if first==0xf4:high=0x8f
			else:return false
			if remaining>bytes.size()-at or bytes[at]<low or bytes[at]>high:return false
			for index:int in range(1,remaining):
				if bytes[at+index]<0x80 or bytes[at+index]>0xbf:return false
			at+=remaining
		return true
