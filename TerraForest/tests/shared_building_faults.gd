# SPDX-License-Identifier: 0BSD
extends "res://tests/shared_building_ensemble.gd"
## Real optional model-provider teardown/recreation and opaque save retention.
func run()->void:
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--shared-output="):output=argument.trim_prefix("--shared-output=")
	if output.is_empty():output="user://tests/shared_building_faults"
	DirAccess.make_dir_recursive_absolute(output);role="faults"
	check(setup(),"fault fixture prepares actual discovered packages and native model stores")
	if service==null:finish();return
	var socket:=PacketPeerUDP.new();socket.bind(0,"127.0.0.1");port=socket.get_local_port();socket.close()
	check(service.host(root,port).ok,"real authority starts for lifecycle checks")
	check(service.request(service.open_source,[service.source_record("doorway"),false]).ok,"authority opens an existing building through the reflected API")
	var key:="example.building_props.wooden_post"
	var definitions:Dictionary=Definition.models(service._context())
	var bounds:Dictionary=definitions[key]
	var edit:Dictionary={"index":-1,"value":{"model":key,"transform":Transform3D(Basis.IDENTITY,Vector3(4,1,3))}}
	check(service.request(service.apply_compound,[PackedInt32Array(),[edit],{key:service._mesh_signature(bounds.mesh)}]).ok,"actual optional-model identity and transform enter one native compound edit")
	var published:Dictionary=service.request(service.save_variant,["Retained optional model"])
	check(published.ok and service.resolve_variant(published.id,published.fingerprint)!=null,"native variant publishes while its optional dependency is available")
	var inventory:RefCounted=rig.player_hud.inventory
	var asset:Resource=service._variants[0]
	var recipes:Dictionary=Furniture.recipes();recipes[key]=definitions[key].recipe
	var recipe:Dictionary=ClassDB.instantiate("NativePrefabPlacement").compile_costs(asset,recipes)
	check(recipe.ok and inventory.grant_items(recipe.costs,inventory.snapshot().revision).ok,"host funds the exact core and optional-model recipes")
	check(service.configure_site(rig.structures.blocks,{key:rig.structures.model(key)},inventory,Vector3i(-12,-2,-12),Vector3i(32,16,32),recipes,rig.construction_protections,rig.construction_site_ready).ok,"bounded site binds the actual package-owned model collection")
	var accepted:Dictionary=service.request(service.place,[published.id,published.fingerprint,Vector3i.ZERO,0,"c".repeat(32)])
	check(accepted.ok and accepted.status=="preparing","optional-model placement reserves without claiming publication")
	check(await wait_until(func()->bool:return not service._placement.busy()),"native paid placement completes within existing advancement budgets")
	check(service._placement._outcomes[accepted.ticket].status=="placed","optional-model placement reaches one terminal paid outcome")
	var data:PackedByteArray=service.capture_state();var balance:PackedByteArray=inventory.capture_storage_snapshot()
	var world:PackedByteArray=rig.structures.blocks.capture_snapshot()
	check(not data.is_empty() and service.validate_state(data,1) and "example.building_props" in service.references,"saved aggregate is self-validating and derives package references from actual content")
	var before:PackedByteArray=packet()
	check(context.packages.disable("example.building_props").ok and not is_instance_valid(rig.structures.model(key)),"normal package disable tears down the actual optional native owner")
	check(service.resolve_variant(published.id,published.fingerprint)==null and not service.request(service.edit,[Vector3(7,0,0),33]).ok,"missing content makes affected editing and placement unavailable")
	check(service.capture_state()==data and service.validate_state(data,1) and packet()==before,"absence preserves exact native variant/model bytes, ticket, material balance and whole save capture")
	check(context.packages.forget("example.building_props"),"disabled addon manifest can be removed without deleting saved data")
	check(packet()==before,"removed package state remains opaque and byte-for-byte retained")
	# A separate fresh provider restores the same aggregate with no live model
	# definition. Native codecs validate stored bounds; active admission stays off.
	var scope=WorldFixture.Scope.new(context.packages,"example.shared_building",91)
	var dormant=WorldFixture.Shared.new()
	check(dormant.prepare(scope) and dormant.restore_state(data,1) and dormant.capture_state()==data,"fresh aggregate owner restores and recaptures dormant missing-model state exactly")
	dormant.deactivate();scope._revoke();dormant=null
	check(context.packages.stage("res://addons/addon_building_props/module.json",true).ok and context.packages.activate("example.building_props").ok,"same prepared addon reinstalls through normal package admission")
	check(service.resolve_variant(published.id,published.fingerprint)!=null and service._placement.collections().has(key),"reinstalled native owner rebinds only after exact retained model records match")
	check(service.capture_state()==data and packet()==before and inventory.capture_storage_snapshot()==balance and rig.structures.blocks.capture_snapshot()==world,"reinstall preserves exact native IDs, transforms, saved draft, paid outcome and inventory")
	var duplicate:Dictionary=service.request(service.place,[published.id,published.fingerprint,Vector3i.ZERO,0,"c".repeat(32)])
	check(duplicate.ok and duplicate.ticket==accepted.ticket and duplicate.status=="placed" and inventory.capture_storage_snapshot()==balance,"post-reinstall retry returns the saved ticket without charging again")
	# Failed admission and source generations cannot publish or debit a pending job.
	var bad:=data.duplicate();bad[-1]^=1
	check(not service.validate_state(bad,1) and service.capture_state()==data,"corrupt saved aggregate refuses without replacing the prior complete state")
	check(service.leave(),"fault fixture releases transport and native job ownership")
	context.close();context=null;service=null;rig.free();rig=null
	await process_frame;finish()
