# SPDX-License-Identifier: 0BSD
# Studio-only CC0-1.0 portrait sculpt. The fitted jaw is the reference.
# Model millimetres, relative to eye height. The face looks towards -Z.
extends RefCounted

const JointFit=preload("joint_fit.gd")
const HEIGHT:=.289
const DISTANCE:=.86
const ANGLES:=[0.,36.,90.,-55.]
const LID_REST:=.105

# The live portrait and the comparison sheets use the same white lights.
static func light(lamp:DirectionalLight3D)->void:
	var rim:=lamp.position.z>0.
	var key:=lamp.position.x>0.
	lamp.light_color=Color.WHITE
	lamp.light_energy=.72 if rim else (1.13 if key else .21)
	lamp.shadow_enabled=rim or key
	lamp.light_angular_distance=0.
	lamp.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.directional_shadow_max_distance=1.5
	lamp.shadow_bias=.015
	lamp.shadow_normal_bias=.85

static func background(env:Environment)->void:
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("314450")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.42

static func _bell(t:float,c:float,r:float)->float:
	var u:=(t-c)/r
	return exp(-u*u)

static func _patch(x:float,y:float,cx:float,cy:float,w:float,h:float)->float:
	return _bell(x,cx,w)*_bell(y,cy,h)

# Keep the real lid margins on the two globes. Bring the orbital rim
# forward below them and let the soft cheek sweep up toward the temple.
static func _sculpt(p:Vector3)->Vector3:
	var x:=absf(p.x)
	var y:=p.y-1680.
	var z:=p.z
	var front:=smoothstep(36.,63.,-z)*(1.-smoothstep(56.,67.,x))
	var reach:=front*smoothstep(-139.,-113.,y)*(1.-smoothstep(22.,42.,y))
	if reach<=0.:return p
	var orbit:=Vector2((x-31.5)/16.9,(y+1.6)/8.1).length()
	reach*=smoothstep(1.,1.62,orbit)
	var dx:=0.
	var dy:=0.
	var dz:=0. # Positive relief goes towards the viewer.
	var arch:=_patch(x,y,28.,18.+.07*(x-26.),28.,13.)
	var inner:=_patch(x,y,14.,14.,14.,12.)
	dz-=1.55*arch+1.15*inner
	dy+=1.65*arch-.5*inner
	dz+=1.8*_patch(x,y,34.,31.,30.,13.)
	var trough:=_patch(x,y,22.,-12.-.43*(x-20.),13.,6.)
	var cheek:=_patch(x,y,40.,-29.+.37*(x-39.),23.,19.)
	var pad:=_patch(x,y,26.,-39.,14.,21.)
	var lower:=_patch(x,y,42.,-50.,22.,24.)
	dz+=1.4*cheek+3.4*pad+1.9*lower-.65*trough
	dx+=1.15*cheek+.45*lower
	dy+=.5*cheek
	# Soften the root, define the wings and bed the nose in the upper
	# cheek. Leave the philtrum between the two upper lip lobes.
	var bridge:=_patch(x,y,0.,-20.,9.,17.)
	var wing:=_patch(x,y,12.,-38.,6.5,6.)
	var sulcus:=_patch(x,y,17.-.46*(y+40.),-44.,4.3,9.)
	dz+=1.55*_patch(x,y,11.,-26.,8.,12.)-1.65*bridge
	dz-=3.15*_patch(x,y,0.,-34.,11.,12.)+.85*sulcus
	dz+=.65*wing+1.65*_patch(x,y,14.,-50.,18.,12.)
	dz+=1.4*_patch(x,y,6.,-36.,4.5,7.)-.85*_patch(x,y,9.,-42.,4.,2.8)
	dz+=1.35*_patch(x,y,2.,-42.,6.,4.)-.75*_patch(x,y,0.,-37.,4.,4.)
	dx+=.35*wing+1.15*_patch(x,y,7.,-34.,5.,8.)
	dy+=.9*_patch(x,y,0.,-42.,14.,8.)
	var mouth:=_patch(x,y,0.,-64.,30.,16.)
	var corner:=_patch(x,y,23.,-65.,9.,8.)
	dz+=.8*mouth+.45*corner+.85*_patch(x,y,7.,-70.,16.,3.8)
	dz+=.6*_patch(x,y,6.,-62.,12.,3.)
	dz-=.75*_patch(x,y,7.,-65.6,18.,1.4)
	dx+=.65*corner
	dy+=1.1*corner-.4*_patch(x,y,0.,-70.,15.,6.)
	# Fill the abrupt lip groove, recess the protruding chin and round
	# its underside back to the throat. Taper both sides of the jaw.
	var chin:=_patch(x,y,0.,-94.,23.,12.)
	var floor_pad:=_patch(x,y,0.,-108.,29.,11.)
	var jaw:=_patch(x,y,42.,-77.-.38*(46.-x),15.,19.)
	dz+=1.5*_patch(x,y,0.,-78.,18.,5.5)-1.75*chin-2.2*floor_pad
	dz+=.75*_patch(x,y,0.,-91.,16.,6.)
	dz+=.75*_patch(x,y,27.,-82.,15.,13.)
	dy-=.9*floor_pad+.45*chin
	dx-=2.1*jaw
	return p+Vector3(signf(p.x)*dx,dy,-dz)*reach

# Cross sections of the nose at 3 mm intervals, starting on the
# midline. Read down the bridge, across the domes and back underneath
# the tip. Use a reflected tangent at the septum and blend the outside
# of each section into the existing cheeks. Depth is positive forwards.
const NOSE_Y:=[4.,0.,-7.,-15.,-22.,-28.,-32.,-35.,-38.,-40.,-42.,-44.,-47.,-51.,-55.]
const NOSE:=[
	[93.,92.9,92.6,92.7,93.,93.,92.,91.],
	[92.,91.8,91.6,91.8,92.4,92.7,92.,91.],
	[96.,95.5,94.1,93.,92.5,92.,91.9,91.8],
	[100.,99.4,97.1,95.5,94.3,93.3,92.9,92.9],
	[103.5,102.7,100.2,97.5,95.5,94.2,93.6,93.2],
	[106.8,106.,103.3,99.6,97.,95.2,93.5,92.6],
	[109.5,109.,106.7,102.,99.,96.3,92.8,91.5],
	[110.6,110.3,108.,104.8,102.6,98.8,93.,91.],
	[110.8,110.4,107.8,104.1,103.1,100.,94.,90.7],
	[110.2,109.5,106.,101.6,101.6,99.,93.7,90.4],
	[108.8,107.7,102.7,98.,99.2,97.2,93.,90.2],
	[106.4,105.2,100.2,97.8,97.,95.,92.,90.],
	[101.,100.6,99.,97.,95.,93.,90.7,89.6],
	[97.,97.4,96.9,95.3,93.6,92.,90.5,89.7],
	[97.,97.9,97.3,95.6,94.,92.5,91.,90.]
]

static func _section(row:Array,x:float)->float:
	var k:=floori(x/3.)
	return cubic_interpolate(row[k],row[k+1],row[absi(k-1)],row[mini(k+2,7)],x/3.-k)

static func _nose(x:float,y:float)->float:
	var k:=0
	while y<NOSE_Y[k+1]:k+=1
	var t:=inverse_lerp(NOSE_Y[k],NOSE_Y[k+1],y)
	return cubic_interpolate(_section(NOSE[k],x),_section(NOSE[k+1],x),
		_section(NOSE[maxi(k-1,0)],x),_section(NOSE[mini(k+2,NOSE.size()-1)],x),t)

# Keep the eye contact loops fixed. Model from the brow bone down to
# the cheek as one surface around each opening, with a higher outer arch.
static func _contour(p:Vector3)->Vector3:
	var x:=absf(p.x)
	var side:=signf(p.x)
	var y:=p.y-1680.
	var depth:=-p.z
	var dx:=0.
	var dy:=0.
	var relief:=0.
	if y> -68. and depth>28.:
		var front:=smoothstep(28.,62.,depth)*(1.-smoothstep(54.,69.,x))
		var orbit:=Vector2((x-31.5)/16.9,(y+1.6)/8.1).length()
		var skin:=smoothstep(.98,1.38,orbit)
		var arch_y:=15.-.009*(x-32.)*(x-32.)
		var brow:=_patch(x,y,30.,arch_y,19.,7.)
		var glabella:=_patch(x,y,0.,12.,13.,10.)
		relief-=3.15*_patch(x,y,1.,18.,46.,11.)+.6*_patch(x,y,42.,19.,11.,11.)
		relief+=2.15*brow+.3*glabella+1.55*_patch(x,y,20.,34.,32.,15.)
		dy+=(1.85+side*.6)*brow+.65*glabella
		# Orbicularis pad, tear trough and the slope of the malar fat pad.
		var outer:=_patch(x,y,49.,.5,10.,11.)
		var pad:=_patch(x,y,30.,-10.+.012*(x-31.)*(x-31.),17.,4.5)
		var tear:=_patch(x,y,22.,-14.-.42*(x-24.),11.,3.8)
		var cheek:=_patch(x,y,41.,-26.+.31*(x-40.),17.,17.)
		var apple:=_patch(x,y,28.,-35.+.53*(x-28.),12.,19.)
		relief+=2.55*outer+2.75*pad-.8*tear+1.15*_patch(x,y,19.,-10.,10.,10.)
		relief+=1.55*_patch(x,y,33.,7.,16.,3.5)+2.1*cheek+1.85*apple
		relief-=.6*_patch(x,y,46.,-48.,14.,15.)
		dx+=.45*cheek-.75*_patch(x,y,43.,-49.,22.,17.)
		dy+=.9*cheek
		if x<18. and y> -55. and y<4.:
			var nose:=smoothstep(-55.,-48.,y)*(1.-smoothstep(0.,4.,y))*(1.-smoothstep(15.,18.,x))
			# Retain a portion of the steep alar fold on the narrow
			# triangles between the domes and the nostril rims.
			nose*=1.-.4*_patch(x,y,10.,-37.,4.,5.)-.46*_patch(x,y,13.,-20.,6.,11.)
			relief=lerpf(relief,_nose(x,y)-depth,nose)
		dx+=smoothstep(1.,12.,x)*1.3*_patch(x,y,12.,-39.,9.,10.)
		dy-=1.35*_patch(x,y,0.,-38.,10.,10.)
		var weight:=front*skin*smoothstep(-68.,-53.,y)*(1.-smoothstep(35.,49.,y))
		p+=Vector3(side*dx,dy,-relief)*weight
	if y< -38. and y> -126. and depth> -16.:
		# Carve back the sides below the cheekbones. Keep the masseter
		# above a rounded jaw angle and a wide chin pad below the lips.
		var lateral:=smoothstep(21.,50.,x)
		var angle:=_patch(depth,y,13.,-75.,22.,16.)*lateral
		var ramus:=_patch(depth,y,27.,-61.,26.,19.)*lateral
		var edge:=_patch(depth,y,54.,-93.+.36*(54.-depth),25.,14.)
		var chin:=_patch(x,y,0.,-96.,24.,13.)*smoothstep(60.,80.,depth)
		var taper:=_patch(depth,y,38.,-72.,43.,23.)*lateral
		dx=1.1*ramus-2.2*angle-3.05*taper-1.1*lateral*edge
		dy=3.4*angle+2.5*edge-.75*chin
		relief=1.9*_patch(x,y,0.,-82.,21.,7.)-.65*chin
		relief+=1.25*_patch(x,y,11.,-91.,10.,10.)-.8*_patch(x,y,30.,-82.,11.,13.)
		# The contact line and lip lobes cross the centre at different
		# heights. Break the mirror symmetry gently at the mouth corners.
		var corner:=_patch(x,y,23.,-64.,10.,10.)
		dy+=(.45-.63*side)*corner-.25*_patch(x,y,0.,-64.,12.,7.)
		dx+=.85*corner
		relief-=.8*corner+1.15*_patch(x,y,0.,-65.,21.,14.)
		relief+=.82*_patch(x,y,6.,-61.,7.,3.)+1.05*_patch(x,y,0.,-70.,14.,3.7)
		relief-=.4*_patch(x,y,0.,-65.4,17.,1.5)
		var weight:=smoothstep(-16.,4.,depth)*smoothstep(-126.,-110.,y)*(1.-smoothstep(-56.,-38.,y))
		p+=Vector3(side*dx,dy,-relief)*weight
	return p

# Round the steps between the coarse forehead and cheek loops. Only
# move along the surface normal so the portrait stays registered.
# Keep the eye margins, lip contact line and hair boundary fixed.
static func _fair(points:PackedVector3Array,rows:Array,refining:bool)->void:
	var faces:PackedInt32Array=rows[Mesh.ARRAY_INDEX]
	var normals:PackedVector3Array=rows[Mesh.ARRAY_NORMAL]
	var mask:=PackedFloat32Array()
	for p in points:
		var x:=absf(p.x)*1000.
		var y:=p.y*1000.-1680.
		if refining:
			var front:=smoothstep(.037,.068,-p.z)
			var forehead:=_patch(x,y,23.,18.,32.,12.)*front
			var nose:=.35*_patch(x,y,0.,-37.,10.,9.)*front
			var jaw:=_patch(-p.z*1000.,y,28.,-82.,48.,17.)*smoothstep(27.,49.,x)
			mask.append(maxf(maxf(forehead,nose),jaw)*smoothstep(1.13,1.55,Vector2((x-31.5)/17.,(y+1.6)/8.1).length()))
			continue
		var strength:=smoothstep(.043,.068,-p.z)*smoothstep(-117.,-91.,y)*(1.-smoothstep(25.,39.,y))
		strength*=smoothstep(1.05,1.52,Vector2((x-31.5)/17.,(y+1.6)/8.1).length())
		strength*=1.-(1.-smoothstep(25.,39.,x))*(1.-smoothstep(9.,19.,absf(y+65.)))
		strength*=1.-.55*_patch(x,y,0.,-89.,20.,12.)
		mask.append(strength)
	var delta:=PackedVector3Array()
	var count:=PackedInt32Array()
	delta.resize(points.size())
	count.resize(points.size())
	for pass_id in 2:
		delta.fill(Vector3.ZERO)
		count.fill(0)
		for i in range(0,faces.size(),3):
			var a:=faces[i]
			var b:=faces[i+1]
			var c:=faces[i+2]
			if mask[a]+mask[b]+mask[c]==0.:continue
			var centre:=(points[a]+points[b]+points[c])/3.
			delta[a]+=centre-points[a]
			delta[b]+=centre-points[b]
			delta[c]+=centre-points[c]
			count[a]+=1
			count[b]+=1
			count[c]+=1
		for i in points.size():
			if mask[i]==0. or count[i]==0 or rows[Mesh.ARRAY_TEX_UV2][i].x>1.5:continue
			var move:=normals[i].dot(delta[i])/count[i]
			points[i]+=normals[i]*mask[i]*clampf(.78*move,-.00068,.00068)

static func build(reference:ArrayMesh,refining:=false)->ArrayMesh:
	var mesh:=reference.duplicate() as ArrayMesh
	var id:=mesh.surface_find_by_name("Head_0")
	var rows:=mesh.surface_get_arrays(id)
	var mat:=mesh.surface_get_material(id)
	var src:PackedVector3Array=rows[Mesh.ARRAY_VERTEX]
	var points:=src.duplicate()
	var colors:PackedColorArray=rows[Mesh.ARRAY_COLOR]
	var chart:PackedVector2Array=rows[Mesh.ARRAY_TEX_UV2]
	for i in src.size():
		var p:=src[i]*1000.
		if refining:
			if p.z<16. and p.y>1554. and p.y<1729. and chart[i].x<=1.5:
				points[i]=_contour(p)*.001
			continue
		if p.z>=-36. or p.y<1541. or p.y>1722.:continue
		if chart[i].x>1.5:
			# Use the rig's authored travel, with the same sphere sweep
			# as the playable lids. Keep clearance even on the clay mesh.
			var y:=p.y-1679.
			var dy:=LID_REST*chart[i].y
			var radius2:=196.-pow(absf(p.x)-31.5,2.)
			var dz:=sqrt(maxf(0.,radius2-y*y))-sqrt(maxf(0.,radius2-(y+dy)*(y+dy)))
			points[i]=src[i]+Vector3(0.,dy,dz)*.001
			continue
		points[i]=_sculpt(p)*.001
		# The portrait already has some shading. Ease the baked shadow
		# under the brow and beneath the lower lip for moving light.
		var x:=absf(p.x)
		var y:=p.y-1680.
		var light:=1.+.13*_patch(x,y,21.,9.,23.,7.)+.16*_patch(x,y,1.,-78.,17.,6.)
		var tint:=colors[i]
		colors[i]=Color(tint.r*light,tint.g*light,tint.b*light,tint.a)
	_fair(points,rows,refining)
	# The scalp and face have separate UV charts. Preserve all shared
	# positions on both sides of that boundary, even under the sideburns.
	var border:={}
	var scalp:=mesh.surface_get_arrays(mesh.surface_find_by_name("Head_1"))
	for p in scalp[Mesh.ARRAY_VERTEX]:border[p]=true
	for i in src.size():
		if border.has(src[i]):points[i]=src[i]
	rows[Mesh.ARRAY_NORMAL]=JointFit._normals(src,points,rows[Mesh.ARRAY_INDEX],rows[Mesh.ARRAY_NORMAL])
	rows[Mesh.ARRAY_VERTEX]=points
	rows[Mesh.ARRAY_COLOR]=colors
	mesh.surface_remove(id)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rows,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var last:=mesh.get_surface_count()-1
	mesh.surface_set_name(last,"Head_0")
	mesh.surface_set_material(last,mat)
	return mesh

# Same optical axis and vertical coverage at the target plane. Perspective
# changes only the projection, so the two rows retain the same framing.
static func frame(lens:Camera3D,model:Skeleton3D,perspective:bool)->void:
	var skull:=model.get_bone_global_pose(model.joints.Head)
	var centre:=model.transform*(skull*Vector3(0.,.078,-.009))
	lens.keep_aspect=Camera3D.KEEP_HEIGHT
	lens.look_at_from_position(centre+Vector3.FORWARD*DISTANCE,centre)
	if perspective:lens.set_perspective(rad_to_deg(2.*atan(.5*HEIGHT/DISTANCE)),.015,8.)
	else:lens.set_orthogonal(HEIGHT,.015,8.)
