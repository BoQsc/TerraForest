# SPDX-License-Identifier: 0BSD
# Original performance curves CC0-1.0. Optical frame, metres, seconds.
extends RefCounted

const Seat = preload("hatchet.gd")
const NAMES := ["Original","A   Overhead","B   Crosscut","C   Heave"]
const OVER := 1
const CUT := 2
const HEAVE := 3
var style := 0
var previous := false
var align_tools := false
var yaw := 0.
var ready:Transform3D
var gather:Transform3D
var crest:Transform3D
var miss:Transform3D
var clear:Transform3D
var one:Transform3D
var across:Transform3D
var withdraw:Transform3D
var start := 0.
var peak := 0.
var lag := 0.
var turn := 0.

static func shaft(at:Vector3,handle:Vector3,edge:Vector3) -> Transform3D:
	var y := handle.normalized()
	var x := edge.slide(y).normalized()
	return Transform3D(Basis(x,y,x.cross(y)),at)

static func hand(at:Vector3,handle:Vector3,edge:Vector3) -> Transform3D:
	var palm := shaft(at,handle,edge).basis*Seat.shaft_frame().transposed()
	return Transform3D(palm,at-palm*Seat.SOCKET)

func next_style() -> int:
	match style:
		HEAVE:return OVER
		OVER:return 0
		_:return HEAVE

func select(index:int) -> void:
	style = index
	yaw = 0.
	match style:
		OVER:
			# From a low guard, lead with the elbows and bring the head
			# over the right brow. Turn the point down late.
			start = .17
			peak = .61
			lag = .073
			turn = .30
			ready = shaft(Vector3(-.097,-.219,-.251),Vector3(.66,.53,-.51),Vector3(-.28,-.04,-1.))
			gather = shaft(Vector3(-.065,-.261,-.221),Vector3(.78,.43,-.44),Vector3(.02,-.31,-1.))
			crest = shaft(Vector3(.004,-.043,-.254),Vector3(.44,.9,.13),Vector3(-.29,.34,-1.))
			miss = shaft(Vector3(-.192,-.317,-.242),Vector3(.45,-.22,-.86),Vector3(-.73,-.84,-.35))
			clear = shaft(Vector3(-.144,-.264,-.172),Vector3(.79,.18,-.56),Vector3(-.23,-.52,-1.))
			one = hand(Vector3(.158,.129,-.211),Vector3(.04,.93,.58),Vector3(-.54,.18,-1.))
			across = hand(Vector3(.067,-.212,-.335),Vector3(-.33,.16,-1.),Vector3(-.54,-1.,-.12))
		CUT:
			# Flare away from the sight, coil across the right shoulder,
			# then unwind diagonally and catch the weight on the left.
			start = .21
			peak = .53
			lag = .10
			turn = .44
			ready = shaft(Vector3(-.084,-.186,-.233),Vector3(.76,.38,-.50),Vector3(-.17,-.09,-1.))
			gather = shaft(Vector3(-.118,-.224,-.279),Vector3(.81,.17,-.57),Vector3(-.28,-.43,-1.))
			crest = shaft(Vector3(.083,-.065,-.244),Vector3(.86,.53,.18),Vector3(.18,.42,-1.))
			miss = shaft(Vector3(-.234,-.259,-.228),Vector3(.19,.035,-.98),Vector3(-1.,-.53,-.26))
			clear = shaft(Vector3(-.19,-.254,-.193),Vector3(.72,.24,-.64),Vector3(-.52,-.30,-1.))
			one = hand(Vector3(.344,.042,-.193),Vector3(.91,.55,.31),Vector3(.03,-.33,-1.))
			across = hand(Vector3(-.083,-.12,-.345),Vector3(-.85,.13,-.51),Vector3(-.77,-.32,-1.))
		HEAVE:
			# Sink into a low scoop, draw the wrists back and shoulder
			# the weight. Hands reverse while the steel is still rising.
			start = .265
			peak = .68
			lag = .062
			turn = .36
			ready = shaft(Vector3(-.138,-.182,-.27),Vector3(.81,.42,-.45),Vector3(-.29,.19,-1.))
			gather = shaft(Vector3(-.176,-.308,-.293),Vector3(.743,.25,-.61),Vector3(-.54,-.58,-.87))
			crest = shaft(Vector3(-.039,-.005,-.303),Vector3(.79,.59,.22),Vector3(.05,.49,-1.))
			miss = shaft(Vector3(-.211,-.33,-.212),Vector3(.42,-.15,-.88),Vector3(-.81,-.62,-.34))
			clear = shaft(Vector3(-.088,-.292,-.161),Vector3(.87,.3,-.48),Vector3(.16,-.37,-1.))
			one = hand(Vector3(.216,.084,-.144),Vector3(.37,.84,.48),Vector3(-.33,.1,-1.))
			across = hand(Vector3(.019,-.189,-.296),Vector3(-.61,.12,-.91),Vector3(-.77,-.68,-.46))
	if style:withdraw = hand(Vector3(.219,-.17,-.199),Vector3(.29,.83,-.35),Vector3(-.67,-.23,-1.))

# The shoulders lead the two hands, which in turn lead the working end.
# All curves use the real tool's contact and finish marks.
func _wind(hold:Transform3D,low:Transform3D,high:Transform3D,bite:Transform3D,t:float) -> Transform3D:
	var draw := smoothstep(0.,start+.065,t)
	var rise := smoothstep(start-.055,peak,t)
	var roll := smoothstep(start-.015,peak+lag,t)
	var drive := clampf((t-peak)/(1.-peak),0.,1.)
	var cut := clampf((t-peak-lag)/(1.-peak-lag),0.,1.)
	var v := drive*drive*(1.9-.9*drive)
	var w := cut*cut*(1.56-.56*cut)
	var target := hold.interpolate_with(low,draw)
	target.origin = target.origin.lerp(high.origin,rise).lerp(bite.origin,v)
	target.basis = target.basis.slerp(high.basis,roll).slerp(bite.basis,w)
	var bow := sin(PI*v)
	target.origin += Vector3(.057 if style==CUT else .018,.052 if style==HEAVE else .029,-.063)*bow
	target.origin += Vector3(.036 if style!=OVER else .008,-.013,.028)*sin(PI*rise)
	yaw = -turn*smoothstep(.03,peak-.03,t)+(turn+.32)*smoothstep(peak-.06,1.08,t)
	return target

func _recover(hold:Transform3D,bite:Transform3D,past:Transform3D,out:Transform3D,u:float,hit:int) -> Transform3D:
	var result := bite
	var pull := .0
	if hit==1:
		var kick := sin(45.*u)*exp(-14.*u)
		result.origin += Vector3(.003,.019,.027)*kick
		result.basis = Basis(Vector3.RIGHT,.063*kick)*result.basis
		pull = smoothstep(.085,.44,u)
	elif hit==2:
		result = bite.interpolate_with(past,.118*(1.-pow(1.-minf(1.,u/.092),2.)))
		pull = smoothstep(.185,.51,u)
		result.origin.z += .05*sin(PI*pull)
	else:
		var follow := 1.-pow(1.-minf(1.,u/(.33 if style==CUT else .29)),1.78)
		result = bite.interpolate_with(past,follow)
		pull = smoothstep(.24,.65,u)
	result = result.interpolate_with(out,pull)
	var regain := smoothstep(.47 if hit else .56,1.,u)
	result = result.interpolate_with(hold,regain)
	result.origin += Vector3(.027,.017,-.015)*sin(PI*regain)
	var torque := .32 if hit else (.54 if style==CUT else .43)
	yaw = lerpf(.29,torque,smoothstep(0.,.26,u))*(1.-smoothstep(.21,.93,u))
	return result

func heavy(hold:Transform3D,bite:Transform3D,t:float,mark:float,end:float,response:int) -> Transform3D:
	if t<mark:return _wind(hold,gather,crest,bite,t/mark)
	return _recover(hold,bite,miss,clear,(t-mark)/(end-mark),response)

# Small weight transfer relative to the lens. Keep mouse aim untouched
# and cross neutral at the strike so the screen ray stays calibrated.
func transfer(view:Camera3D,t:float,mark:float,end:float,stopped:bool,item:int) -> void:
	var phase := t/mark
	var dip := sin(PI*clampf(phase/(start+.14),0.,1.))
	var rise := smoothstep(start-.04,peak,phase)*(1.-smoothstep(peak,.98,phase))
	var after := clampf((t-mark)/(end-mark),0.,1.)
	var settle := sin(PI*smoothstep(.02,.74,after))*(.36 if stopped else 1.)
	var weight := 1. if item in [1,2] else (.18 if item==4 else .6)
	view.h_offset += weight*((.019 if style==CUT else .009)*rise-.013*settle)
	view.v_offset += weight*((.013 if style==OVER else .007)*rise-(.018 if style==HEAVE else .006)*dip-.015*settle)

func single(base:Transform3D,bite:Transform3D,t:float,mark:float,end:float,hit:bool,item:int,hard_stop:=false) -> Transform3D:
	var high := one
	var through := across
	var low := base
	low.origin += Vector3(.004,-.034 if style!=HEAVE else -.083,.027)
	var contact := bite
	var out := withdraw
	if item==2 and not previous:
		# Keep the edge on the sight at contact. Recover outside the
		# aim line and lift the rear of the handle clear of the border.
		low.origin = base.origin+Vector3(.013,-.042 if style==HEAVE else -.023,.008)
		high.origin += Vector3(.016,.01,-.025)
		through = hand(Vector3(.119,-.134,-.33),Vector3(-.401,.15,-.88),Vector3(-.68,-.79,-.41))
		out = hand(Vector3(.222,-.124,-.237),Vector3(.36,.86,-.33),Vector3(-.55,-.16,-1.))
	if item==5:
		# Draw the shovel back by the hip and drive its blade forward.
		high = hand(Vector3(.27,-.128 if style!=OVER else -.034,-.105),Vector3(.34,.42,-.94),Vector3(-.42,-.9,-.08))
		high.origin += Vector3(.078 if style==CUT else 0.,-.044 if style==HEAVE else 0.,0.)
		contact = hand(Vector3(.123,-.107,-.387),Vector3(-.31,.27,-.98),Vector3(-.25,-1.,-.36))
		through = hand(Vector3(.084,-.155,-.39),Vector3(-.53,.1,-.97),Vector3(-.58,-.85,-.37))
	if align_tools:
		# Aim the working end after wrist flexion has been limited by the
		# sleeve solver. Move the whole shaft with the original hand fit.
		match item:
			3:
				contact = hand(Vector3(.145,-.097,-.37),Vector3(-.41,.77,-.32),Vector3(-.54,-.58,-1.))
			4:
				# Six ticks only. A compact forward tap needs no overhead windup.
				high = base
				high.origin += Vector3(.009,.011,.024)
				contact = hand(Vector3(.104,-.126,-.35),Vector3(-.49,.78,-.31),Vector3(-.54,-.58,-1.))
				through = contact
				through.origin += Vector3(-.024,-.027,-.023)
				out = base
			5:
				contact = hand(Vector3(.113,-.077,-.348),Vector3(-.41,.76,-.70),Vector3(-.48,-.64,-.83))
				through = hand(Vector3(.092,-.107,-.37),Vector3(-.48,.63,-.83),Vector3(-.48,-.69,-.88))
				out = hand(Vector3(.196,-.125,-.24),Vector3(-.13,.77,-.68),Vector3(-.5,-.51,-.89))
				high = high.interpolate_with(out,.42)
	if align_tools and item==4 and t<mark:
		var phase := t/mark
		yaw = .32*phase*phase
		return base.interpolate_with(high,smoothstep(0.,.26,phase)).interpolate_with(contact,phase*phase)
	var response := 1 if hard_stop else (2 if hit else 0)
	var target := _wind(base,low,high,contact,t/mark) if t<mark else _recover(base,contact,through,out,(t-mark)/(end-mark),response)
	var amount := .36 if item==4 and not align_tools else (.83 if item==6 else 1.)
	yaw *= amount
	return base.interpolate_with(target,amount)
