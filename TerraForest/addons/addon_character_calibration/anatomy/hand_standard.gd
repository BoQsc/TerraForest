# SPDX-License-Identifier: 0BSD
# One right-hand rig per survivor. The open reference is current 05B.
# The closed reference is the fitted axe. Poses reuse the 05B mesh.
# Joint angles CC0-1.0, local +Y follows the fingers, +X crosses the palm.
extends RefCounted

const Fit=preload("index_fit.gd")
const Rest=preload("hand_rest.gd")
enum Form { CYLINDER, ROUND, WIDE, THICK_EDGE, THIN_EDGE, CUP, FULL, SHALLOW, CURLED, STEM, EMPTY, AXE, CORNER }

# Degrees relative to the live 05B shape. Each finger has flexion at the
# knuckle and two phalangeal joints, then spread. The last row is the
# thumb's opposition, flexion, approach towards the index and tip bend.
const EDGE:=[
	Vector4(-4,-13,7.06,-3),Vector4(-16,-30,15.91,-.91),
	Vector4(-28,-35.81,21.5,2.69),Vector4(-22.81,-41,20.94,4.19)]
const JOINTS:=[
	[Vector4(14,10,20.12,0),Vector4(0,10,0.12,-2.58),
	 Vector4(-14,10,5.75,1.27),Vector4(-13.34,-0.94,7.31,1.64),Vector4(40.84,11.86,-30.55,12.12)],
	[Vector4(0,20,12.94,1.83),Vector4(0,0,-11.56,-1.08),
	 Vector4(-13.78,0,26.69,1.64),Vector4(18.59,13.75,9.19,0.75),Vector4(36,21,-21.05,19.06)],
	[Vector4(11.38,9.06,49.69,-3.05),Vector4(0.22,0,9.69,0.61),
	 Vector4(-14,0,-0.81,1.88),Vector4(-14,-10,-8,-1.59),Vector4(59.57,11.86,-39.53,24.2)],
	[EDGE[0],EDGE[1],EDGE[2],EDGE[3],Vector4(36,-31.88,17.81,25.75)],
	[EDGE[0],EDGE[1],EDGE[2],EDGE[3],Vector4(34,-15,-7.44,12.25)],
	[Vector4(27,31,13,-2),Vector4(18,10,9,-.6),
	 Vector4(13,6,9,1),Vector4(16,8,14,2),Vector4(42,16,5,21)],
	[Vector4(20,17,17.1,1),Vector4(0,9,14,-.4),
	 Vector4(-11,3,12,-2),Vector4(-8,10,5,1),Vector4(42,27,-28,20)],
	[Vector4(12,16,4,-3),Vector4(0,-3,8,-.4),
	 Vector4(-3,-7,8,1),Vector4(0,1,7,2),Vector4(23,11,21,10)],
	[Vector4(19,25,19,-3),Vector4(2,11,15,-.5),
	 Vector4(1,6,2,.75),Vector4(1,6,8,1),Vector4(41,20,-16,18)],
	[Vector4(32,34,32,1),Vector4(36,21,18,-1),
	 Vector4(35,21,12,-2),Vector4(41,20,11,-4),Vector4(52,0,23,24)]]

# Rotate the thumb metacarpal from the heel. The soft base shares this
# motion with the adjoining palm, keeping the joint out of the opening.
const BASE:=[Vector2(21.94,39.14),Vector2(25.61,29),Vector2(6.79,49.8),
	Vector2(13.19,32.),Vector2(62.,8.), Vector2(9,27),Vector2(29.5,41),
	Vector2(0,8),Vector2(29,34)]
const ROLL:=[-14.,-7.25,-16.75,-30.,-39.]
const HEEL:=Vector3(-.035,.036,-.004)
var _study:=OS.get_cmdline_user_args().has("--rest-grip")
static var fitted:="--rest-grip" in OS.get_cmdline_user_args() and "--grip-fit" in OS.get_cmdline_user_args()
var _bread:=fitted or (_study and OS.get_cmdline_user_args().has("--bread-grip"))
var _web:=PackedInt32Array()
var _weights:=PackedFloat32Array()

var empty:Mesh
var axe:Mesh
var _arrays:Array
var _cache:Dictionary={}
var _digits:Array[Phalanges]=[]
var _splits:=PackedInt32Array()

# Recover the five chains once from the actual mesh. Preserve its relaxed
# joint angles, the broad thumb web and the offset of every nail.
class Phalanges:
	var pivot:=PackedVector3Array()
	var along:=PackedFloat32Array([0.])
	var start:int
	var step:int
	var thumb:bool

	func _init(bind:PackedVector3Array,end:int,digit:int)->void:
		thumb=digit==4
		var index:=digit==0
		start=end+Fit.ROOT+1 if index else end-(5-digit)*Rest.DIGIT
		step=Fit.STRIDE if index else Fit.ROOT
		var last:=Fit.PROFILE.size()-1 if index else Rest.SECTIONS.size()-1
		for k in last+1:
			var count:=1 if k==last else (Fit.SIDES if index else step)
			var centre:=Vector3.ZERO
			for i in count:centre+=bind[start+k*step+i]
			pivot.append(centre/count)
			if k:along.append(along[-1]+pivot[k].distance_to(pivot[k-1]))
		for k in last+1:along[k]/=along[last]

	func turn(a:Vector4,t:float)->Basis:
		if thumb:
			var root:=smoothstep(0.,.44,t)
			return Basis(Vector3.FORWARD,a.z*smoothstep(.22,.58,t))*Basis(Vector3.LEFT,a.y*root) \
				*Basis(Vector3.DOWN,a.x*root+a.w*smoothstep(.58,.78,t))
		var curl:=a.x*smoothstep(0.,.18,t)+a.y*smoothstep(.28,.50,t)+a.z*smoothstep(.61,.8,t)
		return Basis(Vector3.FORWARD,a.w*smoothstep(0.,.20,t))*Basis(Vector3.LEFT,curl)

	func bend(a:Vector4,points:PackedVector3Array,normals:PackedVector3Array,base:=Vector2.ZERO,twist:=0.)->void:
		var root:=Basis(Vector3.LEFT,base.y)*Basis(Vector3.DOWN,base.x)
		var centre:=HEEL+root*(pivot[0]-HEEL)
		# The first section is locked to the undeformed web. Rotate each
		# bone from its parent so closing a finger cannot shorten it.
		for k in range(1,pivot.size()):
			centre+=turn(a,.5*(along[k-1]+along[k]))*(root*(pivot[k]-pivot[k-1]))
			var rot:=turn(a,along[k])
			if thumb:
				var fall:=.21+.79*smoothstep(0.,.44,along[k])
				rot=rot*Basis(Vector3.LEFT,base.y*fall)*Basis(Vector3.DOWN,base.x*fall)
				if twist!=0.:
					# Opposition turns the pad toward the page. Distribute
					# rotation down the thumb without displacing its end.
					var axis:=(pivot[mini(k+1,pivot.size()-1)]-pivot[k-1]).normalized()
					rot=rot*Basis(axis,twist*smoothstep(.06,.77,along[k]))
			for j in (1 if k==pivot.size()-1 else step):
				var i:=start+k*step+j
				points[i]=centre+rot*(points[i]-pivot[k])
				normals[i]=rot*normals[i]

func _init(current:Mesh,fitted:Mesh,layout:Fit.GripSkin)->void:
	empty=current
	axe=fitted
	var count:=layout.vertex_count
	_arrays=empty.surface_get_arrays(0)
	var points:PackedVector3Array=_arrays[Mesh.ARRAY_VERTEX]
	var end:=count-Fit.FREE
	for i in range(end-4*Rest.DIGIT):
		var p:=points[i]
		var w:=smoothstep(.017,.041,-p.x)*smoothstep(.006,.031,p.y)*(1.-smoothstep(.048,.078,p.y))
		if w>.001:
			_web.append(i)
			_weights.append(w)
	for i in 5:_digits.append(Phalanges.new(points,end,i))
	# Follow the exact UV cuts from the fit, even when two posed vertices
	# coincide. The index seams precede the thumb and palm duplicates.
	var split:=points.size()-layout.duplicates.size()-layout.index_sources.size()
	for source in layout.index_sources:
		_splits.append(split)
		_splits.append(source)
		split+=1
	# The shaft grip uses the original index layout. Undo its index offset.
	for original in layout.duplicates:
		var source:=original-Fit.FREE if original>=count-Rest.DIGIT else original
		_splits.append(split)
		_splits.append(source)
		split+=1
	# The rest shader's idle drag would bend posed fingers a second time.
	var colors:PackedColorArray=_arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		if colors[i].a<1.:colors[i].a=1.
	_arrays[Mesh.ARRAY_COLOR]=colors
	_use_axe_palm(count,points.size())

# Read the fitted palm and thumb saddle from the axe itself. The whole
# part of U is shaft-specific shadow, so intermediate poses use neutral
# exposure. Keep its seam sign, atlas coordinates and blend weights.
func _use_axe_palm(count:int,vertex_count:int)->void:
	var baked:PackedVector2Array=axe.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var chart:=PackedVector2Array()
	chart.resize(vertex_count)
	chart.fill(Vector2(255.5,.25))
	var thumb:=count-Rest.DIGIT
	var palm_end:=count-5*Rest.DIGIT
	for i in palm_end+5*Fit.ROOT:
		var j:=i if i<palm_end else thumb+i-palm_end
		var uv:=baked[j]
		uv.x=signf(uv.x)*(255.+fposmod(absf(uv.x),1.))
		# 05B replaces the index after its first ring. The thumb and
		# additional vertices at texture seams follow that change.
		chart[j if i<palm_end else j-Fit.FREE]=uv
	for i in range(0,_splits.size(),2):chart[_splits[i]]=chart[_splits[i+1]]
	_arrays[Mesh.ARRAY_TEX_UV2]=chart

# Trail bread. The low saddle and the skin of the palm share the load.
# Pose data in 05B bind space (CC0-1.0). Each entry moves an existing palm
# vertex by millimetres and supplies its averaged skin normal after flexion.
# First link is the offset of the root in mm. The others are unit directions.
# Rotate whole sections about those joints to retain the pad, nail and UVs.
const SADDLE:=[
	560,561,562,563,564,595,596,597,598,599,600,601,602,603,604,605,
	634,635,636,637,638,639,640,641,642,643,644,645,646,673,674,675,
	676,677,678,679,680,681,682,683,709,710,711,712,713,714,715,716,
	717,718,719,746,747,748,749,750,751,752,753,754,755,783,784,785,
	786,787,788,789,790,791,792,793,794,824,825,826,827,828,829,830]
const SADDLE_OFFSET:=[
	Vector3(1.793,-.296,-1.56),Vector3(.86,-.409,-1.09),Vector3(.529,-.23,-.735),
	Vector3(.322,-.172,-.291),Vector3(.186,-.28,.051),Vector3(-.011,-.038,-.039),
	Vector3(-.02,-.091,-.081),Vector3(-.026,-.17,-.717),Vector3(.613,-.674,-.863),
	Vector3(1.142,-.926,-1.277),Vector3(2.146,-3.564,-3.637),Vector3(2.096,-1.806,-3.07),
	Vector3(2.318,-.901,-2.763),Vector3(2.372,-.445,-1.472),Vector3(1.274,-.626,-.23),
	Vector3(.493,-.219,.135),Vector3(-.035,-.089,-.174),Vector3(-.949,-.193,-1.903),
	Vector3(-1.93,.431,-6.163),Vector3(-.026,-1.558,-5.133),Vector3(2.03,-3.961,-4.862),
	Vector3(3.246,-4.682,-4.5),Vector3(9.101,-6.519,-8.564),Vector3(8.626,-5.545,-7.853),
	Vector3(7.941,-4.083,-6.164),Vector3(6.639,-2.776,-3.429),Vector3(3.938,-1.116,-1.292),
	Vector3(1.675,-.207,-.036),Vector3(.642,.069,-.08),Vector3(-.072,-.158,-.577),
	Vector3(-.207,-.607,-2.107),Vector3(-.326,-1.152,-4.174),Vector3(-.026,-2.283,-8.456),
	Vector3(10.759,-7.26,-9.086),Vector3(11.617,-7.719,-9.192),Vector3(10.866,-6.314,-7.341),
	Vector3(9.058,-4.581,-3.442),Vector3(4.761,-1.044,-.694),Vector3(1.617,.38,-.023),
	Vector3(.622,.14,-.148),Vector3(-.02,-.044,-.225),Vector3(-.14,-.422,-1.797),
	Vector3(-.309,-1.063,-3.958),Vector3(-.282,-2.102,-6.417),Vector3(.773,-3.936,-9.809),
	Vector3(11.2,-8.333,-8.05),Vector3(10.488,-7.569,-6.364),Vector3(9.027,-6.091,-4.957),
	Vector3(7.525,-4.389,-2.318),Vector3(2.126,-.123,-.364),Vector3(.732,.161,.087),
	Vector3(-.019,-.066,-.316),Vector3(-.13,-.492,-2.25),Vector3(-.613,-1.264,-4.484),
	Vector3(-.419,-2.476,-7.183),Vector3(1.658,-4.275,-9.068),Vector3(9.697,-5.712,-4.829),
	Vector3(4.633,-3.605,-2.915),Vector3(2.938,-3.466,-3.235),Vector3(1.373,-1.584,-1.805),
	Vector3(.414,.011,-.654),Vector3(-.01,-.056,-.242),Vector3(.127,-.251,-1.973),
	Vector3(-.115,-.673,-2.977),Vector3(.145,-1.295,-4.961),Vector3(2.375,-3.658,-7.541),
	Vector3(4.21,-4.162,-7.098),Vector3(5.975,-4.967,-6.249),Vector3(8.202,-5.019,-5.802),
	Vector3(3.569,-1.223,.844),Vector3(.018,-.226,-.351),Vector3(.007,-.093,-.144),
	Vector3(.002,-.029,-.044),Vector3(-.002,-.01,-.046),Vector3(-.005,-.03,-.145),
	Vector3(-.009,-.077,-.316),Vector3(1.969,-.858,-2.652),Vector3(1.383,-1.439,-2.508),
	Vector3(2.57,-1.678,-1.902),Vector3(3.738,-1.967,-.283)]
const SADDLE_NORMAL:=[
	Vector3(-.4628,-.5471,-.6974),Vector3(-.2997,-.476,-.8268),Vector3(-.1899,-.3968,-.8981),
	Vector3(-.0875,-.3231,-.9423),Vector3(.0162,-.2421,-.9701),Vector3(-.5089,-.1134,.8533),
	Vector3(-.6978,-.1523,.6999),Vector3(-.9071,-.2854,.3092),Vector3(-.9077,-.4192,-.0192),
	Vector3(-.7702,-.5333,-.3498),Vector3(-.2166,-.6831,-.6974),Vector3(-.0995,-.5345,-.8393),
	Vector3(-.0275,-.4359,-.8996),Vector3(.1003,-.3487,-.9318),Vector3(.2071,-.2542,-.9447),
	Vector3(.2643,-.1543,-.952),Vector3(-.4309,-.0956,.8973),Vector3(-.6153,-.1097,.7806),
	Vector3(-.8185,-.2278,.5274),Vector3(-.8585,-.4659,.2143),Vector3(-.7641,-.6382,-.0947),
	Vector3(-.5505,-.7292,-.4063),Vector3(.2913,-.4605,-.8385),Vector3(.1545,-.3338,-.9299),
	Vector3(.2059,-.2297,-.9512),Vector3(.3964,-.1326,-.9084),Vector3(.5249,-.0364,-.8504),
	Vector3(.52,.021,-.8539),Vector3(.4293,.0482,-.9019),Vector3(-.3954,-.0272,.9181),
	Vector3(-.55,-.0317,.8346),Vector3(-.6916,-.0576,.7199),Vector3(-.8073,-.0491,.5881),
	Vector3(.5102,-.0398,-.8591),Vector3(.2499,.0528,-.9668),Vector3(.2903,.1299,-.9481),
	Vector3(.4646,.1866,-.8656),Vector3(.4981,.2255,-.8373),Vector3(.4579,.2142,-.8628),
	Vector3(.3693,.1677,-.914),Vector3(-.2926,.0659,.954),Vector3(-.4676,.0477,.8826),
	Vector3(-.6013,.0234,.7987),Vector3(-.7258,.0038,.6878),Vector3(-.8325,.0412,.5525),
	Vector3(.5645,.2487,-.7871),Vector3(.1823,.3113,-.9327),Vector3(.1714,.3217,-.9312),
	Vector3(.2681,.3251,-.9069),Vector3(.26,.3041,-.9165),Vector3(.2414,.2627,-.9342),
	Vector3(-.2818,.1068,.9535),Vector3(-.4381,.065,.8966),Vector3(-.5859,.0109,.8103),
	Vector3(-.7494,-.0047,.662),Vector3(-.8801,.0589,.4712),Vector3(-.2414,.3769,-.8942),
	Vector3(-.241,.2652,-.9336),Vector3(-.0688,.2775,-.9583),Vector3(.077,.2897,-.954),
	Vector3(.1213,.2681,-.9557),Vector3(-.2431,.0903,.9658),Vector3(-.3311,.0262,.9432),
	Vector3(-.4884,-.047,.8714),Vector3(-.7268,-.0612,.6841),Vector3(-.95,.0275,.3109),
	Vector3(-.9982,.0529,-.0278),Vector3(-.9523,.0944,-.2901),Vector3(-.814,.1956,-.5469),
	Vector3(-.7581,-.053,-.65),Vector3(-.4877,.0703,-.8702),Vector3(-.1346,.1986,-.9708),
	Vector3(-.0016,.2185,-.9758),Vector3(-.1501,.0801,.9854),Vector3(-.327,.036,.9444),
	Vector3(-.6284,-.0111,.7778),Vector3(-.8704,-.0886,.4843),Vector3(-.9845,-.1185,.1292),
	Vector3(-.9822,-.1169,-.1472),Vector3(-.9287,-.1194,-.351)]
const THUMB_LINK:=[
	Vector3(5.6427,-9.9647,-11.191),Vector3(-.209829,.147373,-.966568),
	Vector3(-.01693,.315277,-.948849),Vector3(.070481,.364806,-.928412),
	Vector3(.111557,.402988,-.908381),Vector3(.159423,.442151,-.882659),
	Vector3(.180563,.492876,-.851158),Vector3(.203767,.540403,-.81636),
	Vector3(.231651,.581233,-.780068),Vector3(.271763,.667183,-.69355),
	Vector3(.378446,.864852,-.329864),Vector3(.407057,.869409,-.280057),
	Vector3(.384815,.883061,-.268552),Vector3(.400406,.873737,-.276149),
	Vector3(.433628,.849336,-.30099),Vector3(.396637,.86178,-.31625)]
const THUMB_TURN:=[
	Quaternion(.0899725,-.1971387,-.009497,.9761921),Quaternion(.1420494,-.1823435,.0766212,.9698979),
	Quaternion(.1491078,-.2541279,.1442381,.9446593),Quaternion(.1346355,-.3433041,.1992424,.9079196),
	Quaternion(.1525335,-.4160505,.1704474,.8801041),Quaternion(.1699869,-.5049164,.1025961,.8400226),
	Quaternion(.1779113,-.6059911,-.0064112,.7752943),Quaternion(.1393851,-.6794032,-.051693,.7185478),
	Quaternion(.0716368,-.7099084,-.0123414,.7005326),Quaternion(.0188569,-.7273964,.0029215,.6859522),
	Quaternion(.0079677,-.7274853,.0026581,.6860719),Quaternion(.0049782,-.7284886,-.0002559,.6850398),
	Quaternion(.0053768,-.728845,-.0011536,.6846566),Quaternion(.0041024,-.7274662,.0022536,.6861276),
	Quaternion(.0047967,-.726181,.0054724,.6874651)]
const SADDLE_SKIN:=[
	Vector3(.312,-.6093,-.729),Vector3(.6907,-.235,-.684),Vector3(.853,.0516,-.5193),
	Vector3(.8853,.2234,-.4079),Vector3(.0517,.6263,-.7779),Vector3(-.6534,.5336,-.537),
	Vector3(-.8213,.4623,-.3342),Vector3(-.9021,.4153,-.1173),Vector3(-.9325,.3359,.1328),
	Vector3(-.9192,.2274,.3216),Vector3(-.9098,.077,.4079),Vector3(-.9071,-.1521,.3924),
	Vector3(-.8726,-.4223,.2456),Vector3(-.7658,-.6429,.0133),Vector3(-.5418,-.7944,-.2748),
	Vector3(-.1778,-.8109,-.5575),Vector3(.6723,-.504,-.5422),Vector3(.9397,-.2124,-.2679),
	Vector3(.9946,-.0683,-.0778),Vector3(.9959,.0904,.0025),Vector3(.7577,.629,-.1736),
	Vector3(-.4062,.8404,-.3587),Vector3(-.5636,.784,-.26),Vector3(-.67,.7304,-.1328),
	Vector3(-.817,.575,.0431),Vector3(-.9143,.3481,.2068),Vector3(-.9572,.1096,.2679),
	Vector3(-.9606,-.1285,.2462),Vector3(-.9105,-.4049,.084),Vector3(-.7121,-.6777,-.1832),
	Vector3(-.3807,-.8058,-.4535),Vector3(.079,-.7708,-.6322)]

# The fingers define the family, the thumb opposes the actual surface.
# Each row is a change from the bread grip in degrees. Rotation vectors
# in wrist space follow the metacarpal, proximal and distal sections.
# Entries that contact the same geometry share the cached hand.
const SAME_CONTACT:={202:201,203:201,211:201,208:207,216:214,222:221,223:221,228:221}
const CONTACT:={
	201:[Vector3(-14.352,-6.705,-1.417),Vector3(-2.558,-9.876,-0.066),Vector3(-6.406,8.6,3.662)],
	204:[Vector3(31.277,-10.325,8.239),Vector3(-5.614,-0.795,7.068),Vector3(-33.869,5.637,5.733)],
	206:[Vector3(12.957,-7.917,7.076),Vector3(-7.811,-1.921,5.829),Vector3(-27.045,1.549,4.267)],
	207:[Vector3(13.294,-7.749,7.072),Vector3(-7.958,-1.978,5.745),Vector3(-27.664,1.187,4.092)],
	209:[Vector3(20.937,-8.834,8.114),Vector3(-5.243,-1.838,6.745),Vector3(-30.109,3.605,5.363)],
	212:[Vector3(26.557,-8.713,8.66),Vector3(-7.459,-1.525,6.857),Vector3(-36.555,3.233,4.664)],
	213:[Vector3(32.868,-4.851,8.223),Vector3(35.505,-5.618,4.926),Vector3(-26.18,5.56,1.74)],
	214:[Vector3(35.335,-17.046,8.771),Vector3(3.431,-2.87,0.815),Vector3(-25.564,8.471,2.487)],
	215:[Vector3(43.715,-29.996,16.737),Vector3(5.013,-8.011,-3.542),Vector3(-35.254,11.322,1.661)],
	217:[Vector3(-10.114,-14.012,-2.905),Vector3(-9.759,0.155,-0.043),Vector3(-11.1,6.401,1.524)],
	219:[Vector3(40.329,-13.271,10.854),Vector3(-5.174,-0.137,1.087),Vector3(-37.442,7.734,0.842)],
	220:[Vector3(-15.338,-8.036,-1.031),Vector3(-7.919,-3.401,0.419),Vector3(-4.417,6.763,2.764)],
	221:[Vector3(-16.553,-6.665,-1.076),Vector3(-8.498,-2.84,0.246),Vector3(-3.727,5.602,2.338)],
	224:[Vector3(-7.098,17.024,-0.97),Vector3(17.104,-11.259,-5.188),Vector3(4.515,2.942,-0.363)],
	225:[Vector3(-0.696,-5.667,-3.222),Vector3(-8.754,1.689,-2.12),Vector3(-16.849,3.286,-2.927)],
	226:[Vector3(-11.349,-6.568,-1.166),Vector3(-2.516,-4.745,-0.041),Vector3(-0.734,4.784,2.304)],
	227:[Vector3(32.405,34.535,9.652),Vector3(4.292,-11.836,-9.816),Vector3(-12.371,-5.067,1.618)],
	229:[Vector3(-7.812,0.523,4.134),Vector3(-3.289,-1.541,3.072),Vector3(-5.557,0.054,2.629)],
	301:[Vector3(-15.864,-5.452,-2.722),Vector3(-10.942,0.798,-1.215),Vector3(-9.955,6.442,-0.078)],
	302:[Vector3(-15.988,-6.302,-0.033),Vector3(-5.285,-6.166,0.825),Vector3(-1.231,5.651,3.511)],
	303:[Vector3(-7.272,-6.927,3.568),Vector3(-6.011,-6.759,3.112),Vector3(-13.386,3.538,3.802)],
	304:[Vector3(-27.557,-8.557,-2.915),Vector3(17.47,-27.762,2.192),Vector3(-11.088,12.735,5.17)],
	305:[Vector3(-7.785,-10.076,-1.367),Vector3(-4.376,-2.642,0.387),Vector3(-5.127,7.2,2.416)],
	306:[Vector3(-2.069,0.067,7.447),Vector3(-11.026,1.577,5.78),Vector3(-19.765,-3.823,3.052)],
	601:[Vector3(0.97,7.971,-0.015),Vector3(5.505,3.757,-0.774),Vector3(4.226,2.504,-1.215)],
}

# Keep the pad on the opposing side of the same surface. Only override
# fingers that would enter the item. These use the four JOINTS angles.
const PAD_ANGLES:={
	201:{1:Vector4(-0.13,8.88,14.1,-0.35)},
	206:{0:Vector4(30.97,32.9,32.73,1.4)},
	207:{0:Vector4(30.8,32.69,32.83,1.48)},
	209:{0:Vector4(30.31,31.9,33.15,1.7)},
	212:{0:Vector4(30.75,32.71,33.01,1.41)},
	214:{0:Vector4(-4.33,-13.21,7.3,-2.91),1:Vector4(-16.26,-30.17,16.1,-0.84),2:Vector4(-28.44,-36.1,21.81,2.82),3:Vector4(4.86,-5.24,7.84,0.05)},
	215:{0:Vector4(-4.33,-13.21,7.3,-2.91),1:Vector4(-16.29,-30.18,16.13,-0.83),2:Vector4(-28.28,-35.99,21.7,2.77),3:Vector4(-24.15,-44.1,17.11,4.23)},
	219:{0:Vector4(-4.3,-13.19,7.28,-2.92),1:Vector4(-16.26,-30.17,16.11,-0.84)},
	220:{2:Vector4(-11.14,2.84,12.09,-1.91)},
	225:{1:Vector4(1.56,10.44,15.33,-0.24)},
	226:{1:Vector4(1.19,9.84,15.85,-0.13),2:Vector4(-0.72,4.6,3.52,1.77)},
	229:{0:Vector4(-1.09,20.04,13.68,1.85),1:Vector4(-0.46,-0.38,-11.2,-0.87)},
	301:{1:Vector4(-6.29,9.03,18.67,-0.62)},
	303:{0:Vector4(16.86,24.89,20.97,-3.49),1:Vector4(-0.91,10.56,16.78,0.38)},
	304:{0:Vector4(9.66,20.26,22.69,0.32),2:Vector4(-12.53,1.32,13.5,-1.22)},
	601:{2:Vector4(10.95,4.48,11.1,1.65)},
}
# New item IDs start from the matching grip family until their surface is
# measured. ID zero requests the old hand for matched comparisons.
const FAMILY_CONTACT:=[217,229,0,214,215,224,201,213,225,204,0,0,219]

func contact_id(id:int,form:=Form.EMPTY)->int:
	if not fitted or id==0:return 0
	var slot:int=SAME_CONTACT.get(id,id)
	return slot if CONTACT.has(slot) else FAMILY_CONTACT[form]

static func _opposition(turns:Array,t:float)->Basis:
	var spin:Vector3=turns[0]*smoothstep(0.,3.4,t)+turns[1]*smoothstep(2.4,6.8,t)+turns[2]*smoothstep(7.,10.5,t)
	var degrees:=spin.length()
	return Basis(spin/degrees,deg_to_rad(degrees)) if degrees>.00001 else Basis.IDENTITY

func _seat_thumb(pts:PackedVector3Array,normals:PackedVector3Array,contact:int)->void:
	var turns:Array=CONTACT[contact] if contact else []
	for j in SADDLE.size():
		var vertex:int=SADDLE[j]
		pts[vertex]+=SADDLE_OFFSET[j]*.001
		normals[vertex]=SADDLE_NORMAL[j]
	var digit:=_digits[4]
	var joint:Vector3=digit.pivot[0]+THUMB_LINK[0]*.001
	for k in THUMB_LINK.size():
		if k:
			# Integrate the centreline at half steps. A section only rotates
			# about its own centre, so the fingertip cannot stretch.
			var link:Vector3=THUMB_LINK[k]
			if contact:link=_opposition(turns,k-.5)*link
			joint+=link*digit.pivot[k].distance_to(digit.pivot[k-1])
		var offset:=digit.start+k*digit.step
		if k==THUMB_LINK.size()-1:
			pts[offset]=joint
			normals[offset]=Basis(THUMB_TURN[k-1])*normals[offset]
			if contact:normals[offset]=_opposition(turns,k)*normals[offset]
			break
		var frame:=Basis(THUMB_TURN[k])
		if contact:frame=_opposition(turns,k)*frame
		for i in range(offset,offset+digit.step):
			pts[i]=joint+frame*(pts[i]-digit.pivot[k])
			if k>=10:normals[i]=frame*normals[i]
	# At the junction the surface normal no longer follows a single bone.
	# The first two loops share averaged normals with the palm. Farther up,
	# derive normals from the adjacent sections until the nail begins.
	for j in SADDLE_SKIN.size():normals[digit.start+j]=SADDLE_SKIN[j]
	if contact:
		var root:=_opposition(turns,1.)
		for j in range(digit.start+digit.step,digit.start+2*digit.step):
			normals[j]=root*normals[j]
	for k in range(2,10):
		var first:=digit.start+k*digit.step
		for j in digit.step:
			var i:=first+j
			var prev:=i-digit.step
			var across:=pts[first+(j+1)%digit.step]-pts[first+(j+digit.step-1)%digit.step]
			normals[i]=(pts[i+digit.step]-pts[prev]).cross(across).normalized()

func posed(form:Form,id:=0)->Mesh:
	if form==Form.EMPTY:return empty
	if form==Form.AXE:return axe
	var contact:=contact_id(id,form)
	var key:=int(form)|(contact<<8)
	if _cache.has(key):return _cache[key]
	# A corner hold uses the edge pinch with two free fingers. Leave their
	# original 05B positions intact, including the nails and fingertip pads.
	var corner:=form==Form.CORNER
	if corner:form=Form.THICK_EDGE
	var a:=_arrays.duplicate()
	var pts:PackedVector3Array=_arrays[Mesh.ARRAY_VERTEX].duplicate()
	var normals:PackedVector3Array=_arrays[Mesh.ARRAY_NORMAL].duplicate()
	var base:=Vector2.ZERO
	var seat:=(form==Form.WIDE and _bread) or contact!=0
	if seat:
		_seat_thumb(pts,normals,contact)
	elif form<BASE.size():
		base=BASE[form]*(PI/180.)
		var root:=_digits[4].pivot[0]
		var delta:Vector3=HEEL+Basis(Vector3.LEFT,base.y)*Basis(Vector3.DOWN,base.x)*(root-HEEL)-root
		var axis:=Basis(Vector3.LEFT,.21*base.y)*Basis(Vector3.DOWN,.21*base.x)
		for j in _web.size()+Fit.ROOT:
			var i:=_web[j] if j<_web.size() else _digits[4].start+j-_web.size()
			var w:=_weights[j] if j<_web.size() else 1.
			pts[i]=pts[i].lerp(root+delta+axis*(pts[i]-root),w)
			normals[i]=normals[i].lerp(axis*normals[i],w).normalized()
	var twist:=deg_to_rad(ROLL[form]) if form<ROLL.size() else 0.
	var pads:Variant=PAD_ANGLES.get(contact)
	for i in (2 if corner else 4):
		var angle:Vector4=JOINTS[form][i]
		if _study and i==3:
			if form in [Form.CYLINDER,Form.CUP,Form.FULL,Form.SHALLOW,Form.CURLED]:angle.x-=3.
			if form==Form.WIDE:angle.x-=5.
			if form==Form.THICK_EDGE:angle=Vector4(4,-6,9,0)
			if form==Form.THIN_EDGE:angle=Vector4(-24,-44,17,4.19)
		if pads!=null and pads.has(i):angle=pads[i]
		_digits[i].bend(angle*(PI/180.),pts,normals)
	if not seat:_digits[4].bend(JOINTS[form][4]*(PI/180.),pts,normals,base,twist)
	for i in range(0,_splits.size(),2):
		pts[_splits[i]]=pts[_splits[i+1]]
		normals[_splits[i]]=normals[_splits[i+1]]
	a[Mesh.ARRAY_VERTEX]=pts
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TANGENT]=null
	var shape:=ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	shape.surface_set_material(0,axe.surface_get_material(0))
	_cache[key]=shape
	return shape
