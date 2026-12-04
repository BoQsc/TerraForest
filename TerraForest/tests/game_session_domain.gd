# SPDX-License-Identifier: 0BSD
extends "res://tests/game_session_process.gd"
var domain:RefCounted
var _placed_at:=Vector3i.ZERO
func domain_owner()->RefCounted:
	for provider:Dictionary in world.package_context.packages.entries("session.domain"):
		if provider.id=="example.shared_building":return provider.value
	return null
func admitted_server(writer:Dictionary,observer:Dictionary)->void:
	domain=domain_owner()
	check(domain!=null,"actual headless world discovers the unchanged M05 building domain without a HUD facade")
	if domain==null:return
	check(session.grant_domain(writer.principal,"example.shared_building").ok and session.grant_domain(observer.principal,"example.shared_building").ok,"host separately grants the two admitted principals scoped building roles")
	check(await wait_until(func()->bool:
		var editors:=0
		for grant:Dictionary in session.domain_roles():
			if not grant.read_only:editors+=1
		return editors==2,10000),"both logical domain ports complete bounded source fingerprint and role negotiation")
	check(await wait_until(func()->bool:return not read("writer_domain_ready").is_empty() and not read("observer_domain_ready").is_empty(),15000),"normal shared authoring starts after both initial domain views are ready")
	var role:=0
	for row:Dictionary in session.domain_roles():
		if row.principal==writer.principal:role=row.role
	check(role>1 and role!=writer.principal and domain.transfer_writer(role).ok,"saved builder identity stays separate from connection principal and player spawn handle")
	write("domain_writer",{"role":role})
	check(await wait_until(func()->bool:return not read("domain_edited").is_empty(),15000),"remote authoring edit, undo/redo and variant publication finish on the shared socket")
	check(domain.authoritative_document().document.get_cell(Vector3i(2,0,0))==97 and domain._variants.size()>0,"actual native authoring owner receives committed edit and verified saved definition")
	check(world.package_context.state_owner("player_loadout")==domain._inventory_owner(),"building domain resolves the same canonical saved inventory owner as the headless simulation")
	var inventory:RefCounted=world.package_context.state_owner("player_loadout")
	var empty:RefCounted=load("res://addons/player_runtime/item_catalog.gd").create_inventory()
	var costs:Dictionary=ClassDB.instantiate("NativePrefabPlacement").compile_costs(domain._variants[-1],world.construction_recipes())
	check(costs.ok and inventory.restore_storage_snapshot(empty.capture_storage_snapshot()) and inventory.grant_items(costs.costs,inventory.snapshot().revision).ok,"read-only fixture supplies the native compiled recipe through its actual canonical inventory")
	var point:Vector3=source.interest_position(writer.principal)
	_placed_at=site_target(point)
	var granted:Dictionary=domain.configure_site(world.structures.blocks,{},inventory,_placed_at,Vector3i(4,4,4),world.construction_recipes(),world.construction_protections,world.construction_site_ready)
	check(granted.ok,"headless domain grants a real resident Construction site without a presentation inventory")
	print("DOMAIN_SITE ",JSON.stringify({"grant":granted,"at":_placed_at,"ready":world.construction_site_ready(AABB(Vector3(_placed_at),Vector3(4,4,4))),"terrain":world.terrain.is_collision_region_ready(AABB(Vector3(_placed_at),Vector3(4,4,4))),"structures":world.structures.is_collision_region_ready(AABB(Vector3(_placed_at),Vector3(4,4,4))),"revision":domain.revision()}))
	var site:Dictionary={"at":[_placed_at.x,_placed_at.y,_placed_at.z]};site.merge(site_details());write("domain_site",site)
	check(await wait_until(func()->bool:return not read("domain_placed").is_empty(),15000),"writer's paid placement publishes on the actual shared native world")
	check(await wait_until(func()->bool:
		for row:Dictionary in session._peers.values():
			if row.get("await_view",0)!=0:return false
		return true,10000),"both clients acknowledge the exact committed geometry view before motion resumes")
	write("domain_verified",{"ok":true})
func request_domain(handler:Callable,arguments:Array)->Dictionary:
	var responses:Array=[]
	var completed:=func(_operation:StringName,result:Dictionary)->void:responses.append(result)
	domain.completed.connect(completed)
	var result:Dictionary=domain.request(handler,arguments)
	if result.ok and result.get("pending",false):
		if await wait_until(func()->bool:return not responses.is_empty(),10000):result=responses[0]
		else:result={"ok":false,"reason":"Domain receipt timeout"}
	domain.completed.disconnect(completed);return result
func site_target(point:Vector3)->Vector3i:return Vector3i(point.floor())+Vector3i(6,0,-1)
func site_details()->Dictionary:return {}
func placement_input(asset:Resource)->Dictionary:
	var inspected:Dictionary=load("res://addons/tf_content/prefab_definition.gd").inspect(asset,load("res://addons/tf_content/prefab_definition.gd").models(domain._context()))
	return await request_domain(domain.place,[inspected.id,inspected.fingerprint,_placed_at,0,"b".repeat(32)])
func baseline_client()->void:
	domain=domain_owner()
	if domain!=null:
		domain.connection_failed.connect(func(reason:String)->void:print("DOMAIN_CONNECTION ",reason))
		var connected:=func()->void:
			if domain.replication()!=null and not domain.replication().unavailable.is_connected(_domain_unavailable):domain.replication().unavailable.connect(_domain_unavailable)
		domain.binding_changed.connect(connected);connected.call()
	check(domain!=null and await wait_until(func()->bool:return domain.replication()!=null and domain.replication().ready,10000),"client receives M05 baseline on a logical channel of its existing game socket")
	if domain==null or domain.replication()==null or not domain.replication().ready:
		print("DOMAIN_WAIT ",JSON.stringify({"mode":domain.mode,"stats":domain.replication().stats() if domain.replication()!=null else {},"port":domain._adapter().connected() if domain._adapter()!=null else false,"view":session.stats()}));return
	check(domain._adapter().is_domain_port() and domain._adapter()._domain_parent.get_ref()==session._adapter(),"player and building streams share exactly one physical adapter and ENet pump")
	write(role+"_domain_ready",{"ok":true})
	var personal_owner:RefCounted=world.package_context.state_owner("player_loadout")
	var personal:PackedByteArray=personal_owner.capture_storage_snapshot()
	if role=="writer":
		check(await wait_until(func()->bool:return not read("domain_writer").is_empty() and domain.writer_actor==domain.local_actor(),10000),"host grants the actual client's scoped writer role")
		check((await request_domain(domain.new_scene,[true])).ok,"remote writer creates a native complete building document")
		check((await request_domain(domain.edit,[Vector3(2,0,0),97])).ok,"ordinary reflected M05 edit reaches authority over the game control stream")
		check((await request_domain(domain.edit,[Vector3(2,0,1),97])).ok and (await request_domain(domain.edit,[Vector3(2,0,2),97])).ok,"authoring prepares a small native wall spanning the player's real walking path")
		check((await request_domain(domain.undo,[])).ok and (await request_domain(domain.redo,[])).ok,"committed native undo and redo travel through the same bounded domain")
		check((await request_domain(domain.save_variant,["M06 shared proof"])).ok,"remote authoring saves a verified variant through the host's actual owned fixture library")
		write("domain_edited",{"ok":true})
	check(await wait_until(func()->bool:return not read("domain_site").is_empty() and domain.replication().ready and domain.materials_view()!=null,15000),"native site and material projection arrive before placement input")
	var coordinates:Array=read("domain_site").get("at",[0,0,0]);_placed_at=Vector3i(coordinates[0],coordinates[1],coordinates[2])
	if role=="writer":
		var asset:Resource=domain._received_variants[-1]
		var placed:Dictionary=await placement_input(asset)
		print("DOMAIN_PLACE ",JSON.stringify(placed))
		check(placed.ok and await wait_until(func()->bool:return domain._remote_placement.get("outcomes",{}).get(placed.get("ticket",""),{}).get("status")=="placed",15000),"remote writer places the saved native variant and receives its terminal ticket")
		write("domain_placed",{"ok":true})
	check(await wait_until(func()->bool:return not read("domain_verified").is_empty(),15000),"both clients observe the committed domain proof")
	check(session.stats().view_ready and session.view>1 and await wait_until(func()->bool:return source.native_owner.actor_state(session.entity).get("baseline",false),5000),"matching installed geometry and a fresh native baseline release local prediction")
	check(personal_owner.capture_storage_snapshot()==personal,"received domain data never replaces a client's personal canonical inventory")
	check(domain.projected_document().document.get_cell(Vector3i(2,0,0))==97,"independent observer converges on actual native committed building content")
func after_motion_client()->void:
	if domain==null or domain._received_variants.is_empty():check(false,"shared wall definition remains available for motion queries");return
	var asset:Resource=domain._received_variants[-1]
	var bounds:AABB=asset.placement_bounds(_placed_at,0)
	var hit:Dictionary=world.structures.blocks.raycast_cells(bounds.position+Vector3(-2,.5,.5),bounds.end+Vector3(2,-.5,-.5))
	check(not hit.is_empty() and session.stats().view_ready and source.interest_position(session.principal).x<=bounds.end.x+.4,"native queries and player collision remain on the committed shared wall after real movement")
func _domain_unavailable(reason:String)->void:print("DOMAIN_UNAVAILABLE ",reason)
