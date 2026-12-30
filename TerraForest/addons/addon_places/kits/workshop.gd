# SPDX-License-Identifier: 0BSD
extends RefCounted
## Editor-time kit. One material surface per finish per model, shared texture resources.
## Mesh coordinates in metres, Y up. Attachments have native collision from their bounds.
var palette := {}
var surfaces := {}
var atlas:ImageTexture
var meshes := {}

func material(key:String, tint:String, metal:=0.0, roughness:=.79) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color=Color(tint)
	m.metallic=metal
	m.roughness=roughness
	palette[key]=m
	return m

func prepare() -> bool:
	var image:=Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://addons/addon_places/kits/art/pine_stock.png"))!=OK:return false
	image.generate_mipmaps()
	atlas=ImageTexture.create_from_image(image)
	material("stock","e4e0d9").albedo_texture=atlas
	material("iron","acaaa5",.29,.58)
	material("strap","343531",.46,.57)
	material("zinc","e2e4dd",.28,.45)
	material("paint","49645c",.27)
	material("coal","24231f")
	var glass:=material("glass","8299a0",.22,.19)
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a=.46
	var lamp:=material("lit","ffedb9")
	lamp.emission_enabled=true
	lamp.emission=Color("ffcf80")
	lamp.emission_energy_multiplier=3
	return true

func face(key:String, points:Array, normal:Vector3, uv:Array) -> void:
	if not surfaces.has(key):
		var builder:=SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		builder.set_material(palette[key])
		surfaces[key]=builder
	var st:SurfaceTool=surfaces[key]
	var reverse:bool=(points[1]-points[0]).cross(points[2]-points[0]).dot(normal)>0
	for i in range(1,points.size()-1):
		for index in ([0,i+1,i] if reverse else [0,i,i+1]):
			st.set_normal(normal)
			st.set_uv(uv[index])
			st.add_vertex(points[index])

func finish(key:String) -> void:
	var mesh:=ArrayMesh.new()
	for st:SurfaceTool in surfaces.values():
		st.index()
		st.commit(mesh)
	surfaces.clear()
	mesh.resource_name=key
	meshes[key]=mesh

func box(c:Vector3, size:Vector3, label:String, turn:=Basis.IDENTITY, seed:=0) -> void:
	var timber:=label in ["fresh","beam"]
	for i in 3:
		var j:=(i+1)%3
		var k:=(i+2)%3
		if size[j]<size[k]:
			var swap:=j
			j=k
			k=swap
		var u:=turn[j]*size[j]*.5
		var v:=turn[k]*size[k]*.5
		var start:=Vector2.ZERO
		var span:=Vector2(size[j],size[k])
		if timber:
			start=Vector2(.508 if label=="beam" else .008, .51+.028*(seed%10))
			span=Vector2(.48,clampf(size[k]*.52,.04,.18))
			if i==0 and size.x>size.y:
				start=Vector2(.675,.215)
				span=Vector2(.15,.06)
		for side in [-1,1]:
			var n:=turn[i]*float(side)
			var p:=c+n*size[i]*.5
			face("stock" if timber else label,[p-u-v,p+u-v,p+u+v,p-u+v],n,
				[start,start+Vector2(span.x,0),start+span,start+Vector2(0,span.y)])

func beam(a:Vector3,b:Vector3,width:float,depth:float,key:String) -> void:
	var x:=(b-a).normalized()
	var z:=Vector3.BACK
	if absf(x.dot(z))>.99:z=Vector3.RIGHT
	var y:=z.cross(x).normalized()
	box((a+b)*.5,Vector3(a.distance_to(b),width,depth),key,Basis(x,y,x.cross(y)))

func log_mesh(center:Vector3,length:float,radius:float,variant:int) -> void:
	# Three bark lengths and independent end caps. Keep UVs inside the mip gutter.
	var sides:=16
	var angle:=variant*1.73
	for i in sides:
		var a:=TAU*i/sides
		var b:=TAU*(i+1)/sides
		var u:=Vector3(0,cos(a),sin(a))
		var v:=Vector3(0,cos(b),sin(b))
		var r0:=radius*(1+.024*sin(3*a+angle))
		var r1:=radius*(1+.024*sin(3*b+angle))
		var lower:=center-Vector3.RIGHT*length*.5
		var upper:=center+Vector3.RIGHT*length*.5
		var p:=lower+u*r0
		var q:=lower+v*r1
		var s:=upper+v*r1*.94
		var t:=upper+u*r0*.94
		var x0:=.007+.486*i/sides
		var x1:=.007+.486*(i+1)/sides
		for strip in 3:
			var start:=strip/3.0
			var end:=(strip+1)/3.0
			var y0:=.007 if strip%2==0 else .493
			var y1:=.5-y0
			face("stock",[p.lerp(t,start),q.lerp(s,start),q.lerp(s,end),p.lerp(t,end)],(u+v).normalized(),
				[Vector2(x0,y0),Vector2(x1,y0),Vector2(x1,y1),Vector2(x0,y1)])
		var mid:=Vector2(.75,.25)
		var cap:=[mid,mid+Vector2.from_angle(a+angle)*.241,mid+Vector2.from_angle(b+angle)*.241]
		face("stock",[lower,p,q],Vector3.LEFT,cap)
		face("stock",[upper,t,s],Vector3.RIGHT,cap)

func timber() -> void:
	log_mesh(Vector3(0,.239,0),3.94,.235,2)
	finish("sawlog")
	for x in [-1.34,1.34]:
		box(Vector3(x,.08,0),Vector3(.19,.16,2.22),"beam")
		for z in [-1.07,1.07]:
			box(Vector3(x,.52,z),Vector3(.108,.7,.082),"iron")
	for row in 3:
		for col in 4-row:
			var index:=row*4+col
			log_mesh(Vector3(.041*sin(index*3.1),.399+row*.397,(col-(3-row)*.5)*.467),
				3.93+.12*cos(index),.243,index)
	finish("log_bunk")
	for x in [-1.34,1.34]:
		box(Vector3(x,.08,0),Vector3(.2,.16,1.16),"beam")
	for layer in 8:
		for row in 5:
			box(Vector3(.018*sin(layer*4+row),.22+layer*.13,(row-2)*.223),
				Vector3(3.88,.12,.215),"fresh",Basis.IDENTITY,layer*3+row)
	for x in [-1.28,1.28]:
		for z in [-.563,.563]:
			box(Vector3(x,.68,z),Vector3(.052,1.04,.012),"strap")
		box(Vector3(x,1.198,0),Vector3(.052,.012,1.14),"strap")
	finish("board_pack")

func rails() -> void:
	# A one-metre bay rises one metre, matching four native .25m steps.
	for slope in [0,1]:
		var h:=float(slope)
		for offset in [.22,.63,1.05]:
			beam(Vector3(-.481,offset+.019*h,0),Vector3(.481,offset+.981*h,0),
				.049 if offset>1 else .029,.049 if offset>1 else .029,"zinc")
		for side in [-.45,.45]:
			var y:float=h*(side+.5)
			box(Vector3(side,y+.535,0),Vector3(.045,1.055,.045),"iron")
		if slope:beam(Vector3(-.443,.073,0),Vector3(.443,.959,0),.145,.077,"iron")
		else:box(Vector3(0,.056,0),Vector3(.986,.11,.08),"iron")
		finish("stair_side" if slope else "guard")

func canopy() -> void:
	# Independent single column with two knee braces.
	box(Vector3(0,1.5,0),Vector3(.29,3,.29),"beam")
	box(Vector3(0,.115,0),Vector3(.36,.23,.36),"strap")
	for side in [-1,1]:
		beam(Vector3(0,2.04,0),Vector3(.924*side,2.928,0),.147,.204,"beam")
	for y in [.13,2.18,2.85]:
		box(Vector3(0,y,0),Vector3(.323,.09,.323),"iron")
	finish("fork_post")
	for width in [1,2]:
		var w:=float(width)-.03
		box(Vector3(0,1,0),Vector3(w-.09,1.9,.038),"glass")
		for y in [.055,.78,1.945]:
			box(Vector3(0,y,0),Vector3(w,.08,.14),"beam")
		for i in range(width*2+1):
			box(Vector3((i*.5/width-.5)*(w-.082),1,0),Vector3(.064,1.96,.135),"strap")
		finish("sash_"+str(width))
	box(Vector3(0,.26,0),Vector3(.036,.519,.036),"iron")
	for i in 4:
		box(Vector3(0,.028+i*.034,0),Vector3(.465-i*.085,.038,.465-i*.085),"strap")
	box(Vector3(0,-.021,0),Vector3(.435,.023,.435),"zinc")
	box(Vector3(0,-.045,0),Vector3(.32,.09,.32),"lit")
	finish("pendant")

func saw() -> void:
	for x in [-1.44,.0,1.44]:
		for z in [-.46,.46]:
			box(Vector3(x,.4,z),Vector3(.14,.8,.14),"paint")
	for z in [-.48,.48]:
		box(Vector3(0,.73,z),Vector3(3.56,.16,.12),"paint")
	for i in 13:
		box(Vector3((i-6)*.278,.84,0),Vector3(.116,.115,1.0),"zinc")
	box(Vector3(-.38,1.25,-.61),Vector3(.28,2.5,.36),"paint")
	box(Vector3(-.38,2.31,-.13),Vector3(.38,.39,1.19),"paint")
	box(Vector3(-.38,1.59,.18),Vector3(.032,1.53,.129),"zinc")
	box(Vector3(-.38,1.99,.18),Vector3(.159,.41,.19),"strap")
	box(Vector3(-.9,1,.62),Vector3(.39,.42,.25),"paint")
	for x in [-.99,-.81]:
		box(Vector3(x,1.05,.76),Vector3(.087,.087,.089),"coal")
	finish("bandsaw")

func details() -> void:
	box(Vector3(0,1.5,0),Vector3(.158,2.998,.158),"iron")
	for h in [.065,2.935]:
		box(Vector3(0,h,0),Vector3(.24,.125,.23),"zinc")
	finish("leg")
	# Original hand-lettered casting, packed into one static mesh.
	var letters:={"A":[14,17,17,31,17,17,17],"L":[16,16,16,16,16,16,31],
		"D":[30,17,17,17,17,17,30],"E":[31,16,16,30,16,16,31],
		"R":[30,17,17,30,20,18,17],"U":[17,17,17,17,17,17,14],
		"N":[17,25,25,21,19,19,17]}
	box(Vector3.ZERO,Vector3(2.94,.691,.1),"zinc")
	box(Vector3(0,0,.048),Vector3(2.88,.636,.038),"paint")
	material("enamel","f8dfa7")
	palette["enamel"].emission_enabled=true
	palette["enamel"].emission=Color("957e43")
	var label:="ALDER RUN"
	for i in label.length():
		if not letters.has(label[i]):continue
		for row in 7:
			for col in 5:
				if letters[label[i]][row]&(16>>col):
					box(Vector3((i*6+col-26)*.05,(3-row)*.058,.075),Vector3(.05,.058,.021),"enamel")
	finish("sign")
	box(Vector3(0,.65,0),Vector3(1.47,1.30,.075),"beam")
	for x in 6:
		var at:=(x-2.5)*.216
		box(Vector3(at,.93,.073),Vector3(.035,.035,.092),"iron")
		box(Vector3(at,.68,.092),Vector3(.14,.46,.03),"fresh",Basis.IDENTITY,x)
		box(Vector3(at,.84,.114),Vector3(.062,.04,.019),"coal")
	finish("tally")

func fittings() -> void:
	# Cross-braced antenna with a wide foot seated across the roof crown.
	for x in [-.27,.27]:
		for z in [-.27,.27]:
			box(Vector3(x,1.42,z),Vector3(.062,2.84,.062),"iron")
	for i in 5:
		for side in [-.27,.27]:
			var y:=.025+i*.56
			beam(Vector3(-.27,y,side),Vector3(.27,y+.56,side),.042,.042,"zinc")
			beam(Vector3(.27,y,side),Vector3(-.27,y+.56,side),.042,.042,"zinc")
			beam(Vector3(side,y,-.27),Vector3(side,y+.56,.27),.042,.042,"iron")
	box(Vector3(0,.063,0),Vector3(.88,.126,.88),"iron")
	box(Vector3(0,2.835,0),Vector3(.658,.062,.658),"zinc")
	box(Vector3(0,3.55,0),Vector3(.073,1.427,.073),"iron")
	finish("mast")
	for x in [-.73,.73]:
		for z in [-.195,.195]:
			box(Vector3(x,.221,z),Vector3(.084,.44,.084),"strap")
		box(Vector3(x,.438,0),Vector3(.12,.046,.53),"iron")
	for i in 4:
		box(Vector3(0,.49,(i-1.5)*.132),Vector3(1.95,.064,.125),"beam",Basis.IDENTITY,2*i)
	finish("bench")
	# Window-side work desk with writing ledge, pigeonholes and docket trays.
	for x in [-.83,.83]:
		box(Vector3(x,.403,0),Vector3(.18,.805,.664),"beam")
	box(Vector3(0,.42,-.299),Vector3(1.75,.625,.059),"paint")
	box(Vector3(0,.81,0),Vector3(1.96,.069,.78),"beam")
	for layer in 3:
		box(Vector3(.62,.908+layer*.088,0),Vector3(.48,.044,.338),"iron")
		box(Vector3(.62,.93+layer*.088,0),Vector3(.393,.028,.285),"enamel")
	for i in 4:
		box(Vector3(-.787+i*.121,.986,-.045),Vector3(.106,.29,.237),"paint" if i%2 else "strap")
		box(Vector3(-.787+i*.121,1,.077),Vector3(.072,.048,.009),"enamel")
	finish("desk")
	# Long bolted timber rim under a canopy, centred on X.
	box(Vector3.ZERO,Vector3(1.998,.268,.19),"beam")
	box(Vector3(0,.118,0),Vector3(1.999,.056,.223),"strap")
	for x in [-.89,.89]:
		box(Vector3(x,0,0),Vector3(.085,.225,.194),"iron")
		for y in [-.063,.063]:
			box(Vector3(x,y,.111),Vector3(.032,.032,.044),"zinc")
	finish("rim")
	# Stand-alone gate-length timber fence. Turns as a normal registered object.
	for x in [-1.395,1.395]:
		box(Vector3(x,.565,0),Vector3(.158,1.13,.161),"beam")
		box(Vector3(x,1.131,0),Vector3(.179,.038,.185),"zinc")
	for y in [.357,.896]:
		box(Vector3(0,y,.10),Vector3(2.962,.151,.093),"beam")
		for x in [-1.396,1.396]:
			box(Vector3(x,y,.15),Vector3(.092,.119,.021),"strap")
	finish("yard_fence")
	# Stiffener between outside landing columns. Keep one narrow collision plane.
	for side in [-1,1]:
		beam(Vector3(-2.024,.08 if side==-1 else 2.64,.025*side),
			Vector3(2.024,2.64 if side==-1 else .08,.025*side),.085,.044,"iron")
	finish("cross_brace")
	# A reveal inserted in an open doorway, one AABB per jamb and lintel.
	box(Vector3(0,1.36,0),Vector3(.108,2.72,.97),"beam")
	box(Vector3(0,.134,0),Vector3(.14,.268,.98),"strap")
	finish("jamb")
	box(Vector3.ZERO,Vector3(1.99,.274,.982),"beam")
	finish("head")

func bake() -> Resource:
	if not prepare():return null
	timber()
	rails()
	canopy()
	saw()
	details()
	fittings()
	var catalog:=Resource.new()
	catalog.set_meta("schema",1)
	catalog.set_meta("palette",palette)
	catalog.set_meta("meshes",meshes)
	return catalog
