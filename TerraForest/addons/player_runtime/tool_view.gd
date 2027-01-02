# SPDX-License-Identifier: 0BSD
extends Node3D
# Gameplay listens to this one channel, including when a mounted character
# supplies its own visible action clock and the R11 rig is suspended.
signal equipped(item:int)
signal attack_contact(identity:int)
signal pick_rush(identity:int)
signal attack_finished(identity:int,cancelled:bool)
signal item_use_finished(identity:int,cancelled:bool)
var attack_allowed:Callable
var item_use_allowed:Callable
var attack_identity:=0
var contact_identity:=0
var tools: Dictionary={}
var motion: Tween
var current:=0
var presenter:RefCounted
var _water_ml:=-1
var _bucket_step:=0

func water_fraction()->float:
	if current!=401:return -1.
	return clampf(_water_ml/1000000. if _water_ml>=0 else _bucket_step*.1,0.,1.)

const ASSEMBLY_ATTACK={"clip":"tool_swing","contact":0.1,"duration":0.28}
# Survivor sends a presentation cue. Resolve it only against the item that
# the host found in the actor's slot. Camera, grip and target previews must
# never select a faster contact or recovery on the authority.
const SHARED_CUES:=["right_straight","tool_1","tool_2","tool_3","tool_4","tool_5","tool_6"]
static func authored_attack_profile(item:int,clip:String)->Dictionary:
	const Original=preload("res://addons/characters/runtime/human_view.gd")
	if item>=0 and item<SHARED_CUES.size() and clip==SHARED_CUES[item]:
		clip=ASSEMBLY_ATTACK.clip if item==4 else Original.authored_swing_clip(item)
	if item==4:return ASSEMBLY_ATTACK.duplicate() if clip==ASSEMBLY_ATTACK.clip else {}
	return Original.authored_swing_profile(item,clip)
func part(parent: Node3D,size: Vector3,at: Vector3,color: Color,angle: float=0.0) -> void:
	var mesh:=BoxMesh.new();mesh.size=size
	var material:=StandardMaterial3D.new();material.albedo_color=color;material.roughness=0.8
	var node:=MeshInstance3D.new();node.mesh=mesh;node.material_override=material;node.position=at;node.rotation.z=angle
	node.layers=1<<19;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(node)
var _original = preload("res://addons/characters/runtime/human_view.gd").new()
var _weapon:Node3D
# Session input and combat already read this interface. They must observe
# the same clock that renders the visible firearm, including holstering.
var human:
	get:
		if is_instance_valid(_weapon) and _weapon.current:return _weapon
		return _original

func bind_firearm(source:Node3D)->void:
	_weapon=source
	if source:
		# Combat and audio subscribe once when the world opens.
		source.handgun_event.connect(_original.handgun_event.emit)
		source.rifle_reload_finished.connect(_original.rifle_reload_finished.emit)

func _ready() -> void:
	add_child(human)
	human.swing_contact.connect(_contact)
	human.swing_finished.connect(_finished)
	human.item_use_finished.connect(item_use_finished.emit)
	for id in [0,1,2,3,4,5]:
		var root := Node3D.new();add_child(root);tools[id]=root;root.hide()
		root.position=Vector3(0.34,-0.32,-0.65);root.rotation=Vector3(-0.2,0.15,-0.28)
		if id in human.AUTHORED_TOOLS:continue
		part(root,Vector3(0.045,0.42,0.045),Vector3.ZERO,Color("62472f"))
		part(root,Vector3(0.12,0.045,0.06),Vector3(0,0.18,0),Color("939b9c"))
		for x in [-0.05,0.05]:part(root,Vector3(0.035,0.09,0.06),Vector3(x,0.23,0),Color("939b9c"))
func _contact(identity:int)->void:
	if identity<=0 or identity!=attack_identity or contact_identity==identity:return
	contact_identity=identity
	attack_contact.emit(identity)

func _finished(identity:int,cancelled:bool)->void:
	if identity<=0 or identity!=attack_identity:return
	attack_identity=0
	attack_finished.emit(identity,cancelled)

func bind_presenter(source:RefCounted,restore_tool:=true)->void:
	cancel_attack()
	if presenter:
		presenter.cancel()
		presenter.contact.disconnect(_contact)
		presenter.pick_rush.disconnect(pick_rush.emit)
		presenter.finished.disconnect(_finished)
		presenter.item_use_finished.disconnect(item_use_finished.emit)
		presenter.permitted=Callable()
	else:
		human.cancel_item_use()
		human.cancel_swing()
		if motion:motion.kill()
	presenter=source
	if presenter:
		presenter.contact.connect(_contact)
		presenter.pick_rush.connect(pick_rush.emit)
		presenter.finished.connect(_finished)
		presenter.item_use_finished.connect(item_use_finished.emit)
		presenter.permitted=_permitted
	elif restore_tool:equip(401+_bucket_step if current==401 else current,_water_ml)

func _permitted()->bool:
	if presenter and presenter.use_identity>0:return not item_use_allowed.is_valid() or item_use_allowed.call()
	return attack_identity==0 or not attack_allowed.is_valid() or attack_allowed.call()

func equip(id: int, water_ml:int=-1) -> void:
	cancel_attack()
	_water_ml=water_ml
	var item:=id
	if id>=401 and id<=411:
		_bucket_step=id-401
		id=401

	current=id
	if presenter:
		presenter.cancel()
		equipped.emit(item)
		return
	if motion!=null:motion.kill()
	human.equip(item,water_ml)
	for key in tools:
		tools[key].visible=key==id
		tools[key].rotation.x=-0.2
	equipped.emit(item)
func attack_profile()->Dictionary:
	if presenter:return presenter.profile(current)
	if current in human.AUTHORED_TOOLS:return human.swing_profile()
	if current==4:return ASSEMBLY_ATTACK.duplicate()
	return {}
func begin_attack(identity:int)->bool:
	if identity<=0 or attack_identity!=0 or (not presenter and not is_visible_in_tree()):return false
	attack_identity=identity
	contact_identity=0
	if not _swing(identity):attack_identity=0;return false
	return true
func cancel_attack()->void:
	if attack_identity==0:return
	var identity:=attack_identity;attack_identity=0
	contact_identity=0
	if presenter:
		presenter.cancel()
		attack_finished.emit(identity,true)
		return
	human.cancel_swing()
	if motion!=null:motion.kill()
	if tools.has(current):tools[current].rotation.x=-0.2
	attack_finished.emit(identity,true)
func swing() -> bool:return _swing(0)
func begin_item_use(identity:int)->bool:
	cancel_attack()
	return presenter.begin_use(identity,current) if presenter else human.begin_item_use(identity)
func cancel_item_use()->void:
	if presenter:
		if presenter.use_identity>0:presenter.cancel()
	else:human.cancel_item_use()
func reach_for(pickup:bool)->void:
	if presenter:presenter.reach_for(pickup)
func bucket_use(pouring:bool)->bool:
	return presenter.bucket_use(pouring) if presenter else human.bucket_use(pouring)
func contact_ready(identity:int)->bool:
	if identity<=0 or identity!=attack_identity or identity!=contact_identity:return false
	if presenter:return presenter.identity==identity and presenter.contacted
	return current not in human.AUTHORED_TOOLS or (human.swing_identity==identity and human.contact_sent and human.animation_player.current_animation_position+0.00001>=human.contact_seconds)
func _swing(identity:int) -> bool:
	if presenter:return presenter.strike(identity,current)
	if current==401:return identity==0 and human.bucket_use(human.bucket_fill<=0)
	if current in human.AUTHORED_TOOLS:
		return human.swing(identity)
	if motion!=null and motion.is_running():return false
	if not tools.has(current):return false
	var preview:Node3D=tools[current]
	motion=create_tween();motion.tween_property(preview,"rotation:x",-0.85,0.1)
	if identity>0:motion.tween_callback(func():
		if identity==attack_identity:contact_identity=identity;attack_contact.emit(identity))
	motion.tween_property(preview,"rotation:x",-0.2,0.18)
	if identity>0:motion.tween_callback(func():
		if identity==attack_identity:attack_identity=0;attack_finished.emit(identity,false))
	return true

func place() -> bool:
	cancel_attack()
	if presenter:return presenter.place()
	if not human.place():return false
	if motion!=null:motion.kill()
	for preview in tools.values():preview.hide()
	return true

func _process(_delta:float)->void:
	if _original.item_use_identity>0 and (not is_visible_in_tree() or (item_use_allowed.is_valid() and not item_use_allowed.call())):_original.cancel_item_use()
	if attack_identity>0 and (not is_visible_in_tree() or (attack_allowed.is_valid() and not attack_allowed.call())):cancel_attack()
	if tools.has(current):tools[current].visible=not _original.placement_active
