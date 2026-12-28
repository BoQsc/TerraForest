# SPDX-License-Identifier: 0BSD
# Original lab axe geometry and finish CC0-1.0.
extends RefCounted

const EDGE := Vector3(.089,.136,0.)
const SIDES := 20
var st := SurfaceTool.new()
var model := ArrayMesh.new()

func _start(metal:float,rough:float) -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.metallic = metal
	finish.roughness = rough
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(finish)

func _face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,out:Vector3) -> void:
	var normal := (b-a).cross(c-a).normalized()
	if normal.dot(out)<0.:normal = -normal
	st.set_normal(normal)
	st.set_color(tint)
	for vertex in [a,b,c,a,c,d]:st.add_vertex(vertex)

func _loop(section:Vector4,n:int) -> Vector3:
	var t := TAU*n/SIDES
	return Vector3(section.x+section.z*cos(t),section.y,section.w*sin(t))

func _shaft(sections:Array,col:Color,grain:float) -> void:
	for k in range(1,sections.size()):
		for i in SIDES:
			var a := _loop(sections[k-1],i)
			var b := _loop(sections[k-1],i+1)
			var c := _loop(sections[k],i+1)
			var d := _loop(sections[k],i)
			var offset := grain*(.45+.32*cos(i*17.)+.23*sin(i*7.+k*.13))
			_face(a,b,c,d,col.darkened(offset),Vector3(cos(TAU*i/SIDES),0,sin(TAU*i/SIDES)))

func make() -> Mesh:
	_start(.02,.63)
	_shaft([Vector4(-.022,-.207,.0001,.0001),Vector4(-.021,-.206,.011,.008),
			Vector4(-.021,-.200,.013,.009),Vector4(-.016,-.177,.010,.007),
			Vector4(-.012,-.149,.0087,.0067),Vector4(-.012,.041,.0087,.0067),
			Vector4(-.017,.084,.010,.007),Vector4(-.014,.125,.011,.008),
			Vector4(-.012,.163,.012,.008),Vector4(-.012,.166,.0001,.0001)],Color("a96838"),.35)
	for i in 7:
		var y := .072+.005*i
		_shaft([Vector4(-.016,y,.0102,.0076),Vector4(-.016,y+.0007,.0109,.0081),
				Vector4(-.016,y+.0049,.0107,.008)],Color("503729"),.26)
	st.commit(model)
	_start(.48,.44)
	# Poll, eye, cheeks, beard, polished bevel and curved cutting edge.
	var slices := [Vector4(-.046,.121,.156,.010),Vector4(-.044,.119,.158,.012),
			Vector4(-.029,.119,.158,.012),Vector4(-.017,.118,.159,.0148),
			Vector4(-.002,.119,.159,.014),Vector4(.013,.123,.159,.009),
			Vector4(.039,.118,.162,.0068),Vector4(.055,.108,.166,.0056),
			Vector4(.074,.096,.170,.004),Vector4(.081,.095,.171,.0028),
			Vector4(.088,.094,.172,.0003)]
	for side in [-1.,1.]:
		var prev := PackedVector3Array()
		for k in slices.size():
			var s:Vector4 = slices[k]
			var strip := PackedVector3Array()
			for j in 9:
				var f := j/8.
				var crown := sin(PI*f)
				strip.append(Vector3(s.x+.004*crown*smoothstep(.04,.09,s.x),lerpf(s.y,s.z,f),side*s.w*(.84+.16*crown)))
				if not k or not j:continue
				var tint := Color("33393d") if k<9 else (Color("757e84") if k==9 else Color("c2c8ca"))
				_face(prev[j-1],prev[j],strip[j],strip[j-1],tint.lightened(.018*sin(j*.8+k*.24)+.019),Vector3.BACK*side)
			if k:
				for end in [0,8]:
					var a := prev[end]
					var b := strip[end]
					_face(a,b,Vector3(b.x,b.y,0),Vector3(a.x,a.y,0),Color("424950"),Vector3.UP if end else Vector3.DOWN)
			else:
				_face(strip[0],strip[8],Vector3(s.x,s.z,0),Vector3(s.x,s.y,0),Color("575e61"),Vector3.LEFT)
			prev = strip
	st.commit(model)
	return model
