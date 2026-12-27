# SPDX-License-Identifier: 0BSD
# Original open pages and portions CC0-1.0. These attachments live only on
# the local hands. The actual inventory and pickup resources stay intact.
extends RefCounted

const Fit=preload("right_straight.gd")
var _top:MeshInstance3D
var _leaf:MeshInstance3D
var _portion:MeshInstance3D
var _kind:=""
var _art:={}
var _paper:SurfaceTool

func _attachment(parent:Node3D,label:String)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=label
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.hide()
	parent.add_child(part)
	return part

func fit(visual:MeshInstance3D,left:Node3D,kind:String)->void:
	clear()
	_kind=kind
	if kind not in ["book","tin","berries"]:return
	var bounds:=visual.mesh.get_aabb()
	if not _top:_top=_attachment(visual,"OpenItem")
	if kind=="book":
		if not _leaf:_leaf=_attachment(visual,"LeftPage")
		if not _art.has("right"):
			var cover:=visual.mesh.surface_get_material(0)
			_art.right=_page(false,cover)
			_art.left=_page(true,cover)
		_top.mesh=_art.right
		_leaf.mesh=_art.left
		var hinge:=Vector3(bounds.end.x-.006,bounds.end.y+.001,bounds.get_center().z)
		var axes:=Basis.from_scale(Vector3(bounds.size.x-.009,1.,bounds.size.z-.009))
		_top.transform=Transform3D(axes,hinge)
		_leaf.transform=_top.transform
		return
	if not _portion:_portion=_attachment(left,"Morsel")
	var beans:=kind=="tin"
	# Use the already bound food material. A separate live material for
	# each bite would trigger shader preparation when equipping the item.
	var surface:=mini(1 if beans else 0,visual.mesh.get_surface_count()-1)
	var food:=visual.mesh.surface_get_material(surface)
	if not _art.has(kind):
		var sphere:=SphereMesh.new()
		sphere.radius=.008 if beans else .010
		sphere.height=.023 if beans else .018
		sphere.radial_segments=10
		sphere.rings=5
		var a:=sphere.surface_get_arrays(0)
		var colors:=PackedColorArray()
		colors.resize(a[Mesh.ARRAY_VERTEX].size())
		colors.fill((Color("c27847") if beans else Color("794663")).srgb_to_linear())
		a[Mesh.ARRAY_COLOR]=colors
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		mesh.surface_set_material(0,food)
		_art[kind]=mesh
	_portion.mesh=_art[kind]
	_portion.position=(Fit.BEAN if beans else Fit.BERRY) if Fit.support_trial else Fit.PORTION
	if Fit.Rest.mirror_trial and Fit.support_trial:_portion.position.y+=.0023 if beans else .003
	if beans:
		if not _art.has("stew"):_art.stew=_contents(food)
		_top.mesh=_art.stew
		_top.transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*bounds.size.x*.455),
			Vector3(bounds.get_center().x,bounds.end.y+.0005,bounds.get_center().z))

func clear()->void:
	if _portion:_portion.hide()
	if _top:_top.hide()
	if _leaf:_leaf.hide()

func animate(t:float)->void:
	if _kind=="book":
		var open:=smoothstep(.09,.36,t)*(1.-smoothstep(.68,.92,t))
		_leaf.visible=open>.01
		_top.visible=_leaf.visible
		if _leaf.visible:
			var turn:=lerpf(PI-.042,.12,open)
			_leaf.basis=Basis(Vector3.BACK,turn)*_top.basis
	elif _kind=="tin" or _kind=="berries":
		_portion.visible=t>=.34 and t<.61
		if _kind=="tin":_top.visible=t>.12 and t<.86

func _start()->void:
	_paper=SurfaceTool.new()
	_paper.begin(Mesh.PRIMITIVE_TRIANGLES)

func _finish(mat:Material)->ArrayMesh:
	_paper.set_material(mat)
	_paper.generate_normals()
	var result:=_paper.commit()
	_paper=null
	return result

func _strip(x:float,z:float,width:float,depth:float,y:float,tint:Color)->void:
	var p:=Vector3(x,y,z)
	var a:=Vector3.RIGHT*width
	var b:=Vector3.BACK*depth
	_paper.set_color(tint.srgb_to_linear())
	for point in [p,p+a,p+a+b,p,p+a+b,p+b]:_paper.add_vertex(point)

func _page(left:bool,cover:Material)->ArrayMesh:
	_start()
	var x:=0. if left else -1.
	_strip(x,-.5,1.,1.,0.,Color("e7debd"))
	if left:_strip(x,.5,1.,-1.,-.0004,Color("60533d"))
	_strip(x if left else -.056,-.5,.056,1.,.0004,Color("c9be9f"))
	_strip(x+.11,.335,.47,.036,.0008,Color("80533a"))
	for i in 17:
		if i in [3,10]:continue
		var width:=.58 if i in [2,9,16] else .741+.018*(i%3)
		_strip(x+.86-width,.245-.039*i,width,.009,.0008,Color("777562"))
	return _finish(cover)

func _contents(food:Material)->ArrayMesh:
	_start()
	# Short, flattened lenticular shapes interrupt the surface of the sauce.
	for i in 18:
		var step:=TAU/(40 if i==0 else 8)
		var centre:=Vector3.ZERO
		if i:
			centre=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*(.81*sqrt(i/17.))
			centre.y=.012
		var r:=Vector3(.171,0,.104) if i else Vector3.ONE
		_paper.set_color([Color("a54321"),Color("c07139"),Color("e69b59")][1+i%2 if i else 0].srgb_to_linear())
		for j in (40 if i==0 else 8):
			_paper.add_vertex(centre+Vector3.UP*(.059 if i else 0.))
			_paper.add_vertex(centre+Vector3(cos(j*step),0,sin(j*step))*r)
			_paper.add_vertex(centre+Vector3(cos((j+1)*step),0,sin((j+1)*step))*r)
	return _finish(food)
