# SPDX-License-Identifier: 0BSD
extends RefCounted

const Catalog=preload("res://addons/structures/expansion_catalog.gd")
const City=preload("res://addons/structures/city_catalog.gd")
const Grand=preload("res://addons/structures/grand_buildings/catalog.gd")
const FoundationGeometry=preload("res://addons/structures/foundation_geometry.gd")
const HOMES={"cottage_a2":Vector3(1.1,2.002,2.8),"house_c1":Vector3(2,5.002,1)}
const LARGE={
	"house_c1":[Vector3(2,5.002,1),Vector3(8,5.002,2),Vector3(8,5.002,8)],
	"town_hall_t1":[Vector3(2,5.002,2),Vector3(14,5.002,2),Vector3(8,5.002,14)],
	"school_s2":[Vector3(8,5.002,8),Vector3(17,5.002,5),Vector3(26,5.002,5)],
	"warehouse_w1":[Vector3(2,5.002,11),Vector3(14,5.002,8),Vector3(23,5.002,5)],
	"storage_s1":[Vector3(5,1.002,8),Vector3(14,1.002,14),Vector3(8,1.002,20)],
	"police_p1":[Vector3(5,1.002,2),Vector3(17,1.002,2),Vector3(14,5.002,5)],
	"medical_h1":[Vector3(2,1.002,2),Vector3(8,1.002,8),Vector3(5,5.002,11)],
	"research_r1":[Vector3(14,1.002,2),Vector3(2,5.002,8),Vector3(11,9.002,2)],
	"factory_f1":[Vector3(2,1.002,8),Vector3(14,1.002,8),Vector3(20,1.002,2),Vector3(29,5.002,20)],
	"apartments_a3":[Vector3(2,1.002,2),Vector3(8,5.002,2),Vector3(20,9.002,2),Vector3(2,13.002,8)]
}
# Slots 128.. reserve a bounded indoor cohort; retain the old house slot 1.
const LARGE_ANCHOR_BIT:=1<<41
const CHURCH=[Vector3(6.5,5.002,14),Vector3(6.5,5.002,19),Vector3(6.5,5.002,24),Vector3(6.5,5.002,30),Vector3(2,5.002,12),Vector3(10.5,5.002,12),Vector3(7,1.002,10),Vector3(3.5,1.002,10),Vector3(17,5.002,3),Vector3(17,5.002,10)]

# Saint Brigid, in the baked prefab frame (includes the eight-metre crypt
# offset). Each entry is [feet, seated/lying pose, facing in degrees].
# Slot order is persistent. Append future encounters instead of reordering.
const CATHEDRAL=[
	# Porch, between pews, centre aisle and sanctuary.
	[Vector3(45,9.002,74),1,35], [Vector3(58,9.002,72),2,-64],
	[Vector3(51,9.002,67),2,90], [Vector3(62,9.002,61.5),1,-120],
	[Vector3(43,9.002,56.5),1,68], [Vector3(55,9.002,49),2,-32],
	[Vector3(49.5,9.002,40),1,145], [Vector3(64,9.002,31.5),2,90],
	[Vector3(46,9.002,26.5),1,-95], [Vector3(52,9.002,20),2,22],
	[Vector3(42,9.002,9),2,-48], [Vector3(57,9.002,11),1,130],
	# Both transepts, set back from the side doors.
	[Vector3(8,9.002,35),1,64], [Vector3(14,9.002,44),2,-130],
	[Vector3(25,9.002,32),2,35], [Vector3(30,9.002,47),1,-15],
	[Vector3(77,9.002,36),2,90], [Vector3(83,9.002,47),1,-32],
	[Vector3(94,9.002,44),2,-80], [Vector3(98,9.002,33),1,152],
	# Two galleries. Leave both tower doors and the railings clear.
	[Vector3(36,17.002,53),1,-92], [Vector3(69,17.002,21),2,10],
	[Vector3(48,17.002,4),2,90], [Vector3(56,17.002,77),1,18],
	[Vector3(36,25.002,26),2,175], [Vector3(69,25.002,58),1,100],
	[Vector3(61,25.002,4),1,154], [Vector3(44,25.002,77),2,90],
	# Undercroft and lower crypt. Avoid sarcophagi and stair landings.
	[Vector3(38,5.002,61),1,-76], [Vector3(53,5.002,70),2,27],
	[Vector3(20,5.002,34),2,-30], [Vector3(70,5.002,47),1,110],
	[Vector3(48,5.002,16),2,67], [Vector3(66,5.002,9),1,12],
	[Vector3(40,1.002,56),2,-7], [Vector3(59,1.002,62),1,-125],
	[Vector3(31,1.002,40),1,160], [Vector3(89,1.002,35),2,-35],
	[Vector3(55,1.002,27),1,56], [Vector3(40,1.002,9),2,12]
]

static func key(origin:Vector3i,rotation:int,slot:int=1)->int:
	return (origin.x+1)|((origin.z+1)<<11)|((origin.y+256)<<22)|(rotation<<32)|(slot<<34)

static func plan(lots:Array,seed_value:int)->Dictionary:
	var anchors:Array=[]
	var church_anchors:Array=[]
	var building_anchors:Array=[]
	var buildings:Array=[]
	var checked:Dictionary={}
	for lot:Dictionary in lots:
		var asset:Resource=lot.asset
		var id:String=asset.get_meta("grand_building_id",asset.get_meta("expansion_id",asset.get_meta("city_id","")))
		var cathedral:=id=="grand_cathedral"
		if not HOMES.has(id) and not LARGE.has(id) and id!="church_c1" and not cathedral:continue
		if not checked.has(asset):
			var reference:Resource
			if cathedral:reference=Grand.asset(Grand.IDS.find(id))
			else:reference=Catalog.asset(id) if Catalog.IDS.has(id) else City.asset(City.IDS.find(id))
			if not FoundationGeometry.retains_authored_geometry(asset,reference):return {"ok":false,"reason":"Sleeper anchors require the reviewed building geometry: "+id}
			checked[asset]=true
		var origin:Vector3i=lot.origin
		var rotation:int=lot.rotation
		if origin.x<0 or origin.x>2000 or origin.z<0 or origin.z>2000 or origin.y < -256 or origin.y>512 or rotation<0 or rotation>3:return {"ok":false,"reason":"Invalid authored house transform"}
		if cathedral or LARGE.has(id):
			var group:Array=CATHEDRAL if cathedral else LARGE[id]
			var keys:=PackedInt64Array()
			for index in group.size():
				var position:Vector3=group[index][0] if cathedral else group[index]
				var yaw:float=deg_to_rad(group[index][2]) if cathedral else 0.0
				var pose:int=group[index][1] if cathedral else 1
				for turn in rotation:position=Vector3(1-position.z,position.y,position.x)
				var identity:=key(origin,rotation,1 if id=="house_c1" and index==0 else 128+index)
				keys.append(identity)
				building_anchors.append({"key":identity,"position":Vector3(origin)+position,"yaw":yaw-rotation*PI*.5,"pose":pose})
			buildings.append({"building":id,"origin":origin,"rotation":rotation,"keys":keys})
			continue
		if id=="church_c1":
			for index in CHURCH.size():
				var position:Vector3=CHURCH[index]
				for turn in rotation:position=Vector3(1-position.z,position.y,position.x)
				church_anchors.append({"key":key(origin,rotation,100+index),"position":Vector3(origin)+position,"yaw":-rotation*PI*.5,"pose":1+index%2})
			continue
		var identity:=key(origin,rotation)
		var random:=RandomNumberGenerator.new();random.seed=seed_value^identity
		var rank:=random.randf()
		var position:Vector3=HOMES[id]
		for turn in rotation:position=Vector3(1-position.z,position.y,position.x)
		anchors.append({"key":identity,"position":Vector3(origin)+position,"yaw":-rotation*PI*.5,"pose":random.randi_range(1,2),"rank":rank})
	anchors.sort_custom(func(first:Dictionary,second:Dictionary):return first.key<second.key if first.rank==second.rank else first.rank<second.rank)
	anchors=anchors.slice(0,(anchors.size()+1)/2)
	for anchor:Dictionary in anchors:anchor.erase("rank")
	anchors.append_array(church_anchors)
	anchors.append_array(building_anchors)
	anchors.sort_custom(func(first:Dictionary,second:Dictionary):return first.key<second.key)
	return {"ok":true,"anchors":anchors,"buildings":buildings}

static func populate(game:Node,lots:Array)->Dictionary:
	var planned:=plan(lots,game.terrain.backend.world_seed)
	if not planned.ok:return planned
	var store:RefCounted=game.zombies.population.store
	if not store.initialize(game.terrain.backend.world_seed,game._initial_generation_spawn):return {"ok":false,"reason":"Sleeper population identity mismatch"}
	var result:Dictionary=store.register_sleepers(planned.anchors)
	if result.ok:result["buildings"]=planned.buildings
	if result.ok:game.terrain.changed_since_save=true;game.zombies.population.reset_stream()
	return result
