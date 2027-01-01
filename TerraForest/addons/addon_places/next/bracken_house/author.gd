# SPDX-License-Identifier: 0BSD
extends RefCounted
## Editor-side recipe. The saved building contains only native cells and registered objects.
const Packs = preload("res://addons/structures/pack_registry.gd")
const ID := "place.next.bracken_house"
const PATH := "res://addons/addon_places/next/bracken_house/building.tres"
const SLEEP := Vector3(3.55,6,-7.65)
const BRICK := 0
const BOARDS := 3
const SLATE := 4
const Joinery = preload("res://addons/addon_places/kits/woodcraft.gd")
const LIMESTONE := 2
const ROCK := 8
const PINE := 9
const SETTS := 10
const OAK := 12
var blocks:Node
var cells := {}
var parts:Array = []
var boxes:Array[AABB] = []
var owners:Array[String] = []
var errors:PackedStringArray = []
var bounds := AABB()

func put(x:int,y:int,z:int,finish:int,shape:int=1,turn:int=0)->void:
	var material := 2 if finish in [LIMESTONE,ROCK,SETTS] else (0 if finish==BRICK else 1)
	var value:int = blocks.encode_block(shape,turn,material,finish)
	var p:=Vector3i(x,y,z)
	if value<=0 or cells.has(p):
		errors.append("Invalid or occupied cell %s shape %d" % [p,shape])
		return
	cells[p]=value

func remove(x:int,y:int,z:int)->void:
	if not cells.erase(Vector3i(x,y,z)):
		errors.append("Missing opening at "+str(Vector3i(x,y,z)))

func attach(key:String,pos:Vector3,yaw:float=0,size:Vector3=Vector3.ONE)->Transform3D:
	var pose:=Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),pos)
	if key.begins_with(Joinery.PREFIX):
		var path:=Joinery.PREFIX.length()
		var mesh:Mesh=load("res://addons/structures/packs/woodcraft/models/"+key.substr(path).get_slice("/",0)+".tres")
		check_part(mesh,pose,key.get_slice("/",2)+" at "+str(pos))
	parts.append({"model":key,"transform":pose})
	return pose

func prop(id:int,p:Vector3,yaw:float=0)->void:
	var row:Dictionary=Packs.by_item[id]
	var mesh:Mesh=load(row.directory+"/models/"+row.id+".tres")
	var base:=mesh.get_aabb().position.y
	for box:AABB in mesh.get_meta("collision_boxes"):
		base=minf(base,box.position.y)
	check_part(mesh,attach(row.key,p-Vector3.UP*base,yaw),str(id)+" at "+str(p))

func check_part(mesh:Mesh,pose:Transform3D,who:String)->void:
	bounds=bounds.merge(pose*mesh.get_aabb())
	var n:=boxes.size()
	for box:AABB in mesh.get_meta("collision_boxes"):
		var b: AABB=(pose*box).grow(-.00025)
		for j in n:
			if boxes[j].intersects(b):
				errors.append(who+" overlaps "+owners[j])
				break
		for x in range(floori(b.position.x),ceili(b.end.x)):
			for y in range(floori(b.position.y),ceili(b.end.y)):
				for z in range(floori(b.position.z),ceili(b.end.z)):
					if cells.has(Vector3i(x,y,z)):
						errors.append(who+" overlaps cell "+str(Vector3i(x,y,z)))
		boxes.append(b)
		owners.append(who)

func door(x:int,y:int,z:int,side:bool=false)->void:
	for h in 2:remove(x,y+h,z)
	# Keep open bedroom and study doors clear of the stair gallery.
	var into_room:=side and x==0
	var hinge:=Vector3(x,y,z)+(Vector3(.5,0,0 if into_room else 1) if side else Vector3(0,0,.5))
	var yaw:float=(-PI/2 if into_room else PI/2) if side else 0.
	attach("architecture/wooden_door/v1",hinge,yaw,Vector3(1,2./2.2,1))

func window(x:int,y:int,z:int,side:bool=false,w:int=2,h:int=2)->void:
	for i in w:
		for j in h:remove(x if side else x+i,y+j,z+i if side else z)
	# The native single-light model stays on the narrow cellar openings.
	if h==1 and side:
		var at:=Vector3(x+(.76 if x>0 else .24),y,z+w*.5)
		attach("architecture/wooden_window/v1",at,PI/2,Vector3(w*.5,h*.5,.75))

func shell()->void:
	for y in range(-2,15):
		for x in range(-6,7):
			for z in range(-14,0):
				if x in [-6,6] or z in [-14,-1]:
					var outer:=LIMESTONE if y<2 else BOARDS
					put(x,y,z,outer)
				elif y in [1,5,9,13] and not (x in [-3,-2] and z>=-9 and z<=-6):
					put(x,y,z,OAK if y in [1,5] else BOARDS,8)
	for x in range(-6,7):
		for z in range(-14,0):put(x,-3,z,ROCK)
	for y in [2,6,10]:
		for z in [-1,-14]:
			for x in [-4,3]:window(x,y+1,z)
		for x in [-6,6]:
			for z in [-12,-8,-4]:window(x,y+1,z,true)
	for x in [-6,6]:
		for z in [-11,-5]:window(x,0,z,true,2,1)
	door(0,2,-1)
	door(-1,2,-14)
	# One stacked stairwell. Landings return along the gallery on the east.
	for y in [-2,2,6,10]:
		for i in 4:
			for x in [-3,-2]:
				put(x,y+i,-9+i,PINE,3)
				if i>0:put(x,y+i-1,-9+i,PINE,35,11)
	for y in [2,6,10,14]:
		for x in [-3.15,-.85]:
			for z in [-8,-6]:attach("architecture/wooden_fence/v1",Vector3(x,y,z),0,Vector3(.72,.76,1))
	# Walls east of the stair hall separate the rear rooms from the landing.
	for y in [6,10]:
		for h in 3:
			for z in range(-13,-5):put(0,y+h,z,BOARDS)
			for x in range(1,6):put(x,y+h,-6,BOARDS)
			for z in range(-5,-1):put(1,y+h,z,PINE)
		# Close the gaps between the partition tops and the raised floor plates.
		for z in range(-13,-5):cells[Vector3i(0,y+3,z)]=blocks.encode_block(1,0,1,PINE)
		for x in range(1,6):cells[Vector3i(x,y+3,-6)]=blocks.encode_block(1,0,1,PINE)
		for z in range(-5,-1):cells[Vector3i(1,y+3,z)]=blocks.encode_block(1,0,1,PINE)
		door(0,y,-8,true)
		door(1,y,-3,true)
	# Timber returns leave a cross-passage at the foot of the stairs.
	for y in range(2,5):
		for z in range(-9,-5):put(0,y,z,BOARDS)
		for x in range(1,3):put(x,y,-6,BOARDS)

func roof()->void:
	for x in range(-7,8):
		var height:=21-absi(x)
		var turn:=0 if x<=0 else 2
		for z in range(-14,0):
			if x in [4,5] and z in [-9,-8,-7]:continue # Open the roof through the dormer.
			if z in [-1,-14] and abs(x)<=6:
				for y in range(15,height):put(x,y,z,BOARDS)
				# The triangular infill belongs to the wall, not the overhang.
				put(x,height,z,BOARDS,36 if x==0 else 35,turn)
			else:
				put(x,height,z,SLATE,17 if x==0 else 15,turn)
				if abs(x)!=7 and not cells.has(Vector3i(x,height-1,z)):put(x,height-1,z,SLATE,18 if x==0 else 16,turn)
	for z in [-1,-14]:window(-1,15,z,false,3,2)
	# Masonry continues through the floors and collar, with a projecting cap.
	for x in [2,3]:
		for z in [-5,-4]:
			for y in range(-2,22):
				cells.erase(Vector3i(x,y,z))
				put(x,y,z,BRICK)

func porch()->void:
	# Two courses under the deck close the apron against the cellar wall.
	# The upper rear cells stay thin where there is no exposed stone face.
	for x in range(-5,6):
		for z in range(4):
			if x in [-5,5] or z==3:
				for y in range(-1,2):put(x,y,z,LIMESTONE)
			else:put(x,1,z,BOARDS,8)
	for x in range(-6,7):
		for i in [1,2]:
			put(x,4+(i>>1),3-i,SLATE,19+i%2,3)
			if i==2:put(x,4,3-i,SLATE,21,3)
	for x in range(-1,2):
		for z in range(6,9):put(x,-1,z,SETTS,8)
		put(x,0,5,BOARDS,3,2)
		put(x,1,4,BOARDS,3,2)
		put(x,0,4,LIMESTONE)
	for x in [-1,0]:
		for z in [-18,-17]:put(x,-1,z,SETTS,8)
		put(x,0,-16,LIMESTONE,3)
		put(x,1,-15,LIMESTONE,3)
		put(x,0,-15,LIMESTONE)

func exterior()->void:
	# Baked into native model attachments. No script runs during play.
	for back in [false,true]:
		var wall:=Joinery.new(attach,Vector3(.5,0,-14 if back else 0),PI if back else 0.)
		wall.storey(6.5,2,[-3.5,3.5],false,1. if back else 0.,1. if back else .48)
		for y in [6.,10.]:
			wall.storey(6.5,y,[-3.5,3.5],false)
		wall.frame(6.5,2,3.45 if not back else 4.,[5.46] if back else [])
		wall.frame(6.5,6,8,[6.08,9.42,13.42] if not back else [9.42,13.42])
		wall.gable(14,6,3.,false)
	for side in [-1,1]:
		var wall:=Joinery.new(attach,Vector3(7 if side>0 else -6,0,-7),PI/2*side)
		for y in [2.,6.,10.]:
			wall.storey(7,y,[-4.,0.,4.],false)
		wall.frame(7,2,12,[5.42,9.42,13.42])
		wall.foundation(-7,7)
		wall.run_of("fascia",-7,7,13.715,.814,2.)
	var front:=Joinery.new(attach,Vector3.ZERO)
	front.piece("flue",Vector3(3,22,-4))
	front.piece("flashing",Vector3(3,19,-4))
	var loft:=Joinery.new(attach,Vector3(6,16,-7.5),PI/2)
	loft.dormer()
	var porch_front:=Joinery.new(attach,Vector3(.5,0,4))
	porch_front.raised_porch()
	for sign_x in [-1.,1.]:
		var edge:=Joinery.new(attach,Vector3(.5+sign_x*5.5,0,2),PI/2*sign_x)
		edge.foundation(-2,2)
	# Return the sill along the exposed metre beside each end of the porch.
	front.foundation(-6.164,-5.164)
	front.foundation(6.164,7.164)
	var rear:=Joinery.new(attach,Vector3(.5,0,-14),PI)
	rear.foundation(-6.664,-.5)
	rear.foundation(1.5,6.664)
	front.run_of("fascia",-6,7,3.947,4.001,2.,1.,.51)
	front.piece("lantern",Vector3(-.571,3.43,.068))
	front.piece("lantern",Vector3(1.563,3.43,.068))
	# Keep the middle native courses. The outer courses carry the shake edge.
	for row in [0,3]:
		front.run_of("shingle_course",-6,7,5.5-row*.5,row,4.)

func furnish()->void:
	# Cellar workshop, a crawl of crates blocks only half the descending stair.
	prop(736,Vector3(-2.52,2,-4.58))
	prop(755,Vector3(-3.85,2,-4.25),PI/2)
	prop(750,Vector3(-2,-2,-12.4),PI)
	prop(751,Vector3(-1.48,-1.1,-12.4))
	prop(753,Vector3(-2.45,-1.1,-12.4))
	prop(752,Vector3(-2,-.55,-12.8),PI)
	prop(755,Vector3(-4.4,-2,-9),PI/2)
	prop(758,Vector3(-4,-2,-5))
	prop(754,Vector3(2,-2,-9))
	prop(736,Vector3(4,-2,-11))
	attach("storage/wooden_chest/v1",Vector3(2,-2,-12.4),PI)
	# Entry, kitchen, sitting room, stone hearth.
	prop(791,Vector3(3.3,2,.56),PI)
	prop(797,Vector3(2,2,.4))
	prop(798,Vector3(-3.89,2,2.4))
	prop(794,Vector3(.5,2,.65))
	prop(811,Vector3(-3.1,2,.88),PI-.22)
	prop(760,Vector3(1.35,2,-12.4),PI)
	prop(726,Vector3(2.4,2,-12.4),PI)
	prop(723,Vector3(3.75,2,-12.4),PI)
	prop(725,Vector3(5.15,2,-12.4),PI)
	prop(767,Vector3(3.75,2.91,-12.38))
	prop(810,Vector3(3.9,2,-9.6))
	prop(811,Vector3(2.72,2,-9.6),PI/2)
	prop(811,Vector3(5.05,2,-9.6),-PI/2)
	prop(817,Vector3(3.9,2.82,-9.6))
	prop(789,Vector3(2.96,2,-2.61),PI)
	prop(780,Vector3(4.96,2,-1.97),.85)
	prop(727,Vector3(-3.3,2,-1.8))
	prop(781,Vector3(-3.1,2,-3.04))
	prop(782,Vector3(-4.5,2,-11.8),PI/2)
	prop(734,Vector3(-1.33,2,-12.5))
	# Second floor, bedside wake, cabinet and the seat at the window.
	prop(720,Vector3(4.85,6,-7.38))
	prop(721,Vector3(3.57,6,-6.69))
	prop(807,Vector3(3.57,6.58,-6.69))
	prop(800,Vector3(2.32,6,-12.5),PI)
	prop(728,Vector3(2.12,7.03,-12.5))
	prop(729,Vector3(2.78,7.04,-12.46))
	prop(811,Vector3(4.53,6,-11.85),PI-.26)
	prop(732,Vector3(1.87,8,-12.84),PI)
	prop(795,Vector3(1.26,7.55,-9.44),PI/2)
	prop(735,Vector3(5.46,6,-9.2))
	prop(730,Vector3(3.2,6,-9.6))
	prop(740,Vector3(4.9,6,-2.07),PI/2)
	prop(741,Vector3(4.94,6,-4.43),PI)
	prop(747,Vector3(2.67,6,-1.7))
	prop(790,Vector3(-3.7,6,-1.53))
	prop(739,Vector3(-3.7,6.85,-1.53))
	# Third floor study, spare room, attic stores.
	prop(770,Vector3(4,10,-12.42),PI)
	prop(772,Vector3(4,10.82,-12.42),PI)
	prop(771,Vector3(4,10,-11.28))
	prop(782,Vector3(1.6,10,-10.65),PI/2)
	prop(780,Vector3(4.92,10,-7.5),.84)
	prop(720,Vector3(4.94,10,-2.32),PI)
	prop(721,Vector3(3.59,10,-1.58))
	prop(722,Vector3(-4.52,10,-3),PI/2)
	for x in [-3.,-1.,1.]:prop(736,Vector3(x,14,-12.2))
	prop(805,Vector3(2.7,14,-8))
	prop(755,Vector3(-4.1,14,-7),PI/2)
	attach("storage/wooden_chest/v1",Vector3(.5,14,-1.55))

func build(grid:Node)->Resource:
	if not Packs.discover():return null
	blocks=grid
	shell()
	roof()
	porch()
	exterior()
	furnish()
	if not errors.is_empty():
		var printed:={}
		for error in errors:
			if not printed.has(error):print(error)
			printed[error]=true
		return null
	var records:=PackedInt32Array()
	for p:Vector3i in cells:records.append_array(PackedInt32Array([p.x,p.y,p.z,cells[p]]))
	var asset:Resource=ClassDB.instantiate("NativeBlockPrefab")
	if not asset.configure(records) or not asset.configure_model_attachments(parts):return null
	if not asset.configure_attachment_envelope(bounds.merge(asset.get_bounds()).grow(.01)):return null
	asset.resource_name="Bracken House"
	asset.set_meta("asset_license","CC0-1.0")
	asset.set_meta("description","Timber forest house with a cellar workshop, upstairs bedroom and attic.")
	asset.set_meta("entrances",PackedVector3Array([Vector3(.5,0,6.5),Vector3(-.5,0,-16.5)]))
	asset.set_meta("wake_candidate",SLEEP)
	return asset
