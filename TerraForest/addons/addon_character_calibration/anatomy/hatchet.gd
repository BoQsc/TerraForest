# SPDX-License-Identifier: 0BSD
# Original carry motion CC0-1.0. Transforms use the same camera-local
# wrist convention as hand_rest.gd. No camera or motor animation.
extends RefCounted

# Centres of two handle cross sections on the rack mesh, in metres.
# The origin of the pickup bounds is several centimetres off the shaft.
const LOWER:=Vector3(-.034593,-.027980,0)
const UPPER:=Vector3(-.040189,.038154,0)
const GRIP:=LOWER+(UPPER-LOWER)*.46
# Clock the oval shaft roughly eleven degrees toward the direction
# of travel. The offline hand fit uses this same transform.
const BLADE_TURN:=.19
const LENGTH:=.51
const RACK_SOCKET:=Vector3(0,.086,.023)
const Grip=preload("hatchet_grip.gd")
const SOCKET:=Grip.SOCKET
# Angle the blade over the index knuckle. Keep the handle's diagonal
# across the fist instead of rolling the wrist to make the shaft vertical.
# Offset the deeper grip at the wrist and turn the thumb pad towards
# the eye. Both the hand and the hatchet keep their physical scale.
var _wrap:=Basis(Vector3.RIGHT,.095)*Basis(Vector3.BACK,.055)
var _wrist_offset:=RACK_SOCKET-_wrap*SOCKET

# Keep the immutable bake while this rig is alive. Godot can then share
# the compressed palm texture with other survivors and subsequent fits.
var _bake:ArrayMesh
var _right:Mesh

func grip_mesh(source:Mesh,_skin:RefCounted)->Mesh:
	if _right:return _right
	# The authoring rig fits the open hand once. Bind the survivor's
	# existing skin at runtime so the bake contains only the palm patch.
	# Each survivor owns its material. Do not rebind another player's skin.
	_bake=load(Grip.MESH) as ArrayMesh
	var mesh:=_bake.duplicate() as ArrayMesh
	var material:=_bake.surface_get_material(0).duplicate() as ShaderMaterial
	mesh.surface_set_material(0,material)
	# Keep the fitted mesh and its uniforms, with the addon's shared runtime shader.
	material.shader=preload("grip.gdshader")
	material.set_shader_parameter("cloth_or_skin",source.surface_get_material(0).get_shader_parameter("cloth_or_skin"))
	_right=mesh
	return _right

static func attachment(span:float)->Transform3D:
	# The top of the tool exits past the index, and the edge faces over
	# the knuckles. Align the local tangent through the grip.
	var shaft:=(UPPER-LOWER).normalized()
	var cut:=shaft.cross(Vector3.BACK)
	var axes:=Basis(Vector3.UP,Vector3.LEFT,Vector3.BACK)*Basis(cut,shaft,Vector3.BACK).transposed()
	var fitted:=Grip.seat()*Basis(Vector3.RIGHT,BLADE_TURN)*axes.scaled(Vector3.ONE*LENGTH/span)
	return Transform3D(fitted,SOCKET-fitted*GRIP)

# Exchange only the model in the fitted hand. Shaft centres were measured
# on the existing pickup meshes with authoring/lab_survivor/tool_sections.gd.
# XYZ is the seat in pickup space. W is the full length in metres.
const HANDLES:={
	1:Vector4(-.012,.045,0,.665),
	3:Vector4(0,-.008,0,.382),
	4:Vector4(0,-.042,0,.320),
	5:Vector4(.020,.041,0,.740),
	6:Vector4(.0005,-.024,-.0005,.400),
	401:Vector4(0,.220,0,.325),
}

static func shaft_frame()->Basis:
	return Grip.seat()*Basis(Vector3.RIGHT,BLADE_TURN)*Basis(Vector3.UP,Vector3.LEFT,Vector3.BACK)

static func rack_attachment(item:int,span:float)->Transform3D:
	if item==2:return attachment(span)
	var fit:Vector4=HANDLES[item]
	var frame:=shaft_frame()
	if item==3:frame=frame*Basis(Vector3.UP,.46)
	if item==5:frame=frame*Basis(Vector3.UP,2.62)
	if item==401:
		# The bail runs across the top. Hang the pail below the closed
		# fingers, with the back of the hand facing up.
		var up:=Vector3.BACK.slide(frame.y).normalized()
		frame=Basis(frame.y,up,frame.y.cross(up))
	frame=frame.scaled(Vector3.ONE*fit.w/span)
	return Transform3D(frame,SOCKET-frame*Vector3(fit.x,fit.y,fit.z))

var breath:=0.
var run:=0.
var lag:=0.
var moving:=0.
var brake:=0.
var momentum:=0.
var bail:=false
var torch:=false
var palm_up:=false
var lean:=0.
var draw_time:=0.
var draw_span:=.32
var air_time:=0.
var lift:=0.
var landing:=0.
var _settle:=0.
var _at_touchdown:=0.

func reset(item:=2,draw:=false)->void:
	bail=item==401
	torch=item==6
	# The near end of the hammer head and the scoop otherwise extend
	# through the right edge. Pitch the entire grip, never the shaft alone.
	lean=.32 if item==3 else (.155 if item==5 else 0.)
	draw_span=.45 if torch else .32
	draw_time=draw_span if draw else 0.
	air_time=0.
	lift=0.
	landing=0.
	_settle=0.
	breath=0.
	run=0.
	lag=0.
	moving=0.
	brake=0.
	momentum=0.

func advance(dt:float,speed:float,step:float,grounded:=true)->void:
	# Let the head trail the hand, then carry briefly past it at a stop.
	# All blends are in seconds. Only the player's gait drives the swing.
	breath=fmod(breath+1.65*dt,TAU)
	# A fully settled carry only breathes. Keep all decays and any
	# unfinished equip, jump and landing on the normal clock.
	if grounded and speed==0. and step==0. and draw_time==0. and air_time==0. and _settle==0. \
			and moving==0. and run==0. and lag==0. and momentum==0. and brake==0.:return
	var pace:=clampf(speed/9.9,0.,1.)
	var prior:=moving
	moving=lerpf(moving,pace,1.-exp(-dt*13.))
	momentum=momentum*exp(-dt*8.)+maxf(0.,prior-moving)
	brake=lerpf(brake,momentum,1.-exp(-dt*18.))
	run=lerpf(run,smoothstep(3.,8.,speed),1.-exp(-dt*7.))
	lag=lerpf(lag,step,1.-exp(-dt*12.))
	draw_time=maxf(0.,draw_time-dt)
	# Follow actual takeoff and landing. A longer fall can hold the
	# float pose, without replaying a fixed-duration jump on every stair.
	if not grounded:
		air_time+=dt
		lift=-.021*smoothstep(0.,.11,air_time)+.046*smoothstep(.12,.43,air_time)
	elif air_time>0. or _settle>0.:
		if air_time>0.:
			landing=smoothstep(.08,.38,air_time)
			_at_touchdown=lift
			air_time=0.
			_settle=.34
		_settle=maxf(0.,_settle-dt)
		var t:=.34-_settle
		lift=lerpf(_at_touchdown,-.037*landing,smoothstep(0.,.105,t))*(1.-smoothstep(.105,.32,t))

func wrist(side:float,beat:float)->Transform3D:
	if side<0.:
		var low:=Vector3(-.313,-.305,-.114)+Vector3(.013,.035,-.028)*beat*(.4+run)
		var fingers:=Vector3(-.07,-.32+.08*beat,-.94).normalized()
		var across:=Vector3(.74,.29,.29).slide(fingers).normalized()
		return Transform3D(Basis(across,fingers,across.cross(fingers)),low)
	var inhale:=sin(breath)
	var drive:=lerpf(beat,lag,.42)*(1.+run)*(1.+.092*run)
	var rise:=beat*beat-.4*absf(beat)
	# Hold the burning crown at arm's length so the flame fits above the grip.
	var palm:=Vector3(.255,-.196,-.353) if torch else Vector3(.217,-.129,-.148)
	palm+=Vector3(.0011,.0023,-.0012)*inhale
	palm+=Vector3(.015,-.019,-.007)*run+Vector3(-.008,-.024,-.032)*brake
	palm+=Vector3(-.007,.006,-.009)*drive+Vector3(.003,.010,-.002)*rise
	var lower:=0.
	if draw_time>0.:
		var u:=1.-draw_time/draw_span
		lower=1.-smoothstep(0.,.8,u)-.047*smoothstep(.51,.8,u)*(1.-smoothstep(.8,1.,u))
		palm+=Vector3(.053,-.246,.039)*lower
	palm.y+=lift
	if bail:
		var fingers:=Vector3(-.44,-.055+.014*drive,-.90).normalized()
		var across:=fingers.cross(Vector3.UP).normalized()
		return Transform3D(Basis(across,fingers,across.cross(fingers)),palm+Vector3(-.040,.095,-.125))
	palm.y+=.084*lean
	var tilt:=.16-lean-.129*run-.046*lag-.126*brake+.012*inhale
	if torch:tilt-=.38
	var handle:=Vector3(.31+.055*run+.027*lag+.18*lower,1.,tilt-.55*lower-2.*lift).normalized()
	var edge:=Vector3(-1.005+.036*lag-.024*run,0,-1).slide(handle).normalized()
	var basis:=Basis(-handle,edge,edge.cross(handle))
	# Aim the socket at the carry target before solving the arm's reach.
	return Transform3D(basis*_wrap,palm+basis*_wrist_offset)

func elbow(side:float)->Vector3:
	return Vector3(side,-.32,.37)
