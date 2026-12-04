# SPDX-License-Identifier: 0BSD
extends "res://tests/game_session_process.gd"
var domain:RefCounted
func owner_domain()->RefCounted:
	for provider:Dictionary in world.package_context.packages.entries("session.domain"):
		if provider.id=="example.shared_building":return provider.value
	return null
func admitted_server(writer:Dictionary,observer:Dictionary)->void:
	domain=owner_domain()
	check(session.grant_domain(writer.principal,"example.shared_building",-1).ok and session.grant_domain(observer.principal,"example.shared_building",-1).ok,"world visibility admits view-only roles independently of saved builders")
	var ready:bool=await wait_until(func()->bool:return read("writer_reader_ready").get("ok",false) and read("observer_reader_ready").get("ok",false),12000)
	print("READER_SERVER ",JSON.stringify({"ready":ready,"roles":session.domain_roles(),"error":session.last_error,"stats":domain.replication().stats(),"streams":domain._stream_actors.keys()}))
	check(ready,"two real view-only clients receive the production baseline")
	if not ready:return
	var readers:=true
	for grant:Dictionary in session.domain_roles():readers=grant.read_only and not domain.can_write(grant.role,domain.writer_generation) and readers
	check(readers and domain.builders()==PackedInt32Array([1]),"ephemeral view roles cannot edit and never become saved builders")
	check(await wait_until(func()->bool:
		for grant:Dictionary in session.domain_roles():
			var peer:int=session._leases[grant.principal].peer
			if not domain.replication().peer_idle(peer):return false
		return true,5000),"role transition waits for acknowledged domain publications")
	var first:Dictionary=session.grant_domain(writer.principal,"example.shared_building")
	var second:Dictionary=session.grant_domain(observer.principal,"example.shared_building")
	print("READER_UPGRADE ",JSON.stringify({"writer":first,"observer":second}))
	check(first.ok and second.ok,"host explicitly upgrades view-only roles without another socket")
	check(await wait_until(func()->bool:
		var editors:=0
		for grant:Dictionary in session.domain_roles():
			if not grant.read_only:editors+=1
		return editors==2,10000),"both domain role upgrades complete with distinct saved identities")
	write("reader_upgraded",{"ok":true})
func baseline_client()->void:
	domain=owner_domain()
	var ready:bool=await wait_until(func()->bool:return domain.replication()!=null and domain.replication().ready,10000)
	print("READER_CLIENT ",JSON.stringify({"ready":ready,"mode":domain.mode,"actor":domain.local_actor(),"readonly":domain._game_readonly,"stats":domain.replication().stats() if domain.replication()!=null else {},"error":session.last_error}))
	check(ready and domain._game_readonly and domain.local_actor()>3,"read-only identity receives data without a saved builder role")
	write(role+"_reader_ready",{"ok":ready})
	if not ready:return
	var upgraded:bool=await wait_until(func()->bool:return not read("reader_upgraded").is_empty() and not domain._game_readonly and domain.local_actor() in [2,3] and domain.replication().ready,15000)
	print("READER_RESULT ",JSON.stringify({"ready":upgraded,"actor":domain.local_actor(),"mode":domain.mode,"readonly":domain._game_readonly,"stats":domain.replication().stats(),"incoming":domain.replication()._incoming,"error":session.last_error}))
	check(upgraded,"same logical endpoint safely receives an explicit editor upgrade and fresh baseline")
