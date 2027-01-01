# SPDX-License-Identifier: 0BSD
# Fitted first-person pair for VORAN or KORVEN. The combat host alone accepts shots and spends cartridges.
extends Node3D

signal rifle_reload_finished
signal handgun_event(event:String,details:Dictionary)
const Flash=preload("res://addons/characters/runtime/muzzle_flash.gd")
const Figure=preload("res://addons/addon_character_calibration/mannequin.gd")
const RATE:=60.
const SHOT:=124.
const AIM:=110.
const DRAW:=.28
const INSPECT:=1.8
const RIFLE_AIM:=120.
# Point the bore from the lower right at the centre ray, 12 m ahead.
# These are camera-space metres before the presentation lens is applied.
const RIFLE_BORE:=Vector3(.112,-.115,-.455)
const PISTOL_BORE:=Vector3(.095,-.056,-.400)
const REST_TARGET:=Vector3(0.,0.,-12.)
const FIRST_SHOT:=132.
const CYCLE:=6.
const RECOVERY:=156.
const SETTLE:=.45
const STOCK:=Vector3(0.,.041,.411) # K20 butt contact in assembly space
var current:=9
var _burst:=0
const SIDES:=[.7,-.4,.15,.6,-.65,.3,-.13]
# Fast rearward travel, shoulder compression and signed lateral load (m).
var _kick:=Vector3.ZERO
var _residual:=Vector3.ZERO
var _slope:=Vector3.ZERO
var _force:=Vector3.ZERO
var _side:=0
var rifle_aiming:=false
var handgun_empty:=false
var action_remaining:=0.
var _parts:RefCounted
var _body:Figure
var _carry:=Vector3.ZERO
var model:Node3D
var assembly:Node3D
var player:AnimationPlayer
var flash:Flash
var _eye:Camera3D
var _slide:Node3D
var _bridge:Node3D
var _closed:Vector3
var _barrel:Vector3
var _motion:Animation
var _pos:int
var _rot:int
var _aimed_inverse:Transform3D
var _rifle_rest:Transform3D
var _pistol_rest:Transform3D
var _hip_kick:Transform3D
var _studio:Transform3D
var _lift:=-1.
var _held_frame:=-1.
var _sighted:Transform3D
var _draw:=0.
var _aim:=0.
var _recoil:=1.
var _inspect:=0.
var _elapsed:=0.
var _clock:=0.
var reloading:=false
var _lens:float
var _support:Skeleton3D
var _primary:Skeleton3D
var _support_arm:int
var _primary_arm:int
var _support_track:int
var _primary_track:int
var _support_axis:Vector3
var _primary_axis:Vector3
var _support_hold:Quaternion
var _primary_hold:Quaternion
var _brace:=-1.

func prepare(node:Node3D)->void:
	_eye=get_parent()
	model=node
	add_child(model)
	_studio=model.get_meta("eye")
	model.transform=_studio
	_lens=42. if current==8 else model.get_meta("lens")
	assembly=model.get_node("KORVEN_Assembly" if current==8 else "VORAN_Assembly")
	player=model.get_node("AnimationPlayer")
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_motion=player.get_animation("Motion")
	_pos=_motion.find_track(model.get_path_to(assembly),Animation.TYPE_POSITION_3D)
	_rot=_motion.find_track(model.get_path_to(assembly),Animation.TYPE_ROTATION_3D)
	_sighted=_frame(RIFLE_AIM if current==8 else AIM)
	_aimed_inverse=_sighted.affine_inverse()
	# Both barrels run along assembly -Z. Correct the studio camera pitch
	# once for the fitted pair, preserving the local grip and slide keys.
	var muzzle:Vector3=model.get_meta("muzzle")
	var origin:=RIFLE_BORE if current==8 else PISTOL_BORE
	var bore:=Transform3D(Basis.looking_at(REST_TARGET-origin),origin)
	var rest:=bore.translated_local(Vector3(-muzzle.x,-muzzle.y,0.))
	if current==8:
		_rifle_rest=_studio.affine_inverse()*rest
		_support=assembly.get_node("Support/SupportRig")
		_primary=assembly.get_node("Primary/PrimaryRig")
		_support_arm=_support.find_bone("Forearm")
		_primary_arm=_primary.find_bone("Forearm")
		_support_track=_motion.find_track(NodePath(str(model.get_path_to(_support))+":Forearm"),Animation.TYPE_ROTATION_3D)
		_primary_track=_motion.find_track(NodePath(str(model.get_path_to(_primary))+":Forearm"),Animation.TYPE_ROTATION_3D)
		# Receiver axes in each wrist's local frame. Both elbows yield
		# down and out, while the support arm resists the backward stroke.
		_support_axis=_support.get_parent_node_3d().basis.inverse()*Vector3(.32,-.86,.39).normalized()
		_primary_axis=_primary.get_parent_node_3d().basis.inverse()*Vector3(.49,.85,0.).normalized()
	else:
		_pistol_rest=rest
		_hip_kick=_frame(0.)*_aimed_inverse
		_slide=assembly.get_node("Pistol/Body/Slide")
		_bridge=_slide.get_node("Bridge")
		_closed=_slide.position
		_barrel=_bridge.position
	flash=Flash.new()
	flash.position=muzzle
	flash.rotation.y=PI
	assembly.add_child(flash)
	# Keep the muzzle pulse off the near hand's specular highlight.
	flash.lamp.omni_attenuation=.7
	flash.lamp.omni_range=.64
	player.play("Motion")
	player.seek(0.,true)
	set_process(false)

func mount(parts:RefCounted,empty:bool)->void:
	_parts=parts
	_body=parts.source.body
	_carry=Vector3.ZERO
	_parts.replace_arms(self)
	handgun_empty=empty
	rifle_aiming=false
	_burst=0
	_side=0
	_draw=0.
	_aim=0.
	_recoil=1.
	_inspect=0.
	_elapsed=0.
	_clock=0.
	_lift=-1.
	_held_frame=-1.
	action_remaining=DRAW
	set_process(true)
	_process(0.)

func unmount()->void:
	cancel_rifle_reload()
	set_process(false)
	hide()
	flash.reset_burst()
	if _parts and _parts.source:_parts.replace_arms(null)
	_parts=null
	_body=null

func _frame(n:float)->Transform3D:
	return Transform3D(Basis(_motion.rotation_track_interpolate(_rot,n/RATE)),_motion.position_track_interpolate(_pos,n/RATE))

func handgun_action(action:String)->bool:
	if action!="inspect" or action_remaining>0. or reloading:return false
	_inspect=INSPECT
	action_remaining=INSPECT
	return true

func rifle_action(action:String)->bool:
	if reloading or action_remaining>0.:return false
	if action=="Reload":
		reloading=true
		_held_frame=-1.
		_elapsed=0.
		_recoil=1.
		action_remaining=player.get_animation("Reload").length
		# Reset the index tracks, which are deliberately absent in the magazine take.
		player.seek(0.,true)
		player.play("Reload")
		player.seek(0.,true)
		return true
	if action not in ["Fire","HipFire"]:return false
	if current==8:
		_start_round()
	_held_frame=-1.
	_recoil=0.
	# At t=0 the pose is exactly the previous one. Sample the hands once
	# on the next animation tick and emit the flash at the accepted muzzle.
	if current==8:
		_kick=_residual
		flash.fire()
	else:_pose()
	return true

func flash_handgun()->void:
	flash.fire()
	handgun_event.emit("case_eject",{})

func cancel_rifle_reload()->void:
	if not reloading:return
	reloading=false
	action_remaining=0.
	_elapsed=0.
	player.seek(0.,true)
	player.play("Motion")
	_pose()

func _process(dt:float)->void:
	_clock+=dt
	_recoil=minf(1.,_recoil+dt)
	# Follow the feet through weight transfer and the last step. The body
	# supplies crouch, signed footfall and swing amplitude in arm_state.
	if _aim<1.:
		var stride:=0. if reloading else _body.stride
		if stride>0. and not _body.swimming and not _body.climbing:
			var arms:=_body.arm_state
			var run:=stride if arms.z>.23 else 0.
			var strength:=(1.+.65*run)*(1.-.55*arms.x)
			var bounce:=(stride-2.*arms.y*arms.y)*strength
			var step:=Vector3(.009*arms.y*strength,.005*bounce-.017*run,.003*bounce)
			_carry=_carry.lerp(step,1.-exp(-dt*21.))
		elif _carry!=Vector3.ZERO:
			_carry*=exp(-dt*21.)
			if _carry.length_squared()<1.e-10:_carry=Vector3.ZERO
	else:_carry=Vector3.ZERO
	# At the hip the manual player holds its sample. Only the root moves.
	if _held_frame==0. and not rifle_aiming and action_remaining==0. and not handgun_empty:
		var zoom:=tan(deg_to_rad(_eye.fov)*.5)/tan(deg_to_rad(_lens)*.5)
		var offset:=_carry
		offset.y+=sin(_clock*2.15)*.0018
		transform=Transform3D(Basis(Vector3.BACK,-1.6*offset.x),offset).scaled(Vector3(zoom,zoom,1.))
		return
	_draw=minf(DRAW,_draw+dt)
	_inspect=maxf(0.,_inspect-dt)
	action_remaining=maxf(0.,action_remaining-dt)
	_aim=move_toward(_aim,1. if rifle_aiming and not reloading and _inspect<=0. else 0.,dt*3.8)
	if reloading:
		var old:=_elapsed*RATE
		_elapsed+=dt
		var frame:=_elapsed*RATE
		if current==9:
			if old<51. and frame>=51.:handgun_event.emit("magazine_out",{})
			if old<133. and frame>=133.:handgun_event.emit("magazine_seated",{})
			if handgun_empty and old<154. and frame>=154.:handgun_event.emit("slide_release",{})
		if action_remaining<.00001:
			cancel_rifle_reload()
			rifle_reload_finished.emit()
	_pose()

func _start_round()->void:
	# The outgoing velocity is carried along with displacement. The new
	# impulse starts at zero velocity, including when another round arrives
	# between render frames. These are the polynomial coefficients before
	# exponential damping, evaluated from shot time rather than integrated.
	var t:=_recoil
	if t<SETTLE:
		_residual=_kick
		var decay:=exp(-32.*t)
		_slope=(_slope+2.*t*_force)*Vector3(exp(-51.*t),decay,decay)
	else:
		_residual=Vector3.ZERO
		_slope=Vector3.ZERO
	_burst=mini(3,_burst+1) if t<.155 else 0
	_force=Vector3(100.,24.,24.*SIDES[_side])
	_side=(_side+1)%SIDES.size()

# Keep the six-frame bolt, trigger and hand keys. Apply one recoil about
# the stock instead of combining the baked four-shot arc with a wrist kick.
func _rifle_pose(focus:float)->void:
	var neutral:=_rifle_rest
	if focus>=1.:neutral=_sighted
	elif focus>0.:neutral=_rifle_rest.interpolate_with(_sighted,focus)
	var age:=_recoil*RATE
	if age>=44.:
		# A stationary manual player holds its sample while the root sways.
		if _held_frame==_aim:return
		_held_frame=_aim
		player.seek(lerpf(54.,RIFLE_AIM,_aim)/RATE,true)
		assembly.transform=neutral
		return
	# The fire take was keyed through the sights. Keep the actual
	# stance instead of snapping both elbows to that pose on a hip shot.
	if _brace!=_aim:
		_brace=_aim
		var hold:=lerpf(54.,RIFLE_AIM,_aim)/RATE
		_support_hold=_motion.rotation_track_interpolate(_support_track,hold)
		_primary_hold=_motion.rotation_track_interpolate(_primary_track,hold)
	var start:=FIRST_SHOT+CYCLE*_burst if age<CYCLE else RECOVERY-CYCLE
	player.seek((start+age)/RATE,true)
	var t:=_recoil
	var bend:=0.
	var primary_bend:=0.
	if t<SETTLE:
		# Carry the previous displacement into each round. The stock moves
		# back first (metres), then the muzzle rises (radians).
		var decay:=exp(-32.*t)
		_kick=(_residual+t*(_slope+t*_force))*Vector3(exp(-51.*t),decay,decay)
		# Keep the palms seated. A short drive into the shoulder leads a
		# slower compression and small rise, both reduced down the sights.
		var press:=_kick.y*(1.-.31*focus)
		var drive:=_kick.x*(1.-.24*focus)
		var rear:=drive+press
		# The forearm bone pivots at the wrist. Its weights taper
		# to zero at the palm, keeping fingers and grip anchors planted.
		bend=3.35*drive+.38*press
		primary_bend=.74*drive+1.52*press
		var sway:=_kick.z*(1.-.45*focus)
		var turn:=Basis.from_euler(Vector3(1.35*press,.16*sway,-.32*sway))
		neutral*=Transform3D(turn,STOCK-turn*STOCK+Vector3(.09*sway,0.,rear))
	_support.set_bone_pose_rotation(_support_arm,Quaternion(_support_axis,bend)*_support_hold)
	_primary.set_bone_pose_rotation(_primary_arm,Quaternion(_primary_axis,primary_bend)*_primary_hold)
	assembly.transform=neutral

# The pistol keys already carry the full lift and recoil. Change only
# their unanimated parent, so repeated seeks cannot accumulate scale.
func _pistol_camera(lift:float)->void:
	if lift==_lift:return
	_lift=lift
	if lift==0.:model.transform=_pistol_rest
	elif lift==1.:model.transform=_studio
	else:model.transform=_pistol_rest.interpolate_with(_studio,lift)

func _pose()->void:
	var focus:=smoothstep(0.,1.,_aim)
	var lens:=lerpf(_lens,32.2 if current==8 else 29.8,focus)
	if reloading:
		player.seek(_elapsed,true)
		var n:=_elapsed*RATE
		var raised:=smoothstep(19.,69.,n)*(1.-smoothstep(166.,222.,n))
		if current==9:_pistol_camera(maxf(raised,focus))
		elif raised<1.:
			# The magazine take starts and ends at the original identity.
			assembly.transform=_rifle_rest.interpolate_with(Transform3D.IDENTITY,raised)*assembly.transform
		lens=lerpf(lens,43. if current==8 else 40.,raised)
		if _aim>0.:assembly.transform=assembly.transform.interpolate_with(_sighted,focus)
	elif current==8:
		_rifle_pose(focus)
	else:
		var n:=lerpf(0.,AIM,_aim)
		if _recoil<.33:
			# One confirmed shot samples only the first kick. Apply its relative
			# motion around the grip so hip shots never jump to the sight line.
			player.seek(SHOT/RATE+_recoil,true)
			if _aim==0.:assembly.transform=_hip_kick*assembly.transform
			elif _aim<1.:assembly.transform=_frame(n)*_aimed_inverse*assembly.transform
		elif n!=_held_frame or handgun_empty:
			# The manual player holds this sample until the next seek.
			# Empty-slide overrides must never become the cached hold.
			player.seek(n/RATE,true)
			_held_frame=-1. if handgun_empty else n
		# VORAN's lift runs between frames 43 and 99 of Motion.
		if n!=0. or _lift!=0.:_pistol_camera(smoothstep(43.,99.,n))
	if current==9 and (handgun_empty or reloading):
		var lock:=1. if handgun_empty else 0.
		if reloading:lock*=1.-smoothstep(151.,155.,_elapsed*RATE)
		else:lock*=smoothstep(0.,.04,_recoil)
		var travel:=maxf(_slide.position.z-_closed.z if not reloading else 0.,.01484*lock)
		_slide.position=_closed+Vector3.BACK*travel
		_bridge.position=_barrel+Vector3(0.,-.113,-1.)*travel
	var zoom:=tan(deg_to_rad(_eye.fov)*.5)/tan(deg_to_rad(lens)*.5)
	if focus==1. and (current==8 or _recoil>=.18) and _draw==DRAW:
		transform=Transform3D(Basis.from_scale(Vector3(zoom,zoom,1.)),Vector3.ZERO)
		return
	if current==8 and _draw==DRAW and not reloading:
		# Normal hip and transition poses have no draw or inspection turn.
		var step:=_carry*(1.-focus)
		step.y+=sin(_clock*2.15)*.0018*(1.-focus)
		var scale_xy:=Vector3(zoom,zoom,1.)
		var basis:=Basis.from_scale(scale_xy) if step.x==0. else Basis(Vector3.BACK,-1.6*step.x).scaled(scale_xy)
		transform=Transform3D(basis,step*scale_xy)
		return
	var lower:=1.-smoothstep(0.,DRAW,_draw)
	var look:=smoothstep(0.,.42,_inspect)*smoothstep(0.,.45,INSPECT-_inspect) if _inspect>0. else 0.
	var drift:=sin(_clock*2.15)*.0018*(1.-focus) if not reloading else 0.
	var angles:=Vector3(-.32*lower+.14*look,.55*look,-.48*look)
	var offset:=Vector3(-.04*look,drift-.25*lower+.035*look,.03*look)
	var sway:=_carry*((1.-focus)*(1.-look)*(1.-lower))
	# VORAN keeps its independent wrist kick and keyed slide.
	if current==9 and _recoil<.18:
		var kick:=(.6+.4*smoothstep(0.,.025,_recoil))*(1.-smoothstep(.028,.115,_recoil))
		kick-=.10*smoothstep(.08,.12,_recoil)*(1.-smoothstep(.12,.18,_recoil))
		kick*=(1.-.55*focus)*.8
		offset+=Vector3(0.,.009,.014)*kick
		angles+=Vector3(.018,0.,-.009)*kick
	var turn:=Basis.from_euler(angles)
	var grip:=model.transform*assembly.position
	var pose:=Transform3D(turn,grip-turn*grip+offset)
	if sway!=Vector3.ZERO:pose=Transform3D(Basis(Vector3.BACK,-1.6*sway.x),sway)*pose
	transform=pose.scaled(Vector3(zoom,zoom,1.))
