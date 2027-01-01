# SPDX-License-Identifier: 0BSD
## The native placement stays solid and owns all inventory and persistence.
## Only the open lid needs an additional transient collision shape.
extends RefCounted

var batch: Node3D
var identity := 0
var original: PackedFloat32Array
var rig: Node3D
var lid: StaticBody3D
var tween: Tween

func open(collection: Node3D, id: int) -> void:
	if not is_instance_valid(collection) or not collection.has_method("set_instance_visual_hidden"):
		return
	if is_instance_valid(rig) and (batch!=collection or id!=identity):
		reset()
	if not is_instance_valid(rig):
		var values: PackedFloat32Array = collection.get_instance(id)
		if values.size()!=12:
			return
		var placement := Transform3D(Basis(Vector3(values[0],values[4],values[8]),
			Vector3(values[1],values[5],values[9]),Vector3(values[2],values[6],values[10])),
			Vector3(values[3],values[7],values[11]))
		# A shelf or stacked crate above a saved chest must not trap its contents.
		# Leave the static model in place when the lid has no room to rise.
		var query := PhysicsShapeQueryParameters3D.new()
		var clearance := BoxShape3D.new()
		clearance.size = Vector3(1.2,.68,.82)
		query.shape = clearance
		query.collision_mask = 3
		query.transform = (collection.global_transform*placement).translated_local(Vector3(0,1.091,.01))
		if not collection.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			return
		if not collection.set_instance_visual_hidden(id,true):
			return
		batch = collection
		identity = id
		original = values
		batch.changed.connect(placement_changed)
		rig = load("res://addons/structures/props/chest_motion.scn").instantiate()
		rig.transform = placement
		batch.add_child(rig)
		var hinge := rig.get_node("Hinge") as Node3D
		lid = StaticBody3D.new()
		lid.collision_layer = 2
		lid.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.2,.116,.79)
		shape.shape = box
		shape.position = Vector3(0,.686,.02)-hinge.position
		lid.add_child(shape)
		hinge.add_child(lid)
	move(-1.39)

func placement_changed() -> void:
	if not batch.is_instance_visual_hidden(identity) or batch.get_instance(identity)!=original:
		reset()

func move(angle: float) -> void:
	if tween and tween.is_valid():
		tween.kill()
	tween = rig.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(rig.get_node("Hinge"),"rotation:x",angle,.28)

func close() -> void:
	if is_instance_valid(rig):
		move(0)
		tween.tween_callback(reset)

func reset() -> void:
	if tween and tween.is_valid():
		tween.kill()
	if is_instance_valid(batch) and identity:
		if batch.changed.is_connected(placement_changed):
			batch.changed.disconnect(placement_changed)
		batch.set_instance_visual_hidden(identity,false)
	if is_instance_valid(rig):
		rig.hide()
		lid.collision_layer = 0
		rig.queue_free()
	identity = 0
	batch = null
	rig = null
	lid = null
	tween = null
