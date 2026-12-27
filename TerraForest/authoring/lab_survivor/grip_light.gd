# SPDX-License-Identifier: 0BSD
# Soft contact for a single fixed grasp. Baked once at authoring time.
extends RefCounted

const DIGIT:=preload("res://addons/addon_character_calibration/anatomy/hand_rest.gd").DIGIT
const SAMPLES:=160
const RANGE_MM:=27.

# A deterministic cosine-weighted hemisphere, with near hits contributing
# most. Ray offsets must stay smaller than the space between opposed pads.
static func visibility(surface:TriangleMesh,origin:Vector3,n:Vector3)->float:
	var x:=Vector3.UP if absf(n.y)<.8 else Vector3.RIGHT
	var u:=x.cross(n).normalized()
	var v:=n.cross(u)
	var start:=origin+n*.035
	var blocked:=0.
	for ray in SAMPLES:
		var r2:=(ray+.5)/SAMPLES
		var phi:=ray*2.39996323
		var dir:=sqrt(r2)*(cos(phi)*u+sin(phi)*v)+sqrt(1.-r2)*n
		var hit:=surface.intersect_segment(start,start+dir*RANGE_MM)
		if not hit.is_empty():
			blocked+=1.-smoothstep(1.,RANGE_MM,start.distance_to(hit.position))
	return 1.-blocked/SAMPLES

# Upper area contains the palm. Lower area contains the thumb and
# two lanes of curled skin. Primary skin separates the islands.
const CROP:=Rect2i(112,396,336,520)
const SHEET:=Vector2(288,512)
const PALM:=Vector2(288,356)
# Dorsal thumb. Rows follow the flexion crease and nail bed by distance.
const THUMB_Y:=[10.,24.,37.,47.5,65.,85.,106.,128.,139.,144.,148.]
const THUMB_X:=13.33
# Follow the centre of the straightened nail from cuticle to free edge.
const NAIL_AXIS:=[THUMB_X,THUMB_X,THUMB_X,12.58,12.46,12.32,12.25,12.22,12.18,12.1,12.]

# One skin island under the whole thumbnail. The straight nail margins
# become a rounded cuticle proximally and a narrow free edge distally.
# Both the albedo and nail roughness use this boundary. Return the
# transverse coordinate, distances from the cuticle and free edge, and
# signed distance to the outline (positive inside), in chart texels.
static func thumb_nail(x:float,y:float)->Vector4:
	var u:float=(x-.035*(y-83.))/33.25
	var s:=absf(u)
	var arc:=sqrt(maxf(0.,1.-pow(minf(s,1.),3.14)))
	var centre:=83.
	var start:=centre-31.*arc+1.1*u+.18*sin(x*.245)
	var end:=centre+29.*arc+1.8*u-.23*cos(x*.125)
	var delta:=minf((1.-s)*33.25,minf(y-start,end-y))
	if s>1.:delta=-Vector2((s-1.)*33.25,y-centre).length()
	return Vector4(u,y-start,end-y,delta)

# Build the knuckle and thumbnail region in the lower left of the atlas.
static func thumb_texels(ref:Image,atlas:Image)->void:
	for row in 156:
		for col in 184:
			var x:=col-92.
			var y:=float(row)
			var sample:=thumb_nail(x,y)
			var u:=sample.x
			var s:=absf(u)
			var delta:=sample.w
			# Preserve small colour variations from the existing reference
			# within each anatomical region. Keep lighting in the mesh.
			# The complete rotated patch must stay below the wooden shaft.
			var px:=roundi(1009.+.476*x-.145*(y-76.))
			var py:=roundi(96.+.114*x+.321*(y-76.))
			var skin:=ref.get_pixel(px,py)
			var nx:=clampf(x,-35.,35.)
			var ny:=clampf(y-83.,-35.,28.)
			var src:=ref.get_pixel(roundi(916.+.376*nx-.465*ny),roundi(144.+.345*nx+.36*ny))
			var lines:=0.
			for i in 4:
				var lane:=14.+6.7*i+.035*x+(1.02+i*.27)*sin(.091*x+i*2.7)+.0023*x*x
				var width:=.81+.33*sin(1.11*i+.045*x)
				var active:=exp(-pow((x+1.+sin(2.4*i)*24.)/44.,2.))
				var bend:=(y-lane)/width
				lines+=active*(.44*exp(-pow(bend-1.6,2.))-exp(-bend*bend))
			var grain:=.015*(sin(x*21.43)*cos(y*8.373)+.5*sin(2.85*y+1.23*x))
			var level:=grain+.49*(skin.r-.764)+.114*lines
			var tint:=Color(.685,.448,.351).lerp(skin,.26)+Color(level,.93*level,.86*level,0.)
			var trench:=exp(-pow((delta+.66)/1.5,2.))
			var fold:=exp(-pow((delta+3.45)/2.47,2.))*(1.-smoothstep(98.,125.,y))
			tint+=Color(.056,.049,.043,0.)*fold-Color(1.,.98,.83,0.)*(.087*trench)
			var bed:=Color(.748,.485,.436).lerp(src,.38)
			var lune:=smoothstep(-2.,1.6,9.2-9.*s*s-sample.y)
			var free:=(1.-smoothstep(3.25,4.75,sample.z))*(1.-smoothstep(.76,1.,s))
			var centre_glint:=.039*exp(-pow((u-.17+.1*sin(.075*y))/.315,2.))
			var shine:=centre_glint+.027*sin(u*1.72)+.011*sin(x*2.14+.08*y)+.007*sin(x*.52)
			shine+=.010*cos(y*.36)+grain*.41-.065*exp(-pow((delta-2.)/3.,2.))
			bed+=Color(.067,.119,.110,0.)*lune+Color(.132,.164,.118,0.)*free+Color(shine,shine,shine,0.)
			var value:=tint.lerp(bed,smoothstep(-1.,1.05,delta))
			value.b=minf(value.b,value.r-.127)
			value.a=1.
			atlas.set_pixel(col,356+row,value)

# The inner palm is lit in three dimensions. Transfer closed-hand
# creases into the radial pad and blend away the original shading.
static func skin_panel(ref:Image,patch:Image)->Image:
	# Keep the lower corners of the open palm panel inside the wrist.
	for j in range(220,patch.get_height()):
		var y:=CROP.position.y+j
		var left:=roundi(121.+57.*smoothstep(633.,801.,y))
		var right:=roundi(441.-69.*smoothstep(717.,778.,y)+32.*smoothstep(795.,910.,y))
		for k in range(left-CROP.position.x):patch.set_pixel(k,j,ref.get_pixel(left,y))
		for k in range(right-CROP.position.x,patch.get_width()):patch.set_pixel(k,j,ref.get_pixel(right,y))
	patch.resize(int(PALM.x),int(PALM.y),Image.INTERPOLATE_LANCZOS)
	# Trace the radial pad from the thumb joint to the heel. Stay
	# clear of the fingertips to avoid copying their cast shadow.
	for y in range(84,284):
		var v:=CROP.position.y+(y+.5)*CROP.size.y/PALM.y
		var distance:=smoothstep(524.,585.,v)*(1.-smoothstep(742.,800.,v))
		for x in range(82,patch.get_width()):
			var u:=CROP.position.x+(x+.5)*CROP.size.x/PALM.x
			var arc:=clampf((v-524.)/276.,0.,1.)
			var radial:=smoothstep(315.,430.,u)
			var px:=roundi(1077.+54.*arc+99.*arc*arc-27.*radial)
			var py:=roundi(171.+1.06*(381.-u)-.27*(v-652.)+72.*arc*arc-43.*arc)
			var mask:=distance*smoothstep(227.,284.,u)*(1.-smoothstep(309.,351.,u))
			mask*=smoothstep(0.,20.,py-68.-maxf(0.,px-1120.)*1.35)
			mask*=1.-smoothstep(278.,320.,py)
			mask*=smoothstep(1052.,1087.,px)*(1.-smoothstep(1180.,1220.,px))
			if mask<=.001:continue
			var sample:=ref.get_pixel(px,py)
			var average:=0.
			for dx in [-7,0,7]:
				for dy in [-8,-4,0,4,8]:average+=ref.get_pixel(px+dx,py+dy).r/15.
			var relief:=clampf(.42*(sample.r-average),-.053,.053)
			var tone:=.91*(.755-average)
			var layer:=sample+Color(tone+relief,.965*tone+relief,.913*tone+relief,0.)
			patch.set_pixel(x,y,patch.get_pixel(x,y).lerp(layer,.88*mask))
	# Carry one continuous patch of the closed thumb over both sides
	# of the web. Keep its grain while removing the baked-in shadow
	# of the curled index. The broad palm creases end below this pad.
	for y in range(72,306):
		var v:=CROP.position.y+(y+.5)*CROP.size.y/PALM.y
		var pad:=smoothstep(508.,576.,v)*(1.-smoothstep(750.,838.,v))
		for x in range(142,patch.get_width()):
			var u:=CROP.position.x+(x+.5)*CROP.size.x/PALM.x
			var mix_weight:=pad*smoothstep(281.,342.,u)
			if mix_weight<=.001:continue
			var px:=roundi(1063.+.267*(v-616.)-.115*(u-362.))
			var py:=roundi(93.-.16*(u-380.)+.12*(v-650.))
			var grain:=ref.get_pixel(px,py)
			var mean:=0.
			for dx in [-4,0,4]:
				for dy in [-4,0,4]:mean+=ref.get_pixel(px+dx,py+dy).r/9.
			var detail:=clampf(grain.r-mean,-.05,.05)
			var hue:=Color(.741,.518,.413).lerp(grain,.21)
			var skin:=hue+Color(1.,.92,.84,0.)*(.44*detail+.006*sin(12.74*u)*cos(3.64*v))
			patch.set_pixel(x,y,patch.get_pixel(x,y).lerp(skin,mix_weight))
	var atlas:=Image.create_empty(int(SHEET.x),int(SHEET.y),false,patch.get_format())
	atlas.blit_rect(patch,Rect2i(Vector2i.ZERO,Vector2i(PALM)),Vector2i.ZERO)
	thumb_texels(ref,atlas)
	# Resample two curved strips along the dorsal side of the curled
	# fingers. The proximal joint lies just inside the silhouette.
	# Follow the changing width so no inter-finger shadow becomes a seam.
	for k in 104:
		var s:=k/103.
		var x:=roundi(lerpf(860.,1028.,s))
		var y:=252.+19.*smoothstep(0.,.61,s)
		var limit:=300.+29.*smoothstep(-.04,.42,s)-23.*smoothstep(.76,1.,s)
		for j in 82:
			var v:=roundi(lerpf(y,limit,j/81.))
			atlas.set_pixel(184+k,356+j,joint_detail(knuckle(ref,x,v),k,j/40.5-1.,false))
		x=roundi(lerpf(878.,1009.,s))
		y=341.+11.*smoothstep(0.,.55,s)
		limit=370.+29.*smoothstep(0.,.45,s)-12.*smoothstep(.72,1.,s)
		for j in 74:
			var v:=roundi(lerpf(y,limit,j/73.))
			atlas.set_pixel(184+k,438+j,joint_detail(knuckle(ref,x,v),k,j/36.5-1.,true))
	return atlas

# Follow the two joints around the curled knuckle. Each half-furrow
# breaks before reaching a side wall. The relief lies in the existing
# skin chart, losing contrast where the skin is stretched over the bone.
static func joint_detail(sample:Color,s:float,lane:float,outer:bool)->Color:
	var contour:=lane*lane
	var first:=s-(23.+(2.4 if outer else 4.1)*contour+2.1*lane+sin(5.*lane)*.44)
	var end:=s-(80.8+(1. if outer else 3.)*lane-4.9*contour+sin(7.*lane)*.31)
	var cut:=0.
	var far:=smoothstep(-.97,-.34,lane)*(1.-smoothstep(.48,.97,lane))
	var near:=smoothstep(-.77,-.21,lane)*(1.-smoothstep(.31,.77,lane))
	cut+=near*(exp(-pow(first/.95,2.))-.53*exp(-pow((first+1.75)/1.13,2.)))
	cut+=.53*far*smoothstep(-.12,.62,lane)*exp(-pow((first-4.1+.75*lane)/.9,2.))
	cut+=.46*far*(1.-smoothstep(-.46,.14,lane))*exp(-pow((first-5.-2.*lane)/.86,2.))
	cut+=.91*far*(exp(-pow(end/1.04,2.))-.61*exp(-pow((end-1.6)/1.06,2.)))
	var flush:=far*(exp(-pow((first-2.)/10.,2.))+exp(-pow((end-1.)/8.,2.)))
	var tendon:=near*exp(-pow((s-53.)/17.,2.))
	return sample*Color(1.+.05*flush,1.-.06*flush,1.-.062*flush,1.)+Color(1.,.98,.93,0.)*(.064*tendon-.118*cut)

# Filter out most of the lighting across the joint, leaving dry folds
# and compressed skin in place for shading by the actual game lights.
static func knuckle(ref:Image,x:int,y:int)->Color:
	var sample:=ref.get_pixel(x,y)
	var average:=0.
	for dx in [-6,-3,0,3,6]:
		for dy in [-2,0,2]:average+=ref.get_pixel(x+dx,y+dy).r/15.
	var detail:=clampf(0.1*(sample.r-average),-.065,.055)
	var tone:=clampf(0.36*(.75-average),-.085,.16)
	return sample+Color(tone+detail,.91*tone+detail,.83*tone+detail,0.)

# Preserve skin around each cuticle as the nail faces the camera.
# Adjust only the four curled fingers. The shared thumb has its own UVs.
static func finger_skin(uv:PackedVector2Array,first:int)->void:
	for d in 4:
		for s in range(8,15):
			var row:=first+d*DIGIT+s*16
			var center:=uv[row+10]
			for j in range(6,15):
				var i:=row+j
				var side:=float(j-10)
				var flush:=smoothstep(7.,10.,s)*(1.-smoothstep(11.,14.,s))
				uv[i].x+=(uv[i].x-center.x)*flush*(.068-.014*absf(side))
				uv[i].y+=(.53*side*side*flush-3.*smoothstep(11.,14.,s)-9.*exp(-pow((s-9.6)/1.22,2.)))/1536.

# Spine of each strip on the closed hand, indexed from the finger web.
const JOINT_X:=[3.,6.,11.,16.,24.,34.,52.,68.,80.,94.,99.]
const VEIL:=[0.,.1,.24,.46,.74,.83,.8,.82,.7,.25,0.]
static func joint_uv(d:int,s:int,offset:float)->Vector2:
	var lane:=clampf(offset/2.95,-1.,1.)
	var offset_x:float=[-1.6,1.5,.4,.7][d]
	var skew:float=[-2.4,1.4,-.78,1.85][d]
	var x:float=184.+JOINT_X[s]+offset_x+lane*skew
	var middle:float=[400.,392.,398.,475.][d]
	return Vector2(clampf(x,186.,285.),middle-lane*[31.,29.,34.,31.][d])

static func shade(points:PackedVector3Array,normals:PackedVector3Array,faces:PackedInt32Array,
		tool:PackedVector3Array,colors:PackedColorArray,secondary:PackedVector2Array)->void:
	var first:=points.size()-5*DIGIT
	var surface:=TriangleMesh.new()
	var tris:=PackedVector3Array()
	for i in faces:tris.append(points[i]*1000.)
	for p in tool:tris.append(p*1000.)
	var built:=surface.create_from_faces(tris)
	assert(built)
	for i in points.size():
		var light:=1.
		if i>=440:
			var amount:=visibility(surface,points[i]*1000.,normals[i])
			light=lerpf(1.,.227+.773*pow(amount,1.36),smoothstep(-.02,.022,points[i].y))
		var ink:=1.-colors[i].a if i>=400 else 0.
		var st:=secondary[i]*PALM/SHEET
		var nail:=false
		if i>=first:
			var thumb:=i>=first+4*DIGIT
			var ring:=(i-first)%DIGIT
			var s:=ring/16
			var sector:=float(ring%16)
			var centre:float=NAIL_AXIS[maxi(0,s-5)] if thumb else 10.
			var offset:=wrapf(sector-centre,-8.,8.)
			var arc:=absf(offset)
			if thumb and s<5:
				# Share the web tint with the palm. Occlusion comes from the actual mesh.
				light*=1.+.32*ink
			elif thumb:
				# Project the pad through the end of the thumb. All angles
				# meet at the pole, beyond the nail and its white edge.
				var roundoff:=smoothstep(11.,15.,s)
				var tx:=clampf(92.+offset*20.1*(1.-roundoff),8.,175.)
				var ty:float=THUMB_Y[s-5]
				if s>=8 and s<=12:
					# Keep the cuticle across the joint as the seam turns around the pad.
					ty-=offset*(2.4 if s==8 else lerpf(3.1,0.,smoothstep(9.,11.,s)))*(1.-smoothstep(1.7,3.8,arc))
				if arc>4. and s>=11:ty=lerpf(ty,150.,smoothstep(4.,8.,arc))
				var margin:=thumb_nail(tx-92.,ty).w
				nail=margin>0.
				st=(Vector2(tx,356.+ty)+Vector2(.5,.5))/SHEET
				# Cover both sides of the open thumb's cuticle seam. The
				# underlying atlas has different exposure on the two sides.
				ink=smoothstep(5.,7.,s)*lerpf(1.-smoothstep(2.78,4.46,arc),1.,smoothstep(10.,13.,s))
				light*=1.+.08*smoothstep(-6.,9.,margin)
				var pinch:=exp(-pow((s-8.)/.78,2.))
				var dome:=exp(-pow((s-5.3)/1.08,2.))
				light*=1.-.082*pinch*smoothstep(.35,2.8,arc)-.05*dome
				var bend:=exp(-pow((s-6.85)/1.07,2.))*(1.-smoothstep(1.86,3.98,arc))
				light*=1.+ink*(.48+.15*smoothstep(7.,10.,s))+.083*bend
			else:
				var plate:=pow(arc/1.63,2.)+pow((s-11.05)/1.94,2.)
				nail=plate<1.03
				ink=0.
				var d:=(i-first)/DIGIT
				if s<=10:
					ink=VEIL[s]*(1.-smoothstep(1.62,3.77,arc))
					st=joint_uv(d,s,offset)/SHEET
					light*=1.+ink*(.36+.13*smoothstep(3.,7.,s))
				var hinge:=exp(-pow((s-3.)/.83,2.))+exp(-pow((s-8.)/.9,2.))
				var flush:=hinge*(1.-smoothstep(2.,5.,arc))
				colors[i]*=Color(1.,1.-.155*flush,1.-.190*flush,1.)
				light*=1.+.91*(1.-smoothstep(.62,1.44,plate))
				# Side folds compress at each hinge and release along the
				# straighter skin between them.
				var crease:=exp(-pow((s-4.)/1.26,2.))+exp(-pow((s-8.8)/.71,2.))
				light*=1.+.245*hinge-.29*crease*smoothstep(.15,2.,arc)
				var rim:=1.-smoothstep(.98,1.82,arc)
				if s==13:light*=1.+.25*rim
				if s==9:light*=1.-.16*rim
		elif i>=400:
			# Ease the wrist crease into the forearm.
			ink*=1.-.5*smoothstep(710.4,846.4,CROP.position.y+CROP.size.y*secondary[i].y)
			light*=1.+.40*ink
			var pad:=smoothstep(.42,.64,secondary[i].x)*(1.-smoothstep(.8,.96,secondary[i].y))
			colors[i]*=Color(1.,1.-.145*pad*ink,1.-.113*pad*ink,1.)
		# UV2 is full precision. Decode the two whole numbers in the
		# vertex shader before interpolating the fractional coordinates.
		assert(st.x>0. and st.x<1. and st.y>0. and st.y<1.)
		var data:=st+Vector2(roundf(light*255.),roundf(ink*255.))
		if i>=first+4*DIGIT and floorf(data.y)>114.:data.x=-data.x
		if nail:data.y=-data.y
		secondary[i]=data
