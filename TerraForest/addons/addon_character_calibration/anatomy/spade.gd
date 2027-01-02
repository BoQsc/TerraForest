# SPDX-License-Identifier: 0BSD
# Original shovel performance CC0-1.0.
extends "haft.gd"

# The shovel mesh has a transverse grip, an offset shank and a curved lip.
const BAR := Vector3(.019666,-.168,0.)
const LIP := Vector3(.019666,.175,0.)
const BODY_SIZE := 1.147082/.35
const VIEW_SIZE := .89/.35
const SCOOP_RECOVERY := 84./60.
const LOAD_AT := .062
const SPILL_AT := .87
const BOWL := Vector3(.027,.143,0.)
const COUNT := 19
var earth:MultiMeshInstance3D
var spray:MultiMeshInstance3D
var _in_bowl:Array[Transform3D]=[]
var _flight:Array[Transform3D]=[]
var _velocities:=PackedVector3Array()
var _released:=-1.
# The preview selects the approach. Only the real contact selects the lift.
var digging := false

# The yard and gameplay use the same normalized, straightened blade.
# Keep the carried mesh under HeldItem for the foreground depth pass.
static func _clump(i:int)->Vector3:
	if i>=13:return Vector3(.042,.11+.008*(i-13),.017*cos(i*2.4))
	return Vector3(.031-.004*i/12.,.097+.064*i/12.,.019*sin(2.4*i))

static func attach_load(blade:MeshInstance3D,poses:Array[Transform3D]=[])->MultiMeshInstance3D:
	# Reuse the game's textured soil fragments. One batch follows the
	# blade and then renders in world space with the same grain and colour.
	var clumps:=MultiMesh.new()
	clumps.transform_format=MultiMesh.TRANSFORM_3D
	clumps.use_colors=true
	clumps.use_custom_data=true
	clumps.mesh=preload("res://addons/impact_effects/grounded_style.gd").fragment_mesh("soil")
	clumps.instance_count=COUNT
	clumps.visible_instance_count=COUNT
	poses.resize(COUNT)
	for i in COUNT:
		var grain:=fposmod(i*.618034,1.)
		var size:=(.038+.011*sin(4.*i)) if i<13 else .020
		var axes:=Basis(Vector3(1,2,3).normalized(),2.4*i).scaled(Vector3(size,size*1.25,size))
		poses[i]=Transform3D(axes,_clump(i))
		clumps.set_instance_transform(i,poses[i])
		clumps.set_instance_color(i,Color("614532").lerp(Color("ac865b"),grain).srgb_to_linear())
		clumps.set_instance_custom_data(i,Color(0.,1.,grain,0.))
	var part:=MultiMeshInstance3D.new()
	part.name="ShovelLoad"
	part.multimesh=clumps
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.hide()
	blade.add_child(part)
	return part

func prepare_soil(actor:Node3D)->void:
	if is_instance_valid(earth):return
	earth=attach_load(tool,_in_bowl)
	_flight.resize(COUNT)
	_velocities.resize(COUNT)
	for i in COUNT:
		var speed:=.38+.17*(i%4)
		_velocities[i]=Vector3(cos(i*2.4)*speed,.4+.22*(i%5),sin(i*2.4)*speed)
	spray=MultiMeshInstance3D.new()
	spray.name="ShovelSpill"
	spray.multimesh=earth.multimesh
	spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.top_level=true
	spray.hide()
	actor.add_child(spray)

func clear_soil()->void:
	if is_instance_valid(earth):earth.hide()
	if is_instance_valid(spray):
		spray.hide()
		if _released>=0.:
			for i in COUNT:spray.multimesh.set_instance_transform(i,_in_bowl[i])
	_released=-1.

# Sample after both wrists have been solved. Freeze the release frame in
# world space once, even when a turn and the wrist roll share a draw.
func present_soil(clock:RefCounted,right_axis:Vector3)->void:
	var recovery:float=clock.duration-clock.contact
	var age:float=clock.elapsed-clock.contact
	if age<LOAD_AT:return
	if _released<0.:
		if age<SPILL_AT*recovery/SCOOP_RECOVERY:
			if not earth.visible:earth.show()
			return
		earth.hide()
		_released=age
		var side:=right_axis.slide(Vector3.UP).normalized()
		spray.global_transform=Transform3D(Basis(side,Vector3.UP,side.cross(Vector3.UP)),tool.to_global(BOWL))
		var from_blade:=spray.global_transform.affine_inverse()*tool.global_transform
		for i in COUNT:_flight[i]=from_blade*_in_bowl[i]
		spray.show()
	var t:=age-_released
	var travel:=Vector3(1.12*t,-4.9*t*t,0.)
	var fade:=smoothstep(0.,.12,recovery-age)
	var roll:=Basis(Vector3.RIGHT,t*14.).scaled(Vector3.ONE*fade)
	for i in COUNT:
		var pos:=_flight[i].origin+travel+_velocities[i]*t
		spray.multimesh.set_instance_transform(i,Transform3D(roll*_flight[i].basis,pos))

# Convert from the rack's normalized mesh to authored metres. The collar is
# a straight cylinder. Re-centre the pitched bowl, rib and bright edge
# together, leaving the sleeve, transverse bar, shaft and width intact.
const CENTRE := Vector3(-.06445436,.16554082,0.)
var source:Mesh
var aligned:ArrayMesh

static func straighten(mesh:Mesh) -> ArrayMesh:
	var result:=ArrayMesh.new()
	for part in mesh.get_surface_count():
		var arrays:=mesh.surface_get_arrays(part)
		if part==1 or part==3:
			var pos:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
			for i in pos.size():
				var p:=pos[i]*BODY_SIZE+CENTRE
				if p.y<.42:continue
				if absf(p.y-.51)<.003 and Vector2(p.x,p.z).length()<.0265:continue
				# Remove the longitudinal pitch, keep the transverse dish
				# and a shallow concavity for the load. Transform the
				# normal by the inverse transpose of the local shear.
				var u:=(p.y-.409)/(.73908162-.409)
				var dx:=.139464*u*(1.39-.39*u)
				# Seat both ends of the narrow underside rib in the
				# socket and blade. The rack leaves daylight beneath it.
				if absf(p.z)<.015 and ((p.y<.445 and p.x+dx<-.009) or (p.y>.56 and p.y<.58 and p.x+dx<-.018)):
					dx+=.010 if p.y<.445 else .007
				var slope:=.139464*(1.39-.78*u)/(.73908162-.409)
				pos[i]+=Vector3.RIGHT*(dx/BODY_SIZE)
				var n:=normals[i]
				normals[i]=Vector3(n.x,n.y-slope*n.x,n.z).normalized()
				if not tangents.is_empty():
					var k:=i*4
					var t:=Vector3(tangents[k]+slope*tangents[k+1],tangents[k+1],tangents[k+2]).normalized()
					tangents[k]=t.x
					tangents[k+1]=t.y
					tangents[k+2]=t.z
			arrays[Mesh.ARRAY_VERTEX]=pos
			arrays[Mesh.ARRAY_NORMAL]=normals
			arrays[Mesh.ARRAY_TANGENT]=tangents if not tangents.is_empty() else null
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.surface_set_material(part,mesh.surface_get_material(part))
	return result

func release() -> void:
	clear_soil()
	if tool and tool.mesh==aligned:tool.mesh=source
	super.release()

func mount(c:Node,cut:bool,tip:Vector3) -> void:
	super.mount(c,cut,tip)
	if not aligned or source!=tool.mesh:
		source=tool.mesh
		aligned=straighten(source)
	tool.mesh=aligned
	ready = Stroke.shaft(Vector3(.136,-.146,-.182),Vector3(.12,.29,-1.),Vector3.UP)
	guide = BAR

# Approach with a late, accelerating drive. The point has velocity at
# contact. A miss continues along the same line before coming back.
func _approach(rest:Transform3D,draw:Transform3D,stop:Transform3D,p:float) -> Transform3D:
	var load_up := smoothstep(.015,.54,p)
	var reach := maxf(0.,(p-.435)/.565)
	var stroke := reach*reach*(1.63-.63*reach)
	var pose := rest.interpolate_with(draw,load_up).interpolate_with(stop,stroke)
	pose.origin.y += (.046 if digging else .021)*sin(PI*stroke)
	return pose

func _release(rest:Transform3D,stop:Transform3D,u:float,response:int) -> Transform3D:
	var miss := response==Contact.AIR
	var flex := .026 if response==FLESH else .009
	var run := .134 if miss else flex
	var coast := minf(1.,u/(.174 if miss else .072))
	var brake := run*coast*(2.-coast)
	var retrace := smoothstep(.108,.68,u)
	var settle := smoothstep(.54,1.,u)
	var pose := stop.interpolate_with(rest,smoothstep(.15,.94,u))
	pose.origin += stop.basis.y*(brake*(1.-retrace)-.085*sin(PI*retrace))
	pose.origin.y -= (.077 if miss else .038)*sin(PI*retrace)
	pose.basis *= Basis(Vector3.UP,-.22*retrace*(1.-settle))
	return pose

# Pry around the lip, raise the loaded bowl, then turn the wrists to spill.
func _scoop(rest:Transform3D,stop:Transform3D,lift:Transform3D,spill:Transform3D,u:float,size:float) -> Transform3D:
	var lever := smoothstep(.032,.277,u)
	var pose := stop
	var edge := (LIP-BAR)*size
	var pivot := stop*edge
	pose.basis = Basis(stop.basis.z,(-.29 if size==VIEW_SIZE else -.162)*lever)*stop.basis
	pose.origin = pivot-pose.basis*edge+stop.basis.y*.062*sin(PI*minf(1.,u/.265))
	pose = pose.interpolate_with(lift,smoothstep(.16,.526,u))
	pose = pose.interpolate_with(spill,smoothstep(.461,.693,u))
	pose = pose.interpolate_with(rest,smoothstep(.667,1.,u))
	return pose

func body_shaft(centre:Vector3,pitch:float,low_stance:float,p:float,u:float,goal:Vector3,response:int) -> Transform3D:
	var rest := Stroke.shaft(centre+Vector3(.29,-.334,-.057),Vector3(-.615,.184,-1.),Vector3.UP)
	if p<=0.:return rest
	var draw := Stroke.shaft(centre+Vector3(.36,-.234,.274),Vector3(-.435,.225,-1.),Vector3.UP)
	var aim := goal
	if aim==Vector3.ZERO:
		aim = centre+Vector3(0.,.16+sin(pitch)*1.12,-1.23*cos(pitch))
	var base := centre+Vector3(.315,-.242,-.089)
	if digging:
		draw = Stroke.shaft(centre+Vector3(.291,-.044,.01),Vector3(-.463,-.48,-1.),Vector3.UP)
		base.y = lerpf(1.113,.796,low_stance)
		base.z -= low_stance*.187
		base.x -= low_stance*.036
	var axis := (aim-base).normalized()
	var stop := Stroke.shaft(Vector3.ZERO,axis,Vector3.UP)
	stop.origin = aim-stop.basis*((LIP-BAR)*BODY_SIZE)
	if p<1.:return _approach(rest,draw,stop,p)
	if response!=Contact.SOIL:return _release(rest,stop,u,response)
	var lift := Stroke.shaft(centre+Vector3(.219,-.436,-.117),Vector3(-.21,-.055,-1.),Vector3.UP)
	var spill := Stroke.shaft(centre+Vector3(.308,-.28,-.133),Vector3(.41,-.24,-1.),Vector3.UP)
	spill.basis *= Basis(Vector3.UP,1.52)
	return _scoop(rest,stop,lift,spill,u,BODY_SIZE)

# Rigid landmarks are identical on every draw. Only the approach,
# response and the live carry target change during a stroke.
var _draw := Stroke.shaft(Vector3(.257,-.167,.052),Vector3(-.185,.145,-1.),Vector3.UP)
var _dig_draw := Stroke.shaft(Vector3(.169,-.064,-.018),Vector3(-.256,.231,-1.),Vector3.UP)
var _thrust := _stop_pose(.098)
var _dig := _stop_pose(.113)
var _lift := Stroke.shaft(Vector3(.111,-.164,-.145),Vector3(-.147,.378,-1.),Vector3.UP)
var _spill := Stroke.shaft(Vector3(.142,-.164,-.10),Vector3(.232,.418,-1.),Vector3.UP)

static func _stop_pose(tilt:float)->Transform3D:
	var stop := Stroke.shaft(Vector3.ZERO,Vector3(-.083,tilt,-1.),Vector3.UP)
	stop.origin = Vector3(0,0,-1.067)-stop.basis*((LIP-BAR)*VIEW_SIZE)
	return stop

func _optical(rest:Transform3D,p:float,u:float,response:int) -> Transform3D:
	if p<=0.:return rest
	var stop := _dig if digging else _thrust
	if p<1.:return _approach(rest,_dig_draw if digging else _draw,stop,p)
	if response!=Contact.SOIL:return _release(rest,stop,u,response)
	var spill := _spill
	spill.basis *= Basis(Vector3.UP,1.52)
	return _scoop(rest,stop,_lift,spill,u,VIEW_SIZE)

func sample(hold:Transform3D,t:float,mark:float,end:float,response:int,support:RefCounted,body_pose:=Transform3D.IDENTITY) -> Transform3D:
	var p := minf(1.,t/mark)
	var u := clampf((t-mark)/(end-mark),0.,1.)
	var outside := body_pose!=Transform3D.IDENTITY
	var target := body_pose if outside else _optical(hold,p,u,response)
	var brace := smoothstep(.37,.965,p)*(1.-smoothstep(.128,.68,u))
	var raise := smoothstep(.04,.52,p)*(1.-smoothstep(.54,.975,p))
	var dump := smoothstep(.46,.693,u)*(1.-smoothstep(.667,1.,u)) if response==Contact.SOIL else 0.
	var slide := smoothstep(.18,.84,p)*(1.-smoothstep(.19,.62,u))
	var gap := (.423 if outside else .28)-((.216 if digging else .084) if outside else .102)*slide+.024*raise
	var size := BODY_SIZE if outside else VIEW_SIZE
	seat = BAR+Vector3.UP*gap/size
	# Seat the right fist through the D and let the left feed along
	# the shaft. Both wrist transforms derive from a single rigid tool.
	var angle := -1.78+.78*raise+.39*brace+.89*dump
	if outside:
		var press := smoothstep(.49,.99,p)*(1.-smoothstep(.035,.369,u))
		angle = .16+(-1.46*press-.61*raise if digging else 1.12*brace+.23*raise)+.42*dump
	var palm := Basis(Vector3.BACK,angle)*Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT)*frame
	var heel := Basis(Vector3.UP,(1.91-.33*raise-.26*brace if outside else 1.17+.28*brace)-.86*dump)*Basis.FLIP_Z*frame*Basis.FLIP_X
	var a := Transform3D(palm,-(palm*Fit.SOCKET))
	var b := Transform3D(heel,Vector3.UP*gap-heel*LEFT)
	support.offset = a.affine_inverse()*b
	support.rolling = false
	support.follow = false
	support.right = Vector3(.58,-.91,.73)
	support.pole = Vector3(-.45,-1.,.15)
	right.set_blend_shape_value(0,0.)
	left.set_blend_shape_value(0,.52*sin(PI*slide)+.11*raise)
	var axes := palm.transposed().scaled(Vector3.ONE*size)
	tool.transform = Transform3D(axes,Fit.SOCKET-axes*BAR)
	yaw = -.13*raise+.083*brace-.15*dump
	return target*a

func transfer(view:Camera3D,clock:RefCounted) -> void:
	var p := minf(1.,clock.elapsed/clock.contact)
	var u:float = (clock.elapsed-clock.contact)/(clock.duration-clock.contact)
	var press := smoothstep(0.,.076,u)*(1.-smoothstep(.11,.56,u))
	view.v_offset += (.012 if digging else .004)*sin(PI*p)-(.018 if digging else .009)*press
	view.h_offset += .008*sin(PI*p)-.007*press
