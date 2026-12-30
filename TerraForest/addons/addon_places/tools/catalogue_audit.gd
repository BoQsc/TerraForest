# SPDX-License-Identifier: 0BSD
extends RefCounted
## Compare the complete compiled set with what the production services
## registered. A per-Place source count cannot catch a full shared light pool.
const Registry=preload("../runtime/registry.gd")

static func audit(flow:RefCounted)->bool:
	var world:Node3D=flow.game.structures
	var lights:Node3D=world.resident_lights
	if not flow.check(lights!=null and lights.has_meta("source_keys"),"resident light catalogue"):return false
	var lighting:Dictionary=lights.statistics()
	var keys:Array=lights.get_meta("source_keys")
	var models:Dictionary=world.model_collections()
	var report:={"sources":keys,"capacity":lighting.capacity,"active":lighting.active,"objects":models.size(),
			"bindings":{},"hinges":[],"lights":[]}
	flow.report.catalogue=report
	if not flow.check(keys.size()==lighting.sources and lighting.active<=lighting.capacity,
			"published light sources and slots"):return false
	for row:Dictionary in Registry.Index.ENTRIES:
		if not row.site.ENABLED or not row.props:continue
		var fixtures:Script=load(row.site.PATH+"fixtures.gd")
		if not flow.check(fixtures!=null,"missing fixture definitions for "+row.id):return false
		report.bindings[row.id]=row.site.KEYS.size()
		for kind:String in row.site.KEYS:
			var id:String=row.key+"/"+kind+"/v1"
			if not flow.check(models.has(id) and world.object_definitions.has(id) and fixtures.PROFILES.has(kind),
					"missing model or object "+id):return false
			var definition:Dictionary=world.object_definitions[id]
			var data:Array=fixtures.PROFILES[kind]
			if not flow.check(definition.name==data[0] and definition.durability.material==data[3]
					and definition.durability.health==int(data[2]),"durability profile "+id):return false
			if fixtures.HINGES.has(kind):
				if not flow.check(flow.game.doors.types.has(id) and flow.game.doors.types[id].collection==models[id],
						"missing usable hinge "+id):return false
				report.hinges.append(id)
		for lamp:Array in fixtures.LIGHTS:
			var id:String=row.key+"/"+lamp[0]+"/v1"
			report.lights.append(id)
			if not flow.check(keys.count(id)==1,"light source omitted or duplicated in shared pool "+id):return false
	return true
