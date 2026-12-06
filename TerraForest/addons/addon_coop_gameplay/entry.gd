# SPDX-License-Identifier: 0BSD
extends RefCounted
const WorldSource=preload("world_source.gd")
const Profiles=preload("gameplay_domain.gd")
const InventorySource=preload("inventory_source.gd")
const PickupSource=preload("pickup_source.gd")
const Containers=preload("container_session.gd")
var source:RefCounted
var profiles:RefCounted
var inventory:RefCounted
var progression:RefCounted
var equipment:RefCounted
var survival:RefCounted
var pickups:RefCounted
var containers:RefCounted
var presentation:RefCounted
func prepare(context:RefCounted)->bool:
	source=WorldSource.new();profiles=Profiles.new();inventory=InventorySource.new();progression=InventorySource.new();equipment=InventorySource.new();survival=InventorySource.new();pickups=PickupSource.new();containers=Containers.new()
	presentation=preload("actor_presentation.gd").new()
	return source.prepare(context) and profiles.prepare(context) and inventory.prepare(context,profiles) and profiles.bind_inventory(inventory) and progression.prepare(context,profiles,"progression","NativeSnapshotReplica","player_progression") and equipment.prepare(context,profiles,"equipment","NativeSnapshotReplica","player_equipment",&"container_patch_state") and survival.prepare(context,profiles,"survival","NativeSnapshotReplica","player_survival") and pickups.prepare(context) and containers.prepare(context,profiles) and profiles.bind_containers(containers) and presentation.prepare(context,profiles)
func activate()->bool:return source!=null
func quiesce()->bool:return (source==null or source.quiesce()) and (profiles==null or profiles.quiesce())
func deactivate()->void:
	if source!=null:source.end()
	if profiles!=null:profiles.end()
	source=null;profiles=null;inventory=null;progression=null;equipment=null;survival=null;pickups=null;containers=null;presentation=null
