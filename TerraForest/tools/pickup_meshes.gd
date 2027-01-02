# SPDX-License-Identifier: 0BSD
# Original shared supply geometry, moved from player_runtime/item_models.gd.
# Build one independent surface per invocation.
extends RefCounted

var _surface:=SurfaceTool.new()

func build(item:int)->ArrayMesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match item:
		0:_pouch()
		220:_coal()
		224:_offcuts()
		225:_cloth()
		229:_apple()
		230:_bottle()
		601:_coins()
	_surface.generate_normals()
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.roughness=.46 if item in [224,230,601] else .9
	material.metallic=.42 if item in [224,601] else 0
	_surface.set_material(material)
	return _surface.commit()

func _triangle(a:Vector3,b:Vector3,c:Vector3,tint:Color)->void:
	_surface.set_color(tint)
	_surface.add_vertex(a)
	_surface.add_vertex(b)
	_surface.add_vertex(c)

## Join successive cross sections, closing both ends. Each row gives the
## axial coordinate, radius, side color and optional alternating fold depth.
func _profile(pose:Transform3D,outline:PackedVector2Array,rows:Array,cap:Color)->void:
	var last:=PackedVector3Array()
	var n:=outline.size()
	for row:Array in rows:
		var ring:=PackedVector3Array()
		for i in n:
			var p:=outline[i]*float(row[1])
			if row.size()>3 and i%2:p*=1.0-float(row[3])
			ring.append(pose*Vector3(p.x,row[0],p.y))
		for i in n:
			var j:=(i+1)%n
			if last.is_empty():
				_triangle(pose*Vector3(0,row[0],0),ring[j],ring[i],row[2])
			else:
				_triangle(last[i],last[j],ring[j],row[2])
				_triangle(last[i],ring[j],ring[i],row[2])
		last=ring
	var tip:=pose*Vector3(0,rows.back()[0],0)
	for i in n:_triangle(tip,last[i],last[(i+1)%n],cap)

func _circle(count:int)->PackedVector2Array:
	var ring:=PackedVector2Array()
	for i in count:ring.append(Vector2.from_angle(TAU*i/count))
	return ring

func _pouch()->void:
	var leather:=Color("885135")
	var canvas:=Color("bd8756")
	var gold:=Color("f1c578")
	var cord:=Color("493329")
	_profile(Transform3D.IDENTITY,_circle(20),[
		[-.17,.094,leather],[-.148,.13,leather],[-.105,.151,canvas,.035],
		[-.015,.145,canvas,.08],[.045,.111,canvas,.16],[.080,.058,canvas,.24],
		[.081,.061,cord],[.093,.061,cord],[.096,.054,gold],[.101,.054,cord],
		[.136,.089,canvas,.32],[.144,.085,leather,.32]],leather)
	# Knot and two uneven hanging ends.
	_profile(Transform3D(Basis.IDENTITY,Vector3(0,.086,.061)),_circle(8),
		[[-.016,.013,cord],[0,.022,gold],[.015,.01,gold]],cord)
	for side:float in [-1,1]:
		var start:=Vector3(0,.084,.066)
		var tail:=Vector3(.043*side,-.074+.014*side,.075)
		var pose:=Transform3D(Basis(Quaternion(Vector3.UP,tail.normalized())),start)
		_profile(pose,_circle(6),[[0,.006,cord],[tail.length(),.006,cord],[tail.length()+.016,.009,gold]],gold)

# Original CC0-1.0 sport bottle with a narrow open drinking spout. One
# opaque surface, a dark foot, two grip rings and a lemon-coloured band.
func _bottle()->void:
	var resin:=Color("277b8a")
	var shade:=Color("15536b")
	var grip:=Color("174356")
	var trim:=Color("f8c857")
	var base:=Transform3D(Basis.IDENTITY,Vector3(0,-.17,0))
	_profile(base,_circle(20),[
		[0,.023,grip],[.004,.027,grip],[.012,.027,shade],[.015,.026,resin],
		[.021,.021,shade],[.026,.019,resin],[.106,.019,resin],[.113,.020,shade],
		[.117,.025,trim],[.128,.025,Color("f4edcf")],[.131,.024,trim],
		[.134,.022,Color("3796a0")],
		[.139,.017,resin],[.143,.016,shade],[.144,.019,grip],[.150,.019,grip,.045],
		[.154,.019,trim],[.157,.017,grip],[.158,.009,grip],[.172,.009,Color("ece7d3")],
		[.175,.010,Color("e0d9bd")],[.178,.010,Color("fff9e3")],[.178,.006,Color("c4bdab")],
		[.172,.006,Color("28363a")]],Color("10232a"))

func _apple()->void:
	# A shallow dimple, five lobes, bent stem and folded leaf.
	var shape:=_circle(20)
	for i in shape.size():shape[i]*=1.0+.037*cos(TAU*i/4.0)
	var skin:=Color("d82f23")
	var stem:=Color("754326")
	var leaf:=Color("76a62d")
	var base:=Transform3D(Basis.IDENTITY,Vector3(0,-.17,0))
	_profile(base,shape,[
		[0,.021,Color("852130")],[.008,.032,Color("ad1e25")],
		[.031,.045,Color("c52624")],[.058,.050,skin],[.076,.046,Color("eb3b1b")],
		[.088,.036,Color("f45123")],[.091,.022,Color("ff6931")],
		[.080,.008,Color("bf2c1e")]],Color("92212b"))
	var tilt:=Basis(Vector3.BACK,-.28)
	_profile(base*Transform3D(tilt,Vector3(0,.078,0)),_circle(7),
		[[0,.0036,stem],[.023,.003,stem],[.038,.0027,stem]],Color("bd8350"))
	var root:=base*Vector3(.007,.101,0)
	var tip:=root+Vector3(-.054,.015,.006)
	var mid:=root+Vector3(-.026,.018,.002)
	for side:float in [-1,1]:
		var edge:=mid+Vector3(0,-.008+.005*side,side*.014)
		var tint:=leaf if side<0 else leaf.darkened(.24)
		for end:Vector3 in [root,tip]:
			_triangle(end,edge,mid,tint)
			_triangle(end,mid,edge,tint)

func bake_pickup_mesh(textures:Dictionary,sizes:Dictionary)->ArrayMesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_uv2(Vector2.ZERO)
	_surface.set_uv(Vector2.ZERO)
	_pouch()
	_surface.set_uv(Vector2.ONE)
	_apple()
	# Each silhouette shares the existing 256-instance universal batch.
	# Membership masks change only when the ordered visible IDs change.
	var params:="uniform int apples[8];\n"
	var select:="int variant_id = (apples[INSTANCE_ID / 32] >> (INSTANCE_ID % 32)) & 1;\n"
	var shade:=""
	var variant:=1
	for id:int in textures:
		var texture:Texture2D=textures[id]
		var vertices:PackedVector3Array=texture.get_meta("vertices")
		var uv:PackedVector2Array=texture.get_meta("uv")
		variant+=1
		_surface.set_uv(Vector2(variant,0))
		_surface.set_color(Color.WHITE)
		# Each face gets clockwise winding and a flat normal.
		for i in range(0,vertices.size(),3):
			var normal:Vector3=(vertices[i+2]-vertices[i]).cross(vertices[i+1]-vertices[i])
			var reverse:=normal.y*(vertices[i].y+.17-.00001)<0 and uv[i].x>=0
			for j in 3:
				var k:=i+(2-j if reverse else j)
				_surface.set_uv2(uv[k])
				_surface.add_vertex(vertices[k])
		params+="uniform int bits%d[8];\nuniform sampler2D icon%d : source_color, filter_linear_mipmap;\n"%[id,id]
		select+="if (((bits%d[INSTANCE_ID / 32] >> (INSTANCE_ID %% 32)) & 1) != 0) { variant_id = %d; }\n"%[id,variant]
		shade+="if (int(round(UV.x)) == %d) { ALBEDO = UV2.x < 0.0 ? vec3(0.035) : texture(icon%d, UV2).rgb; }\n"%[variant,id]
	_surface.generate_normals()
	_surface.index()
	_surface.optimize_indices_for_cache()
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
%s
void vertex() {
	%s
	if (variant_id != int(UV.x)) { VERTEX = vec3(0.0); }
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	ALBEDO = COLOR.rgb;
	%s
	ROUGHNESS = 0.9;
}"""%[params,select,shade]
	var material:=ShaderMaterial.new()
	material.shader=shader
	# Embed GPU-ready profiles. The inventory can load its independent
	# lossless thumbnails later without a first-visible shader build.
	for id:int in textures:
		var image:Image=textures[id].get_image()
		if image.is_compressed():image.decompress()
		image.convert(Image.FORMAT_RGB8)
		image.generate_mipmaps()
		if image.compress(Image.COMPRESS_S3TC)!=OK:return null
		material.set_shader_parameter("icon%d"%id,ImageTexture.create_from_image(image))
	material.set_meta("item_ids",textures.keys())
	_surface.set_material(material)
	var compact:=_surface.commit()
	# Fit each silhouette independently. The alpha contour can exclude a
	# few transparent edge pixels, so measure its vertices, not the icon.
	# Share textures, instance masks and the original compact mesh.
	var arrays:=compact.surface_get_arrays(0)
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var ids:=textures.keys()
	for id:int in sizes:
		var tag:=ids.find(id)+2
		var profile:=PackedInt32Array()
		var box:=AABB()
		for i in vertices.size():
			if roundi(uv[i].x)!=tag:continue
			box=AABB(vertices[i],Vector3.ZERO) if profile.is_empty() else box.expand(vertices[i])
			profile.append(i)
		if not box.has_volume():return null
		var size:Vector3=sizes[id]
		var floor_center:=Vector3(0,-.17+size.y*.5,0)
		for index in profile:
			vertices[index]=(vertices[index]-box.get_center())*size/box.size+floor_center
	arrays[Mesh.ARRAY_VERTEX]=vertices
	var original:=ArrayMesh.new()
	original.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	original.surface_set_material(0,material)
	original.set_meta("compact",compact)
	return original

func _offcuts()->void:
	var color:=Color("8297a4")
	var outline:=PackedVector2Array([Vector2(-.12,-.052),Vector2(.095,-.052),
		Vector2(.08,-.012),Vector2(.14,-.018),Vector2(.105,.052),
		Vector2(-.115,.052),Vector2(-.14,.028),Vector2(-.14,-.032)])
	for i in 3:
		var base:=Vector3(0,-.17+.023*i,0)
		var shade:=color.lightened(.08*i)
		_profile(Transform3D(Basis(Vector3.UP,(i-1)*.52),base),outline,[
			[0,.91,color],[.006,1.0,shade.darkened(.2)],[.017,1.0,shade],
			[.023,.94,shade.lightened(.25)]],shade)

func _cloth()->void:
	var fabric:=Color("9d8058")
	var end:=Color("d9b685")
	var ring:=_circle(10)
	for i in 3:
		var center:=Vector3(0,-.113,0)
		if i<2:center.z=.056 if i else -.056
		else:center.y+=.096
		var pose:=Transform3D(Basis(Vector3.BACK,PI/2),center)
		var length:=.142-.009*i
		_profile(pose,ring,[[-length,.031,end],[-length+.001,.05,end.darkened(.18)],
			[-length+.005,.055,fabric],[length-.005,.055,fabric.lightened(i*.07)],
			[length-.001,.05,end],[length,.031,end.darkened(.18)]],end)
		for offset:float in [-.074,.074]:
			_profile(pose,ring,[[offset,.057,fabric],[offset+.013,.057,Color("d1b27d")]],fabric)

func _coal()->void:
	var tint:=Color("2d2e35")
	var ring:=PackedVector2Array([Vector2(1,0),Vector2(.65,.66),Vector2(-.1,.89),
		Vector2(-.74,.61),Vector2(-1,-.28),Vector2(-.21,-.81),Vector2(.64,-.77)])
	for i in 3:
		var center:=Vector3(-.059,-.17,0) if i==0 else Vector3(.075,-.17,.061 if i==1 else -.07)
		var radius:=.103 if i==0 else .079
		var color:=tint.lightened(i*.04)
		_profile(Transform3D(Basis(Vector3.UP,i*2.2),center),ring,[
			[0,radius*.58,color],[.048,radius,color.darkened(.25)],
			[.104,radius*.89,color,.27],[.183-.025*i,radius*.46,color.lightened(.06)]],color)

func _coins()->void:
	var gold:=Color("eab246")
	var ring:=_circle(16)
	for i in 3:
		var center:=Vector3(-.062,-.17,0) if i==0 else Vector3(.054,-.17,.065 if i==1 else -.065)
		for j in 4-i:
			var pose:=Transform3D(Basis.IDENTITY,center+Vector3(.008*sin(3*j+i),j*.022,0))
			_profile(pose,ring,[[0,.06,gold],[.004,.064,gold.darkened(.35)],
				[.018,.064,gold],[.022,.059,gold.lightened(.34)],[.023,.046,gold.darkened(.15)]],gold)
