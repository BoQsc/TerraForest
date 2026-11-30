# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/state_provider.gd"
## One world's active surface definitions and optional saved selection. Image
## decoding/mips use native Image operations; native blocks own the shared GPU
## material. No geometry, collision, cell words or simulation callbacks change.
var requested := ""
var selected := ""
var errors: Array[String] = []
var definitions := {}
var _host: WeakRef
var _blocks: WeakRef
var _baseline := ""
var _images := {}
var _closed := false

func _init() -> void:super("terraforest.materials.selection")
func bind(host: RefCounted, blocks: Node3D) -> bool:
	if _host!=null or _closed or not blocks.has_method("set_texture_layers"):return false
	_host=weakref(host); _blocks=weakref(blocks); _baseline=blocks.get_texture_set(); selected=_baseline
	host.changed.connect(_refresh)
	_refresh(0); return true
func choices() -> Array[Dictionary]:
	var rows: Array[Dictionary]=[{"id":_baseline,"name":"Built-in surfaces"}]
	for value: Dictionary in definitions.values():rows.append({"id":value.id,"name":value.name})
	return rows
func _refresh(_revision: int) -> void:
	if _closed or _host==null or _host.get_ref()==null:return
	var host: RefCounted=_host.get_ref(); var next := {}; errors.clear()
	for entry: Dictionary in host.entries("block.texture_set"):
		if next.size()>=64:errors.append("Surface provider capacity reached"); break
		if not host.is_trusted(entry.module) or not entry.get("name") is String or entry.name.is_empty() or entry.name.length()>96 or not entry.get("layers") is Array or entry.layers.size()!=4:
			errors.append("Invalid surface definition: "+entry.id); continue
		var paths: Array[String]=[]; var valid := true
		for path: Variant in entry.layers:
			if not path is String or not Manifest.local_path(path):valid=false; break
			paths.append(host.manifest(entry.module).path.get_base_dir().path_join(path))
		if not valid:errors.append("Surface paths must be package-local: "+entry.id); continue
		entry.layers=paths; next[entry.id]=entry
	for key: String in _images.keys():
		if next.get(key)!=definitions.get(key):_images.erase(key)
	definitions=next
	var wanted := requested if definitions.has(requested) else _baseline
	if selected!=wanted:_apply(wanted)
	changed.emit()
func select(identity: String) -> bool:
	if _closed or (identity!=_baseline and not definitions.has(identity)):return false
	if not _apply(identity):return false
	requested=identity; changed.emit(); return true
func _apply(identity: String) -> bool:
	var blocks: Node3D=_blocks.get_ref() if _blocks!=null else null
	if blocks==null:return false
	if identity==_baseline:
		if not blocks.set_texture_set(_baseline):return false
		selected=_baseline; return true
	if not definitions.has(identity):return false
	if not _images.has(identity):
		var images: Array[Image]=[]
		for path: String in definitions[identity].layers:
			var image: Image
			if (path.begins_with("res://") and ResourceLoader.exists(path)) or path.get_extension().to_lower() in ["res","tres","ctex"] or not FileAccess.file_exists(path):
				if not ResourceLoader.exists(path):return false
				var resource: Resource=load(path)
				if resource is Image:image=resource
				elif resource is Texture2D:image=resource.get_image()
			else:
				var file := FileAccess.open(path,FileAccess.READ)
				if file==null or file.get_length()>4*1024*1024:return false
				file.close(); image=Image.new()
				if image.load(path)!=OK:return false
			if image==null or image.is_empty() or image.get_width()<128 or image.get_width()>2048 or image.get_height()!=image.get_width():return false
			images.append(image)
		_images.clear() # Retain only one prepared palette, independent of pack count.
		_images[identity]=images
	if not blocks.set_texture_layers(identity,_images[identity]):return false
	selected=identity; return true
func capture_state() -> PackedByteArray:return requested.to_utf8_buffer()
func validate_state(payload: PackedByteArray, schema: int) -> bool:
	if schema!=1 or payload.size()>96:return false
	var text := payload.get_string_from_utf8()
	return payload==text.to_utf8_buffer() and (text.is_empty() or Manifest.valid_id(text))
func restore_state(payload: PackedByteArray, schema: int) -> bool:
	if not validate_state(payload,schema):return false
	requested=payload.get_string_from_utf8()
	if _host!=null:_refresh(0)
	return true
func close() -> void:
	if _closed:return
	if _host!=null and _host.get_ref()!=null and _host.get_ref().changed.is_connected(_refresh):_host.get_ref().changed.disconnect(_refresh)
	if _blocks!=null and _blocks.get_ref()!=null and selected!=_baseline:_blocks.get_ref().set_texture_set(_baseline)
	_closed=true; _host=null; _blocks=null; _images.clear(); definitions.clear()

## Apply the current world appearance to an owned preview without adding a
## second definition inventory or modifying the saved selection.
func apply_to(target:Node3D)->bool:
	if _closed or target==null or not target.has_method("set_texture_layers"):return false
	if selected==_baseline:return target.set_texture_set(_baseline)
	if not _images.has(selected) and not _apply(selected):return false
	return target.set_texture_layers(selected,_images[selected])
