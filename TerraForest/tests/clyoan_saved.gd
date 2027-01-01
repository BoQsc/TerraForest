# SPDX-License-Identifier: 0BSD
# Source-only check. The shared harness opens a read-only world and checks
# the save digest after shutdown. All preference writes go to this receipt.
extends "res://authoring/ranged_weapons/play_rifle.gd"

func exercise()->void:
	var rifle:=OS.get_cmdline_user_args().has("--korven")
	if not check(mode=="world","use the read-only world sequence"):return
	if rifle:await super.exercise()
	else:await exercise_pistol()
	if failures:return
	var id:=8 if rifle else 9
	var key:="weapon.korven" if rifle else "weapon.voran"
	var addon:RefCounted=game.combat.weapon_addon
	var camera:Node=game.player_view
	var scene:Node=game.character_driver
	var before:int=game.combat.state.get_rounds(id)
	if not check(equip(id),"re-equip for camera handoff"):return
	for third in [false,true,false]:
		scene.third=third
		camera.set_enabled(third,false)
		for tick in 90:
			camera._physics_process(DT)
			camera.update(DT)
			game.combat._physics_process(DT)
		if third:
			check(addon.view==null,"no duplicate foreground pair")
			if not check(scene.presentation.firearm!=null and scene.firearm.current==id,"third person equips current item"):return
			check(scene.firearm._body.is_visible_in_tree() and scene.firearm._body.get_meta("asset_id","")==key,"published world body")
			check(scene.firearm.action_remaining==0.,"draw completes in real camera")
			await capture("third")
			var title:String=addon.TITLES[id]
			var hud:Node=game.player_hud
			check(hud.equipped_weapon_name==title and title in hud.action_hint.text and "first person" in hud.action_hint.text,"third person belt and camera hint")
			check(not game.combat.can_use(),"carrying does not grant shot authority")
			var counter:Control=game.combat.ammo_label
			if counter is Label:check(counter.text.begins_with(title),"third person ammunition title")
			addon.toggle.button_pressed=false
			camera.update(DT)
			check(scene.presentation.firearm==null and addon.Library.key_for(id)=="" and hud.equipped_weapon_name.is_empty(),"live opt-out releases world weapon and belt label")
			addon.toggle.button_pressed=true
			camera.update(DT)
			check(scene.presentation.firearm!=null and addon.Library.key_for(id)==key,"live re-enable in third person")
		else:
			check(scene.presentation.firearm==null and game.combat.mounted_weapon() and addon.view.current==id,"single first-person owner")
		check(game.combat.state.get_rounds(id)==before,"camera never credits or spends ammo")
