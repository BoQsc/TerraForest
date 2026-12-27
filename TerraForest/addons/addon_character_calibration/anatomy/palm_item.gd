# SPDX-License-Identifier: 0BSD
# Local 05B grip placement and wrist poses CC0-1.0.
extends RefCounted

const Hand=preload("hand_standard.gd")
const Hatchet=preload("hatchet.gd")
const Motion=preload("tool_motion.gd")
const FACE:=Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
const UPRIGHT:=Basis(Vector3.BACK,Vector3.LEFT,Vector3.DOWN)

# Local Euler angles in degrees, then centre and longest span in mm.
# The same loose support is shared across the original inventory meshes.
const STONE:=[Hand.Form.FULL,Vector3(-90.13,-19.6,-76.27),Vector4(-4.64,77.35,-45.35,87.1)]
const BAG:=[Hand.Form.FULL,Vector3(173.82,4.95,-95),Vector4(-16.11,84,-49.15,75.85)]
const STOCK:={
	201:STONE,202:STONE,203:STONE,211:STONE,
	213:[Hand.Form.SHALLOW,Vector3(-66.51,-0.63,3.94),Vector4(3.75,90.55,-17.4,93.67)],
	220:[Hand.Form.FULL,Vector3(-79.88,19.47,99.41),Vector4(-8.8,77.75,-46.75,79.35)],
	224:[Hand.Form.CUP,Vector3(-99.06,-24.75,9.63),Vector4(2.6,78.3,-35.75,79.03)],
	225:[Hand.Form.CURLED,Vector3(-100.58,-2.92,-23.88),Vector4(2.4,75.5,-53.45,77.8)],
	226:[Hand.Form.CURLED,Vector3(-65.31,-25.01,-57.84),Vector4(0.41,78.1,-40.9,84.67)],
	227:[Hand.Form.SHALLOW,Vector3(-86.62,-19.51,-30.66),Vector4(-7.42,77.9,-35.15,84.08)],
	301:[Hand.Form.FULL,Vector3(-99.81,6.56,-5.25),Vector4(-8.63,85.15,-56.2,83.15)],
	302:[Hand.Form.FULL,Vector3(-86.75,15.68,187.38),Vector4(-3.91,86.5,-61.3,79.97)],
	303:[Hand.Form.CURLED,Vector3(-92.25,-4.05,-24.71),Vector4(2.26,83.4,-46.25,85.75)],
	304:[Hand.Form.FULL,Vector3(-60.87,-23.21,96.22),Vector4(-12.56,87.8,-47.85,85.88)],
	305:[Hand.Form.CURLED,Vector3(-83.49,40.54,161.38),Vector4(3.91,79.4,-60.7,75.53)],
	306:[Hand.Form.FULL,Vector3(-71.41,-4.28,-171.5),Vector4(-14.18,81.75,-62.35,80.67)],
	601:[Hand.Form.CUP,Vector3(-105.56,16.03,97.21),Vector4(-3.71,70.9,-39.7,72.15)],
}
# Pinch the stem at its base. The flower meshes contain three stalks.
const STEMS:={
	204:Vector3(-19.,90.3,-48.3),206:Vector3(-20.,88.7,-46.8),
	207:Vector3(-20.,88.7,-45.9),208:Vector3(-20.,88.7,-45.9),
	209:Vector3(-20.,87.,-50.),212:Vector3(-20.,88.,-50.),
}

var bail:=false
var palm_up:=true
var verb:=""
var item:=0
var form:=Hand.Form.CUP
var _rest:RefCounted
var _hand:Hand
var _run:=0.
var _breath:=0.
var _draw:=0.
var _step:=0.
var hold:=Vector3.ZERO
var rim:=Vector3.ZERO
var radius:=0.
var bite_depth:=0.
var _turn:=Basis.IDENTITY
var page_frame:=Basis.IDENTITY
var page_size:=Vector3.ZERO
var _rest_position:=Vector3.ZERO
var _rest_axis:=Vector3.ZERO

func prepare(c:Node)->void:
	_rest=c.study_hands.rest
	_hand=c.study_hands.right_hand()

func grip_mesh(_source:Mesh,_skin:RefCounted)->Mesh:
	return _hand.posed(form,item)

# The bottle and stem bundles use the shaft grip. Other supplies register against
# the curved fingers and opposing thumb of the same hand, in wrist space.
func fit(visual:MeshInstance3D,span:float,action:String,draw:bool,id:int)->void:
	item=id
	verb=action
	palm_up=verb!="drink" and id!=205 and id!=210
	var bounds:=visual.mesh.get_aabb()
	var scale:=span/maxf(.001,bounds.get_longest_axis_size())
	var centre:=bounds.get_center()
	var axes:=FACE
	var roll:=.38
	_rest_position=Vector3(.229,-.157,-.262)
	_rest_axis=Vector3(-.72,.046,-.83)
	if not palm_up:
		form=Hand.Form.AXE
		axes=Hatchet.shaft_frame()
		hold=Hatchet.SOCKET
		# Seat the bottle clear of the web without modifying the axe fist.
		if id==230 and Hand.fitted:hold.y+=.002
		centre.y=bounds.position.y+bounds.size.y*.396
		if id==205 or id==210:
			# Short grass and twigs have multiple stems. Gather them up at
			# the index end of the handle grip.
			hold+=axes.y*.026
			centre.y=bounds.position.y
	elif id==219:
		# Thumb on the near lip, index and middle underneath. The other
		# fingers keep the open reference curl outside the corner.
		form=Hand.Form.CORNER
		var support:=Basis(Vector3.BACK,.12)*Basis(Vector3.LEFT,.32)
		axes=support*Basis(Vector3.FORWARD,deg_to_rad(9.81))*FACE*Basis(Vector3.UP,PI/2.)
		scale=.82
		hold=Vector3(-.034,.068,-.01572)+support*Vector3(-.00933,.081,-.000033)
		centre=Vector3(0,bounds.position.y,0)
		roll=.15
		_rest_position=Vector3(.197,-.081,-.205)
		_rest_axis=Vector3(-.66,-.13,-.76)
	elif id==217:
		form=Hand.Form.CYLINDER
		axes=Basis(Vector3.FORWARD,deg_to_rad(8.))*Basis(Vector3.UP,deg_to_rad(12.))*UPRIGHT
		scale=.07134/bounds.size.y
		hold=Vector3(-.012,.0885,-.04878)
		roll=1.72
		_rest_position=Vector3(.208,-.110,-.236)
		_rest_axis=Vector3(-.59,.18,-.82)
	elif id==229:
		form=Hand.Form.ROUND
		scale=.08554/bounds.size.y
		roll=1.84
		axes=Basis(Vector3.FORWARD,deg_to_rad(33.))*Basis(Vector3.UP,.71+deg_to_rad(30.))*FACE
		hold=Vector3(-.015,.092,-.04683)
		centre.y=bounds.position.y+.40*bounds.size.y
		_rest_position=Vector3(.209,-.092,-.234)
		_rest_axis=Vector3(-.53,.174,-.85)
	elif id==218:
		form=Hand.Form.WIDE
		scale=.1322/bounds.size.x
		axes=Basis(Vector3.FORWARD,deg_to_rad(4.06))*Basis(Vector3.UP,deg_to_rad(14.69))*Basis(Vector3.RIGHT,deg_to_rad(.09))*FACE
		hold=Vector3(.00128,.087,-.04497)
		_rest_position=Vector3(.210,-.089,-.235)
		_rest_axis=Vector3(-.61,.189,-.79)
		roll=1.906

	elif action=="read":
		form=Hand.Form.THIN_EDGE if id==215 else Hand.Form.THICK_EDGE
		# Tilt the page against curled fingertips. The thumb pad overlaps
		# the near corner while the other hand can reach the free edge.
		page_frame=Basis(Vector3.BACK,.12)*Basis(Vector3.LEFT,.32)
		var book_trial:=id!=215 and OS.get_cmdline_user_args().has("--rest-grip")
		if book_trial:page_frame=Basis(Vector3.BACK,.12)*Basis(Vector3.LEFT,.35055)*Basis(Vector3.BACK,.68)
		axes=page_frame*FACE
		if id!=215:axes.y*=.016/(scale*bounds.size.y)
		page_size=bounds.size*scale
		page_size.y*=axes.y.length()
		var corner:=Vector3(-.034,.068,-.01572)
		if book_trial:corner=Vector3(-.02611,.07352,-.01442)
		hold=corner+axes*(bounds.size*scale*.5)
		_rest_position=Vector3(.191,-.151,-.228)
		_rest_axis=Vector3(-.52,.40,-.84)
		roll=1.16 if id==215 else 1.06
		if book_trial:
			_rest_position=Vector3(.235,-.123,-.219)
			_rest_axis=Vector3(-.6565,-.0121,-.7542)
			roll=1.2334
	elif STEMS.has(id):
		form=Hand.Form.STEM
		axes=UPRIGHT
		hold=STEMS[id]*.001
		centre.y=bounds.position.y
		_rest_axis=Vector3(-.685,.13,-.723)
		_rest_position=Vector3(.204,-.130,-.227)
		roll=1.65
	else:
		var profile:Array=STOCK.get(id,BAG)
		form=profile[0]
		var spin:Vector3=profile[1]*(PI/180.)
		axes=Basis(Vector3.BACK,spin.z)*Basis(Vector3.UP,spin.y)*Basis(Vector3.RIGHT,spin.x)
		var fit:Vector4=profile[2]
		scale=fit.w*.001/maxf(.001,bounds.get_longest_axis_size())
		hold=Vector3(fit.x,fit.y,fit.z)*.001
		# Narrow pieces must sit in front of the finger roots.
		if Hand.fitted and id==213:hold+=Vector3(0,-.00185,-.00118)
		if Hand.fitted and id==224:hold+=Vector3(0,-.00262,-.0011)
		if id==227 and Hand.fitted:
			# The lower rod otherwise cuts across the root of the thumb.
			var swivel:=Vector3(11.49,-2.02,7.36)
			axes=Basis(swivel.normalized(),deg_to_rad(swivel.length()))*axes
			hold+=Vector3(.0056,-.00334,-.00355)
		if id in [221,222,223,228]:
			_rest_position=Vector3(.208,-.111,-.221)
			_rest_axis=Vector3(-.64,.204,-.79)
			roll=1.92
		else:
			_rest_axis=Vector3(-.633,.162,-.79)
			_rest_position=Vector3(.217,-.135,-.238)
			roll=.68
	_turn=Basis(Vector3.UP,-roll)
	axes=axes.scaled(Vector3.ONE*scale)
	visual.transform=Transform3D(axes,hold-axes*centre)
	rim=hold+axes.y*(bounds.end.y-centre.y)
	radius=.5*maxf(bounds.size.x,bounds.size.z)*scale
	# The stem extends beyond the flesh. Register the whole fruit relative
	# to the bite point, retaining the radius of the flesh for the full rig.
	bite_depth=radius*1.16
	if id==229:bite_depth=maxf(bite_depth,(bounds.end.y-centre.y)*scale)
	_draw=1. if draw else 0.

func frame(fingers:Vector3)->Basis:
	return up_frame(fingers)*_turn

func reset(_item:int)->void:
	_breath=0.
	_run=0.
	_draw=0.
	_step=0.

func advance(dt:float,speed:float,step:float,grounded:=true)->void:
	_breath=fmod(_breath+dt*1.83,TAU)
	_run=move_toward(_run,smoothstep(3.,7.,speed),dt*4.)
	_draw=maxf(0.,_draw-dt*3.35)
	_step=lerpf(_step,step if grounded else 0.,1.-exp(-dt*12.))

static func up_frame(fingers:Vector3)->Basis:
	var y:=fingers.normalized()
	var x:=y.cross(Vector3.DOWN).normalized()
	return Basis(x,y,x.cross(y))

func wrist(side:float,beat:float)->Transform3D:
	if side<0.:return _rest.wrist(side,beat)
	var drop:=smoothstep(0.,1.,_draw)
	var sway:=beat*.45+_step*.55
	var offset:=Vector3(-.007,.005,-.009)*sway*(1.+_run)+Vector3(0,.002*sin(_breath),0)
	offset+=Vector3(.028,-.043,.006)*_run+Vector3(.046,-.25,.04)*drop
	if not palm_up:
		return Motion.frame(Vector3(.177,-.119,-.274)+offset,Vector3(.16,1.,-.12),Vector3(-.64,0.,-1.))
	return Transform3D(frame(_rest_axis+Vector3.UP*(.023*sway)),_rest_position+offset)

func elbow(side:float)->Vector3:
	if side<0.:return Vector3(-.077,.30,.96)
	return Vector3(side,-.4,.31)
