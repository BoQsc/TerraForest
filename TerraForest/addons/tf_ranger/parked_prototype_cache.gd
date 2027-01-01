# SPDX-License-Identifier: 0BSD
extends RefCounted

const ModelBake = preload("res://addons/tf_runtime/engine/model_bake.gd")
const PATH := "res://addons/tf_ranger/assets/SUV.parked.res"
const RECEIPT := "res://addons/tf_ranger/assets/SUV.parked.bake.json"
const RECIPE := [
	"res://addons/tf_runtime/engine/model_bake.gd",
	"res://addons/tf_ranger/car.tscn",
	"res://addons/tf_ranger/car.gd",
	"res://addons/tf_ranger/car_native.gd",
	"res://addons/tf_vehicles/native/vehicle_prototype.cpp",
	"res://addons/tf_vehicles/native/vehicle_prototype.hpp",
	"res://tools/bake_vehicle_prototype.gd",
]
const MODELS := ["res://addons/tf_ranger/assets/SUV.scn","res://addons/tf_ranger/assets/paint.res","res://addons/tf_ranger/assets/glass.res"]

static var mesh: Mesh
static var checked := false
static var current := false
static var worker: Thread
static var _source_parts := 0

static func request() -> void:
	if checked or worker != null:
		return
	worker = Thread.new()
	if worker.start(_load_validated) != OK:
		worker = null
		checked = true

static func _load_validated() -> Dictionary:
	if not FileAccess.file_exists(RECEIPT):
		return {}
	var receipt: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECEIPT))
	if not valid_receipt(receipt):
		return {}
	return {"mesh": load(PATH) as Mesh, "source_parts": int(receipt.bake.source_parts)}

static func ready() -> bool:
	request()
	if worker != null and worker.is_alive():
		return false
	finish()
	return checked

static func finish() -> void:
	if worker == null:
		return
	var prepared: Dictionary = worker.wait_to_finish()
	worker = null
	mesh = prepared.get("mesh")
	_source_parts = prepared.get("source_parts", 0)
	current = mesh != null
	checked = true

static func valid_receipt(receipt: Variant) -> bool:
	if not receipt is Dictionary or not receipt.get("bake") is Dictionary:
		return false
	var count: Variant = receipt.bake.get("source_parts")
	# The native assembler accepts between 2 and 64 rigid contributors.
	if not (count is int or count is float) or not is_finite(count) or count < 2 or count > 64 or count != int(count):
		return false
	return (receipt.bake.get("ok") is bool and receipt.bake.ok
		and ModelBake.current(receipt, PATH, RECIPE, MODELS))

static func parts(original: Array) -> Array:
	if not checked:
		# Offline compatibility. A live provider waits for preparation_ready().
		request()
		finish()
	if not current or mesh == null or original.size() != _source_parts:
		return original
	return [{"mesh":mesh, "transform":Transform3D.IDENTITY, "material":null}]
