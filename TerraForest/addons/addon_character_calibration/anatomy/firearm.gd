# SPDX-License-Identifier: 0BSD
# Pose data CC0-1.0. One item clock per equipped survivor. No motion
# integration, inventory or shot authority. Tracks are actor-local targets.
extends Node3D
signal handgun_event(event_name:String,details:Dictionary)
signal rifle_reload_finished
signal stowed(item:int)

const Art=preload("../../characters/runtime/firearm_art.gd")
const Motion=preload("../../characters/runtime/px9/item_motion.gd")
const Mount=preload("../../characters/runtime/px9/item_mount.gd")
const Definition=preload("../../characters/runtime/px9/item_definition.gd")
const Tracks=preload("firearm_motion.res")
const Grip=preload("hatchet_grip.gd")
const Package=preload("survivor_package.gd")
const Figure=preload("../mannequin.gd")
const S=preload("../scale.gd")
const AMBIENT:=["idle","idle_empty","walk","walk_empty","run","run_empty","jump","jump_empty","aim","aim_idle","aim_idle_empty"]

var current:=0
var wanted:=0
var rifle_aiming:=false
var handgun_empty:=false
var action_remaining:float:
	get:
		if current==0 or not clock.active or clock.current_action in AMBIENT:return 0.
		return maxf(.000001,(clock.duration_seconds()-clock.time_seconds)/clock.speed)
var clock:=Motion.new()
# Observers follow the actual equipped clip, including cancellation.
var motion:Motion:
	get:return clock
var _player:=AnimationPlayer.new()
var weapon:=Node3D.new()
var magazine:=Node3D.new()
var guide:=Node3D.new()
var primary:=Node3D.new()
# The spatial audio observer queries the held item for a lit torch.
var torch_effects:Node3D
var _local:=false
var _aim=preload("../../characters/runtime/px9_aim_layer.gd").new()
var _mechanism:Skeleton3D
var _mag_index:=-1
# A magazine is animated on a separate socket. Cache each attachment
# once per actor, while the motion clock and both hand meshes stay shared.
const Cache=preload("res://addons/player_runtime/presentation_cache.gd")
var _bodies:=Cache.new()
var _magazines:=Cache.new()
var _pistol_data:Dictionary
var _pistol_player:AnimationPlayer
var _pistol_flash:Node3D
var _rifle_flash:Node3D
var _body:Node3D
var _mag:Node3D
var _flash:Node3D
var _remaining:=0.
var _support:MeshInstance3D
var _right:MeshInstance3D
var _prior_left:Mesh
var _prior_right:Mesh
var _left:Mesh
var _grip:Mesh
const WorldModel=preload("res://addons/addon_clyoan_weapons/world_model.gd")
var _published:Dictionary

func _ready()->void:
	var nodes:=[weapon,magazine,guide,primary]
	for i in nodes.size():
		nodes[i].name=Tracks.get_animation(&"Rifle_Idle").track_get_path(i*2).get_name(0)
		add_child(nodes[i])
	add_child(_player)
	_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.add_animation_library("",Tracks)
	clock.auto_process=false
	add_child(clock)
	clock.set_process(false)
	clock.event_reached.connect(handgun_event.emit)
	clock.action_finished.connect(_finished)
	_grip=Package.pose("PowerGripR")
	_left=Package.pose("SlideL")
	hide()

func _finished(action:String)->void:
	if action in ["reload","reload_empty"]:
		handgun_empty=false
		rifle_reload_finished.emit()

func select(item:int,figure:Node3D)->void:
	if current==0:
		figure.paired_grip=true
		_local=figure.local_view
		_support=figure.parts.HandL
		_right=figure.parts.HandR
		_prior_left=_support.mesh
		_prior_right=_right.mesh
		_equip(item)
	else:
		wanted=item
		if item!=current and clock.current_action!="holster":_play("holster")

func _equip(item:int)->void:
	current=item
	wanted=item
	_remaining=0.
	handgun_empty=false
	rifle_aiming=false
	_body=_bodies.find(item,weapon)
	if not _body:
		match item:
			7:
				_body=MeshInstance3D.new()
				_body.mesh=Tracks.get_meta("body")
			8:
				_body=Node3D.new()
				_rifle_flash=Art.ranger_flash(_body)
				_rifle_flash.hide()
			9:
				_body=load(WorldModel.Library.item_role(item,"action_rig")).instantiate()
				_pistol_data=Definition.load_definition(Art.PX9_PATH)
				Art.empty_clips(_body,_pistol_data)
				_pistol_flash=Art.pistol_flash(_body)
				_pistol_player=Mount.find_player(_body)
				_mechanism=Mount.find_skeleton(_body)
				_mag_index=_mechanism.find_bone("magazine")
		_bodies.add(item,weapon,_body)
	var status:Error
	if item==9:
		_flash=_pistol_flash
		status=clock.configure(_player,_pistol_player,_pistol_data)
	else:
		if item==8:_flash=_rifle_flash
		_mag=_magazines.find(item,magazine)
		if not _mag:
			if item==7:
				_mag=MeshInstance3D.new()
				_mag.mesh=Tracks.get_meta("magazine")
			else:
				_mag=Node3D.new()
			_magazines.add(item,magazine,_mag)
		status=clock.configure_tracks(_player,null,Tracks.get_meta("local" if _local else "rifle"))
	if status!=OK:
		push_error("Survivor firearm tracks do not match equipment")
		return
	if item in [8,9] and not _published.has(item):
		var model:=WorldModel.new()
		model.prepare(item,_body,_mag,_mechanism if item==9 else null)
		_published[item]=model
	Cache.wake(_body)
	if _mag:Cache.wake(_mag)
	if _local:_aim.prepare(clock,item!=9)
	_right.mesh=_grip
	_support.mesh=_left
	_support.set_blend_shape_value(0,.66 if item==9 else .97)
	show()
	_play("equip")

# Offline camera handoff only. The session still owns its holster clock.
func release_visual()->void:
	if not current:return
	wanted=0
	_stow()

func _stow()->void:
	_aim.clips.clear()
	clock.clear()
	_player.stop()
	if current==9:_flash.reset_burst()
	elif current==8:_flash.hide()
	Cache.park(_body)
	if _mag:Cache.park(_mag)
	_body=null
	_mag=null
	_flash=null
	if wanted in [7,8,9]:
		_equip(wanted)
		return
	get_parent().paired_grip=false
	_support.mesh=_prior_left
	_right.mesh=_prior_right
	current=0
	hide()
	stowed.emit(wanted)

func _play(id:String)->bool:
	clock.speed=Art.PX9_RELOAD_SPEED if current==9 and id in ["reload","reload_empty"] else 1.
	return clock.play_action(id)==OK

func rifle_action(action:String)->bool:
	if current==0 or clock.current_action=="holster":return false
	if current==9:return handgun_action(Art.pistol_action(action,handgun_empty))
	if action_remaining>0:return false
	if action=="Reload":return _play("reload")
	if action not in ["HipFire","Fire"]:return false
	if current==8:
		_remaining=.035
		return _play("auto_hip" if _local and action=="HipFire" else "automatic")
	return _play("hip" if _local and action=="HipFire" else "fire")

func handgun_action(id:String)->bool:
	if current!=9 or clock.current_action=="holster":return false
	if action_remaining>0 and not (id in ["reload","reload_empty"] and clock.current_action in ["fire","fire_last","aim_fire","aim_fire_last","dry_fire"]):return false
	return _play(id)

func flash_handgun()->void:
	if current==9:Art.flash(_flash)

func cancel_rifle_reload()->void:
	if current and clock.current_action in ["reload","reload_empty"]:
		_play("idle_empty" if current==9 and handgun_empty else "idle")

func advance(dt:float,speed:float,grounded:bool)->void:
	if current==0:return
	if clock.current_action in AMBIENT:
		var id:="jump" if not grounded else ("run" if speed>6.5 else ("walk" if speed>.15 else "idle"))
		if rifle_aiming:id="aim_idle" if current==9 else "aim"
		if current==9 and handgun_empty:id+="_empty"
		if id!=clock.current_action:_play(id)
	clock.auto_return=clock.current_action not in ["jump","jump_empty"]
	clock.advance(dt)
	if _local:_aim.advance(dt,rifle_aiming,clock)
	if clock.current_action=="holster" and not clock.active:
		_stow()
		return
	if current==8:
		_flash.visible=_remaining>0.
		_remaining=maxf(0.,_remaining-dt)

# The two support paths are measured in the clip's reference frame.
# Preserve the weapon and magazine transforms together when correcting
# reach. The gait and shoulders always belong to the displayed survivor.
func solve(figure:Figure,pitch:float,eye:Transform3D)->void:
	var p:=figure.parts
	var chest:Vector3=p.Torso.position+p.Torso.basis.y*(S.SHOULDER-S.HIP)
	var across:Vector3=p.Torso.basis.x*S.SPAN*.5
	var yaw:=Basis(Vector3.RIGHT,clampf(pitch,-1.25,1.25)*.72)
	var frame:=Transform3D(yaw,chest-yaw*Vector3.UP*S.SHOULDER)
	if figure.local_view:
		# The authored camera is 1.65 m high. Seat the exposed iron sights
		# at the eye, clear of the higher edge of each stock. Move the
		# entire assembly so the two hand contacts stay in weapon space.
		var lens:=Vector3(0.,-1.65,.03)
		if _aim.clips.has(clock.current_action):
			var weight:=smoothstep(0.,1.,_aim.weight)
			# The PX9 front post tops out 83 mm above the clip origin.
			# Lower its whole aimed frame while keeping the hip offset.
			if current==9:lens+=Vector3(0.,.037,-.075).lerp(Vector3(0.,-.0048,0.),weight)
			else:lens+=Vector3(0.,-.0305 if current==7 else -.037,.105)*weight
		frame=eye.translated_local(lens)
	var pistol:=current==9
	# Both long guns share the original carbine socket convention (+Z).
	# The handgun uses the opposite forward axis and a recessed grip.
	var facing:=weapon.transform if pistol else weapon.transform*Transform3D(Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD),Vector3.ZERO)
	var seat:=Vector3(0,-.010,.075) if pistol else Vector3(0.,.019,0.)
	var grip:=facing*Transform3D(Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)*Grip.seat().inverse(),seat)
	grip.origin-=grip.basis*Grip.SOCKET
	var palm:Transform3D
	var support_socket:=Vector3(-Grip.SOCKET.x,Grip.SOCKET.y,Grip.SOCKET.z)
	if pistol:
		palm=facing*Transform3D(Basis(Vector3.UP,Vector3.FORWARD,Vector3.LEFT),seat+Vector3(-.028,-.010,-.022))
	else:
		var under:=Basis(Vector3.FORWARD,Vector3.RIGHT,Vector3.DOWN)
		palm=facing*Transform3D(Basis(Vector3.UP,.27)*under,Vector3(.003,.101,-.245))
	palm.origin-=palm.basis*support_socket
	var id:=clock.current_action
	if id in ["reload","reload_empty","holster","equip","inspect","rack"]:
		var t:=clock.time_seconds
		var length:=clock.duration_seconds()
		var release:=smoothstep(.0,.38,t)*smoothstep(.0,.38,length-t)
		if id=="equip":release=smoothstep(.0,.38,length-t)
		if id=="holster":release=smoothstep(.0,.38,t)
		var middle:=guide.position
		var basis:=palm.basis
		if id.begins_with("reload"):
			var at_mag:=smoothstep(.29,.64,t)*smoothstep(.37,.84,length-t)
			var magazine_grip:=Transform3D.IDENTITY
			if pistol:
				var mag_frame:=_mechanism.get_bone_global_pose(_mag_index)
				magazine_grip=weapon.transform*Transform3D(Basis(Vector3.UP,Vector3.FORWARD,Vector3.LEFT),mag_frame.origin-Vector3.UP*.043)
			else:
				magazine_grip=magazine.transform*Transform3D(Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT),Vector3(0.,-.06,.128))
			middle=middle.lerp(magazine_grip.origin-magazine_grip.basis*support_socket,at_mag)
			basis=basis.slerp(magazine_grip.basis,at_mag)
		palm=palm.interpolate_with(Transform3D(basis,middle),release)
	if not figure.local_view:
		for i in 2:
			var r:=frame*grip.origin-(chest+across)
			frame.origin+=r.limit_length(S.ARM+S.FOREARM-.003)-r
			var l:=frame*palm.origin-(chest-across)
			frame.origin+=l.limit_length(S.ARM+S.FOREARM-.003)-l
	transform=frame
	_arm(p.UpperArmR,p.ForearmR,_right,frame*grip,chest+across,Vector3(.65,-1.,.32)+frame.basis*(primary.position-grip.origin)*3.,figure.local_view)
	_arm(p.UpperArmL,p.ForearmL,_support,frame*palm,chest-across,Vector3(-.65,-1.,.32),figure.local_view)

func _arm(upper:Node3D,fore:Node3D,hand:Node3D,wrist:Transform3D,top:Vector3,pole:Vector3,local:bool)->void:
	if local:
		# The existing optical sleeve absorbs shoulder travel with pitch.
		top=wrist.origin+(top-wrist.origin).limit_length(S.ARM+S.FOREARM-.003)
	var elbow:=Figure.hinge(top,wrist.origin,pole,S.ARM,S.FOREARM)
	upper.transform=Transform3D(Figure.frame(elbow-top),top)
	fore.transform=Transform3D(Figure.frame(wrist.origin-elbow),elbow)
	hand.transform=wrist
