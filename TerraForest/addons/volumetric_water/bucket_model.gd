# SPDX-License-Identifier: 0BSD
extends RefCounted
# One Blender-authored PBR asset shared by inventory and native pickup rendering.
const PICKUP=preload("res://addons/volumetric_water/assets/Bucket.pickup.res")
const HELD=preload("res://addons/volumetric_water/assets/Bucket.held.res")
const BAIL=preload("res://addons/volumetric_water/assets/Bucket.bail.res")
static func mesh() -> Mesh:
 return PICKUP

# The water surface is a visual gauge. The actual amount remains in the
# inventory slot and is never inferred from this mesh.
static func surface() -> CylinderMesh:
 var disk:=CylinderMesh.new()
 disk.top_radius=.135
 disk.bottom_radius=.135
 disk.height=.001
 disk.radial_segments=96
 var material:=StandardMaterial3D.new()
 material.albedo_color=Color("284d58")
 material.roughness=.15
 material.metallic=.15
 material.clearcoat_enabled=true
 material.clearcoat=.85
 material.clearcoat_roughness=.1
 disk.material=material
 return disk

static func level(fill:float)->Transform3D:
 var radius:=lerpf(.108,.137,fill)/.135
 return Transform3D(Basis.from_scale(Vector3(radius,1.,radius)),Vector3(0.,lerpf(-.412,-.252,fill),0.))
