# SPDX-License-Identifier: 0BSD
# Zombie A uses the world's resident lifecycle, navigation, damage and
# ragdoll services. Its geometry, skin, actions and reactions are Humanoid57.
extends "zombie.gd"

const REVISION:="infected_a"
const CIVILIAN:MeshLibrary=preload("assets/ZombieA.res")
const Rig=preload("zombie_a_rig.gd")
const Profile=Rig.Profile
const Driver=Rig.Driver
const Gait=Driver.Gait
const Pressure=Driver.Pressure
const Injury=Driver.Injury
const Impact=Driver.Impact
const ATTACKS=Rig.ATTACKS
static var _skin:Skin
var gait:Gait
var reaction:Impact
var injury:Injury
var pressure:Pressure
var travelled:=0.
var age:=0.
var held:bool:
	get:return pressure!=null and pressure.caught
var last_light:=-10.
var last_stagger:=-10.

func _init(saved_pose_admission:=false,saved_missing_mask:=0)->void:
	super(saved_pose_admission,saved_missing_mask)
	revision_id=REVISION
	model_path=CIVILIAN.resource_path

static func new_model()->Node3D:
	var actor:=Profile.new()
	actor.build_profile()
	if not Rig.aliases(actor):
		actor.free()
		return null
	var root:=Node3D.new()
	root.name="Model"
	root.add_child(actor)
	actor.name="Rig"
	actor.rotation.y=PI
	if _skin==null:_skin=actor.create_skin_from_rest_transforms()
	for part:String in PARTS:
		var mesh:=MeshInstance3D.new()
		mesh.name="Z_"+PARTS[part].mesh
		mesh.mesh=CIVILIAN.get_item_mesh(CIVILIAN.find_item_by_name(part))
		mesh.skin=_skin
		mesh.skeleton=NodePath("..")
		actor.add_child(mesh)
	var player:=AnimationPlayer.new()
	player.name="AnimationPlayer"
	player.add_animation_library("",CIVILIAN.get_meta("motion"))
	player.add_animation_library("sleepers",CIVILIAN.get_meta("sleepers"))
	root.add_child(player)
	return root

func _configuration_scene()->bool:
	model=new_model()
	geometry_source=null
	return model!=null

func _configuration_bake(_deadline:int)->bool:
	# The CPU packet is only needed if this part detaches.
	return true

func _load_behavior_contract()->void:
	behavior_contract=CIVILIAN.get_meta("contract").duplicate()
	# The portrait faces -Z in bind space. Do not query the R4 (+Z) lip box.
	behavior_contract.contact_regions={"mouth":{"bind_min_godot_m":[-.035,1.56,-.155],"bind_max_godot_m":[.035,1.627,-.063]}}
	animation_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	actions_enabled=true
	attack_specs=ATTACKS
	attack_damage=1.
	var drivers:=Driver.new(skeleton,417,false)
	gait=drivers.gait
	pressure=drivers.pressure
	reaction=drivers.impact
	injury=drivers.injury

func _tick_navigation(delta:float,goal:Vector3,stop_distance:float)->void:
	var speed:=walk_speed
	var boost:=chase_speed_multiplier
	var fast:=awareness_state in ["chase","investigate","search","reposition"]
	if not _crawling:
		walk_speed=pressure.approach(gait,injury,travelled,global_position.distance_to(goal),delta,fast,age-last_light,age-last_stagger)
		chase_speed_multiplier=1.
	super._tick_navigation(delta,goal,stop_distance)
	walk_speed=speed
	chase_speed_multiplier=boost

func _is_shared_standing_gait(clip:String)->bool:
	return super._is_shared_standing_gait(clip) or clip in ["Zombie_Limp_L","Zombie_Limp_R"]

func _standing_walk_clip()->String:
	if gait.bad_leg!=0.:return "Zombie_Limp_L" if gait.bad_leg<0. else "Zombie_Limp_R"
	if travelled<Gait.FIRST_CATCH:return "Zombie_Walk_Drag_Right"
	return super._standing_walk_clip()

func _physics_tick(delta:float)->void:
	var start:=position
	super._physics_tick(delta)
	if not initialized or not alive or sleeper_active():return
	age+=delta
	if state=="shamble":
		travelled+=Vector2(position.x-start.x,position.z-start.z).length()
	elif state!="crawl":pressure.stop()
	if injury.arms and not _crawling:injury.arms_pose(gait,age,state=="attack")
	if reaction.elapsed<.72:reaction.apply(gait,delta)

func _choose_attack()->String:
	var distance:=_target_distance()
	if _crawling:return "crawl_bite" if distance<=Injury.REACH else ""
	if distance>Pressure.SWIPE_RANGE:return ""
	var grab:=distance<=Pressure.CLUTCH_RANGE and _attack_is_eligible("both")
	if pressure.choose(distance,injury.arms,gait.resistant,grab)==Pressure.CLUTCH:return "both"
	for key:String in ["right","left","bite"]:
		if _attack_is_eligible(key) and distance<=float(attack_specs[key].reach):return key
	return ""

func request_attack(action:String="")->bool:
	if not super.request_attack(action):return false
	# Explicit previews use canonical time. AI attacks vary the lead-in only.
	if action.is_empty() and _active_action in ["right","left","both"]:
		animation_player.speed_scale=float(attack_specs[_active_action].windup)/pressure.windup
	return true

func _tick_attack(delta:float)->void:
	var key:=_active_action
	var step:=delta*animation_player.speed_scale
	if key=="both" and _action_time+step>=Pressure.CLUTCH_MARK and not _attack_sent:
		if _action_time<Pressure.CLUTCH_MARK:pressure.caught=true
		pressure.caught=held and is_instance_valid(target)
		if held:
			for id in [gait.joints.Hand_L,gait.joints.Hand_R]:
				var p:Vector3=skeleton.global_transform*skeleton.get_bone_global_pose(id).origin
				if not Pressure.within_reach(p,target.global_position,1.74,_target_distance(),Pressure.HAND_RADIUS):
					pressure.caught=false
	if animation_player.speed_scale!=1. and _action_time+step>=float(attack_specs[key].windup):
		animation_player.speed_scale=1.
	super._tick_attack(step)
	if _active_action.is_empty() and not key.is_empty():
		pressure.caught=false
		_action_cooldown=Injury.BITE_RECOVERY if key=="crawl_bite" else pressure.recovery_time(gait)

func _cancel_attack()->void:
	if pressure:pressure.caught=false
	if animation_player and _active_action in attack_specs:animation_player.speed_scale=1.
	super._cancel_attack()

func _find_attack_contact(action:String)->Dictionary:
	if action=="both" and not held:return {"valid":false,"reason":"escaped clutch"}
	return super._find_attack_contact(action)

func receive_hit(part:String,damage:float,world_point:=Vector3.ZERO,impulse:=Vector3.ZERO,force_sever:=false,impact:="melee",spring_reaction:=true,hit_animation:=true)->void:
	if not initialized or not PARTS.has(part) or missing.get(part,false):return
	if not alive or damage<=0. or not is_finite(damage) or not impulse.is_finite() or not world_point.is_finite():return
	var before:=health
	var heavy:=impact in ["heavy","cutting","firearm"]
	var right:=part.ends_with("_r")
	var arm:=part.begins_with("upper_arm") or part.begins_with("forearm") or part.begins_with("hand")
	var grounded:=_crawling or _crawl_transition
	var result:=Injury.IGNORE
	if right or part.ends_with("_l"):
		result=injury.limb_result(arm,right,heavy or force_sever,grounded)
	var interrupt:=held or grounded or result>=Injury.DISABLE
	var stagger:=injury.record_blow(age,part=="head",heavy,gait.upright_build,age-last_stagger,interrupt)
	super.receive_hit(part,damage,world_point,impulse,force_sever,impact,false,hit_animation and (stagger or interrupt))
	if not alive or health>=before:return
	if stagger:last_stagger=age
	else:last_light=age
	if held:_cancel_attack()
	if spring_reaction and not impulse.is_zero_approx():
		var bone:=skeleton.find_bone(PARTS[part].bone)
		var point:=world_point if world_point!=Vector3.ZERO else skeleton.global_transform*skeleton.get_bone_global_pose(bone).origin
		reaction.begin(self,bone,point,impulse)
	if result==Injury.BRUISE and missing[part]:
		result=injury.limb_result(arm,right,true,grounded)
	injury.apply_limb(result,gait,arm,right)
	if result==Injury.BUCKLE and not _crawling and not _crawl_transition:_start_crawl()
	if _active_action in attack_specs and not _attack_is_eligible(_active_action):_cancel_attack()

func injury_bits()->int:
	var legs:=3 if _crawling or _crawl_transition else (1 if gait.bad_leg<0. else (2 if gait.bad_leg>0. else 0))
	return injury.bruises|(injury.arms<<4)|(legs<<6)

func restore_injury_bits(bits:int)->void:
	injury.bruises=bits&15
	injury.arms=(bits>>4)&3
	if not _has_full_arm("l"):injury.arms|=1
	if not _has_full_arm("r"):injury.arms|=2
	var legs:=bits>>6
	gait.bad_leg=-1. if legs==1 else (1. if legs==2 else 0.)
	injury.leg_hits=2 if legs==3 else int(legs>0)
	if legs==3 and not _crawling:
		_crawl_transition=false
		_crawling=true
		_active_action=""
		_set_crawl_capsule(1.)
		_set_movement_mode("crawling")
		state="crawl_idle"
		_play_animation("Zombie_Crawl_Idle",true)
		animation_player.advance(0.)

func _has_standing_legs()->bool:
	return super._has_standing_legs() and injury.leg_hits<2

func _has_full_arm(side:String)->bool:
	return super._has_full_arm(side) and (injury.arms&(1 if side=="l" else 2))==0

func restore_population_vitals(bytes:PackedByteArray)->bool:
	if not super.restore_population_vitals(bytes):return false
	_refresh_injuries()
	return true

func _refresh_injuries()->void:
	injury.arms=0
	gait.bad_leg=0.
	for side:String in ["l","r"]:
		if not _has_full_arm(side) or _arm_condition(side)<.78:injury.arms|=1 if side=="l" else 2
		for prefix:String in ["thigh_","shin_","foot_"]:
			var key:=prefix+side
			if float(limb_health[key])<.8*float(PARTS[key].health):gait.bad_leg=-1. if side=="l" else 1.
	injury.leg_hits=2 if _crawling else int(gait.bad_leg!=0.)
