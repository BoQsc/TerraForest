# SPDX-License-Identifier: 0BSD
extends Resource
# Original CC0 field geometry. Save once with the standalone bake_field.gd.
# The editor, launcher and addon never write to the installed resource.
@export var revision := 1
@export var tiles:Array[ArrayMesh] = []
@export var surface:ConcavePolygonShape3D
@export var trunks:=PackedVector3Array() # alternating centres and sizes
@export var horizon_state:int

func ready_for_use() -> bool:
    if revision!=1 or tiles.size()!=32 or not surface or trunks.size()%2!=0: return false
    for tile in tiles:
        if not tile or tile.get_surface_count()!=1: return false
    return true
