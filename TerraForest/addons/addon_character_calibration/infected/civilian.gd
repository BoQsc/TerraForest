# SPDX-License-Identifier: 0BSD
# A dressed archetype. Spawn independently posed actors without a player or yard.
extends "../anatomy/human.gd"

func build() -> bool:
	if not super.build(): return false
	var library := load(LIBRARY) as MeshLibrary
	var head := library.get_item_mesh(library.find_item_by_name("Head")) as ArrayMesh
	var index := head.surface_find_by_name("Cap")
	if index < 0: return false
	var cap := MeshInstance3D.new()
	var cloth := ArrayMesh.new()
	cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, head.surface_get_arrays(index))
	cloth.surface_set_material(0, head.surface_get_material(index))
	cap.name = "Cap"
	cap.mesh = cloth
	cap.position = Vector3.UP * 1.68 - origins.Head
	$Eyes.add_child(cap)
	return true
