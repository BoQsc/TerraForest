# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/state_provider.gd"
## A tiny dependent addon: remember a selected boat across package removal.
## This is a saved equipment selection, not a complete fishing simulation.
var selected_boat := 0
var _scope: RefCounted
func prepare(context: RefCounted) -> bool:
	_scope=context; identity=context.package_id+".selection"
	references=PackedStringArray(["example.boats.rowboat.v1"])
	return context.provide_state(self) and context.provide("boat.fishing",context.package_id,self)
func activate() -> bool: return true
func quiesce() -> bool: return true
func deactivate() -> void: _scope=null
func select_boat(value: int) -> bool:
	if _scope==null or _scope.cancelled or value<0: return false
	if selected_boat!=value:selected_boat=value;changed.emit()
	return true
func capture_state() -> PackedByteArray:
	var bytes := PackedByteArray(); bytes.resize(8); bytes.encode_s64(0,selected_boat); return bytes
func validate_state(bytes: PackedByteArray, schema: int) -> bool:
	return schema==1 and bytes.size()==8 and bytes.decode_s64(0)>=0
func restore_state(bytes: PackedByteArray, schema: int) -> bool:
	if not validate_state(bytes,schema): return false
	selected_boat=bytes.decode_s64(0); return true
