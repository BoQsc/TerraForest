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
var _replacement:Node3D
var _masked:Dictionary
var _pairs:Dictionary

# Bind a fitted pair once for the lifetime of this camera. Hidden parked
# models retain their layer/depth bindings. Only the real arms need masking.
func replace_arms(pair:Node3D)->void:
	if pair==_replacement:return
	_replacement=pair
	if pair and not _pairs.has(pair):
		_pairs[pair]=true
		pair.tree_exiting.connect(_forget.bind(pair))
		_attach(pair)
	for i in _nodes.size():
		if _masked.has(_nodes[i]):
			_nodes[i].layers=0 if pair else (_render_layer if _render_layer else _layers[i])

func _forget(pair:Node3D)->void:
	if _replacement==pair:replace_arms(null)
	if pair.tree_exiting.is_connected(_forget.bind(pair)):pair.tree_exiting.disconnect(_forget.bind(pair))
	_pairs.erase(pair)
	_detach(pair)

func _init(character:Node3D,roots:Array=[])->void:
	source=character
	depth.held_supplies=true
	_roots.assign(source.first_person_parts() if roots.is_empty() else roots)
	for root:Node in _roots:_attach(root)

func wanted(covered:=false)->bool:
	# The body learns its first-person stance on the first motor sample.
	# During loading only the mounted pair needs a render before that tick.
	return source.view.current and source.is_visible_in_tree() and (source.first_person_parts_visible() \
		or (covered and _replacement!=null and _replacement.is_visible_in_tree()))

# The detailed shadow option moves the hands to a separate camera.
func shares_view(eye:Camera3D)->bool:
	return _render_layer==0 or (_render_layer & eye.cull_mask)!=0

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
		var ordinary:=true
		for pair:Node3D in _pairs:
			if pair==node or pair.is_ancestor_of(node):
				ordinary=false
				break
		if ordinary:_masked[node]=true
		if _replacement and ordinary:node.layers=0
		elif _render_layer:node.layers=_render_layer
	for child:Node in node.get_children():_attach(child)

func _detach(node:Node)->void:
	if not node.child_entered_tree.is_connected(_attach):return
	node.child_entered_tree.disconnect(_attach)
	node.child_exiting_tree.disconnect(_detach)
	for child:Node in node.get_children():_detach(child)
	if not node is MeshInstance3D:return
	_masked.erase(node)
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
	if _replacement:
		for mesh:MeshInstance3D in _masked:
			if mesh.layers:mesh.layers=0
	# Picking up an item or closing a fist can replace a mesh on a live
	# node. Drop the previous surface overrides before binding the new skin.
	if use_depth or depth.active:
		for i in _nodes.size():
			var node:=_nodes[i]
			# The original held item can change beneath the fitted pair.
			# Rebind it only when its layer is visible again.
			if _meshes[i]!=node.mesh:
				if _replacement and _masked.has(node):
					# Even reselecting the same tool needs fresh overrides.
					_meshes[i]=null
					continue
				depth.release(node)
				_meshes[i]=node.mesh
				depth.register(node)
	depth.set_active(use_depth)

func dispose()->void:
	replace_arms(null)
	for pair:Node3D in _pairs.keys():_forget(pair)
	for root:Node in _roots:
		if is_instance_valid(root):_detach(root)
	_roots.clear()
	depth.dispose()
	source=null
