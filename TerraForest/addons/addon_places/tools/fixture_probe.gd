# SPDX-License-Identifier: 0BSD
extends RefCounted
## Registration and tool compatibility use the same object catalogue as play.
const Structures=preload("res://addons/structures/structures_world.gd")
const Attack=preload("res://addons/player_runtime/world_attack.gd")
const Durability=preload("res://addons/player_runtime/durability_catalog.gd")

static func probe(tree:SceneTree)->void:
	var entry:Dictionary=tree.entry
	var report:Dictionary=tree.report
	var owner:Node3D=Structures.new()
	owner.generation_only=true
	tree.root.add_child(owner)
	var fixtures:Script=load(entry.site.PATH+"fixtures.gd")
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	if not tree.check(owner.prepare() and fixtures!=null and entry.site.register(owner,
			entry.site.read_models(entry.site.PATH+"props.res")) and fixtures.define(owner),"prepare objects"):
		owner.free()
		return
	report.missing={}
	report.definitions={}
	report.damage_checks=0
	for kind:String in entry.site.KEYS:
		var id:String=entry.key+"/"+kind+"/v1"
		var definition:Dictionary=owner.object_definitions[id]
		var profile:Dictionary=Durability.model_profile(id,owner.object_definitions)
		var data:Array=fixtures.PROFILES[kind]
		if not tree.check(profile.name==data[0] and profile.health==data[2] and
				definition.recipe=={data[1]:6} and definition.salvage=={data[1]:2},"preserve recipe "+id):break
		report.definitions[id]=[profile.name,profile.health,data[1],definition.behavior.type]
		for tool:int in Attack.TOOLS:
			if not Attack.TOOLS[tool].has(profile.material):
				report.missing[id]=profile.material
				continue
			if not tree.check(Attack.material_damage(tool,profile.material)>0,"tool damage "+id):break
			report.damage_checks+=1
	report.samples=[]
	const CALLS=128
	for repeat in 12:
		var before:=OS.get_static_memory_usage()
		var start:PackedInt64Array=meter.thread_work()
		var began:=Time.get_ticks_usec()
		var count:=0
		for i in CALLS:
			owner.object_definitions.clear()
			if fixtures.define(owner):count+=1
		var elapsed:=Time.get_ticks_usec()-began
		var end:PackedInt64Array=meter.thread_work()
		report.samples.append([elapsed,end[0]-start[0],end[1]-start[1],OS.get_static_memory_usage()-before])
		if not tree.check(count==CALLS and owner.object_definitions.size()==entry.site.KEYS.size(),"all definitions"):break
	report.definitions_per_sample=CALLS*entry.site.KEYS.size()
	var previous:Dictionary=owner.object_definitions.duplicate(true)
	tree.check(not fixtures.define(owner) and owner.object_definitions==previous,"atomic duplicate rejection")
	if tree.request.get("object_profiles")=="original":
		tree.check(not report.missing.is_empty(),"reproduced unsupported tool category")
	else:
		tree.check(report.missing.is_empty() and report.damage_checks==entry.site.KEYS.size()*Attack.TOOLS.size(),
				"every authored material works with every tool")
	print("PLACES FIXTURES ",report.definitions.size()," invalid ",report.missing.size(),
			" tool checks ",report.damage_checks)
	owner.free()
	await tree.process_frame
