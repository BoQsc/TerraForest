# SPDX-License-Identifier: 0BSD
# Original shovel performance CC0-1.0.
extends "haft.gd"

# The shovel mesh has a transverse grip, an offset shank and a curved lip.
const BAR := Vector3(.019666,-.168,0.)
const LIP := Vector3(.019666,.175,0.)
const BODY_SIZE := 1.147082/.35
const VIEW_SIZE := .89/.35
const SCOOP_RECOVERY := 84./60.
# The preview selects the approach. Only the real contact selects the lift.
var digging := false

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
