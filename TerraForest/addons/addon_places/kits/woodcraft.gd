# SPDX-License-Identifier: 0BSD
extends RefCounted
## Editor-time Woodcraft assemblies. Coordinates are local metres, +Z out.
## The host only needs attach(key, position, yaw, scale) to emit a stock prefab.
const PREFIX:="packs/woodcraft/"
var place:Callable
var origin:Vector3
var yaw:float

func _init(emit:Callable,base:Vector3,angle:float=0.)->void:
	place=emit
	origin=base
	yaw=angle

func piece(kind:String,p:Vector3,scale:=Vector3.ONE,rotation:=0.)->void:
	place.call(PREFIX+kind+"/v1",origin+Basis(Vector3.UP,yaw)*p,yaw+rotation,scale)

func run_of(kind:String,a:float,b:float,y:float,z:float,span:float,depth:=1.,height:=1.)->void:
	if b-a<.0001:return
	var n:=ceili((b-a)/span)
	var stride:=(b-a)/n
	for i in n:
		piece(kind,Vector3(a+(i+.5)*stride,y,z),Vector3(stride/span,height,depth))

func boards(a:float,b:float,y:float,h:float)->void:
	var rows:=4 if h>2 else (2 if h>1 else 1)
	run_of("clapboard_"+str(rows),a,b,y,0,4.,1.,h/rows)

# Cut around the actual openings. Each exclusion is an interval on this row.
func course(half_width:float,y:float,h:float,holes:Array=[])->void:
	var cursor:=-half_width
	for hole:Vector2 in holes:
		boards(cursor,hole.x,y,h)
		cursor=hole.y
	boards(cursor,half_width,y,h)

func sash(x:float,y:float,width:float,shutters:bool)->void:
	piece("casement",Vector3(x,y,0),Vector3(width*.5,1,1))
	if not shutters:return
	for sign_x in [-1,1]:
		var shift:float=sign_x*(width*.58+.46)
		piece("shutter_l" if sign_x<0 else "shutter_r",Vector3(x+shift,y,.072))

func storey(half_width:float,y:float,centres:Array,shutters:bool,entry:=INF,cap_height:=1.)->void:
	var bays:Array=[]
	for centre:float in centres:
		bays.append(Vector2(centre-1,centre+1))
		sash(centre,y+1,2,shutters)
	if not is_finite(entry) and bays.size()==2:
		# Two bays share continuous sill and head courses on a wide wall.
		course(half_width,y,1.)
		course(half_width,y+1,2.,bays)
		if cap_height>0:course(half_width,y+3,cap_height)
		return
	if not is_finite(entry):
		course(half_width,y,3.+cap_height,bays)
		for bay:Vector2 in bays:
			boards(bay.x,bay.y,y,1)
			if cap_height>0:boards(bay.x,bay.y,y+3,cap_height)
		return
	var door_bay:=Vector2(entry-.5,entry+.5)
	course(half_width,y,1.,[door_bay])
	var split:=bays.duplicate()
	split.append(door_bay)
	split.sort_custom(func(a,b):return a.x<b.x)
	course(half_width,y+1,1,split)
	course(half_width,y+2,1,bays)
	if cap_height>0:course(half_width,y+3,cap_height)

func frame(half_width:float,y:float,h:float,bands:Array)->void:
	if h<=0:return
	for s in [-1,1]:
		piece("post",Vector3(s*(half_width-.044),y,.067),Vector3(1,h/4.,1))
	for level:float in bands:
		run_of("belt",.156-half_width,half_width-.156,level,.067,4.)

# Origin is the bottom edge of a three-metre opening on a steep roof.
func dormer()->void:
	piece("dormer",Vector3.ZERO)
	piece("casement",Vector3(0,.25,0),Vector3(.73,.735,1.))

func gable(y:float,run:int,window_width:=3.,shutters:=true)->void:
	# A 1:1 gable sits on a wall of odd width. Its half-metre peak is
	# sheltered by the ridge. One extra rake segment creates each eave.
	boards(-run-.5,run+.5,y,1.)
	for i in run:
		var reach:=float(run-i)-.5
		var holes:Array=[Vector2(-window_width*.5,window_width*.5)] if i<2 else []
		course(reach,y+1+i,1,holes)
		for s in [-1,1]:
			piece("gable_left" if s<0 else "gable_right",Vector3(s*(reach+.5),y+1+i,0))
	sash(0,y+1,window_width,shutters)
	for j in range(1,run+2):
		for s in [-1,1]:
			piece("rake_l" if s<0 else "rake_r",Vector3(j*s,y+run+1-j,0))
	piece("ridge",Vector3(0,y+run+1,0))

# +Z points away from the building. Attach to the base of the
# foundation. Leave clear spans for cellar windows and adjoining stairs.
func foundation(a:float,b:float,top:=2.,grilles:Array=[])->void:
	run_of("water_table",a,b,top-.318,0.,2.)
	for x:float in grilles:
		piece("air_grille",Vector3(x,top-.973,0))

# Two metres rise over two metres run. Place the native stair cells first.
# The two strings need clear side strips. Width is the *clear* stair width.
func stair_dress(width:=3.)->void:
	piece("stair_cladding",Vector3.ZERO,Vector3(width/3.,1,1))
	for sign_x in [-1.,1.]:
		var x:float=sign_x*(width*.55+.136)
		piece("stair_rail",Vector3(x,0,1.187),Vector3(.932,1,1),PI/2)

# Straight, symmetric raised porch, with a central three-metre stair.
# Each side bay has its own bearing, vent, sill, guard and header.
func raised_porch(bay:=3.,depth:=4.)->void:
	var outer:=2.+bay
	for sign_x in [-1.,1.]:
		var x:float=sign_x*(2.+bay*.5)
		foundation(x-bay*.5+.39,x+bay*.5-.39,2.,[x])
		for pos:float in [sign_x*2.,sign_x*outer]:
			piece("plinth",Vector3(pos,0,0),Vector3(.90 if absf(pos)==2. else 1.,1,1))
			piece("porch_column",Vector3(pos,2,-.5))
			piece("knee_brace",Vector3(pos,3.03,-.131))
		piece("balustrade",Vector3(x,2,-.5),Vector3((bay-.5)/2.47,1,1))
		piece("balustrade",Vector3(sign_x*outer,2,-(depth+.63)*.5),Vector3((depth-.87)/2.47,1,1),PI/2)
		piece("porch_beam",Vector3(x+sign_x*.25,3.84,-.5),Vector3((bay+.5)/3.,1,1))
		var end:float=sign_x*(outer+.527)
		foundation(end-.136,end+.136)
	piece("porch_beam",Vector3(0,3.84,-.5),Vector3(4./3.,1,1))
	stair_dress()
