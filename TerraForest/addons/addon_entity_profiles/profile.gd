# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_actors/actor_population.gd"
## Local policy example: native orders/persistence/physics remain inherited.
const MAX_ORDER_DISTANCE:=16.0
func order(actor:int,identity:int,target:Vector3,patrol:bool=false)->Dictionary:
	if _closed or store==null:return {"ok":false,"reason":"Population unavailable"}
	var handle:int=store.resolve_identity(identity)
	if handle!=0 and store.get_position(handle).distance_to(target)>MAX_ORDER_DISTANCE:return {"ok":false,"reason":"Outside this profile order range"}
	return super.order(actor,identity,target,patrol)
