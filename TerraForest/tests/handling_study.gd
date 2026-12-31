# SPDX-License-Identifier: 0BSD
# Original first-person action study and diagnostic frames CC0-1.0.
extends RefCounted

const DT := 1./60.
const TICKS := 360
var frames:Array[PackedByteArray]
var sheet:Image
var stage:SubViewport
var suite:SceneTree
var before := false
var film := false
var contact_demo := false
var pcm := PackedByteArray()
var review := false
var receipt:String

func run(owner:SceneTree,yard:Node,cost:RefCounted) -> void:
	suite = owner
	stage = owner.stage
	receipt = owner.receipt
	before = "--civilian-handling-before" in owner.args
	film = "--civilian-handling-film" in owner.args
	contact_demo = "--civilian-handling-contact" in owner.args
	if contact_demo:
		pcm.resize(288000)
		film = true
	review = "--civilian-handling-sheet" in owner.args
	Engine.max_physics_steps_per_frame = 1
	yard.view.current = true
	if "--civilian-melee-before" in owner.args or "--civilian-melee" in owner.args or "--civilian-melee-sheet" in owner.args:
		before = "--civilian-melee-before" in owner.args
		review = "--civilian-melee-sheet" in owner.args
		suite.check(world_limits(yard,cost),"world combat fixture completed")
		if suite.failures:return
		await all_melee(yard,cost)
		if not before and not review and not suite.failures:
			await suite.physics_frame
			yard._select_sample(0)
			yard.command(KEY_F1)
			await reach_limits(yard,cost,false)
		return
	if "--civilian-reach-before" in owner.args or "--civilian-reach" in owner.args:
		await reach_limits(yard,cost,"--civilian-reach-before" in owner.args)
		return
	if "--civilian-handling-hands" in owner.args:
		await hand_review(yard)
		return
	if review: sheet = Image.create_empty(1600,1296,false,Image.FORMAT_RGB8)
	for style in 3:
		if contact_demo and style!=1:continue
		if style and not contact_demo:
			yard.command(KEY_F1)
			await owner.physics_frame
			yard.command(KEY_F1)
		await owner.practice(yard,1)
		yard._select_sample(0)
		yard.character.hands = true
		yard.character.look_yaw = PI
		yard.character.look_pitch = -.13 if contact_demo else -.19
		yard.player.reset_at(Vector3(-2.6,.004,12.71),PI)
		yard.character.reset_pose()
		var foe = yard.infected
		foe.rotation.y = 0.
		foe.recovery = 2.85
		if not before:
			var memory := OS.get_static_memory_usage()
			var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
			var begin := Time.get_ticks_usec()
			for n in style+1: yard.command(KEY_F4)
			print("HANDS guard changes=",style+1," bind_us=",Time.get_ticks_usec()-begin," retained=",OS.get_static_memory_usage()-memory," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects)
		await owner.practice(yard,33)
		owner.check(yard._can_punch() and not yard.character.third and foe.gait.upright_build,"empty hands in the live upright lab")
		if not yard._can_punch():return
		await take(yard,cost,style)
	if review: save_sheet("handling.jpg")
	if film and not owner.failures: owner.encode(frames,true,pcm)
	if not before and not review and not film:
		await range_check(yard,cost)
		await interactions(yard)

# Run the real world target resolver and zombie world picker with a known
# skin plane and optional nearer surface, without creating or saving a world.
class StrikePlane extends CharacterBody3D:
	const PARTS := {"torso":{"health":100},"head":{"health":100}}
	var health := 100.
	var limb_health := {"head":100.}
	var missing := {"head":false}
	var alive := true
	var response := ""
	func receive_hit(_part:String,amount:float,_point:Vector3,_force:Vector3,_cut:bool,kind:String,_react:bool,_motion:bool) -> void:
		health -= amount
		response = kind
	var physical_bones := {}
	var anatomy
	var depth := 0.
	var probes := 0
	func pick(start:Vector3,stop:Vector3) -> Dictionary:
		probes += 1
		if depth>start.distance_to(stop):return {}
		return {"position":start+Vector3.FORWARD*depth,"normal":Vector3.BACK,"part":"head"}

class TestWear extends RefCounted:
	var uses := 0
	var reactions := 0
	func snapshot() -> Dictionary:return {"revision":1}
	func wear_tool(_slot:int,_amount:int,_revision:int) -> void:uses += 1
	func provoke(_id:int,_point:Vector3) -> void:reactions += 1

class TestHud extends Node:
	var inventory:RefCounted
	var progression:RefCounted
	var reward_inbox:RefCounted
	var survival:RefCounted
	var active_slot := 0

class SceneQuery extends Node3D:
	var zombies
	var world_attack
	var structures := {"_models":{}}
	var world_vehicle
	func hit_identity(_body:Variant,_rid:RID) -> int:return 0
	var ground_enabled := false
	var terrain := {"backend":{"region_terrain":false}}
	var wall := INF
	var rays := 0
	var equipped_tool := 0
	var player:CharacterBody3D
	var player_hud := TestHud.new()
	var camera:Node3D
	func raycast_scene(start:Vector3,end:Vector3,_mask:int,_exclude:Array) -> Dictionary:
		rays += 1
		if wall>start.distance_to(end):return {}
		return {"position":start+Vector3.FORWARD*wall,"normal":Vector3.BACK}
	func _terrain_pick(_a:Vector3,_b:Vector3) -> Dictionary:
		return {}

func world_limits(yard:Node,cost:RefCounted) -> bool:
	var game := SceneQuery.new()
	game.world_vehicle = game
	game.structures.blocks = game
	game.zombies = load("res://addons/characters/runtime/zombie_world.gd").new()
	game.zombies.world_geometry = game
	game.player = yard.player
	game.camera = Node3D.new()
	yard.add_child(game)
	game.add_child(game.player_hud)
	game.add_child(game.camera)
	var skin := StrikePlane.new()
	game.add_child(skin)
	skin.anatomy = skin
	game.zombies.residents.append(skin)
	var attack = load("res://addons/player_runtime/world_attack.gd").new()
	attack.game = game
	game.world_attack = attack
	var menu = load("res://addons/player_runtime/session_menu.gd").new()
	menu.game = game
	var page := VBoxContainer.new()
	var toggle:CheckButton = menu.add_melee_option(page)
	suite.check(not toggle.button_pressed and not attack.extended_melee,"normal work distances on entry")
	toggle.button_pressed = not before
	suite.check(attack.extended_melee==(not before),"player reach setting")
	var actor = load("res://addons/player_runtime/world_action_context.gd").new()
	actor.body = game.player
	var errors := 0
	var hits := 0
	var ticks := 0
	cost.start_cost()
	for repeat in 64:
		cost.begin_tick()
		for item in 7:
			game.equipped_tool = item
			actor.item = item
			var base := 1.65 if item==0 else 3.5
			for test in 7:
				# Old edge, added distance, too far, obstructed, out-of-range
				# work, near work, and cover within the new combat margin.
				skin.depth = base+float([-.01,.23,.25,.12,2.,2.,.20][test])
				game.wall = base+float([2.,2.,2.,-.10,.10,-.01,.07][test])
				var choice:Dictionary = attack.target(actor if repeat%2 else null)
				if game.rays!=2*(ticks+1) or skin.probes!=ticks+1:
					suite.check(false,"world target returned no dictionary")
					errors += 1
					break
				var kind:String = choice.get("kind","")
				var want := "terrain" if test in [3,5] else ("zombie" if test==0 or (test==1 and not before) else "")
				if kind!=want:
					if not errors:print("MELEE unexpected item=",item," test=",test," got=",kind," expected=",want)
					errors += 1
				if kind=="zombie":hits += 1
				ticks += 1
			if errors:break
		cost.end_tick()
		if errors:break
	print("MELEE world requests=",ticks," hits=",hits," rays=",game.rays," skin=",skin.probes," errors=",errors,
		" cycles=",cost.cycles," cpu_us=",cost.cpu_us," elapsed_us=",cost.elapsed," net=",OS.get_static_memory_usage()-cost.mem,
		" objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-cost.objects," peak=",OS.get_static_memory_peak_usage())
	suite.check(errors==0 and game.rays==ticks*2 and skin.probes==ticks,"world reach and occlusion")
	# Follow the resolved target into the world's real damage and feedback
	# adapters. The test target and wear counter have no persistent state.
	var tally := TestWear.new()
	game.zombies.awareness = tally
	game.zombies.target = game.player
	game.zombies.enabled = true
	actor.inventory = tally
	actor.active_slot = 0
	game.wall = INF
	var particles = load("res://addons/impact_effects/impact_effects.gd").new()
	for item in 7:
		actor.item = item
		skin.depth = (1.65 if item==0 else 3.5)+(.23 if not before else -.01)
		skin.health = 100.
		var target:Dictionary = attack.target(actor)
		if target.get("kind")!="zombie":
			suite.check(false,"missing combat contact")
			break
		suite.check(attack.apply_target(target,actor) and skin.health==100.-attack.TOOLS[item].other,"one damage event")
		suite.check(tally.uses==item and tally.reactions==item+1 and actor.feedback.remaining==int(skin.health),"wear, provocation and damage readout")
		suite.check(skin.response==attack.ZOMBIE_IMPACTS[item] and particles.material_for(target)=="flesh" and target.has("normal"),"impact and particle routing")
	particles.free()
	print("MELEE world impacts=",tally.reactions," tool_wear=",tally.uses)
	actor.item = 3
	skin.depth = 3.62
	game.wall = INF
	actor.repairing = true
	suite.check(attack.target(actor).is_empty(),"repair cannot reach a distant zombie")
	game.wall = 3.6
	suite.check(attack.target(actor).is_empty(),"repair cannot reach a distant surface")
	game.wall = 3.49
	suite.check(attack.target(actor).get("kind")=="terrain","repair probe keeps old work range")
	game.equipped_tool = 3
	game.wall = INF
	attack.pending = {"repairing":true}
	suite.check(attack.target().is_empty(),"local repair ignores distant zombie")
	attack.pending.clear()
	toggle.button_pressed = false
	suite.check(attack.target().is_empty(),"live switch restores shorter reach")
	page.free()
	menu.free()
	game.zombies.free()
	game.free()
	return true

func all_melee(yard:Node,cost:RefCounted) -> void:
	await suite.practice(yard,1)
	yard.command(KEY_F4)
	var trial = yard.handling
	var foe = yard.infected
	foe.shared_melee = not before
	var pattern := ""
	var ticks := 0
	var contacts := 0
	if review:sheet = Image.create_empty(1080,480,false,Image.FORMAT_RGB8)
	# Original, all F4 punches and palm shoves, then the six toolbelt
	# attacks. Include both routes for the hatchet.
	var cases := [Vector2i(0,0),Vector2i(1,0),Vector2i(2,0),Vector2i(3,0),
			Vector2i(1,-1),Vector2i(2,-1),Vector2i(3,-1),Vector2i(2,1),
			Vector2i(2,2),Vector2i(2,3),Vector2i(2,4),Vector2i(2,5),Vector2i(2,6),Vector2i(0,2)]
	var tiles := [2,7,8,9,11,12]
	for which in cases.size():
		var profile:int = cases[which].x
		var item:int = cases[which].y
		var special := profile==2 and item==2
		var shove := item<0
		var mark := 27 if special else (int(yard.Motion.SWING[item].x)+2 if item>0 else 25)
		yard._select_sample(maxi(0,item))
		trial.select(yard,profile)
		await suite.practice(yard,12)
		if which==0:cost.start_cost()
		for test in 3:
			yard._motion.cancel(yard.character)
			yard._punch.cancel(yard.body)
			foe.restart()
			foe.rotation.y = 0.
			foe.recovery = 5.
			trial.select(yard,profile)
			var at := (1.57 if item>0 else 1.16)+float([-.01,.23,.25][test])
			var bone:int = foe.gait.joints.Chest if shove else foe.gait.joints.Head
			var node:Transform3D = foe.actor.global_transform*foe.actor.get_bone_global_pose(bone)
			var target := node*Vector3(0.,.065,-.045) if shove else node.origin
			var dy:float = target.y-yard.eye_actual-.004
			yard.player.reset_at(Vector3(target.x,.004,target.z-sqrt(at*at-dy*dy)),PI)
			yard.character.look_yaw = PI
			yard.character.look_pitch = asin(dy/at)
			if shove:yard.request_shove()
			elif item:yard.request_tool_strike()
			else:yard.request_straight()
			suite.check(trial.busy() or yard._punch.active or yard._motion.active,"action started %d/%d"%[profile,item])
			var landed := -1
			for i in mark+23:
				await suite.physics_frame
				cost.begin_tick()
				if i<mark:
					trial.tick(yard,DT)
					foe.player_action(yard,DT)
				else:yard._physics_process(DT)
				yard.character.present(1.,DT)
				yard.animate_hands(DT)
				cost.end_tick()
				ticks += 1
				if landed<0 and foe.impact.count:landed = i
				if i%2==1:
					await RenderingServer.frame_post_draw
					cost.sample_draw()
					if review and test==1 and which in tiles and landed>=0 and i-landed in [5,6]:
						var tile := tiles.find(which)
						var shot := stage.get_texture().get_image()
						shot.resize(360,240,Image.INTERPOLATE_LANCZOS)
						sheet.blit_rect(shot,Rect2i(0,0,360,240),Vector2i(tile%3*360,tile/3*240))
			var long := not before or (profile==2 and item<=0) or special
			var success := test==0 or (long and test==1)
			var damage := 0 if shove else (42 if item else 12)
			if not before:
				var bursts:int = trial.hatchet.contact.bursts if special else trial.splash.bursts
				var fx = trial._feedback
				var cues:int = fx.tool_counts.y if special else fx.counts[1 if shove else 0]
				suite.check(bursts==int(success and not shove) and cues==int(success),"spray and impact sounds %d/%d/%d"%[profile,item,test])
				if item>0 and not special:suite.check(yard._motion.resisted==success,"resistance on contact only")
			suite.check(foe.impact.count==int(success) and foe.hp==100-(damage if success else 0),
				"style %d item %d at %.2f got HP %d hits %d"%[profile,item,at,foe.hp,foe.impact.count])
			pattern += "X" if foe.impact.count else "-"
			contacts += foe.impact.count
		pattern += " "
	cost.log_cost("MELEE cost")
	print("MELEE pattern=",pattern," hits=",contacts," ticks=",ticks)
	if review:
		var data := sheet.save_jpg_to_buffer(.88)
		suite.check(data.size()>0 and data.size()<=192*1024,"impact review size")
		if data.size()<=192*1024:
			var out := FileAccess.open(receipt.path_join("melee.jpg"),FileAccess.WRITE)
			suite.check(out!=null and out.store_buffer(data),"save impact review")
	yard.command(KEY_F1)

# Keep the target stationary through the contact tick. A normal approaching
# opponent can move inside the shorter range during the windup. Run the
# full encounter after contact to measure flinch, pushback and blood.
func reach_limits(yard:Node,cost:RefCounted,prior:bool) -> void:
	await suite.practice(yard,1)
	yard.command(KEY_F4)
	yard.command(KEY_F4)
	var trial = yard.handling
	var foe = yard.infected
	if prior:foe.player_reach_bonus = 0.
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6,2.,.06)
	shape.shape = box
	wall.add_child(shape)
	yard.add_child(wall)
	wall.position = Vector3(-2.6,1.3,12.95)
	wall.collision_layer = 0
	var probes := 0
	var guards := 0
	var hits := 0
	var ticks := 0
	var pattern := ""
	var actions := ["punch","shove","hatchet"]
	for action in 3:
		yard._select_sample(2 if action==2 else 0)
		await suite.practice(yard,34)
		if action==0:cost.start_cost()
		var old := 1.57 if action==2 else 1.16
		var mark := [14,19,27][action] as int
		for test in 6:
			foe.restart()
			foe.rotation.y = 0.
			foe.recovery = 5.
			trial.select(yard,2)
			var at := old+float([-.01,.01,.23,.25,.12,.12][test])
			var bone:int = foe.gait.joints.Chest if action==1 else foe.gait.joints.Head
			var node:Transform3D = foe.actor.global_transform*foe.actor.get_bone_global_pose(bone)
			var target := node*Vector3(0.,.065,-.045) if action==1 else node.origin
			var dy:float = target.y-yard.eye_actual-.004
			var start := Vector3(target.x,.004,target.z-sqrt(at*at-dy*dy))
			var yaw := PI+(.94 if test==4 else 0.)
			yard.player.reset_at(start,yaw)
			yard.character.look_yaw = yaw
			yard.character.look_pitch = asin(dy/at)
			wall.collision_layer = 1 if test==5 else 0
			await suite.physics_frame
			match action:
				0:yard.request_straight()
				1:yard.request_shove()
				2:yard.request_tool_strike()
			suite.check(trial.busy(),"ready for "+actions[action])
			for i in 48:
				await suite.physics_frame
				cost.begin_tick()
				if i<mark:
					trial.tick(yard,DT)
					foe.player_action(yard,DT)
				else:yard._physics_process(DT)
				yard.character.present(1.,DT)
				yard.animate_hands(DT)
				cost.end_tick()
				if i%2==1:
					await RenderingServer.frame_post_draw
					cost.sample_draw()
			var success:bool = test==0 or (not prior and test in [1,2])
			var actual:int = trial.hits+trial.shoves if action!=2 else trial.hatchet.hits
			var damage:int = [12,0,42][action] if success else 0
			suite.check(actual==int(success) and foe.hp==100-damage,"%s at %.2f case %d got %d HP" % [actions[action],at,test,foe.hp])
			suite.check(foe.player_hp==100 and foe.impact.count==actual,"one contact per success")
			if action==2:suite.check(trial.hatchet.contact.bursts==actual,"spray only on damage")
			elif action==1:suite.check((foe.position.z>foe.START.z+.01)==success,"shove displacement")
			probes += foe.probes
			guards += foe.guards
			hits += actual
			pattern += "X" if actual else "-"
			ticks += 48
		wall.collision_layer = 0
		pattern += " "
	cost.log_cost("REACH cost")
	print("REACH order=punch,shove,hatchet pattern=",pattern," hits=",hits," ticks=",ticks," probes=",probes," guards=",guards)
	wall.queue_free()
	yard._select_sample(0)
	await suite.practice(yard,34)
	await range_check(yard,cost,prior)
	yard.command(KEY_F1)

# No tracked aim. Test the F1 view, the normal approach and point blank.
func range_check(yard:Node,cost:RefCounted,prior:=false) -> void:
	var foe = yard.infected
	var trial = yard.handling
	for profile in [1,2,3]:
		trial.select(yard,profile)
		var idle := 0.
		var result := ""
		var movement := 0.
		var approach := 0.
		cost.start_cost()
		for test in [Vector3(.68,-.13,0),Vector3(.93,-.13,0),Vector3(1.03,-.13,0),
				Vector3(.68,-.40,0),Vector3(.93,-.36,0),Vector3(1.03,-.36,0),
				Vector3(.93,-.13,.91),Vector3(1.67,-.13,0),
				Vector3(1.30,-.13,0),Vector3(1.50,-.13,0),Vector3(1.95,-.13,0)]:
			yard.command(KEY_T)
			await suite.practice(yard,1)
			yard.player.reset_at(Vector3(-2.6,.004,13.6-test.x),PI)
			yard.character.look_yaw = PI+test.z
			yard.character.look_pitch = test.y
			yard.character.reset_pose()
			foe.rotation.y = 0.
			foe.recovery = 5.
			await suite.practice(yard,17)
			yard.character.present(1.,DT)
			var l:Vector3 = yard.body.parts.HandL.position
			var r:Vector3 = yard.body.parts.HandR.position
			yard.animate_hands(DT)
			idle = maxf(idle,maxf(l.distance_to(yard.body.parts.HandL.position),r.distance_to(yard.body.parts.HandR.position)))
			yard.request_straight()
			for i in 30:
				await suite.physics_frame
				if is_equal_approx(test.x,1.67) and not trial._judged:
					# Last distance before the physics step that judges this punch.
					var head:Vector3 = foe.actor.global_transform*foe.actor.get_bone_global_pose(foe.gait.joints.Head).origin
					var eye:Vector3 = yard.player.global_position+Vector3.UP*yard.eye_actual
					var aim:Vector3 = -(yard.player.global_basis*Basis(Vector3.RIGHT,yard.character.look_pitch)).z
					approach = (head-eye).dot(aim)
				cost.begin_tick()
				yard._physics_process(DT)
				yard.character.present(1.,DT)
				yard.animate_hands(DT)
				cost.end_tick()
				movement = maxf(movement,absf(yard.view.v_offset))
				if i%2==1:
					await RenderingServer.frame_post_draw
					cost.sample_draw()
			result += ("H" if foe.hp==88 else "T") if foe.hp<100 else "-"
		cost.log_cost("RANGE %d"%profile)
		print("REACH ",profile," pattern=",result," rest_error_m=",idle," peak_vertical_m=",movement," head_at_167=",approach)
		# Initial body spacing differs from the distance to the leaning head.
		# C winds up for 335 ms, letting the opponent close more distance.
		var expected := "HHHTTT--H--" if prior else ("HHHTTT-HHH-" if profile==3 else "HHHTTT--HH-")
		suite.check((approach<=foe.HAND_REACH+foe.player_reach_bonus)==(result[7]=="H"),"check actual head range at impact")
		suite.check(result==expected and idle<.0001,"restored guard, aimed punches at normal distances, no grace on misses")

func save_sheet(name:String) -> void:
	var data := sheet.save_jpg_to_buffer(.89)
	suite.check(data.size()>0 and data.size()<=512*1024,"hand review image size")
	if data.size()<=512*1024:
		var out := FileAccess.open(receipt.path_join(name),FileAccess.WRITE)
		suite.check(out!=null and out.store_buffer(data),"save hand comparison")

# Same orthographic scale on both sides. Each pair is left, then right.
func hand_review(yard:Node,hatchet:=false,pick:=false) -> void:
	if not hatchet:
		yard._select_sample(0)
		await suite.practice(yard,40)
		yard.command(KEY_F4)
		await suite.practice(yard,15)
	var trial = yard.handling
	if pick:suite.check(yard.pick.mounted and yard.body.gripping,"two-handed tool")
	elif hatchet:suite.check(trial.carrying and yard.body.gripping,"fitted tool")
	else:suite.check(trial._using and trial._fist!=null,"raised fitted pair")
	if suite.failures:return
	var studio := SubViewport.new()
	studio.size = Vector2i(320,256)
	studio.world_3d = World3D.new()
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	suite.root.add_child(studio)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("29313c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .42
	studio.world_3d.environment = env
	var camera := Camera3D.new()
	studio.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = .26
	var key := DirectionalLight3D.new()
	camera.add_child(key)
	key.rotation_degrees = Vector3(-38.,-36.,0.)
	key.light_energy = 1.65
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color("e6c6a9")
	var hands:Array[MeshInstance3D] = []
	for i in 2:
		var hand := MeshInstance3D.new()
		studio.add_child(hand)
		hand.material_override = clay
		hands.append(hand)
	sheet = Image.create_empty(1600,1024 if hatchet else 768,false,Image.FORMAT_RGB8)
	var views := [Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT,Vector3.UP]
	var empty = yard.body.empty_pose
	var poses := [[yard.body.open_left_hand(),yard.body.open_right_hand()],[empty.left,empty.right]]
	if pick:poses[1][0] = yard.pick._open
	if hatchet:
		poses.append([yard.body.parts.HandL.mesh,yard.body.parts.HandR.mesh])
		poses.append(poses[2])
	else:poses.append([trial._rest.left,trial._fist])
	for row in poses.size():
		var sources:Array = poses[row]
		for i in 2:
			hands[i].mesh = sources[i]
			if row>=2 and (i or pick):
				if pick and hands[i].get_blend_shape_count():
					var actual:MeshInstance3D = yard.body.parts.HandR if i else yard.body.parts.HandL
					hands[i].set_blend_shape_value(0,actual.get_blend_shape_value(0))
				if not hatchet:hands[i].set_blend_shape_value(0,1.)
				elif row==3:
					if not pick:hands[0].hide()
					var tool := MeshInstance3D.new()
					hands[i].add_child(tool)
					tool.mesh = yard.character.held_visual.mesh
					tool.transform = yard.character.held_visual.transform
					if not i:tool.transform = yard.body.parts.HandL.global_transform.affine_inverse()*yard.character.held_visual.global_transform
		for col in 5:
			var direction:Vector3 = views[col]
			var up := Vector3.FORWARD if col==4 else Vector3.UP
			camera.look_at_from_position(direction,Vector3.ZERO,up)
			for i in 2:
				var hand := hands[i]
				hand.rotation.y = PI if col in [2,3] and i else 0.
				var separation := 0. if row==3 and not pick else .156
				hand.position = camera.basis.x*(i-.5)*separation-hand.basis*Vector3(0.,.079,-.012)
			if pick and row==3:
				# Isolate each grip to keep the opposite blade out of its half.
				for i in 2:
					hands[i].show()
					hands[1-i].hide()
					await RenderingServer.frame_post_draw
					var half := studio.get_texture().get_image()
					half.convert(Image.FORMAT_RGB8)
					sheet.blit_rect(half,Rect2i(i*160,0,160,256),Vector2i(col*320+i*160,row*256))
				continue
			await RenderingServer.frame_post_draw
			var pic := studio.get_texture().get_image()
			pic.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(pic,Rect2i(0,0,320,256),Vector2i(col*320,row*256))
	studio.queue_free()
	if not pick:save_sheet("grip.jpg" if hatchet else "hands.jpg")

func take(yard:Node,cost:RefCounted,style:int) -> void:
	var foe = yard.infected
	var start:Vector3 = foe.position
	var far := 0.
	var old_hp:int = foe.hp
	var strikes := 0
	var lost := 0
	var previous := Engine.get_physics_frames()
	var peak := 0
	var previous_hand := Vector3.ZERO
	var path := 0.
	var p:int = [55,59,65][style]
	var s:int = [157,163,169][style]
	var snap := [29,p-4,p,p+6,p+13,s-7,s,s+8,s+23,p+197]
	var index := 0
	var interrupted := false
	var safe := false
	var flinched := false
	var cues := Vector3i.ZERO
	cost.start_cost()
	for i in TICKS:
		await suite.physics_frame
		lost += maxi(0,Engine.get_physics_frames()-previous-1)
		previous = Engine.get_physics_frames()
		var us := Time.get_ticks_usec()
		cost.begin_tick()
		if not before and not contact_demo:
			# One recorded aim path for all three timings, no target lock.
			var glance := smoothstep(13.,42.,i)*(1.-smoothstep(89.,136.,i))
			var follow := smoothstep(207.,244.,i)*(1.-smoothstep(277.,327.,i))
			yard.character.look_yaw = PI+.144*glance+.19*follow
			yard.character.look_pitch = -.19-.10*follow
		var incoming:bool = foe.attack>=0. and foe.attack<foe.pressure.windup
		if i==46 or i==243: yard.request_straight()
		if i==145 and not before: yard.request_shove()
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		yard.animate_hands(DT)
		if incoming and foe._retreat_time>0. and foe.attack<0.:interrupted = true
		if i==222:safe = foe.player_hp==100
		if not before and foe.player_hp<100 and yard.handling._flinch>.65:flinched = true
		cost.end_tick()
		peak = maxi(peak,Time.get_ticks_usec()-us)
		if contact_demo:
			var fx = yard.handling._feedback
			for kind in 3:
				if cues[kind]==fx.counts[kind]:continue
				cues[kind] += 1
				var wave:PackedByteArray = fx.sounds[kind].stream.data
				var pos := i*800 # 400 mono samples per 60 Hz tick.
				for sample in range(0,mini(wave.size(),pcm.size()-pos),2):
					pcm.encode_s16(pos+sample,clampi(pcm.decode_s16(pos+sample)+wave.decode_s16(sample),-32768,32767))
				print("CUE tick=",i," kind=",kind)
		if review:
			var h = yard.handling
			if h.active and h._judged and h.elapsed<h.marks.x+DT-.00001:
				print("MARK ",i," hit=",h.contact," wrist=",yard.view.transform.affine_inverse()*yard.body.parts.HandR.position," player=",foe.player_hp)
		var hand:Vector3 = yard.body.parts.HandR.position
		if i: path += hand.distance_to(previous_hand)
		previous_hand = hand
		far = maxf(far,start.distance_to(foe.position))
		if foe.hp!=old_hp:
			print("HANDS contact style=",style," tick=",i," hp=",foe.hp," bone=",foe.actor.get_bone_name(foe.impact.bone))
			old_hp = foe.hp
			strikes += 1
		if i%2==1:
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if film: frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.94))
			if review:
				for t in snap:
					if (int(t)|1)!=i:continue
					var cell := stage.get_texture().get_image()
					cell.resize(320,216,Image.INTERPOLATE_LANCZOS)
					cell.convert(Image.FORMAT_RGB8)
					sheet.blit_rect(cell,Rect2i(0,0,320,216),Vector2i((index%5)*320,(style*2+floori(index/5.))*216))
					index += 1
	cost.log_cost("HANDS style=%d" % style)
	print("HANDS path=",path," shift=",far," hits=",strikes," player=",foe.player_hp," hp=",foe.hp," guards=",foe.guards," rays=",foe.probes," routes=",foe.work," lost=",lost," high_us=",peak)
	suite.check(lost==0 and strikes==2,"two gestures delivered in the same fixed interval")
	if not before:
		var trial = yard.handling
		print("HANDS actions profile=",trial.style," punches=",trial.hits," shoves=",trial.shoves," misses=",trial.misses)
		suite.check(trial.style==style+1 and trial.hits==2 and trial.shoves==1 and trial.misses==0,"punch, interrupt with shove, punch on return")
		suite.check(absf(far-trial.BACKSTEP[style])<.025 and interrupted and safe,"step back and interrupt windup before swipe")
		# The slow cross meets the raised arm on the return.
		var blocked:bool = foe.actor.get_bone_name(foe.impact.bone)==&"UpperArm_R"
		suite.check(foe.player_hp==78 and foe.hp==(83 if style==2 else 76) and blocked==(style==2) and flinched,"contact region and counterattack")
		suite.check(trial._feedback.counts==Vector3i(2,1,1),"two punches, one push and one incoming impact cue")

func interactions(yard:Node) -> void:
	var foe = yard.infected
	yard.command(KEY_T)
	await suite.practice(yard,40)
	yard.request_straight()
	yard.command(KEY_F4)
	suite.check(yard.handling.style==3,"switch blocked during commitment")
	await suite.practice(yard,60)
	yard.request_shove()
	await suite.practice(yard,70)
	suite.check(foe.hp==100 and yard.handling.misses==2,"out of range gestures miss")
	suite.check(yard.handling._feedback.counts==Vector3i.ZERO,"no false miss feedback")
	yard.command(KEY_F4)
	suite.check(yard.handling.style==0 and not yard.handling._using,"return to original guard")
	yard.command(KEY_F4)
	yard.request_shove()
	yard.command(KEY_T)
	await suite.practice(yard,1)
	suite.check(not yard.handling.active and foe.hp==100 and foe._retreat_time==0.,"restart during windup")
	yard.request_straight()
	await suite.practice(yard,5)
	yard.command(KEY_V)
	await suite.practice(yard,2)
	suite.check(not yard.handling._using and not yard.handling.active and is_zero_approx(yard.view.v_offset) and is_zero_approx(yard.view.h_offset),"restore camera on third person switch")
	yard.command(KEY_V)
	await suite.practice(yard,34)
	suite.check(yard.handling._using,"return to first person")
	yard._select_sample(1)
	await suite.practice(yard,2)
	suite.check(not yard.handling._using and yard.character.held_item!=0,"tool takes over")
	yard.command(KEY_F1)
	suite.check(not yard.infected and not yard.handling,"leave handling study")
