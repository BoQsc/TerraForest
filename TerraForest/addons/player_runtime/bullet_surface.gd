# SPDX-License-Identifier: 0BSD
extends RefCounted
## Native batches share a node between independent, movable placements.
static func pose(batch: Node3D, id: int) -> Transform3D:
	var p: PackedFloat32Array = batch.get_instance(id)
	if p.size() != 12: return Transform3D(Basis.IDENTITY, Vector3.INF)
	var axes := Basis(Vector3(p[0],p[4],p[8]), Vector3(p[1],p[5],p[9]), Vector3(p[2],p[6],p[10]))
	return batch.global_transform * Transform3D(axes, Vector3(p[3],p[7],p[11]))
