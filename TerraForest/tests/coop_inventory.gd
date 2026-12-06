# SPDX-License-Identifier: 0BSD
extends SceneTree
## Actual package catalog, native owners and save-store phases. No scene,
## transport, new world, asset import or substitute inventory codec.
const World=preload("res://addons/tf_runtime/engine/world_context.gd")
const Scope=preload("res://addons/tf_runtime/api/package_context.gd")
const Profiles=preload("res://addons/addon_coop_gameplay/gameplay_domain.gd")
const Items=preload("res://addons/player_runtime/item_catalog.gd")
const Rules=preload("res://addons/player_runtime/progression_rules.gd")
const State=preload("res://addons/tf_runtime/api/state_provider.gd")
const ItemProvider=preload("res://addons/tf_gameplay/item_provider.gd")
const Consumables=preload("res://addons/player_runtime/consumables.gd")
const ITEM="example.coop_pack.repair_tool"
var assertions:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func register_profiles(world:RefCounted)->Dictionary:
	var scope:=Scope.new(world.packages,"example.coop_gameplay",1);var profiles:=Profiles.new()
	check(profiles.prepare(scope),"actual optional profile state registers beside the catalog owner")
	var plan:Dictionary=world.saves.prepare_activation([scope])
	check(plan.ok and world.saves.commit_activation(plan),"profile state activates through the real save-store lifecycle")
	return {"scope":scope,"profiles":profiles}
func setup(with_history:bool,profile_first:bool=false)->Dictionary:
	var world:=World.new();var inventory:RefCounted=Items.create_inventory();var inbox:RefCounted=ClassDB.instantiate("NativeRewardInbox");var progression:RefCounted=Rules.create()
	var equipment:RefCounted=Items.create_equipment(inventory);var survival:RefCounted=Consumables.create()
	var entries:Array[Dictionary]=[]
	for pair:Array in [["player_loadout",inventory],["pending_rewards",inbox],["player_progression",progression],["player_equipment",equipment],["player_survival",survival]]:
		entries.append({"name":pair[0],"capture":pair[1].capture_storage_snapshot,"restore":pair[1].restore_storage_snapshot,"validator":pair[1],"empty":pair[1].capture_storage_snapshot()})
	check(world.saves.register_components(entries),"actual canonical legacy owners register before package activation")
	var registration:Dictionary={}
	if profile_first:registration=register_profiles(world)
	check(world.packages.stage("res://addons/tf_runtime/module.json",true).ok and world.packages.stage("res://addons/tf_gameplay/module.json",true).ok and world.packages.activate("terraforest.gameplay").ok,"actual runtime and item-catalog package activate without a scene or socket")
	var catalog:RefCounted=world.packages.entries("item.catalog")[0].value
	if with_history:catalog.contracts={ITEM:{"limit":1,"durability":500}}
	check(catalog.bind(world.packages,inventory),"actual item provider binds its immutable historical contracts to the native inventory")
	check(catalog.definitions.is_empty(),"item pack is absent; schema retention does not synthesize active item actions or art")
	if not profile_first:registration=register_profiles(world)
	return {"world":world,"inventory":inventory,"catalog":catalog,"scope":registration.scope,"profiles":registration.profiles}
func run()->void:
	for extension in ["tf_runtime/tf_runtime","player_runtime/player_runtime"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	var first:=setup(true);var lineage:PackedByteArray="missing pack profile fixture".sha256_buffer()
	check(first.profiles.ensure_authority(lineage),"native profile uses the actual host's retained item schema")
	var admitted:Dictionary=first.profiles.create_player(22);var owner:RefCounted=first.profiles.owners(22).inventory
	var item:=ItemProvider.native_id(ITEM)
	check(admitted.ok and owner.grant_durable(item,27,owner.snapshot().revision).ok,"real remote profile can carry an unavailable-pack durable item with canonical wear metadata")
	var equipped:RefCounted=first.profiles.owners(22).equipment
	check(equipped!=null and equipped.seed_contents(1,PackedInt64Array([item,1])),"actual private equipment component retains an optional item under its canonical native catalog")
	var exact_equipment:PackedByteArray=equipped.capture_storage_snapshot()
	var exact:PackedByteArray=owner.capture_storage_snapshot();first.profiles.release(22)
	var saved:Dictionary=first.world.saves.capture();var key:=State.section_name(first.catalog.identity)
	var public_view:Dictionary=first.world.saves.public_sections(saved.sections)
	check(public_view.ok and public_view.sections.size()==1 and public_view.sections.has(key),"public checkpoint exposes only actual shared item contracts, never private inventories or profile verifiers")
	var second:=setup(false,true)
	check(not second.catalog.contracts.has(ITEM) and not second.inventory.grant(item,1,second.inventory.snapshot().revision).ok,"fresh context begins with no pack and no manually preinstalled future item ID")
	var restored:bool=second.world.saves.begin_restore(saved.sections,1)
	check(restored and second.world.saves.advance_restore(0),"profile validation and restoration resolve saved item contracts without depending on package restore order")
	if restored and second.world.saves.restore_ok:
		check(second.profiles.authenticate(333,admitted.credential).ok,"original credential authenticates the same remote profile after missing-pack restoration")
		var actual:RefCounted=second.profiles.owners(333).inventory
		check(actual.capture_storage_snapshot()==exact and second.catalog.contracts.has(ITEM) and second.catalog.definitions.is_empty(),"exact item count/wear survives while unavailable actions and art remain withdrawn")
		check(second.profiles.owners(333).equipment.capture_storage_snapshot()==exact_equipment,"missing-pack restoration retains exact optional item bytes inside the actual private equipment component")
		check(actual.grant(item,1,actual.snapshot().revision).ok,"restored profile uses the canonical live native schema for later grants and transfers")
		var next_item:="example.coop_pack.added_later"
		second.catalog.contracts[next_item]={"limit":99,"durability":0};second.catalog._refresh(0)
		check(actual.grant(ItemProvider.native_id(next_item),2,actual.snapshot().revision).ok,"later native catalog extension reaches existing remote owners by reference without rebuilding profiles")
		var current:Dictionary=actual.snapshot();var added_slot:=-1
		for index in current.slots.size():
			if current.slots[index].item==ItemProvider.native_id(next_item):added_slot=index;break
		var restored_equipment:RefCounted=second.profiles.owners(333).equipment
		check(added_slot>=0 and restored_equipment.deposit(1,actual,added_slot,2,current.revision,restored_equipment.container_patch_state().revision).get("ok",false),"later live item contracts reach existing native equipment contents and their restored factory schema")
		second.profiles.release(333)
	var refused:=setup(false,true);var damaged:Dictionary=saved.sections.duplicate()
	var private_key:=State.section_name(first.profiles.identity);var packet:PackedByteArray=damaged[private_key].duplicate();packet[packet.size()-1]^=1;damaged[private_key]=packet
	check(not refused.world.saves.begin_restore(damaged,2) and refused.catalog.contracts.is_empty() and not refused.inventory.grant(item,1,refused.inventory.snapshot().revision).ok and refused.inventory.snapshot().revision==0,"rejected profile snapshot leaves the real catalog and inventory unchanged despite preparing a saved-schema view")
	refused.scope._revoke();refused.world.close()
	first.scope._revoke();second.scope._revoke();first.world.close();second.world.close()
	canonical_projection()
	catalog_bind_admission()
	print("COOP_INVENTORY assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)
func catalog_bind_admission()->void:
	var history:RefCounted=Items.create_inventory();var live:RefCounted=Items.create_inventory();var optional:=1900000123
	check(history.extend_catalog(PackedInt64Array([optional,1,500])),"unused optional contract belongs to the historical schema before live binding")
	var owner:RefCounted=ClassDB.instantiate("NativeSessionPlayers")
	check(owner.configure("catalog admission".sha256_buffer(),history,Rules.create(),history.capture_storage_snapshot(),ClassDB.instantiate("NativeWorldArchive")) and owner.set_host_owners(live,ClassDB.instantiate("NativeRewardInbox"),Rules.create()),"actual native profile admission uses distinct historical and live catalog owners")
	var saved:PackedByteArray=owner.capture_storage_snapshot()
	check(not owner.bind_live_schema(live) and owner.capture_storage_snapshot()==saved and history.grant_durable(optional,100,history.get_revision()).get("ok",false),"missing unused live contract refuses atomically without redirecting the historical schema")
	check(live.extend_catalog(PackedInt64Array([optional,1,501])) and not owner.bind_live_schema(live) and owner.capture_storage_snapshot()==saved,"conflicting live durability refuses before any profile or catalog link mutation")
func canonical_projection()->void:
	check(ClassDB.class_exists("NativeSnapshotReplica"),"canonical small-state projection registers beside the existing replication registry")
	if not ClassDB.class_exists("NativeSnapshotReplica"):return
	var schema:RefCounted=Rules.create();var a:RefCounted=Rules.create();var b:RefCounted=Rules.create()
	var source:RefCounted=ClassDB.instantiate("NativeSnapshotReplica")
	check(source.configure(schema) and source.bind_owner(2,a) and source.bind_owner(3,b) and not source.bind_owner(4,a),"actual native state owners bind once without a duplicate progression schema or slot serializer")
	var registry:RefCounted=ClassDB.instantiate("NativeReplicationRegistry")
	check(registry.register_source(7,source) and registry.set_interest(10,Vector3.ZERO,1) and registry.set_interest(20,Vector3.ZERO,512) and registry.refresh_sources() and registry.collect(10,7).is_empty() and registry.collect(20,7).is_empty(),"generic canonical state remains owner-private and default-deny regardless of spatial interest")
	check(registry.set_private_interest(10,7,2),"trusted authority authorizes exactly the initiating profile's native state")
	var bytes:PackedByteArray=registry.collect(10,7);var local:RefCounted=Rules.create();var receiver:RefCounted=ClassDB.instantiate("NativeSnapshotReplica")
	check(bytes.size()==544 and bytes.decode_u64(0)==2 and bytes.decode_u32(32)==a.capture_storage_snapshot().size() and receiver.configure(local) and receiver.bind_receiver(2,local) and receiver.apply_records(bytes),"private projection installs the existing native progression bytes inside the unchanged bounded record envelope")
	check(local.capture_storage_snapshot()==a.capture_storage_snapshot() and local.snapshot().revision!=a.snapshot().revision and receiver.authority_revision(local.snapshot().revision)==a.snapshot().revision,"authoritative revision correspondence preserves each native owner's own restoration rules")
	check(source.drain_records().is_empty() and registry.collect(20,7).is_empty(),"unchanged canonical state produces no new publication and never leaks to an unauthorized peer")
	check(a.award(800,0).ok and a.spend(1,a.snapshot().revision).ok and registry.refresh_sources(),"actual native XP and skill mutations drive the projection without network-specific progression edits")
	bytes=registry.collect(10,7)
	check(receiver.apply_records(bytes) and local.capture_storage_snapshot()==a.capture_storage_snapshot() and receiver.authority_revision(local.snapshot().revision)==a.snapshot().revision,"canonical skill ranks and earned XP converge exactly with the usable host revision")
	var before:PackedByteArray=local.capture_storage_snapshot();var bad:=bytes.duplicate();bad.encode_u32(12,bytes.decode_u32(12)+1);bad[48]^=255
	check(not receiver.apply_records(bad) and local.capture_storage_snapshot()==before,"future publication with damaged native state refuses before changing the receiver")
	bad=bytes.duplicate();bad.encode_u32(12,bytes.decode_u32(12)+1);bad[543]=1
	check(not receiver.apply_records(bad) and not receiver.apply_records(bytes.slice(0,543)) and local.capture_storage_snapshot()==before,"noncanonical padding and truncated envelopes leave native state unchanged")
	bad=bytes.duplicate();bad.encode_u64(0,3)
	check(not receiver.apply_records(bad) and not receiver.apply_records(bytes),"another private identity and stale publications cannot overwrite this profile")
	check(local.award(1,local.snapshot().revision).ok and receiver.authority_revision(local.snapshot().revision)==-1 and a.capture_storage_snapshot()==before,"unauthorized local mutation invalidates revision correspondence without altering authority")
	a.award(1,a.snapshot().revision);registry.refresh_sources();bytes=registry.collect(10,7)
	check(receiver.apply_records(bytes) and local.capture_storage_snapshot()==a.capture_storage_snapshot(),"later authority publication repairs a locally changed projection through the actual native codec")
	var old:=bytes
	check(source.unbind_owner(2) and source.bind_owner(2,a) and registry.refresh_sources(),"disconnect/rebind retains the real saved owner and creates a new bounded generation")
	bytes=registry.collect(10,7)
	check(bytes.decode_u32(8)>old.decode_u32(8) and receiver.apply_records(bytes) and not receiver.apply_records(old),"higher-generation private rebind resumes while delayed old publications remain rejected")
	a.award(1,a.snapshot().revision);var thread:=Thread.new();thread.start(source.drain_records)
	var foreign:PackedByteArray=thread.wait_to_finish();bytes=source.drain_records()
	check(foreign.is_empty() and bytes.size()==544,"foreign-thread capture cannot consume the next native owner publication")
	before=local.capture_storage_snapshot();thread=Thread.new();thread.start(receiver.apply_records.bind(bytes));var applied:bool=thread.wait_to_finish()
	check(not applied and local.capture_storage_snapshot()==before and receiver.apply_records(bytes),"foreign-thread installation refuses before mutation and leaves the valid main-thread product usable")
	var definitions:=PackedInt64Array()
	for identity in range(1,33):definitions.append_array(PackedInt64Array([identity,5,50]))
	var maximum:RefCounted=ClassDB.instantiate("NativePlayerProgression");var maximum_view:RefCounted=ClassDB.instantiate("NativePlayerProgression")
	maximum.configure(definitions);maximum_view.configure(definitions)
	var full:RefCounted=ClassDB.instantiate("NativeSnapshotReplica");var full_view:RefCounted=ClassDB.instantiate("NativeSnapshotReplica")
	check(full.configure(maximum) and full.bind_owner(8,maximum) and full_view.configure(maximum_view) and full_view.bind_receiver(8,maximum_view) and full_view.apply_records(full.replication_baseline()) and maximum_view.capture_storage_snapshot()==maximum.capture_storage_snapshot(),"the native maximum skill catalog uses the same adapter and canonical bytes without per-skill network definitions")
	var oversized:RefCounted=ClassDB.instantiate("NativeSnapshotReplica")
	check(oversized.configure(Items.create_inventory()),"bounded larger canonical snapshots use native compression without changing the existing specialized inventory source")
	var equipment:RefCounted=Items.create_equipment(Items.create_inventory());var equipment_view:RefCounted=Items.create_equipment(Items.create_inventory())
	check(equipment.seed_contents(1,PackedInt64Array([301,1,302,1])) and equipment.capture_storage_snapshot().size()==544,"actual original equipment owner exceeds the inline state size without a replacement slot serializer")
	var equipment_source:RefCounted=ClassDB.instantiate("NativeSnapshotReplica");var equipment_receiver:RefCounted=ClassDB.instantiate("NativeSnapshotReplica")
	check(equipment_source.configure(equipment,&"container_patch_state") and equipment_source.bind_owner(2,equipment) and equipment_receiver.configure(equipment_view,&"container_patch_state") and equipment_receiver.bind_receiver(2,equipment_view),"generic state source binds the equipment owner's actual native revision query")
	bytes=equipment_source.replication_baseline()
	check(bytes.size()==544 and bytes.decode_u32(36)==544 and equipment_receiver.apply_records(bytes) and equipment_view.capture_storage_snapshot()==equipment.capture_storage_snapshot(),"native compression retains the original bounded record envelope and exact canonical equipment bytes")
	check(equipment_source.drain_records().is_empty() and equipment_receiver.authority_revision(equipment_view.container_patch_state().revision)==equipment.container_patch_state().revision,"unchanged compressed equipment produces no repeat publication and preserves actual authority revision correspondence")
	bad=bytes.duplicate();bad.encode_u32(12,bytes.decode_u32(12)+1);bad.encode_u32(36,16385);before=equipment_view.capture_storage_snapshot()
	check(not equipment_receiver.apply_records(bad) and equipment_view.capture_storage_snapshot()==before,"inflated decompression length refuses before allocation or native receiver mutation")
