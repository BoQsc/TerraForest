# SPDX-License-Identifier: 0BSD
# A player provider can expose separate arm meshes without the split-body
# adapter used by the original rig. Follow the actual equipment beneath them.
extends RefCounted

const Depth=preload("first_person_depth.gd")
var depth:=Depth.new()
var source:Node3D
var _roots:Array[Node]=[]
var _nodes:Array[MeshInstance3D]=[]
var _meshes:Array[Mesh]=[]
var _layers:=PackedInt32Array()
var _render_layer:=0

func _init(character:Node3D)->void:
	source=character
	depth.held_supplies=true
	_roots.assign(source.first_person_parts())
	for root:Node in _roots:_attach(root)

func wanted()->bool:
	return source.view.current and source.is_visible_in_tree() and source.first_person_parts_visible()

func arm_meshes()->Array[MeshInstance3D]:
	return _nodes

func _attach(node:Node)->void:
	if node.child_entered_tree.is_connected(_attach):return
	node.child_entered_tree.connect(_attach)
	node.child_exiting_tree.connect(_detach)
	if node is MeshInstance3D:
		_nodes.append(node)
		_layers.append(node.layers)
		_meshes.append(node.mesh)
		depth.register(node)
		if _render_layer:node.layers=_render_layer
	for child:Node in node.get_children():_attach(child)

func _detach(node:Node)->void:
	if not node.child_entered_tree.is_connected(_attach):return
	node.child_entered_tree.disconnect(_attach)
	node.child_exiting_tree.disconnect(_detach)
	for child:Node in node.get_children():_detach(child)
	if not node is MeshInstance3D:return
	var index:=_nodes.find(node)
	node.layers=_layers[index]
	depth.release(node)
	_nodes.remove_at(index)
	_meshes.remove_at(index)
	_layers.remove_at(index)

func sync(use_depth:bool,render_layer:=0)->void:
	if _render_layer!=render_layer:
		_render_layer=render_layer
		for i in _nodes.size():_nodes[i].layers=_render_layer if _render_layer else _layers[i]
	# Picking up an item or closing a fist can replace a mesh on a live
	# node. Drop the previous surface overrides before binding the new skin.
	if use_depth or depth.active:
		for i in _nodes.size():
			var node:=_nodes[i]
			if _meshes[i]!=node.mesh:
				depth.release(node)
				_meshes[i]=node.mesh
				depth.register(node)
	depth.set_active(use_depth)

func dispose()->void:
	for root:Node in _roots:
		if is_instance_valid(root):_detach(root)
	_roots.clear()
	depth.dispose()
	source=null
