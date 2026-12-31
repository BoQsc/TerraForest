# SPDX-License-Identifier: 0BSD
# One scene instance per equipment slot and owner. Mesh-only tools already
# share the actor's HeldItem attachment and the item catalog's mesh cache.
extends RefCounted

var _nodes:Dictionary={}

func find(item:int,parent:Node)->Node3D:
	var node:Variant=_nodes.get(item)
	if is_instance_valid(node) and node.get_parent()==parent and not node.is_queued_for_deletion():
		return node
	drop(item)
	return null

func add(item:int,parent:Node,node:Node3D)->void:
	assert(not _nodes.has(item))
	_nodes[item]=node
	park(node)
	parent.add_child(node)

static func park(node:Node3D)->void:
	node.hide()
	node.process_mode=Node.PROCESS_MODE_DISABLED

static func wake(node:Node3D)->void:
	node.process_mode=Node.PROCESS_MODE_INHERIT
	node.show()

func drop(item:int)->void:
	var node:Variant=_nodes.get(item)
	_nodes.erase(item)
	if is_instance_valid(node):
		park(node)
		node.queue_free()

func retain(items:Dictionary)->void:
	for item:int in _nodes.keys():
		if not items.has(item):drop(item)
