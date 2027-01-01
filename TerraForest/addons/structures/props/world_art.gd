# SPDX-License-Identifier: 0BSD
extends RefCounted

# Every catalog, placement check and prewarm resolves the same published mesh.
const ROOT := "res://addons/structures/props/"
const MOTION := preload("res://addons/structures/props/door_motion.scn")

static func path(key: String) -> String:
	return ROOT + ("chest" if key=="storage_chest" else key) + ".res"
