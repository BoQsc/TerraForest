# SPDX-License-Identifier: 0BSD
extends RefCounted
## Original simple salvage silhouettes, built once for batched world drops.
static func mesh(item:int)->ArrayMesh:
	var tool:=SurfaceTool.new();tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var color:Color=Color("bc794b") if item==226 else Color("9aa8aa")
	for index in (2 if item==226 else 3):
		var piece:PrimitiveMesh
		var pose:=Transform3D.IDENTITY
		if item==226:
			var ring:=TorusMesh.new();ring.inner_radius=.08;ring.outer_radius=.12;ring.rings=12;ring.ring_segments=6;piece=ring
			pose.origin=Vector3(index*.04-.02,index*.032,0)
		else:
			var bolt:=CylinderMesh.new();bolt.top_radius=.018;bolt.bottom_radius=.018;bolt.height=.18;bolt.radial_segments=6;piece=bolt
			pose=Transform3D(Basis(Vector3.RIGHT,PI/2).rotated(Vector3.UP,(index-1)*.18),Vector3(index*.058-.058,0,0))
		var bounds:=Transform3D(pose.basis,Vector3.ZERO)*piece.get_aabb()
		pose.origin.y+=-.17-bounds.position.y
		tool.append_from(piece,0,pose)
	var material:=StandardMaterial3D.new();material.albedo_color=color;material.roughness=.8;material.metallic=.45
	tool.set_material(material)
	return tool.commit()
