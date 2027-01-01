# SPDX-License-Identifier: 0BSD
# Source-only check. The shared harness opens a read-only world and checks
# the save digest after shutdown. All preference writes go to this receipt.
extends "res://authoring/ranged_weapons/play_rifle.gd"

# Observe the shot from the combat host in the actual loaded world.
# The bank alone cannot show whether a stale provider played the report.
func capture(label:String)->void:
	if label=="fire" and OS.get_cmdline_user_args().has("--korven"):
		var stage:Node=game.combat.sound_stage
		if check(is_instance_valid(stage) and is_instance_valid(stage.audio),"world sound stage"):
			const Library=preload("res://addons/tf_content/asset_library.gd")
			var voices:Array=load(Library.role("audio.korven.local","gameplay")).get_meta("voices")
			var combined:float=stage.bus_volume("Weapons")*stage.bus_volume("Effects")
			var expected:=10.5
			if combined>.296:expected-=.95*linear_to_db(combined/.296)
			var reports:=0
			for slot in stage.audio._channels:
				if slot.key!="gun/korven" or not slot.handle:continue
				reports+=1
				check(voices.has(slot.node.stream) and slot.node.bus==&"TerraForestWeapons" and is_equal_approx(slot.node.volume_db,expected),"live Redwood and Quarry voice and trim")
			check(reports==1,"one KORVEN report on first round")
			for bus in ["Weapons","Effects"]:
				var index:=AudioServer.get_bus_index("TerraForest"+bus)
				var send:=&"TerraForestEffects" if bus=="Weapons" else &"Master"
				check(index>=0 and AudioServer.get_bus_send(index)==send and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(index)),stage.bus_volume(bus)),"live gain and route for "+bus)
	await super.capture(label)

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
