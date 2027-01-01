# SPDX-License-Identifier: 0BSD
extends RefCounted
## Editor-only. Stock native collections render and persist the finished parts.
const DIR := "res://addons/structures/packs/woodcraft/"
const ID := "terraforest.woodcraft"
const TIMBER := 0
const OAK := 1
const PAINT := 2
const SHAKES := 3
const IRON := 4
const BRASS := 5
const GLASS := 6
const GLOW := 7
const SHADOW := 8
const PARCHMENT := 9
const COAL := 10
const STONE := 11
const COUNT := 28
const TRIM_SOURCE := "res://addons/structures/textures/expansion_v2/soot_stone_trim.trtex"
const TRIM := DIR+"dressed_stone.res"
const FACE := Vector3.BACK
var library := {}
var rows:Array = []
var finishes := {}
var surfaces := {}
var serial := 0

func palette(sheet:Texture2D,stone:Texture2D)->void:
	var trim:=StandardMaterial3D.new()
	trim.albedo_texture=stone
	trim.roughness=.91
	trim.vertex_color_use_as_albedo=true
	trim.vertex_color_is_srgb=true
	trim.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	finishes[STONE]=trim
	var wood:=StandardMaterial3D.new()
	wood.albedo_texture=sheet
	wood.vertex_color_use_as_albedo=true
	wood.vertex_color_is_srgb=true
	wood.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	wood.roughness=.72
	for k in [TIMBER,OAK,PAINT,SHAKES,SHADOW,PARCHMENT,COAL]:finishes[k]=wood
	for k in [IRON,BRASS,GLASS,GLOW]:
		var m:=StandardMaterial3D.new()
		finishes[k]=m
		m.albedo_color=Color({IRON:"2c2e2e",BRASS:"796c54",GLASS:"243137",GLOW:"c5ad84"}[k])
		m.metallic=.55 if k in [IRON,BRASS] else 0.
		m.roughness=.14 if k==GLASS else .55
		if k==GLASS:
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a=.56
		if k==GLOW:
			m.emission_enabled=true
			m.emission=Color("efa966")
			m.emission_energy_multiplier=.72

# The first edge of every quad follows the grain. Separate planks pick
# different spans of the same sheet without tiling across the strip edges.
func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,finish:int,seed_value:int)->void:
	var mat:Material=finishes[finish]
	if not surfaces.has(mat):
		var tool:=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(mat)
		surfaces[mat]=tool
	var st:SurfaceTool=surfaces[mat]
	var v:=absi(seed_value*5653+187)
	var band:int=1 if finish>3 else finish
	var span:=clampf(a.distance_to(b)/4.4,.035,.965)
	var width:=clampf(a.distance_to(d)/4.4,.014,.213)
	var u:=.012+(1.-span-.024)*float(v%73)/73.
	var t:=band*.25+.014+(.222-width)*float(v%47)/47.
	if finish==SHAKES:
		t=.756
		width=.236
		span=clampf(a.distance_to(b)*.36,.16,.97)
		u=.01+(.98-span)*float(v%19)/19.
	if finish==STONE:
		span=a.distance_to(b)*.74
		width=a.distance_to(d)*.74
		u=float(v%53)/53.
		t=float(v%41)/41.
	if v%3==1:
		u+=span
		span=-span
	var uv:=[Vector2(u,t+width),Vector2(u+span,t+width),Vector2(u+span,t),Vector2(u,t)]
	var pts:=[a,b,c,d]
	var color:Color={TIMBER:Color("e9eef0"),OAK:Color("a7acad"),PAINT:Color("d9deda"),
		STONE:Color("e1e4e6"),SHAKES:Color("f1f0eb"),SHADOW:Color("626669"),PARCHMENT:Color("dbdcd7"),COAL:Color("46494b")}.get(finish,Color.WHITE)
	var gain:=.915+float(v%13)*.006
	color=Color(color.r*gain,color.g*gain,color.b*gain)
	var cross:=(b-a).cross(d-a)
	if cross.length_squared()<1e-14:return
	var normal:=cross.normalized()
	if normal.dot(n)<0:normal=-normal
	for i in ([0,2,1,0,3,2] if cross.dot(normal)>0 else [0,1,2,0,2,3]):
		st.set_normal(normal)
		st.set_uv(uv[i])
		if mat==finishes[TIMBER] or finish==STONE:st.set_color(color)
		st.add_vertex(pts[i])

func stick(p:Vector3,size:Vector3,k:int,turn:=Basis.IDENTITY,edge:=0.)->void:
	serial+=1
	var index:=0 if size.x>=size.y else 1
	if size.z>size[index]:index=2
	var along:Vector3=turn[index]*size[index]*.5
	var j:=(index+1)%3
	var l:=(index+2)%3
	var h:=size[j]*.5
	var w:=size[l]*.5
	var e:=minf(edge,minf(h,w)*.72)
	var section:Array[Vector2]=[Vector2(-h,-w),Vector2(h,-w),Vector2(h,w),Vector2(-h,w)]
	if e>.0005:
		section=[Vector2(-h+e,-w),Vector2(h-e,-w),Vector2(h,-w+e),Vector2(h,w-e),
			Vector2(h-e,w),Vector2(-h+e,w),Vector2(-h,w-e),Vector2(-h,-w+e)]
	var verts:Array[Vector3]=[]
	for v in section:verts.append(turn[j]*v.x+turn[l]*v.y)
	for i in verts.size():
		var a:=verts[i]
		var b:=verts[(i+1)%verts.size()]
		quad(p+a-along,p+a+along,p+b+along,p+b-along,a+b,k,serial)
	for side in [-1,1]:
		var mid:=p+along*float(side)
		for i in range(1,verts.size()-1,2):
			quad(mid+verts[0],mid+verts[i],mid+verts[i+1],mid+verts[i+2] if i+2<verts.size() else mid+verts[0],along*float(side),k,serial+1)

func timber(p:Vector3,size:Vector3,k:=OAK,edge:=.012)->void:
	stick(p,size,k,Basis.IDENTITY,edge)

func strut(a:Vector3,b:Vector3,width:float,depth:float,k:=OAK)->void:
	var delta:=b-a
	stick((a+b)*.5,Vector3(delta.length(),width,depth),k,Basis(FACE,atan2(delta.y,delta.x)),.009)

func peg(x:float,y:float,z:float,r:=.032,k:=IRON)->void:
	stick(Vector3(x,y,z),Vector3(r,r,r*.44),k,Basis(FACE,PI/4),r*.18)

func part(id:String,item:int,title:String,proxies:Array[AABB],mount:="wall",cost:=2)->void:
	var mesh:=ArrayMesh.new()
	for st:SurfaceTool in surfaces.values():
		st.index()
		st.commit(mesh)
	surfaces.clear()
	mesh.resource_name=title
	mesh.set_meta("pack_id",ID)
	mesh.set_meta("collision_boxes",proxies)
	mesh.set_meta("authored_size",mesh.get_aabb().size)
	library[id]=mesh
	rows.append({"id":id,"name":title,"item":item,"mount":mount,"material":"wood",
		"health":120,"recipe":[102,cost],"salvage":[102,1]})
	serial=0

# Individual overlapping courses with dark lower lips. The wedge variants
# let siding continue through a gable instead of ending in a stepped line.
func siding(height:int,direction:=0)->void:
	for i in height*4:
		var y:=i*.25
		var left:=-2. if not direction else -.5
		var right:=2. if not direction else .5
		var a:=left+(y if direction==-1 else 0.)
		var b:=right-(y if direction==1 else 0.)
		var c:=right-(y+.249 if direction==1 else 0.)
		var d:=left+(y+.249 if direction==-1 else 0.)
		var key:=i+height*7+direction
		var p:=Vector3(a,y+.003,.061)
		var q:=Vector3(b,y+.003,.061)
		var r:=Vector3(c,y+.25,.03)
		var s:=Vector3(d,y+.25,.03)
		quad(p,q,r,s,FACE,TIMBER,key)
		quad(p,q,Vector3(b,y,.006),Vector3(a,y,.006),Vector3.DOWN,SHADOW,key)
		quad(s,r,Vector3(c,y+.25,.006),Vector3(d,y+.25,.006),Vector3.UP,TIMBER,key)
		for pair in [[p,s,-1.],[q,r,1.]]:
			var lo:Vector3=pair[0]
			var hi:Vector3=pair[1]
			quad(lo,hi,Vector3(hi.x,hi.y,.006),Vector3(lo.x,lo.y,.006),Vector3.RIGHT*float(pair[2]),OAK,key)
	if direction:
		part("gable_left" if direction<0 else "gable_right",853 if direction<0 else 854,
			"Gable cladding left" if direction<0 else "Gable cladding right",
			[AABB(Vector3(-.5,0,.005),Vector3(1,.995,.056))])
	else:
		part("clapboard_"+str(height),850+int(log(float(height))/log(2.)),"Clapboard panel 4 x "+str(height),
			[AABB(Vector3(-2,0,.005),Vector3(4,height,.056))],"wall",height+1)

func framing()->void:
	# Shallow belt course with a drip mould above and a narrow shadow below.
	timber(Vector3(0,.085,.044),Vector3(4,.13,.084),OAK,.005)
	timber(Vector3(0,.16,.065),Vector3(4,.028,.123),OAK,.004)
	timber(Vector3(0,.017,.041),Vector3(4,.032,.069),SHADOW,.004)
	part("belt",855,"Oak band beam",[AABB(Vector3(-2,0,.002),Vector3(4,.174,.125))])
	# The two edge fillets leave a single vertical reveal. A long run can
	# use one length without stretching repeating pegs or end blocks.
	timber(Vector3(0,2,.041),Vector3(.222,4,.08),OAK,.006)
	for s in [-1,1]:
		timber(Vector3(.092*s,2,.083),Vector3(.032,4,.019),OAK,.004)
	part("post",856,"Notched corner post",[AABB(Vector3(-.111,0,.001),Vector3(.222,4,.092))])

func casement()->void:
	# Two rebated timber leaves, six glass panes on each side.
	for side in [-1,1]:
		var x:=float(side)*.46
		stick(Vector3(x,1,-.078),Vector3(.89,1.87,.016),GLASS)
		for edge in [-.441,.441]:
			timber(Vector3(x+edge,1,-.028),Vector3(.052,1.90,.114),PARCHMENT,.005)
		for h in [.08,1.92]:
			timber(Vector3(x,h,-.024),Vector3(.85,.085,.134),PARCHMENT,.006)
		for h in [.693,1.307]:
			timber(Vector3(x,h,-.036),Vector3(.85,.031,.071),PARCHMENT,.004)
		timber(Vector3(x,1,-.037),Vector3(.032,1.80,.07),PARCHMENT,.004)
		timber(Vector3(side*.957,1,-.046),Vector3(.085,2,.29),SHADOW)
		timber(Vector3(side*1.003,1,.108),Vector3(.133,2.065,.087),OAK)
		timber(Vector3(side*.923,1,.112),Vector3(.033,2.0,.049),PARCHMENT,.006)
	timber(Vector3(0,2.044,.118),Vector3(2.14,.11,.105))
	timber(Vector3(0,2.118,.155),Vector3(2.232,.046,.169),OAK)
	timber(Vector3(0,-.061,.12),Vector3(2.143,.096,.112))
	stick(Vector3(0,.009,.158),Vector3(2.258,.057,.322),OAK,Basis(Vector3.RIGHT,.095),.008)
	stick(Vector3(0,1,.052),Vector3(.094,.16,.026),IRON)
	stick(Vector3(.048,1,.078),Vector3(.146,.034,.04),BRASS)
	part("casement",857,"Twelve light casement",[
		AABB(Vector3(-.999,.001,-.192),Vector3(1.998,1.998,.257)),
		AABB(Vector3(-1.07,-.108,.067),Vector3(2.14,2.249,.121)),
		AABB(Vector3(-1.126,-.035,.189),Vector3(2.252,.068,.129))],"wall",5)

func shutter(side:int)->void:
	for i in 4:
		var x:=(i-1.5)*.216
		timber(Vector3(x,1,.037),Vector3(.214,1.997,.073),PAINT,.009)
		for y in [.147,1.84]:peg(x,y,.111,.023,BRASS)
	for y in [.144,1.84]:
		timber(Vector3(0,y,.09),Vector3(.878,.146,.039),PAINT,.006)
	for y in [.41,1.59]:
		timber(Vector3(-side*.177,y,.087),Vector3(.664,.064,.03),IRON,.007)
		stick(Vector3(-side*.468,y,.092),Vector3(.048,.18,.067),IRON,Basis.IDENTITY,.012)
		peg(side*.153,y,.101,.084)
		for x in [-.37,-.168,.064]:peg(x*side,y,.11,.025,BRASS)
	timber(Vector3(side*.351,.865,.089),Vector3(.071,.107,.041),IRON)
	part("shutter_l" if side<0 else "shutter_r",858 if side<0 else 859,
		"Green shutter left" if side<0 else "Green shutter right",
		[AABB(Vector3(-.442,0,.001),Vector3(.884,2,.124))])

# Plumb cuts close the board ends at either pitch. The narrow fascia, the
# underside and the shake roof have independent UVs and finishes.
func profile(x0:float,x1:float,y0:float,y1:float,z0:float,z1:float,h:float,k:int,soffit:int=-1)->void:
	serial+=1
	var a:=Vector3(x0,y0-h,z1)
	var b:=Vector3(x1,y1-h,z1)
	var c:=Vector3(x1,y1,z1)
	var d:=Vector3(x0,y0,z1)
	var back:=FACE*(z0-z1)
	quad(a,b,c,d,FACE,k,serial)
	quad(a+back,b+back,c+back,d+back,-FACE,k,serial)
	quad(d,c,c+back,d+back,Vector3.UP,k,serial)
	quad(a,b,b+back,a+back,Vector3.DOWN,k if soffit<0 else soffit,serial)
	quad(a,d,d+back,a+back,Vector3.LEFT,k,serial)
	quad(b,c,c+back,b+back,Vector3.RIGHT,k,serial)

func rake(side:int,tip:bool)->void:
	var name:="ridge" if tip else ("rake_l" if side<0 else "rake_r")
	for j in ([-1,1] if tip else [side]):
		var a:=.0 if tip and j>0 else -.5
		var b:=.0 if tip and j<0 else .5
		var h1:float=(.5 if tip else 0.) if j<0 else 1.
		var h2:float=1. if j<0 else (.5 if tip else 0.)
		if tip:
			h1-=.5
			h2-=.5
		profile(a,b,h1,h2,.001,.922,.116,TIMBER,SHADOW)
		# Turn the slate back over the top of the end-wall block. Its cut
		# face keeps the timber finish. No extra block or collision layer.
		var low:=Vector3(a if j<0 else b,minf(h1,h2)+.018,0)
		var rise:=Vector3(b-a if j<0 else a-b,absf(h2-h1),0)
		for row in (1 if tip else 2):
			var bottom:=low+rise*(row*.5 if not tip else 0.)
			var top:=bottom+rise*(.5 if not tip else 1.)
			quad(bottom-FACE, bottom+FACE*.921,top+FACE*.921,top-FACE,Vector3.UP,SHAKES,row)
		profile(a,b,h1+.018,h2+.018,.841,.981,.259,OAK)
		profile(a,b,h1+.04,h2+.04,.852,1.006,.052,IRON)
		profile(a,b,h1-.19,h2-.19,.958,.995,.035,TIMBER)
	if tip:
		timber(Vector3(0,.223,.909),Vector3(.107,.223,.222),OAK)
	part(name,862 if tip else (860 if side<0 else 861),
		"Gable peak" if tip else ("Bargeboard left" if side<0 else "Bargeboard right"),
		[AABB(Vector3(-.5,-.295,.252),Vector3(1,.86 if tip else 1.358,.8))])

func porch_parts()->void:
	timber(Vector3(0,.938,0),Vector3(2.47,.112,.187),OAK)
	timber(Vector3(0,.124,0),Vector3(2.44,.113,.121),TIMBER)
	for i in 10:
		var x:=(i-4.5)*.247
		timber(Vector3(x,.514,0),Vector3(.074,.81,.083),OAK,.005)
		for y in [.808,.217]:peg(x,y,.046,.026)
	part("balustrade",863,"Porch balustrade",[AABB(Vector3(-.997,0,-.084),Vector3(1.994,1,.168))],"floor",4)
	for i in 2:
		timber(Vector3(-.88+1.76*i,.565+.88*i,0),Vector3(.171,1.13+1.76*i,.171))
		timber(Vector3(-.88+1.76*i,1.13+1.76*i,0),Vector3(.219,.085,.219),TIMBER)
	strut(Vector3(-.88,1.073,0),Vector3(.88,2.833,0),.122,.158)
	strut(Vector3(-.88,.221,0),Vector3(.88,1.981,0),.128,.14,TIMBER)
	for x in [-.63,-.38,-.13,.13,.38,.63]:timber(Vector3(x,1.525+x,0),Vector3(.059,.825,.059))
	part("stair_rail",864,"Stair rail 45 degrees",[
		AABB(Vector3(-.985,0,-.105),Vector3(.213,1.174,.21)),
		AABB(Vector3(-.77,.33,-.075),Vector3(.769,1.63,.15)),
		AABB(Vector3(0,1.13,-.075),Vector3(.77,1.63,.15)),
		AABB(Vector3(.772,0,-.105),Vector3(.214,2.93,.21))],"floor",3)
	for side in [-1,1]:
		strut(Vector3(side*.05,.094,0),Vector3(side*.794,.825,0),.133,.176)
		peg(.18*side,.236,.098,.048)
		peg(.679*side,.713,.098,.048)
	timber(Vector3(0,.838,0),Vector3(1.81,.13,.203),OAK)
	timber(Vector3(0,.418,0),Vector3(.22,.821,.17),TIMBER)
	part("knee_brace",865,"Porch knee braces",[AABB(Vector3(-.91,.068,-.111),Vector3(1.82,.838,.222))])
	# One-metre projecting course with a folded drip edge.
	profile(-1,1,.24,.24,0,.18,.23,OAK)
	profile(-1,1,.282,.282,0,.225,.058,IRON)
	part("fascia",866,"Fascia and drip edge",[AABB(Vector3(-1,.001,0),Vector3(2,.282,.222))])
	# The canopy skin follows the existing shallow roof, with dressed edges.
	for i in 2:
		var y:=.5-i*.25
		var z:=i*.5
		quad(Vector3(-2,y-.25,z+.51),Vector3(2,y-.25,z+.51),Vector3(2,y,z),Vector3(-2,y,z),Vector3.UP,SHAKES,i)
		quad(Vector3(-2,y-.274,z+.51),Vector3(2,y-.274,z+.51),Vector3(2,y-.25,z+.51),Vector3(-2,y-.25,z+.51),FACE,SHADOW,i)
	quad(Vector3(-2,-.024,1.01),Vector3(2,-.024,1.01),Vector3(2,.476,0),Vector3(-2,.476,0),Vector3.DOWN,TIMBER,6)
	part("shingle_course",867,"Cedar roof course",[AABB(Vector3(-2,0,0),Vector3(4,.48,1))])

# A three-metre dormer for a 1:1 roof. Local Z points down the slope.
# The opening takes a scaled stock casement. Keep its glass independent.
func dormer()->void:
	var proxies:Array[AABB]=[]
	for side in [-1,1]:
		var sign_x:=float(side)
		var x:=sign_x*1.436
		for i in 8:
			var y:=float(i)*.25
			# Bevelled cheek courses taper into the original roof plane.
			for k in [-1,1]:
				var u:float=x+.064*k
				quad(Vector3(u,y,0),Vector3(u,y,-y-.002),Vector3(u,y+.25,-y-.25),Vector3(u,y+.25,0),Vector3.RIGHT*float(k),TIMBER,i+17)
			quad(Vector3(x-.064,y,0),Vector3(x-.064,y,-y-.002),Vector3(x+.064,y,-y-.002),Vector3(x+.064,y,0),Vector3.DOWN,SHADOW,i)
			timber(Vector3(sign_x*1.115,y+.125,-.033),Vector3(.768,.245,.096),TIMBER)
		timber(Vector3(sign_x*1.41,1.04,.061),Vector3(.166,2.1,.139))
		proxies.append(AABB(Vector3(-1.499 if side<0 else 1.37,0,-1.997),Vector3(.129,2,1.884)))
		proxies.append(AABB(Vector3(-1.499 if side<0 else .731,0,-.112),Vector3(.768,2,.157)))
		# The leading and trailing edges have different lengths at the valley.
		for i in 4:
			var lo:=i*.429
			var hi:=lo+.432
			var a:=Vector3(lo*sign_x,3.54-lo,.387)
			var b:=Vector3(lo*sign_x,3.54-lo,-3.56+lo)
			var c:=Vector3(hi*sign_x,3.54-hi,-3.56+hi)
			var d:=Vector3(hi*sign_x,3.54-hi,.387)
			quad(a,b,c,d,Vector3.UP,SHAKES,i)
			quad(a-Vector3.UP*.097,b-Vector3.UP*.097,c-Vector3.UP*.097,d-Vector3.UP*.097,Vector3.DOWN,OAK,i)
		strut(Vector3(0,3.454,.397),Vector3(sign_x*1.714,1.74,.397),.194,.153)
		strut(Vector3(0,3.564,.428),Vector3(sign_x*1.734,1.83,.428),.054,.191,TIMBER)
		timber(Vector3(1.684*sign_x,1.756,-.721),Vector3(.093,.173,2.205),OAK)
		for y in [.34,1.67]:peg(sign_x*1.41,y,.135,.052)
	for j in 6:
		var y:=2.+j*.25
		var h:=3.5-y
		var tip:=maxf(.001,h-.25)
		for z in [-.126,.04]:
			quad(Vector3(-h,y,z),Vector3(h,y,z),Vector3(tip,y+.247,z),Vector3(-tip,y+.247,z),FACE*float(sign(z)),TIMBER,j)
		quad(Vector3(-h,y,-.126),Vector3(h,y,-.126),Vector3(h,y,.04),Vector3(-h,y,.04),Vector3.DOWN,SHADOW,j)
	timber(Vector3(0,2.011,.052),Vector3(2.97,.142,.19))
	timber(Vector3(0,.122,-.031),Vector3(1.462,.244,.114),TIMBER)
	timber(Vector3(0,1.863,-.031),Vector3(1.462,.274,.114),TIMBER)
	timber(Vector3(0,3.56,-1.515),Vector3(.107,.068,3.924),IRON)
	proxies.append(AABB(Vector3(-.731,0,-.086),Vector3(1.462,.244,.114)))
	proxies.append(AABB(Vector3(-.731,1.729,-.086),Vector3(1.462,.271,.114)))
	proxies.append(AABB(Vector3(-1.489,2,-1.996),Vector3(2.978,.683,2.384)))
	proxies.append(AABB(Vector3(-.879,2.683,-1.996),Vector3(1.758,.736,2.384)))
	part("dormer",870,"Pitched dormer surround",proxies,"floor",8)

func flashing()->void:
	# Two-metre masonry flue. Fold the apron over the top of the roof
	# blocks on each side. The two rising courses overlap at the seam.
	var metal:Array[AABB]=[]
	for z in [-1.052,1.052]:
		profile(-1.054,1.054,1.34,-.768,z-.035,z+.035,.345,IRON)
		profile(-1.07,1.07,1.38,-.76,z-.044,z+.044,.049,COAL)
		for i in 2:
			var x:=float(i)-.5
			var y:=1.-i
			profile(x-.49,x+.49,y+.127,y+.012,z-.041,z+.041,.135,IRON)
			metal.append(AABB(Vector3(x-.49,y+.007,z-.035),Vector3(.98,.082,.07)))
	for i in 2:
		var x:=float(i*2-1)*1.034
		timber(Vector3(x,-x+.135,0),Vector3(.066,.308,2.14),IRON)
		timber(Vector3(x,-x+.284,0),Vector3(.09,.051,2.16),COAL)
	metal.append(AABB(Vector3(1.005,-.986,-1.),Vector3(.059,.223,2.)))
	part("flashing",871,"Chimney flashing 45 degrees",metal,"floor",3)
	rows.back().material="other"
	rows.back().recipe=[103,3]
	rows.back().salvage=[103,1]

func hardware()->void:
	timber(Vector3(0,.62,.20),Vector3(.042,.09,.39),IRON)
	timber(Vector3(0,.325,.31),Vector3(.237,.336,.207),GLOW)
	for x in [-.126,.126]:
		for z in [.196,.424]:timber(Vector3(x,.315,z),Vector3(.031,.37,.031),IRON)
	for h in [.107,.531]:
		timber(Vector3(0,h,.31),Vector3(.315,.065,.285),IRON)
		timber(Vector3(0,h+.029,.31),Vector3(.255,.055,.237),BRASS)
	timber(Vector3(0,.34,.031),Vector3(.15,.55,.055),IRON)
	part("lantern",868,"Coach lantern",[AABB(Vector3(-.16,.071,.003),Vector3(.32,.612,.456))])
	for y in [.083,.563]:
		timber(Vector3(0,y,0),Vector3(2.22,.136,2.22),COAL,.026)
		timber(Vector3(0,y+.082,0),Vector3(2.126,.043,2.126),IRON)
	for x in [-.851,.851]:
		for z in [-.851,.851]:timber(Vector3(x,.327,z),Vector3(.16,.405,.16),IRON)
	part("flue",869,"Vented flue cap",[AABB(Vector3(-1.11,0,-1.11),Vector3(2.22,.67,2.22))],"floor",4)
	rows.back().material="other"
	rows.back().recipe=[103,4]
	rows.back().salvage=[103,1]

# Fit a full flight over native stairs (shape 3, quarter-metre steps).
# Centre at the top landing edge, feet at y=0. Only the side strings
# need their own collision. The six native cells support the walker.
func stair_finish()->void:
	var cheeks:Array[AABB]=[]
	for i in 8:
		var y:=(i+1)*.25
		var z:=2.-i*.25
		timber(Vector3(0,y-.136,z+.008),Vector3(3.022,.234,.019),TIMBER,.004)
		timber(Vector3(0,y-.044,z+.018),Vector3(3.025,.035,.034),SHADOW,.004)
		timber(Vector3(0,y+.004,z-.128),Vector3(3.046,.009,.246),PARCHMENT,.002)
		timber(Vector3(0,y-.014,z+.017),Vector3(3.046,.046,.054),PARCHMENT,.009)
	# A bevelled stringer and a fine dark line under the weathering strip.
	for s in [-1.,1.]:
		var x:float=1.573*s
		var slope:=Basis(Vector3.UP,PI/2)
		for j in 8:
			var h:float=(8-j)*.25
			timber(Vector3(x,h*.5,.125+.25*j),Vector3(.134,h,.25),TIMBER,.002)
		stick(Vector3(x,1.103,1),Vector3(2.824,.203,.146),OAK,slope*Basis(FACE,PI/4),.007)
		stick(Vector3(x,1.259,1),Vector3(2.887,.052,.18),PARCHMENT,slope*Basis(FACE,PI/4),.008)
		for j in 4:
			cheeks.append(AABB(Vector3(x-.067,0,.5*j+.002),Vector3(.134,2.117-j*.5,.496)))
	part("stair_cladding",872,"Treads and stringers 3 x 2 m",cheeks,"floor",6)

func masonry(id:String,item:int,title:String,box:AABB,qty:int)->void:
	part(id,item,title,[box],"wall",qty)
	rows.back().material="stone"
	rows.back().health=220
	rows.back().recipe=[201,qty]
	rows.back().salvage=[201,1]

func base_trim()->void:
	# Two-metre cap. A recessed bed joint and overhanging drip protect
	# the rubble behind it. The upper board is the rim of the deck.
	timber(Vector3(0,.026,.057),Vector3(2,.05,.106),SHADOW,.004)
	timber(Vector3(0,.106,.082),Vector3(1.996,.125,.164),STONE,.012)
	timber(Vector3(0,.179,.062),Vector3(2,.032,.124),COAL,.003)
	timber(Vector3(0,.248,.055),Vector3(2,.112,.11),OAK,.007)
	timber(Vector3(0,.302,.073),Vector3(2,.032,.146),TIMBER,.005)
	masonry("water_table",873,"Stone cap and timber sill",AABB(Vector3(-1,0,.002),Vector3(2,.316,.158)),3)
	rows.back().recipe=[201,3,102,1]
	# Square dressed stones under a post. The alternating lengths keep
	# the joints of the return visible against the coursed wall.
	timber(Vector3(0,.86,.06),Vector3(.579,1.698,.12),SHADOW)
	for i in 5:
		var y:=.239+i*.282
		timber(Vector3(0,y+.141,.094),Vector3(.609 if i%2 else .674,.274,.182),STONE,.011)
	timber(Vector3(0,.103,.119),Vector3(.754,.26,.23),STONE,.014)
	timber(Vector3(0,1.695,.121),Vector3(.719,.135,.241),STONE,.011)
	timber(Vector3(0,1.817,.134),Vector3(.806,.116,.268),STONE,.012)
	timber(Vector3(0,1.934,.103),Vector3(.649,.119,.206),TIMBER,.006)
	masonry("plinth",874,"Dressed stone pier",AABB(Vector3(-.386,.002,.003),Vector3(.772,1.989,.254)),5)
	# Recess-like cast iron air grille with a projecting stone lintel.
	timber(Vector3(0,.207,.026),Vector3(.878,.358,.051),COAL,.005)
	for x in [-.45,.45]:
		timber(Vector3(x,.214,.054),Vector3(.057,.398,.093),IRON,.007)
		for y in [.093,.329]:peg(x,y,.103,.036,IRON)
	for i in 5:
		stick(Vector3(0,.094+.062*i,.062),Vector3(.85,.026,.071),IRON,Basis(Vector3.RIGHT,.38),.004)
	for x in [-.215,.0,.215]:timber(Vector3(x,.205,.095),Vector3(.025,.324,.032),IRON,.004)
	for y in [.039,.39]:timber(Vector3(0,y,.07),Vector3(1.04,.077,.14),STONE,.01)
	part("air_grille",875,"Cast iron cellar grille",[AABB(Vector3(-.52,0,.002),Vector3(1.04,.43,.134))],"wall")
	rows.back().material="other"
	rows.back().recipe=[104,2,201,1]
	rows.back().salvage=[104,1]
	# Deck height to underside of the beam is 1.84 m on the stock porch.
	# Caps and shoe pick up the bearings at the two ends of the run.
	timber(Vector3(0,.925,0),Vector3(.34,1.81,.34),TIMBER,.021)
	timber(Vector3(0,.097,0),Vector3(.482,.189,.482),OAK,.014)
	timber(Vector3(0,.237,0),Vector3(.423,.158,.423),TIMBER,.011)
	for y in [.047,.297,1.64]:
		timber(Vector3(0,y,0),Vector3(.448,.062,.448),OAK,.009)
	timber(Vector3(0,1.746,0),Vector3(.498,.188,.498),OAK,.016)
	for x in [-.112,.112]:
		peg(x,.128,.245,.031)
		peg(x,1.734,.253,.03)
	part("porch_column",876,"Chamfered porch column",[AABB(Vector3(-.25,0,-.25),Vector3(.5,1.84,.5))],"floor",4)
	timber(Vector3(0,.085,0),Vector3(3,.154,.436),TIMBER,.009)
	timber(Vector3(0,.031,0),Vector3(3,.062,.48),OAK,.005)
	timber(Vector3(0,.149,0),Vector3(3,.05,.996),SHADOW,.004)
	part("porch_beam",877,"Porch header beam",[AABB(Vector3(-1.5,0,-.246),Vector3(3,.16,.492))],"floor",3)

func construct(sheet:Texture2D,stone:Texture2D)->void:
	palette(sheet,stone)
	for height in [1,2,4]:siding(height)
	for side in [-1,1]:
		siding(1,side)
		shutter(side)
		rake(side,false)
	framing()
	casement()
	rake(1,true)
	porch_parts()
	hardware()
	dormer()
	flashing()
	stair_finish()
	base_trim()
	rows.sort_custom(func(a,b):return a.item<b.item)
