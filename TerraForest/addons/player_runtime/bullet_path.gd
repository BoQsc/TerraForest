# SPDX-License-Identifier: 0BSD
extends RefCounted
## At most one energy loss per round. Empty openings cost no energy.
const Surface = preload("bullet_surface.gd")
const Glazing = preload("window_damage.gd")
const DOOR = preload("res://addons/structures/door_catalog.gd").KEY
const BOULDER = "vegetation/boulder_proxy/v1"
const PANEL := 9
const MAX_SKIPS := 6

static func _spend(bullet: Dictionary, fraction: float) -> bool:
	if bullet.has("spent"): return false
	bullet.spent = true
	bullet.damage = maxi(1,roundi(bullet.damage*fraction))
	bullet.block_damage = maxi(1,roundi(bullet.block_damage*fraction))
	return true

# Test thickness along the shot, not just the material tag. No extrapolation
# through generic props, stone, metal, full timber blocks or reinforced doors.
static func cross_surface(game: Node, bullet: Dictionary, target: Dictionary, direction: Vector3) -> bool:
	if target.has("stage"):
		return target.stage==Glazing.BROKEN and _spend(bullet,.45)
	if bullet.weapon==9 or bullet.has("spent"): return false
	var cosine: float = -target.normal.dot(direction)
	if cosine<.78: return false
	if target.has("panel_axis"):
		var axis: Vector3 = target.panel_axis
		if absf(axis.dot(target.normal))<.999: return false
		# The native panel is 1/8 m along its local Y axis. Snap the exit
		# face so a flush neighbouring cell is still tested at fraction zero.
		var p: Vector3 = target.position+direction*(.125/cosine)
		var component := axis.abs().max_axis_index()
		p[component]=snappedf(p[component],.125)
		bullet.panel_exit = p
		return _spend(bullet,.30)
	if target.get("asset")!=DOOR or target.get("material")!="wood" or not target.has("id"): return false
	if target.anchor.is_removal_protected(target.id) or game.get("doors")==null or game.doors.lock_for(target.anchor,target.id)!=null: return false
	var pose := Surface.pose(target.anchor,target.id)
	if not pose.origin.is_finite(): return false
	var ray := pose.basis.inverse()*direction
	return absf(ray.z)>.001 and .14/absf(ray.z)<=.18 and _spend(bullet,.30)

static func bind_model(target: Dictionary, batch: Node3D, id: int) -> void:
	if id<=0 or batch==null: return
	target.anchor=batch
	target.id=id
	target.depth=.18 if target.get("asset")==DOOR or target.get("asset")==Glazing.KEY else .52
	if target.get("asset")==BOULDER: target.depth=.85

static func bind_vehicle(target: Dictionary, vehicles: Node, id: int) -> void:
	target.kind="vehicle"
	target.depth=.85
	if vehicles.fleet_enabled and id>0:
		target.anchor=vehicles
		target.fleet=true
		target.id=id
	elif is_instance_valid(vehicles.car):
		target.anchor=vehicles.car

static func message(target: Dictionary, material: String, mark: bool) -> Dictionary:
	var data := {"kind":target.get("kind","surface"),"normal":target.normal,"material":material,"mark":mark}
	if target.has("id"):
		data.id=target.id
		if target.has("asset"): data.asset=target.asset
		if target.has("flat_frame"): data.flat_frame=true
	if target.has("stage"):
		# The session wire supports Vector3, not Vector2.
		data.glass=Vector3(target.glass.x,target.glass.y,0)
		data.stage=target.stage
	return data

static func receive(game: Node, glass: RefCounted, data: Dictionary, point: Vector3) -> Dictionary:
	var target := {"kind":data.kind,"position":point,"normal":data.normal}
	if data.has("id") and (not data.id is int or data.id<=0): return {}
	if data.has("stage") or data.has("glass"):
		if data.kind!="model" or not Glazing.supports(data.get("asset")) or data.get("material")!="glass" or data.mark: return {}
		if not data.get("stage") is int or not data.get("glass") is Vector3 or not data.glass.is_finite(): return {}
		if not glass.apply(Glazing.record_id(data),data.stage,Vector2(data.glass.x,data.glass.y)): return {}
		target.stage=data.stage
	elif data.mark:
		match data.kind:
			"model":
				if not data.has("asset") and not data.has("id"):
					target.static_mark=true
					return target
				if not data.get("asset") is String: return {}
				target.asset=data.asset
				if data.asset==Glazing.KEY and data.get("flat_frame")==true:target.flat_frame=true
				var batch: Node3D=game.ground_cover.rock_collision if data.asset==BOULDER else game.structures.model(data.asset)
				bind_model(target,batch,data.get("id",0))
			"tree": bind_model(target,game.vegetation.trunk_collision,data.get("id",0))
			"vehicle": bind_vehicle(target,game.world_vehicle,data.get("id",0))
	return target
