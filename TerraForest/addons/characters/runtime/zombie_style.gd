# SPDX-License-Identifier: 0BSD
# NativeZombiePopulation appends developer residents after its 2,500 base
# slots. Missing sections (including older saves) inherit the world default.
extends RefCounted

const Current=preload("zombie_a.gd")
const Legacy=preload("zombie.gd")
const DEFAULT_KIND:="zombie"
const LEGACY_KIND:="zombie_r4"

# Population flags, replicas and previews all resolve the same two providers.
static func provider(legacy:bool)->Script:
	return Legacy if legacy else Current

static func model(legacy:bool)->Node3D:
	var selected:=provider(legacy)
	if selected==Legacy:return Legacy.DEFAULT_MODEL.instantiate()
	return Current.new_model()

const FIRST:=2501
const SIZE:=32
var flags:=PackedByteArray()
var injuries:Dictionary={}

func legacy(identity:int)->bool:
	var i:=identity-FIRST
	return i>=0 and i<SIZE*8 and not flags.is_empty() and (flags[i>>3]&(1<<(i&7)))!=0

func set_legacy(identity:int)->bool:
	var i:=identity-FIRST
	if i<0 or i>=SIZE*8:return false
	if flags.is_empty():flags.resize(SIZE)
	flags[i>>3]|=1<<(i&7)
	return true

# A first bruise and a subsequent disabled limb can have identical
# native vitals. Store that extra byte only for affected A residents.
func set_injury(identity:int,bits:int)->void:
	if bits==0:injuries.erase(identity)
	else:injuries[identity]=bits

func validate_snapshot(bytes:PackedByteArray)->bool:
	if bytes.is_empty():return true
	if bytes.size()<SIZE or (bytes.size()-SIZE)%3 or bytes.size()>SIZE+2756*3:return false
	var previous:=0
	for offset in range(SIZE,bytes.size(),3):
		var id:=bytes.decode_u16(offset)
		if id<=previous or id>2756 or bytes[offset+2]==0:return false
		if id>=FIRST and bytes[(id-FIRST)>>3]&(1<<((id-FIRST)&7)):return false
		previous=id
	return true

func restore(bytes:PackedByteArray)->bool:
	if not validate_snapshot(bytes):return false
	flags=bytes.slice(0,SIZE)
	injuries.clear()
	for offset in range(SIZE,bytes.size(),3):
		injuries[bytes.decode_u16(offset)]=bytes[offset+2]
	return true

func capture()->PackedByteArray:
	if injuries.is_empty():return flags.duplicate()
	var bytes:=flags.duplicate()
	var ids:=injuries.keys()
	ids.sort()
	bytes.resize(SIZE+ids.size()*3)
	var offset:=SIZE
	for id:int in ids:
		bytes.encode_u16(offset,id)
		bytes[offset+2]=injuries[id]
		offset+=3
	return bytes
