# SPDX-License-Identifier: 0BSD
extends "res://tests/game_session_process.gd"
var domain:RefCounted
func owner_domain()->RefCounted:
	for provider:Dictionary in world.package_context.packages.entries("session.domain"):
		if provider.id=="example.shared_building":return provider.value
	return null
func admitted_server(writer:Dictionary,observer:Dictionary)->void:
	domain=owner_domain()
	check(session.grant_domain(writer.principal,"example.shared_building").ok and session.grant_domain(observer.principal,"example.shared_building").ok,"concurrent readers begin through production scoped role admission")
	check(domain.request(domain.new_scene,[true]).ok,"authority creates a document while initial domain snapshots are pending")
	for index in 12:
		check(domain.request(domain.edit,[Vector3(index,0,0),97]).ok,"native edit publishes during a receiver baseline")
		await physics_frame
	write("concurrent_committed",{"revision":domain.authoritative_document().revision()})
	check(await wait_until(func()->bool:return read("writer_concurrent_ready").get("ok",false) and read("observer_concurrent_ready").get("ok",false),15000),"both live clients converge after initial snapshot replacement and queued native edits")
func baseline_client()->void:
	domain=owner_domain()
	var ready:bool=await wait_until(func()->bool:return not read("concurrent_committed").is_empty() and domain.replication()!=null and domain.replication().ready and domain.projected_document().revision()==read("concurrent_committed").revision,15000)
	check(ready,"client receives the final complete generation despite edits during baseline transfer")
	if ready:
		check(domain.projected_document().document.get_cell(Vector3i(11,0,0))==97,"last committed native cell survives snapshot replacement")
	write(role+"_concurrent_ready",{"ok":ready})
