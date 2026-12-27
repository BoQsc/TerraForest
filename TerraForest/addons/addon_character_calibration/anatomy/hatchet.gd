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

var _right:Mesh

func grip_mesh(source:Mesh,_skin:RefCounted)->Mesh:
	if _right:return _right
	# The authoring rig fits the open hand once. Bind the survivor's
	# existing skin at runtime so the bake contains only the palm patch.
	# Each survivor owns its material. Do not rebind another player's skin.
	var mesh:=ResourceLoader.load(Grip.MESH,"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as ArrayMesh
	var material:=mesh.surface_get_material(0) as ShaderMaterial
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

var breath:=0.
var run:=0.
var lag:=0.
var moving:=0.
var brake:=0.
var momentum:=0.

func reset()->void:
	breath=0.
	run=0.
	lag=0.
	moving=0.
	brake=0.
	momentum=0.

func advance(dt:float,speed:float,step:float)->void:
	# Let the head trail the hand, then carry briefly past it at a stop.
	# All blends are in seconds. Only the player's gait drives the swing.
	breath=fmod(breath+1.65*dt,TAU)
	var pace:=clampf(speed/9.9,0.,1.)
	var prior:=moving
	moving=lerpf(moving,pace,1.-exp(-dt*13.))
	momentum=momentum*exp(-dt*8.)+maxf(0.,prior-moving)
	brake=lerpf(brake,momentum,1.-exp(-dt*18.))
	run=lerpf(run,smoothstep(3.,8.,speed),1.-exp(-dt*7.))
	lag=lerpf(lag,step,1.-exp(-dt*12.))

func wrist(side:float,beat:float)->Transform3D:
	if side<0.:
		var low:=Vector3(-.313,-.305,-.114)+Vector3(.013,.035,-.028)*beat*(.4+run)
		var fingers:=Vector3(-.07,-.32+.08*beat,-.94).normalized()
		var across:=Vector3(.74,.29,.29).slide(fingers).normalized()
		return Transform3D(Basis(across,fingers,across.cross(fingers)),low)
	var inhale:=sin(breath)
	var drive:=lerpf(beat,lag,.42)*(1.+run)*(1.+.092*run)
	var lift:=beat*beat-.4*absf(beat)
	var palm:=Vector3(.217,-.129,-.148)
	palm+=Vector3(.0011,.0023,-.0012)*inhale
	palm+=Vector3(.015,-.019,-.007)*run+Vector3(-.008,-.024,-.032)*brake
	palm+=Vector3(-.007,.006,-.009)*drive+Vector3(.003,.010,-.002)*lift
	var handle:=Vector3(.31+.055*run+.027*lag,1.,.16-.129*run-.046*lag-.126*brake+.012*inhale).normalized()
	var edge:=Vector3(-1.005+.036*lag-.024*run,0,-1).slide(handle).normalized()
	var basis:=Basis(-handle,edge,edge.cross(handle))
	# Aim the socket at the carry target before solving the arm's reach.
	return Transform3D(basis*_wrap,palm+basis*_wrist_offset)

func elbow(side:float)->Vector3:
	return Vector3(side,-.32,.37)
