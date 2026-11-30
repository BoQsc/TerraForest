# SPDX-License-Identifier: 0BSD
extends RefCounted
## Preserve the original API-1 object and its fields without a forwarding layer.
## Inspect inheritance only at provider preparation. No eager legacy dependency.
static func create(driver: Script) -> RefCounted:
	var ancestor := driver
	while ancestor != null:
		if ancestor.resource_path == "res://addons/vehicle_runtime/vehicle_adapter.gd":
			return driver.new() if driver.can_instantiate() else null
		ancestor = ancestor.get_base_script()
	return null
