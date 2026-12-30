# SPDX-License-Identifier: 0BSD
# Use the same read-only slot, input, camera and isolated foreground pass as VORAN.
extends "play_pistol.gd"

# Test the barrel itself in eye space. Projectiles already follow the
# camera, even if a presentation error points the model somewhere else.
func check_rest(actor:Node,label:String)->void:
	var pose:Transform3D=actor.transform*actor.model.transform*actor.assembly.transform
	var muzzle:Vector3=pose*Vector3(actor.model.get_meta("muzzle"))
	var forward:Vector3=-pose.basis.z
	var hit:=muzzle+forward*((-12.-muzzle.z)/forward.z)
	print("WEAPON ",label," muzzle=",muzzle," bore_at_12m=",hit)
	check(muzzle.x>0. and muzzle.y<0. and forward.z<0. and Vector2(hit.x,hit.y).length()<.008,
			label+" barrel converges on crosshair within idle sway")

func exercise()->void:
	if not check(select_survivor(),"Survivor player selected"):return
	var combat:Node=game.combat
	var hud:Node=game.player_hud
	var bag:RefCounted=hud.inventory
	if not check(bag.grant(223,80,bag.get_revision()).ok and equip(8),"Ranger and matching cartridges"):return
	game.player_view._physics_process(DT)
	game.player_view.update(DT)
	var addon:RefCounted=combat.weapon_addon
	if mode=="baseline":
		if combat.mounted_weapon():addon.set_enabled(false)
		check(not combat.can_use() and not combat.reload(),"Survivor rifle gate reproduced")
		await compare_weapon(8,true)
		return
	combat._physics_process(DT)
	if not check(combat.mounted_weapon() and combat.can_use(),"KORVEN ready"):return
	if not check(addon.enabled and addon.toggle.button_pressed,"enabled by default"):return
	if mode in ["gates","cost"]:
		await compare_weapon(8)
		return
	var actor:Node=addon.view
	actor.set_process(false)
	var state:RefCounted=combat.state
	var parts:RefCounted=game.first_person_view.parts
	var eye:Camera3D=game.character_driver.view
	var old_fov:=eye.fov
	while state.get_rounds(8)>0:state.take_round(8)
	state.load_rounds(30,8)
	var reserve:int=combat.rounds_in_bag(8)
	var pistol_reserve:int=combat.rounds_in_bag(9)
	actor._process(.5)
	combat._physics_process(DT)
	await RenderingServer.frame_post_draw
	check(actor.current==8 and parts._replacement==actor and parts._masked.size()>=6,"one KORVEN pair")
	check(hud.equipped_weapon_id==8 and "KORVEN" in hud.action_hint.text and "inspect" not in hud.action_hint.text,"rifle belt")
	check(game._lake_notice==addon.hint(),"KORVEN equip notice")
	for mesh in parts._masked:check(mesh.layers==0,"original hidden")
	check_rest(actor,"idle")
	await capture("idle")
	var tally:int=combat.shots
	button(MOUSE_BUTTON_RIGHT,true)
	combat._physics_process(DT)
	actor._process(.36)
	check(actor.rifle_aiming and eye.fov==old_fov,"aim held without camera override")
	for point:Vector3 in actor.model.get_meta("sights"):
		var sight:=eye.to_local(actor.assembly.to_global(point))
		check(sight.z<0. and Vector2(sight.x,sight.y).length()<.0001,"centred iron sight "+str(sight))
	await capture("aim")
	var slide:Node3D=actor.assembly.find_child("Slide",true,false)
	var closed:=slide.position
	combat.shot_random.seed=1845
	button(MOUSE_BUTTON_LEFT,true)
	for tick in 31:
		combat._physics_process(DT)
		actor._process(DT)
		if tick==1:
			check(slide.position.distance_to(closed)>.03,"bolt moves on shot")
			await capture("fire")
		actor.flash.advance(DT)
		if tick==2:check(not combat.fire(),"cadence gate")
		if tick==0 and not combat.projectiles.is_empty():
			var bullet:Dictionary=combat.projectiles.back()
			check(bullet.weapon==8 and bullet.velocity.normalized().dot(-eye.global_basis.z)>cos(deg_to_rad(.26)),"aimed spread around visible eye")
	button(MOUSE_BUTTON_LEFT,false)
	button(MOUSE_BUTTON_RIGHT,false)
	check(combat.shots-tally==6 and state.get_rounds(8)==24 and actor.flash.bursts==6,"six automatic shots at ten per second")
	for tick in 55:
		combat._physics_process(DT)
		actor._process(DT)
	actor.flash.advance(55.*DT)
	check_rest(actor,"recovery")
	check(not actor.flash.lamp.visible,"muzzle light ends before reload")
	check(not actor.rifle_aiming and combat.shots-tally==6 and slide.position.is_equal_approx(closed),"release ends fire and recovers")
	key(KEY_R)
	check(actor.reloading and combat.reload_slot==hud.active_slot and not combat.fire(),"R starts reload and blocks shot")
	actor._process(1.85)
	var fresh:Node3D=actor.assembly.find_child("FreshMagazine",true,false)
	var old:Node3D=actor.assembly.find_child("Magazine",true,false)
	check(fresh.visible and not old.visible,"replacement magazine in hand")
	await capture("reload")
	check(equip(9) and addon.view!=null and addon.view.current==9 and hud.equipped_weapon_name=="VORAN","direct switch to VORAN")
	check(combat.reload_slot<0 and state.get_rounds(8)==24 and combat.rounds_in_bag(8)==reserve,"cancel keeps rifle ammunition")
	if not check(equip(8) and addon.view.current==8 and hud.equipped_weapon_name=="KORVEN","direct switch back"):return
	actor=addon.view
	actor.set_process(false)
	actor._process(.4)
	key(KEY_R)
	actor._process(3.95)
	check(state.get_rounds(8)==24 and not combat.reload(),"no early or repeated refill")
	actor._process(.06)
	check_rest(actor,"reloaded")
	check(state.get_rounds(8)==30 and combat.rounds_in_bag(8)==reserve-6 and combat.rounds_in_bag(9)==pistol_reserve and combat.reload_slot<0,"one matching refill")
	check(actor.assembly.find_child("Magazine",true,false).visible and not actor.assembly.find_child("FreshMagazine",true,false).visible,"magazine restored")
	while state.get_rounds(8)>1:state.take_round(8)
	combat.timer+=1.
	check(combat.fire(),"hip shot")
	combat.timer+=.12
	check(not combat.fire() and actor.reloading,"held empty starts reload without dry shot")
	actor._process(4.05)
	check(state.get_rounds(8)==30 and combat.rounds_in_bag(8)==reserve-36,"empty refill")
	combat.timer+=1.
	check(combat.fire(),"interrupt test shot")
	key(KEY_R)
	addon.settings_path=folder.path_join("selection.cfg")
	addon.toggle.button_pressed=false
	check(combat.reload_slot<0 and state.get_rounds(8)==29 and addon.view==null and parts._replacement==null,"disable cancels reload")
	check(not read_preference(combat,addon.settings_path),"saved opt-out survives reopen")
	addon.toggle.button_pressed=true
	check(read_preference(combat,addon.settings_path) and combat.mounted_weapon(),"saved enable")
	check(game.player_view.switch_view("original",false)==OK and addon.view==null,"original fallback")
	check(select_survivor(),"return to Survivor")
	game.player_view._physics_process(DT)
	game.player_view.update(DT)
	combat._physics_process(DT)
	if not check(combat.mounted_weapon(),"restore rifle"):return
	var c:Node3D=game.character_driver
	c.player.swimming=true
	addon.sync()
	check(addon.view==null,"swimming suspends rifle")
	c.player.swimming=false
	c.third=true
	addon.sync()
	check(addon.view==null,"third person suspends rifle")
	c.third=false
	addon.sync()
	if not check(combat.mounted_weapon(),"first person restores rifle"):return
	# Empty a whole magazine without pulsing the trigger. Keep the button
	# down through reload and verify that the next accepted shot is live.
	actor=addon.view
	actor.set_process(false)
	actor._process(.4)
	combat.timer+=1.
	var available:int=state.get_rounds(8)
	var before:int=combat.rounds_in_bag(8)
	tally=combat.shots
	button(MOUSE_BUTTON_LEFT,true)
	for tick in (available+1)*6:
		combat._physics_process(DT)
		actor._process(DT)
		actor.flash.advance(DT)
	check(actor.reloading and combat.shots-tally==available and state.get_rounds(8)==0,"held magazine runs dry once")
	for tick in 260:
		combat._physics_process(DT)
		actor._process(DT)
		if combat.shots-tally>available:break
	button(MOUSE_BUTTON_LEFT,false)
	check(combat.shots-tally==available+1 and state.get_rounds(8)==29 and combat.rounds_in_bag(8)==before-30,"held fire resumes on one full reload")
	actor.set_process(true)
	await live_actions(combat,addon)
	check_previous_body(combat,addon)
	check(equip(2) and addon.view==null and hud.equipped_weapon_name.is_empty(),"tool restores standard hands")
