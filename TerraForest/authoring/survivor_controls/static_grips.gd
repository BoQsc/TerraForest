# SPDX-License-Identifier: 0BSD
# Use the registered rigid controls for both sides of each still review.
# The static pose, palm, forearm and fingers all come from the same record.
extends RefCounted

static func registered(profiles:Script,weapons:Array)->Dictionary:
	var values:=profiles.get_script_constant_map().duplicate()
	for name:String in weapons:
		var prefix:=name+"_RIGID"
		if not values.has(prefix):return {}
		values[name+"_STATIC"]=values[prefix]
		for suffix in ["_PRIMARY_ARM","_SUPPORT_ARM","_PRIMARY_ROLL","_SUPPORT_ROLL","_PRIMARY_PALM","_SUPPORT_PALM"]:
			if not values.has(prefix+suffix):return {}
			values[name+suffix]=values[prefix+suffix]
	return values

static func options()->PackedStringArray:
	return PackedStringArray(["--alternate","--opposition","--refined","--rigid"])
