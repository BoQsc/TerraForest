# SPDX-License-Identifier: 0BSD
extends SceneTree
## Actual native owners and codecs. No world generation, filesystem or transport
## substitute; production private admission/restart is a separate required proof.
const Items=preload("res://addons/player_runtime/item_catalog.gd")
const Progression=preload("res://addons/player_runtime/progression_rules.gd")
var assertions:=0
var failures:=0
const Consumables=preload("res://addons/player_runtime/consumables.gd")
func component_profiles(world:PackedByteArray,with_components:bool)->Dictionary:
	var store:=profiles(world);var inventory:RefCounted=Items.create_inventory();var equipment:RefCounted=Items.create_equipment(inventory);var survival:RefCounted=Consumables.create()
	check(store.set_host_owners(inventory,ClassDB.instantiate("NativeRewardInbox"),Progression.create()),"component profile table retains the original legacy host owners")
	if with_components:
		check(store.register_component("equipment",Items.create_equipment.bind(inventory),equipment) and store.register_component("survival",Consumables.create,survival),"actual native component factories register once without duplicate state definitions")
		check(not store.register_component("equipment",Items.create_equipment.bind(inventory),equipment) and not store.register_component("inventory",Items.create_equipment.bind(inventory),equipment),"duplicate and reserved profile component identities refuse")
	return {"store":store,"equipment":equipment,"survival":survival}
func component_persistence()->void:
	var world:PackedByteArray="native profile components".sha256_buffer();var first:=component_profiles(world,true);var store:RefCounted=first.store
	var remote:Dictionary=store.create_profile(22);check(remote.ok and store.bind_host(11).ok,"real host and remote profiles bind independent component owners")
	var owners:Dictionary=store.owners(22)
	check(store.owners(11).equipment==first.equipment and store.owners(11).survival==first.survival and owners.equipment!=first.equipment and owners.survival!=first.survival,"host equipment/survival alias legacy owners while remote owners are private")
	check(owners.equipment.seed_contents(1,PackedInt64Array([301,1])) and owners.survival.advance(60000),"actual native remote equipment and hunger mutate without a HUD")
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	check(store.set_private_record(22,archive.encode({"terrain":PackedByteArray(),"future_owner":PackedByteArray([7,9,13])})),"new profile components coexist with an unknown future attachment")
	var equipment:PackedByteArray=owners.equipment.capture_storage_snapshot();var survival:PackedByteArray=owners.survival.capture_storage_snapshot();var saved:PackedByteArray=store.capture_storage_snapshot()
	check(not saved.is_empty() and store.validate_snapshot(saved) and saved.decode_u32(64+24)==0,"existing profile envelope captures component records while excluding host legacy payloads")
	var thread:=Thread.new();thread.start(store.validate_snapshot.bind(saved));var foreign:bool=thread.wait_to_finish()
	check(not foreign and store.capture_storage_snapshot()==saved and store.validate_snapshot(saved),"foreign-thread component validation refuses before invoking registered factories and leaves the main-thread snapshot intact")
	check(not store.register_component("late",Consumables.create,first.survival),"component schema cannot change under existing durable owners")
	var absent:=component_profiles(world,false)
	check(absent.store.restore_storage_snapshot(saved) and absent.store.capture_storage_snapshot()==saved,"absent component implementation retains exact opaque saved records without inventing state")
	var resumed:=component_profiles(world,true)
	check(resumed.store.restore_storage_snapshot(saved) and resumed.store.authenticate(77,remote.credential).ok,"fresh registered native owners restore the same durable credential")
	var restored:Dictionary=resumed.store.owners(77)
	check(restored.equipment.capture_storage_snapshot()==equipment and restored.survival.capture_storage_snapshot()==survival and resumed.equipment.capture_storage_snapshot()==first.equipment.capture_storage_snapshot(),"fresh restore retains exact remote equipment/hunger and leaves original host equipment unchanged")
	var extra:Dictionary=archive.decode(resumed.store.private_record(77))
	check(extra.ok and extra.sections.future_owner==PackedByteArray([7,9,13]),"canonical component capture and restore preserve unknown attachment bytes")
	resumed.store.release(77);store.release(11);store.release(22)
	check(absent.store.authenticate(88,remote.credential).ok,"component-absent authority keeps original authentication usable")
	extra=archive.decode(absent.store.private_record(88));extra.sections.profile_equipment=PackedByteArray([1,2,3]);absent.store.set_private_record(88,archive.encode(extra.sections));var damaged:PackedByteArray=absent.store.capture_storage_snapshot()
	var before:PackedByteArray=resumed.store.capture_storage_snapshot()
	check(not resumed.store.restore_storage_snapshot(damaged) and resumed.store.capture_storage_snapshot()==before,"valid outer archive with invalid known native component refuses before replacing live saved owners")
	absent.store.release(88)
class LegacyBackend extends RefCounted:
	var save_path:="user://m07_lineage_guard.trw"
	var readonly_snapshot:=false
	var temporary:=false
	var public_cache:RefCounted
class LegacyTerrain extends Node:
	var backend:=LegacyBackend.new()
	var world_ready:=true
	var snapshot_restore_ok:=true
	var changed_since_save:=false
class LegacyScene extends Node:
	var persistence:RefCounted=preload("res://addons/world_runtime/world_persistence.gd").new()
	var terrain:=LegacyTerrain.new()
	func _init()->void:
		persistence._terrain=terrain;persistence.location_baselines=ClassDB.instantiate("NativeLocationBaselineStore")
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func profiles(world:PackedByteArray)->RefCounted:
	var schema:RefCounted=Items.create_inventory();Items.grant_starter_loadout(schema,true)
	var value:RefCounted=ClassDB.instantiate("NativeSessionPlayers")
	if not value.configure(world,schema,Progression.create(),schema.capture_storage_snapshot(),ClassDB.instantiate("NativeWorldArchive")):return null
	return value
func sign_bytes(data:PackedByteArray)->PackedByteArray:
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(data.slice(0,data.size()-32))
	return data.slice(0,data.size()-32)+hash.finish()
func run()->void:
	for extension in ["tf_runtime/tf_runtime","player_runtime/player_runtime","world_runtime/world_runtime"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	if not ClassDB.class_exists("NativeSessionPlayers"):check(false,"native persistent player owner registers");quit(1);return
	var world:="profile fixture world".sha256_buffer();var store:=profiles(world)
	check(store!=null and store.statistics().profiles==0,"native world-scoped profile owner configures with actual catalog and progression")
	var host_inventory:RefCounted=Items.create_inventory();host_inventory.grant(201,99,host_inventory.snapshot().revision)
	var host_rewards:RefCounted=ClassDB.instantiate("NativeRewardInbox");var host_progression:RefCounted=Progression.create();host_progression.award(500,0)
	check(store.set_host_owners(host_inventory,host_rewards,host_progression),"host binds existing canonical legacy owners by reference")
	var host:Dictionary=store.bind_host(11)
	check(host.ok and host.profile==1 and host.credential.size()==40 and store.owners(11).inventory==host_inventory,"host profile preserves existing inventory without a starter grant or shadow owner")
	var first:Dictionary=store.create_profile(1001)
	check(first.ok and first.profile==2 and first.credential.size()==40,"host issues one world-local durable remote credential")
	var owner:Dictionary=store.owners(1001)
	check(owner.ok and owner.inventory!=host_inventory and owner.progression!=host_progression,"remote inventory and progression are distinct native owners")
	var starter:PackedByteArray=owner.inventory.capture_storage_snapshot()
	check(not store.create_profile(1001).ok and not store.authenticate(1002,first.credential).ok,"bound connection and active profile cannot be admitted twice")
	check(owner.inventory.grant(201,17,owner.inventory.snapshot().revision).ok and owner.rewards.accept(PackedInt64Array([202,9]),1).ok and owner.progression.award(800,0).ok,"profile actions use real inventory, overflow and progression APIs")
	var inventory:PackedByteArray=owner.inventory.capture_storage_snapshot();var rewards:PackedByteArray=owner.rewards.capture_storage_snapshot();var progression:PackedByteArray=owner.progression.capture_storage_snapshot()
	check(inventory!=starter and host_inventory.snapshot().revision==1,"remote mutations do not alter host's legacy inventory")
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var extra:PackedByteArray=archive.encode({"terrain":PackedByteArray(),"future_profile_owner":PackedByteArray([7,9,13])})
	check(store.set_private_record(1001,extra),"future private owner records use the existing native archive codec")
	extra[0]^=1
	check(not store.set_private_record(1001,extra) and store.private_record(1001)!=extra,"invalid private records cannot replace valid state or mutate stored COW bytes")
	var oversized:=PackedByteArray();oversized.resize(16385)
	check(not store.set_private_record(1001,oversized),"private profile attachment admission is bounded before decoding")
	var snapshot:PackedByteArray=store.capture_storage_snapshot()
	check(not snapshot.is_empty() and store.validate_snapshot(snapshot),"profile table captures a canonical checksummed native snapshot")
	check(snapshot.decode_u32(64+12)==0 and snapshot.decode_u32(64+16)==0 and snapshot.decode_u32(64+20)==0,"host table references legacy owners without duplicating their saved payload")
	check(not snapshot.hex_encode().contains(first.credential.slice(8).hex_encode()) and not snapshot.hex_encode().contains(host.credential.slice(8).hex_encode()),"host persistence stores verifiers and never resumable secrets")
	check(not store.restore_storage_snapshot(snapshot) and store.owners(1001).inventory==owner.inventory,"restoration refuses active connections without replacing their owners")
	var forged:PackedByteArray=first.credential.duplicate();forged[39]^=1
	check(not store.authenticate(1002,forged).ok and store.profile_for(1002)==0,"forged credential cannot select another durable player")
	forged=first.credential.duplicate();forged.encode_u64(0,1)
	check(not store.authenticate(1002,forged).ok,"a valid remote secret cannot claim the host profile")
	check(store.release(1001) and not store.release(1001) and store.authenticate(2002,first.credential).ok,"fresh connection binds the original durable profile after release")
	check(store.owners(2002).inventory==owner.inventory and store.owners(2002).inventory.capture_storage_snapshot()==inventory,"reconnect preserves the same inventory and never refills starters")
	check(store.capture_storage_snapshot()==snapshot,"volatile connection identities and bindings are absent from durable storage")
	check(store.release(11) and store.release(2002),"session bindings drain independently of saved profiles")
	var restored:=profiles(world);var legacy:RefCounted=Items.create_inventory();legacy.grant(201,3,legacy.snapshot().revision)
	check(restored.set_host_owners(legacy,ClassDB.instantiate("NativeRewardInbox"),Progression.create()) and restored.restore_storage_snapshot(snapshot),"fresh native owner restores the durable table beside the existing legacy save owners")
	check(restored.authenticate(77,first.credential).ok and restored.profile_for(77)==2,"same credential survives authority restart with a new connection principal")
	var actual:Dictionary=restored.owners(77)
	check(actual.inventory.capture_storage_snapshot()==inventory and actual.rewards.capture_storage_snapshot()==rewards and actual.progression.capture_storage_snapshot()==progression,"fresh restore retains exact item metadata, overflow receipt and earned progression")
	check(restored.bind_host(1).ok and restored.owners(1).inventory==legacy and legacy.snapshot().revision==1,"host table restoration does not overwrite the separate legacy payload")
	check(restored.release(77) and restored.release(1),"restored active owners may quiesce before another checkpoint")
	var before:PackedByteArray=restored.capture_storage_snapshot();var damaged:=snapshot.duplicate();damaged[damaged.size()-1]^=1
	check(not restored.restore_storage_snapshot(damaged) and restored.capture_storage_snapshot()==before,"checksum failure leaves all previously restored owners unchanged")
	for offset:int in [44,60,64+28]:
		damaged=snapshot.duplicate();damaged.encode_u32(offset,1);damaged=sign_bytes(damaged)
		check(not restored.restore_storage_snapshot(damaged) and restored.capture_storage_snapshot()==before,"noncanonical reserved field refuses atomically at "+str(offset))
	damaged=snapshot.duplicate();damaged.encode_u32(64+12,0xffffffff);damaged=sign_bytes(damaged)
	check(not restored.restore_storage_snapshot(damaged),"oversized owner payload refuses before allocation or mutation")
	var foreign:=profiles("another world".sha256_buffer())
	check(not foreign.validate_snapshot(snapshot) and not foreign.authenticate(1,first.credential).ok,"world lineage binds both credentials and snapshots")
	var limit:=profiles(world);var bounded:=true
	for actor in range(1,129):bounded=limit.create_profile(actor).ok and bounded
	var count:Dictionary=limit.statistics()
	check(bounded and not limit.create_profile(129).ok and limit.statistics()==count,"active-profile capacity rejects without inventing a profile or consuming an identity")
	private_projection(owner.inventory,host_inventory)
	package_persistence(world)
	var extended:=package_world(true)
	var configured:bool=extended.domain.ensure_authority(world)
	check(configured,"profile creation discovers the actual host progression schema including addon-defined skills")
	if configured:
		var custom:Dictionary=extended.domain.create_player(1)
		check(custom.ok and extended.domain.owners(1).progression.snapshot().skills.has(909),"new player owns a clean native progression instance with the host's discovered skill definitions")
		extended.domain.release(1)
	extended.scope._revoke();extended.world.close()
	var stopping:=package_world();var source:RefCounted=preload("res://addons/addon_coop_gameplay/inventory_source.gd").new();var scene:=Node.new()
	check(source.prepare(stopping.scope,stopping.domain) and stopping.domain.bind_inventory(source) and source.begin(scene,true),"actual inventory source binds before a host-only session without opening a domain port")
	check(stopping.domain.ensure_authority(world) and stopping.domain.bind_host(777).ok and stopping.domain.native_owner().statistics().active==1,"host-only binding uses the canonical profile API")
	var progression_source:RefCounted=preload("res://addons/addon_coop_gameplay/inventory_source.gd").new()
	check(progression_source.prepare(stopping.scope,stopping.domain,"progression","NativeSnapshotReplica","player_progression") and progression_source.begin(scene,true) and stopping.domain._bind_private(777,1),"the same source binding connects actual inventory and canonical progression on a data-only authority without a HUD")
	check(source.native_owner.replication_baseline().size()==544 and progression_source.native_owner.replication_baseline().size()==544,"one durable profile supplies both private native families without duplicating saved player state")
	stopping.domain.source_stopped(RefCounted.new())
	check(stopping.domain.native_owner().statistics().active==1,"an unrelated source cannot retire live private profile ownership")
	var bound_profile:Dictionary=stopping.domain.owners(777)
	check(bound_profile.progression.award(20,bound_profile.progression.snapshot().revision).ok and progression_source.native_owner.drain_records().size()==544,"actual per-player native progression mutations publish through the generic canonical-state source")
	progression_source.stop()
	check(stopping.domain.native_owner().statistics().active==0 and source.native_owner.replication_baseline().is_empty(),"stopping any required private family synchronously releases profile and sibling inventory bindings")
	source.stop()
	check(stopping.domain.native_owner().statistics().active==0,"source teardown retires the host binding synchronously even when no remote gameplay domain ever opened")
	stopping.scope._revoke();stopping.world.close();scene.free()
	legacy_lineage()
	component_persistence()
	print("COOP_PROFILES assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)
func legacy_lineage()->void:
	var domain:RefCounted=preload("res://addons/addon_coop_gameplay/gameplay_domain.gd").new()
	check(domain.has_method("prepare_game_world"),"persistent profiles prepare a stable legacy-world identity before session source admission")
	if not domain.has_method("prepare_game_world"):return
	var scene:=LegacyScene.new();var path:=ProjectSettings.globalize_path(scene.terrain.backend.save_path)
	check(not FileAccess.file_exists(path) and not DirAccess.dir_exists_absolute(path+".baselines"),"lineage control has no personal save or original-location archive")
	check(domain.prepare_game_world(scene,true).ok and scene.terrain.changed_since_save,"writable legacy authority initializes and dirties native identity metadata before issuing credentials")
	var identity:PackedByteArray=scene.persistence.location_baselines.world_identity()
	var saved:PackedByteArray=scene.persistence.location_baselines.capture_storage_snapshot()
	check(identity.size()==32 and saved.size()==80 and scene.persistence.location_baselines.state().locations==0,"identity migration records only the existing native manifest and invents no location originals")
	scene.terrain.changed_since_save=false
	check(domain.prepare_game_world(scene,true).ok and scene.persistence.location_baselines.capture_storage_snapshot()==saved and not scene.terrain.changed_since_save,"repeated host preparation preserves exactly the same identity without dirtying another save")
	var reopened:=LegacyScene.new();reopened.terrain.backend.readonly_snapshot=true
	check(reopened.persistence._bind_location_baselines() and reopened.persistence.location_baselines.restore_storage_snapshot(saved) and domain.prepare_game_world(reopened,true).ok,"restored native lineage supports a verified read-only authority without rewriting identity")
	check(reopened.persistence.location_baselines.world_identity()==identity and not reopened.terrain.changed_since_save,"fresh-process manifest restore retains the original profile namespace")
	var owner:=profiles(identity.hex_encode().sha256_buffer());var issued:Dictionary=owner.create_profile(1);owner.release(1)
	var restored:=profiles(reopened.persistence.location_baselines.world_identity().hex_encode().sha256_buffer())
	check(restored.restore_storage_snapshot(owner.capture_storage_snapshot()) and restored.authenticate(2,issued.credential).ok,"a credential resumes against the persisted lineage after restoring the native profile table")
	var readonly:=LegacyScene.new();readonly.terrain.backend.readonly_snapshot=true
	check(not domain.prepare_game_world(readonly,true).ok and readonly.persistence.location_baselines.world_identity().is_empty() and not readonly.terrain.changed_since_save,"lineage-free read-only authority refuses migration without writing or generating data")
	var client:=LegacyScene.new();client.terrain.backend.public_cache=RefCounted.new()
	check(domain.prepare_game_world(client,false).ok and client.persistence.location_baselines.world_identity().is_empty() and not client.persistence._baselines_bound,"downloaded client preparation remains read-only and obtains no baseline filesystem capability")
	var old:=LegacyScene.new();domain._players=owner
	check(not domain.prepare_game_world(old,true).ok and old.persistence.location_baselines.world_identity().is_empty() and not old.terrain.changed_since_save,"an existing lineage-free profile table is never silently rekeyed or discarded")
	check(not FileAccess.file_exists(path) and not DirAccess.dir_exists_absolute(path+".baselines"),"lineage admission and restore create no save or fabricated baseline directory")
	for fixture:Node in [scene,reopened,readonly,client,old]:
		var terrain:Node=fixture.terrain;fixture.terrain=null;fixture.persistence._terrain=null
		terrain.free();fixture.free()
func private_projection(first:RefCounted,second:RefCounted)->void:
	var source:RefCounted=ClassDB.instantiate("NativeSessionInventory")
	var registry:RefCounted=ClassDB.instantiate("NativeReplicationRegistry")
	check(source.bind_owner(2,first) and source.bind_owner(3,second) and not source.bind_owner(4,first),"one canonical inventory owner binds each private durable entity")
	check(registry.register_source(1,source) and registry.set_interest(10,Vector3.ZERO,1) and registry.set_interest(20,Vector3(9000,9000,9000),1) and registry.set_interest(30,Vector3.ZERO,512),"private family joins the real bounded registry")
	check(registry.refresh_sources() and registry.collect(10,1).is_empty() and registry.collect(20,1).is_empty() and registry.collect(30,1).is_empty(),"private families deny every peer by default regardless of spatial interest")
	check(registry.set_private_interest(10,1,2) and registry.set_private_interest(20,1,3),"trusted authority explicitly selects exactly one private owner per peer")
	var a:PackedByteArray=registry.collect(10,1);var b:PackedByteArray=registry.collect(20,1)
	check(a.size()==544 and b.size()==544 and a.decode_u64(0)==2 and b.decode_u64(0)==3 and registry.collect(30,1).is_empty(),"two peers receive only their own inventory even outside spatial range")
	var local:RefCounted=Items.create_inventory();var receiver:RefCounted=ClassDB.instantiate("NativeSessionInventory")
	check(receiver.bind_receiver(2,local) and receiver.apply_records(a) and local.capture_storage_snapshot()==first.capture_storage_snapshot() and local.snapshot().revision==first.snapshot().revision,"private delivery delegates to canonical inventory validation and preserves authoritative revision")
	var before:PackedByteArray=local.capture_storage_snapshot()
	check(not receiver.apply_records(b) and not receiver.apply_records(a) and local.capture_storage_snapshot()==before,"another profile and stale deliveries cannot modify the local inventory")
	check(first.grant(201,1,first.snapshot().revision).ok and registry.refresh_sources(),"actual inventory commits publish their changed native revision")
	a=registry.collect(10,1)
	check(receiver.apply_records(a) and local.capture_storage_snapshot()==first.capture_storage_snapshot(),"changed authoritative slots converge through the actual private family")
	check(registry.set_private_interest(10,1,0) and registry.collect(10,1).is_empty(),"revocation emits no old private body through a hide packet")
	check(registry.set_private_interest(20,1,2) and registry.collect(20,1).decode_u64(0)==2 and registry.collect(30,1).is_empty(),"changing authorization clears previous visibility and never mixes private records")
	registry.remove_peer(20)
	check(not registry.set_private_interest(20,1,2) and registry.set_interest(20,Vector3.ZERO) and registry.collect(20,1).is_empty(),"reused peer numbers inherit no private authorization")
	check(registry.unregister_source(1) and registry.collect(10,1).is_empty(),"source retirement clears native private interests")
	check(source.unbind_owner(2) and source.bind_owner(2,first),"retired connections release bounded native replication bindings without resetting their durable inventory")
func package_world(custom_progression:bool=false)->Dictionary:
	var context:RefCounted=preload("res://addons/tf_runtime/engine/world_context.gd").new()
	var inv:RefCounted=Items.create_inventory();var reward:RefCounted=ClassDB.instantiate("NativeRewardInbox");var prog:RefCounted=Progression.create()
	if custom_progression:
		prog=ClassDB.instantiate("NativePlayerProgression");prog.configure(PackedInt64Array([909,4,50]))
	var entries:Array[Dictionary]=[]
	for pair:Array in [["player_loadout",inv],["pending_rewards",reward],["player_progression",prog]]:
		entries.append({"name":pair[0],"capture":pair[1].capture_storage_snapshot,"restore":pair[1].restore_storage_snapshot,"validator":pair[1],"empty":pair[1].capture_storage_snapshot()})
	check(context.saves.register_components(entries),"actual world save store registers canonical private legacy owners")
	var scope:RefCounted=preload("res://addons/tf_runtime/api/package_context.gd").new(context.packages,"example.coop_gameplay",1)
	var domain:RefCounted=preload("res://addons/addon_coop_gameplay/gameplay_domain.gd").new()
	check(domain.prepare(scope),"package registers its actual optional private profile owner once")
	var activation:Dictionary=context.saves.prepare_activation([scope])
	check(activation.ok and context.saves.commit_activation(activation),"uninitialized profile state activates before any network session without changing legacy saves")
	return {"world":context,"scope":scope,"domain":domain,"inventory":inv}
func package_persistence(identity:PackedByteArray)->void:
	var first:=package_world();var domain:RefCounted=first.domain
	check(domain.ensure_authority(identity) and not domain.ensure_authority("foreign".sha256_buffer()),"profile authority binds once to the real world lineage")
	var host:Dictionary=domain.bind_host(11);var remote:Dictionary=domain.create_player(22)
	check(host.ok and remote.ok and domain.owners(11).inventory==first.inventory,"package host profile aliases the real registered legacy owner")
	var owner:RefCounted=domain.owners(22).inventory
	var unadmitted:PackedByteArray=owner.capture_storage_snapshot()
	check(not domain.actor_context(remote.profile).ok and not domain.move_stack(remote.profile,0,31,1,owner.snapshot().revision).ok and owner.capture_storage_snapshot()==unadmitted,"a saved/known profile without a confirmed active physical actor cannot mutate inventory through gameplay commands")
	check(not domain.drop_supply(remote.profile,0,1,owner.snapshot().revision).ok and not domain.collect_supply(remote.profile,owner.snapshot().revision).ok and owner.capture_storage_snapshot()==unadmitted,"unadmitted profiles cannot spend inventory or collect another player's world supplies")
	owner.grant(201,19,owner.snapshot().revision);first.inventory.grant(201,7,first.inventory.snapshot().revision);domain.committed()
	var saved:Dictionary=first.world.saves.capture()
	var public_view:Dictionary=first.world.saves.public_sections(saved.sections)
	check(saved.sections.size()==4 and public_view.ok and public_view.sections.is_empty(),"public checkpoint projection contains neither profiles nor private legacy inventories")
	var second:=package_world()
	check(second.world.saves.begin_restore(saved.sections,1) and second.world.saves.advance_restore(0),"package profile restoration precedes legacy restoration on the actual save path")
	check(second.domain.authenticate(333,remote.credential).ok and second.domain.owners(333).inventory.capture_storage_snapshot()==owner.capture_storage_snapshot(),"new package/native owners recover remote inventory with the original secret and no starter refill")
	check(second.domain.bind_host(444).ok and second.domain.owners(444).inventory==second.inventory and second.inventory.capture_storage_snapshot()==first.inventory.capture_storage_snapshot(),"legacy host restoration updates the aliased native owner without a duplicate saved host payload")
	domain.release(11);domain.release(22);second.domain.release(333);second.domain.release(444)
	check(domain.quiesce() and second.domain.quiesce(),"live connection bindings drain before package lifecycle teardown")
	first.scope._revoke();second.scope._revoke();first.world.close();second.world.close()
	check(domain.native_owner()==null and second.domain.native_owner()==null,"retired package scopes cannot expose old profile authority")
