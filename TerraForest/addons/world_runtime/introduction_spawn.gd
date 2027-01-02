# SPDX-License-Identifier: 0BSD
extends RefCounted

const Catalog=preload("res://addons/structures/expansion_catalog.gd")
const LOCAL=Vector3(.5,9.02,2)
const EXIT=[LOCAL,Vector3(2.5,9.02,.8),Vector3(2.5,5.02,-5.2),Vector3(.5,5.02,-5.2),Vector3(.5,5.02,8.5)]

static func point(lot:Dictionary,local:Vector3)->Vector3:
	for turn in int(lot.rotation):local=Vector3(1-local.z,local.y,local.x)
	return Vector3(lot.origin)+local

static func select(sites:Array)->Dictionary:
	var trader:=Vector3.INF
	var houses:Array=[]
	for site:Dictionary in sites:
		for lot:Dictionary in site.get("lots",[]):
			if lot.asset.has_meta("trader_anchor") and not trader.is_finite():trader=point(lot,lot.asset.get_meta("trader_anchor").origin)
			if lot.asset.get_meta("expansion_id","")=="house_c1":houses.append(lot)
	if not trader.is_finite():return {"ok":false,"reason":"No trader for the upstairs introduction"}
	var selected:Dictionary={};var distance:=200.0
	for lot:Dictionary in houses:
		var candidate:float=point(lot,LOCAL).distance_to(trader)
		if candidate<distance:distance=candidate;selected=lot
	if selected.is_empty():return {"ok":false,"reason":"No approved two-storey house within 200 m of the trader"}
	var reference:Resource=Catalog.asset("house_c1")
	if selected.asset.get_records()!=reference.get_records() or selected.asset.get_model_attachments()!=reference.get_model_attachments():return {"ok":false,"reason":"Upstairs spawn requires the approved house geometry"}
	var route:=PackedVector3Array()
	for local:Vector3 in EXIT:route.append(point(selected,local))
	return {"ok":true,"position":route[0],"exit":route,"lot":selected,"trader":trader,"distance":distance}

static func clear(game:Node,position:Vector3)->bool:
	var space:PhysicsDirectSpaceState3D=game.get_world_3d().direct_space_state
	var floor_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(position+Vector3.UP*.2,position-Vector3.UP*.25,7,[game.player.get_rid()]))
	if floor_hit.is_empty() or floor_hit.normal.y<.85 or absf(floor_hit.position.y-position.y)>.08:return false
	var capsule:=CapsuleShape3D.new();capsule.radius=.34;capsule.height=1.8
	var query:=PhysicsShapeQueryParameters3D.new();query.shape=capsule;query.transform=Transform3D(Basis.IDENTITY,position+Vector3.UP*.9);query.collision_mask=7;query.exclude=[game.player.get_rid()]
	return space.intersect_shape(query,1).is_empty()

# Author-defined starts and the two historical resolvers share one menu and
# one publication path. Empty means an older caller supplied only a recipe.
const Places=preload("res://addons/addon_places/runtime/registry.gd")
const ROAD:="regional.road"
const FRONTIER:="frontier.upstairs"

static func choices(generator:int,profile:int)->Array[Dictionary]:
	var list:Array[Dictionary]=[]
	for row:Dictionary in Places.Index.ENTRIES:
		var start:Dictionary=row.site.DATA.get("start",{})
		if not start.is_empty() and row.site.ENABLED and generator>=row.generator:
			list.append(start)
			for alternate:Dictionary in start.get("alternatives",[]):list.append(alternate)
	list.append({"id":FRONTIER,"label":"Frontier House","description":"Wake upstairs in the original two-storey house near the trader.",
		"reason":"" if profile==0 else "Choose Frontier expedition or another regional world with a civic district."})
	list.append({"id":ROAD,"label":"City arrival" if profile in [1,2] else "Regional road",
		"description":"Begin outside on the original road through the settlement."})
	return list

static func preferred(generator:int,options:Dictionary)->String:
	var profile:=int(options.get("profile",0))
	for item:Dictionary in choices(generator,profile):
		if item.get("default",false):return item.id
	return legacy(options)

static func legacy(options:Dictionary)->String:
	return FRONTIER if int(options.get("introduction",0))==1 and int(options.get("profile",0))==0 else ROAD

static func unavailable(id:String,generator:int,profile:int)->String:
	for item:Dictionary in choices(generator,profile):
		if item.id==id:return item.get("reason","")
	return "This starting location is unavailable. Choose a different start."

static func resolve(id:String,prepared:Dictionary,sites:Array,road:Vector3)->Dictionary:
	if id==ROAD:return {"ok":true,"position":road,"indoor":false}
	if id==FRONTIER:
		var room:=select(sites)
		if room.ok:room["indoor"]=true
		return room
	for row:Dictionary in Places.Index.ENTRIES:
		var start:Dictionary=row.site.DATA.get("start",{})
		var marker:=Places.start_marker(start,id)
		if marker.is_empty() or not row.site.ENABLED:continue
		var placement:Dictionary=prepared.get("placed_sites",{}).get(row.id,{})
		if placement.is_empty():return {"ok":false,"reason":row.label+" could not be placed safely."}
		var room:=from_marker(placement,marker)
		if start.has("belt"):room["belt"]=start.belt
		return room
	return {"ok":false,"reason":"Unknown starting location"}

static func from_marker(placement:Dictionary,start:Dictionary)->Dictionary:
	var route:=PackedVector3Array()
	for a:Array in [start.feet,start.look_at]:
		route.append(point(placement,Vector3(a[0],a[1],a[2])))
	return {"ok":true,"position":route[0],"exit":route,"indoor":true,"shelter":start.shelter}

# Build the whole belt in an empty clone. Commit only to the initial
# generation inventory. No path from Continue, death or a guest request.
static func prepare_belt(inventory:RefCounted,rows:Array)->bool:
	var draft:RefCounted=inventory.clone_schema()
	if draft==null:return false
	for row:Array in rows:
		var slot:=(int(row[0])+9)%10
		if not draft.grant(row[1],row[2],draft.get_revision()).ok:return false
		var state:Dictionary=draft.snapshot()
		var source:=-1
		for i in state.slots.size():
			if state.slots[i].item==row[1]:
				source=i
				break
		if source<0 or int(state.slots[source].count)!=row[2]:return false
		if slot!=source and (state.slots[slot].count!=0 or not draft.transfer(source,slot,row[2],state.revision).ok):return false
	return inventory.restore_storage_snapshot(draft.capture_storage_snapshot())
