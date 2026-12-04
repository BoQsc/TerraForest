# SPDX-License-Identifier: 0BSD
extends "res://tests/game_session_process.gd"
const PACKAGE:="example.session_beacon"
const SOURCE:="example.session_beacon.values"
const EDIT:=Color(.8,.3,.2)
const FINAL:=Color(.2,.35,.9)
func beacon()->RefCounted:
	for provider:Dictionary in world.package_context.packages.entries("replication.source"):
		if provider.value.identity==SOURCE:return provider.value
	return null
func has_projection(color:Color)->bool:
	var value:=beacon()
	return value!=null and value.native_owner!=null and value.native_owner.get_value(1).get("value")==color
func admitted_server(_writer:Dictionary,_observer:Dictionary)->void:
	var value:=beacon();check(value!=null and value.native_owner!=null,"independent addon discovers its canonical native source without an engine/player/router case")
	if value==null:return
	check(await wait_until(func()->bool:return not read("writer_beacon_ready").is_empty() and not read("observer_beacon_ready").is_empty()),"two clients receive the independent optional source baseline")
	check(value.set_color(EDIT),"authority edits the addon's actual canonical native value")
	check(await wait_until(func()->bool:return not read("writer_beacon_edit").is_empty() and not read("observer_beacon_edit").is_empty()),"canonical change notification reaches both component projections")
	var saved:PackedByteArray=value.saved.capture_state();var old_family:int=session._sources[SOURCE].family
	check(world.package_context.packages.disable(PACKAGE).ok and not session._sources.has(SOURCE),"disabling the addon retires its live family while player replication continues")
	check(await wait_until(func()->bool:return not read("writer_beacon_removed").is_empty() and not read("observer_beacon_removed").is_empty()),"both clients retire optional projections without a whole-session disconnect")
	check(world.package_context.packages.activate(PACKAGE).ok,"same installed package reactivates through ordinary addon lifecycle")
	value=beacon()
	check(value!=null and value.saved.capture_state()==saved and session._sources[SOURCE].family>old_family,"reactivation restores exact saved native data under a fresh binding generation")
	write("beacon_reinstalled",{"ok":true})
	check(await wait_until(func()->bool:return not read("writer_beacon_reinstalled").is_empty() and not read("observer_beacon_reinstalled").is_empty()),"new baseline restores both projected values after reinstall")
	write("beacon_local_remove",{"ok":true})
	check(await wait_until(func()->bool:return not read("observer_beacon_local_removed").is_empty()),"one client may remove its optional addon independently")
	check(value.set_color(FINAL),"authority remains editable while a client lacks the optional source")
	check(await wait_until(func()->bool:return not read("writer_beacon_final").is_empty()),"another client continues receiving native updates without the removed package")
	write("beacon_local_restore",{"ok":true})
	check(await wait_until(func()->bool:return not read("observer_beacon_final").is_empty()),"client reinstall obtains a fresh current baseline instead of resurrecting stale packets")
	write("beacon_finished",{"ok":true})
func baseline_client()->void:
	var value:=beacon()
	check(value!=null and await wait_until(func()->bool:return value.native_owner!=null and value.native_owner.get_value(1).ok),"optional addon projection receives its actual native value baseline")
	if value==null or value.native_owner==null:return
	var personal:PackedByteArray=value.saved.capture_state()
	write(role+"_beacon_ready",{"ok":true})
	check(await wait_until(func()->bool:return has_projection(EDIT)),"independent source receives the canonical color edit")
	write(role+"_beacon_edit",{"ok":true})
	check(await wait_until(func()->bool:return not session._sources.has(SOURCE) and value.native_owner==null),"authority removal clears only this source's client projection")
	check(session.mode=="joined" and value.saved.capture_state()==personal,"addon removal preserves the active player and personal saved addon bytes")
	write(role+"_beacon_removed",{"ok":true})
	check(await wait_until(func()->bool:return not read("beacon_reinstalled").is_empty() and has_projection(EDIT)),"reinstalled authority source publishes its restored value through a fresh family")
	write(role+"_beacon_reinstalled",{"ok":true})
	if role=="observer":
		check(await wait_until(func()->bool:return not read("beacon_local_remove").is_empty()),"local remove boundary arrives")
		check(world.package_context.packages.disable(PACKAGE).ok and not session._sources.has(SOURCE),"local optional addon can be disabled without stopping the game session")
		write("observer_beacon_local_removed",{"ok":true})
		check(await wait_until(func()->bool:return not read("beacon_local_restore").is_empty()),"local restore boundary arrives")
		check(world.package_context.packages.activate(PACKAGE).ok,"local addon reactivation uses ordinary saved-state restoration")
	check(await wait_until(func()->bool:return has_projection(FINAL)),"latest canonical state arrives without a duplicate manual field definition or stale binding")
	check(beacon().saved.capture_state()==personal,"network views never overwrite personal saved addon state, including local reinstall")
	write(role+"_beacon_final",{"ok":true})
	check(await wait_until(func()->bool:return not read("beacon_finished").is_empty()),"live replacement proof finishes while player session remains joined")
