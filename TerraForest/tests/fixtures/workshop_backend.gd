# SPDX-License-Identifier: 0BSD
extends "res://addons/volumetric_terrain/terrain_backend.gd"
var fixture:String
var cache:String
func start(_temporary:bool)->Error:
	save_path=fixture;cache_path=cache;disk_cache.byte_limit=24*1024*1024
	return super.start(false)
