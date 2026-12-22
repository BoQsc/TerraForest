# SPDX-License-Identifier: 0BSD
extends Node3D
const Geo = preload("geometry.gd")
const S = preload("scale.gd")
const Field = preload("field_data.gd")
const FIELD_PATH := "res://addons/addon_character_calibration/field.res"
var from_bake:=false
const CEMENT := Color("a4ada5")
const INK := Color("263d3d")
const GRAPHITE := Color("425852")
const WHITE := Color("f5edda")
const ORANGE := Color("de783b")
const YELLOW := Color("f2bb5c")
const MINT := Color("81c3a9")
var deco := Geo.new()
var _field_material:StandardMaterial3D
var solids := StaticBody3D.new()
var stair_layer:=1<<30
var flights:Array[Dictionary]=[]
var rng := RandomNumberGenerator.new()
var witness:Node3D
var sample:Node3D
var survivor_datum:Node3D
var door := AnimatableBody3D.new()
var door_goal := PI*.5
const HINGE := Vector3(-3.515,0,-6.57)

func light_yard() -> void:
    var env := Environment.new()
    var sky := Sky.new()
    var sm := ProceduralSkyMaterial.new()
    sm.sky_top_color = Color("527e96")
    sm.sky_horizon_color = Color("dee1cf")
    sm.sky_curve = .27
    sm.ground_horizon_color = sm.sky_horizon_color
    sm.ground_bottom_color = Color("506656")
    sky.sky_material = sm
    env.background_mode = Environment.BG_SKY
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("deedf4")
    env.ambient_light_energy = .58
    env.fog_enabled = true
    env.fog_light_color = Color("c3d2c8")
    env.fog_density = .008
    var e := WorldEnvironment.new()
    e.environment = env
    add_child(e)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-43,-32,0)
    sun.light_color = Color("ffe6be")
    sun.light_energy = 1.15
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 56
    sun.shadow_bias = .028
    add_child(sun)

static func collider(owner_node:PhysicsBody3D,at:Vector3,size:Vector3,rot:=Basis.IDENTITY,tread:=false,flight:StaticBody3D=null) -> void:
    var col := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    col.shape = shape
    col.transform = Transform3D(rot,at)
    if tread: col.set_meta("calibration_tread",true)
    if flight: col.set_meta("stair_flight",flight)
    owner_node.add_child(col)

# A walkable surface connects the tread noses. Its lower edge meets the
# floor one tread before the first riser. Boxes still own the top landing,
# side faces, all visible geometry and all interaction queries.
static func stair_support(parent:Node3D,start:Vector3,width:float,rise:float,run:float,count:int,turn:int,layer:int) -> StaticBody3D:
    var support:=StaticBody3D.new()
    support.name="StairSupport"
    support.collision_layer=layer
    support.collision_mask=0
    support.transform=Transform3D(Basis(Vector3.UP,turn*PI*.5),start)
    var hull:=ConvexPolygonShape3D.new()
    var points:=PackedVector3Array()
    for x in [-width*.5,width*.5]:
        points.append(Vector3(x,0,run))
        points.append(Vector3(x,0,-(count-1)*run))
        points.append(Vector3(x,count*rise,-(count-1)*run))
    hull.margin=.0005
    hull.points=points
    var col:=CollisionShape3D.new()
    col.shape=hull
    # The capsule may hit a box and the support plane at the same
    # edge. Give both the same flight identity and incline.
    col.set_meta("calibration_tread",true)
    col.set_meta("stair_flight",support)
    support.set_meta("stair_grade",support.basis*Vector3(0,run,rise).normalized())
    support.add_child(col)
    parent.add_child(support)
    return support

func block(at:Vector3,size:Vector3,color:Color,rot:=Basis.IDENTITY,tread:=false,flight:StaticBody3D=null) -> void:
    deco.box(at,size,color,rot)
    collider(solids,at,size,rot,tread,flight)

func sign3(at:Vector3,txt:String,metres:float,color:=WHITE,yaw:=0.0) -> Label3D:
    var l := Label3D.new()
    l.text = txt
    l.font_size = 64
    l.pixel_size = metres/64.0
    l.modulate = color
    l.outline_size = 0
    l.shaded = false
    l.position = at
    l.rotation.y = yaw
    l.double_sided = false
    add_child(l)
    return l

func placard(at:Vector3,text:String,width:float,yaw:=0.0) -> void:
    var rot := Basis(Vector3.UP,yaw)
    deco.box(at,Vector3(width,.405,.071),INK,rot)
    deco.box(at+rot.x*(.043-width*.5)+rot.z*.04,Vector3(.069,.405,.012),YELLOW,rot)
    sign3(at+rot.z*.048,text,minf(.185,1.44*width/text.length()),WHITE,yaw)

func build(avatar:PackedScene) -> void:
    rng.seed = 1764
    light_yard()
    solids.name = "Fixtures"
    add_child(solids)
    block(Vector3(0,-.25,1.5),Vector3(40,.5,33),Color("7b8b83"))
    for x in range(-20,21):
        var w := .023 if x%5==0 else .009
        deco.box(Vector3(x,.002,1.5),Vector3(w,.003,33),GRAPHITE)
    for z in range(-15,19):
        deco.box(Vector3(0,.002,z),Vector3(40,.003,.022 if z%5==0 else .009),GRAPHITE)
    for z in [0,1,2,3,4,5,6]:
        for side in [-1,1]:
            deco.box(Vector3(side*.63,.005,z),Vector3(.17,.004,.033),WHITE)
    for x in [-.73,.73]:
        deco.box(Vector3(x,.005,3),Vector3(.024,.005,6),WHITE)
    for distance in [1,3,6]:
        sign3(Vector3(.939,.014,distance),"%d m"%distance,.18).rotation.x = -PI*.5
    for station in S.START.slice(0,6):
        var rot := Basis(Vector3.UP,deg_to_rad(station.w))
        for flank in [-1,1]:
            deco.box(Vector3(station.x+.62*flank,.008,station.z),Vector3(.18,.005,.12),ORANGE,rot)
    build_datum(avatar)
    build_cabin()
    build_stairs()
    build_slopes()
    build_bench()
    landscape()
    deco.attach(self,"FieldGeometry",1.0,_field_material)
    deco = null

func build_datum(avatar:PackedScene) -> void:
    var model = preload("mannequin.gd").new()
    model.name = "H01"
    add_child(model)
    model.construct()
    model.batch_reference()
    model.rotation.y = PI
    witness = model
    var body := StaticBody3D.new()
    add_child(body)
    collider(body,Vector3(0,.89,0),Vector3(.48,1.78,.27))
    block(Vector3(-.57,1.05,0),Vector3(.13,2.10,.105),INK)
    for i in range(41):
        var w := .113 if i%10==0 else (.069 if i%2==0 else .031)
        deco.box(Vector3(-.51-w*.5,i*.05,.056),Vector3(w,.009,.009),WHITE)
        if i%10==0 and i>0:
            sign3(Vector3(-.787,.05*i,.06),"%.1f"%(i*.05),.074,WHITE)
    deco.box(Vector3(-.444,S.EYE,.063),Vector3(.38,.016,.018),YELLOW)
    sign3(Vector3(-.838,S.EYE,.06),"1.68 m",.09,YELLOW)
    deco.box(Vector3(-.286,1.807,0),Vector3(.57,.011,.038),MINT)
    placard(Vector3(-.91,2.285,0),"H01   /   1.80 m",1.37)
    block(Vector3(1.59,.5,0),Vector3.ONE,ORANGE)
    for y in [.023,.977]:
        deco.box(Vector3(1.59,y,.504),Vector3(.96,.025,.01),INK)
    sign3(Vector3(1.59,.53,.511),"1 m",.192)
    sign3(Vector3(1.59,.30,.511),"UNIT   /   01",.078)
    if avatar != null:
        sample = avatar.instantiate() as Node3D
        if sample:
            sample.position = Vector3(-2.04,0,0)
            add_child(sample)
            placard(Vector3(-2.15,2.2,0),"B   /   SAMPLE",1.32)

func show_survivor(enabled:bool) -> void:
    if sample!=null:return
    if survivor_datum==null and enabled:
        var figure:=preload("mannequin.gd").new()
        figure.construct_from(witness)
        if not figure.use_survivor(true):
            figure.free()
            return
        for node:MeshInstance3D in figure.parts.values():
            node.visibility_range_end=8.0
            node.visibility_range_end_margin=.5
        figure.name="Survivor"
        figure.position=Vector3(-1.48,0,0)
        figure.rotation.y=PI
        add_child(figure)
        survivor_datum=figure
    if survivor_datum!=null:survivor_datum.visible=enabled

func build_cabin() -> void:
    # Front wall 1 m deep. Interior is open to a rear service passage.
    for x in [-3.0,0.0,3.0]:
        var w := 2.0 if x==0 else 1.0
        var h := 1.20 if x==3 else 2.0
        var color := ORANGE if x==3 else GRAPHITE
        for sign_x in [-1,1]:
            var j:float = x+sign_x*(w*.5+(3-w)*.25)
            block(Vector3(j,1.5,-6),Vector3((3-w)*.5,3,1),CEMENT)
            deco.box(Vector3(x+sign_x*(w*.5+.036),h*.5,-5.489),Vector3(.072,h,.02),color)
            for k in range(1,12):
                deco.box(Vector3(j,k*.25,-5.497),Vector3((3-w)*.5-.02,.007,.006),Color("87948b"))
        block(Vector3(x,(h+3)*.5,-6),Vector3(w,3-h,1),CEMENT)
        deco.box(Vector3(x,h+.047,-5.48),Vector3(w+.144,.094,.035),color)
        placard(Vector3(x,2.505,-5.443),("%.0f × %.2f m" % [w,h]),2.04)
        for k in 4:
            deco.box(Vector3(x,.008,-5.36+.5*k),Vector3(.085,.01,.25),YELLOW if x==3 else WHITE)
    for side in [-1,1]:
        block(Vector3(side*4.25,.5,-9),Vector3(.5,1,5),GRAPHITE)
        block(Vector3(side*4.25,2.685,-9),Vector3(.5,.63,5),CEMENT)
        for z in [-7.0,-10.9]:
            block(Vector3(side*4.25,1.68,z),Vector3(.5,1.38,.36),GRAPHITE)
        block(Vector3(2.87*side,1.5,-11.6),Vector3(3.26,3,.36),GRAPHITE)
    block(Vector3(0,3.136,-8.6),Vector3(9.4,.272,6.98),INK)
    block(Vector3(0,2.61,-11.6),Vector3(2.48,.78,.36),CEMENT)
    placard(Vector3(0,3.53,-5.41),"02    /    CLEARANCE",3.9)
    for z in [-8.0,-9.0,-10.0]:
        for x in [-2.0,2.0]:
            block(Vector3(x,1.35,z),Vector3(.205,2.7,.272),INK)
    build_door()
    # Same roof, two floors. The raised finish consumes the last 5 cm of clearance.
    block(Vector3(5.5,.925,-8.5),Vector3(.23,1.85,4),GRAPHITE)
    block(Vector3(6.73,.925,-8.5),Vector3(.23,1.85,4),GRAPHITE)
    block(Vector3(6.115,1.965,-8.5),Vector3(1.46,.23,4),ORANGE)
    placard(Vector3(6.115,2.3,-6.5),"1.85 m",1.44)
    block(Vector3(6.115,.030,-9.6),Vector3(1,.060,1.8),GRAPHITE)
    deco.box(Vector3(6.115,.06,-8.77),Vector3(.992,.003,.12),ORANGE)
    sign3(Vector3(6.115,.073,-9.1),"+ 60 mm",.136,YELLOW).rotation.x = -PI*.5

func build_door() -> void:
    door.name = "CottageDoor"
    door.sync_to_physics = false
    add_child(door)
    door.position = HINGE
    door.rotation.y = PI*.5
    var g := Geo.new()
    var wood := Color("855b43")
    for k in 6:
        g.box(Vector3(.096+k*.164,1,0),Vector3(.161,1.974,.058),wood.lightened(.025*(k%3)))
    for y in [.236,1.76]:
        g.box(Vector3(.51,y,0),Vector3(.98,.1,.086),INK)
    for side in [-1,1]:
        g.box(Vector3(.902,1.02,side*.037),Vector3(.086,.205,.03),INK)
        g.box(Vector3(.902,1.04,side*.063),Vector3(.036,.036,.034),YELLOW)
        g.box(Vector3(.85,1.04,side*.085),Vector3(.145,.033,.026),YELLOW)
    g.attach(door,"Panel")
    collider(door,Vector3(.509,1,0),Vector3(.986,1.974,.064))

func toggle_door() -> void:
    door_goal = PI*.5 if door_goal<.1 else 0.0

func door_gap(feet:Vector3,angle:float) -> float:
    var local := Basis(Vector3.UP,-angle)*(feet-HINGE)
    var nearest := Vector2(clampf(local.x,.016,1.002),clampf(local.z,-.032,.032))
    return Vector2(local.x,local.z).distance_to(nearest)

func swing(dt:float,feet:Vector3) -> void:
    if is_equal_approx(door.rotation.y,door_goal): return
    var angle := move_toward(door.rotation.y,door_goal,dt*1.95)
    var gap := door_gap(feet,angle)
    # A player leaning against the panel must be able to open it away from them.
    if feet.y<2 and gap<S.RADIUS+.02 and gap<door_gap(feet,door.rotation.y): return
    door.rotation.y = angle

# Keep the actual tread dimensions available to a visual foot solver.
# The capsule still travels along its original collision surface.
func place_feet(actor:CharacterBody3D,figure:Node3D) -> bool:
    var facing:=global_basis.z.dot(actor.global_basis.z)
    if absf(facing)<.94:return false
    var at:=to_local(actor.global_position)
    for flight in flights:
        var local:Vector3=at-flight.start
        if absf(local.x)>flight.half_width-.19:continue
        var reach:float=flight.run*flight.count
        if -local.z< -flight.run*2.2 or -local.z>reach+flight.run*1.9:continue
        var grade:float=clampf(-local.z/flight.run,0.,flight.count)*flight.rise
        if absf(local.y-grade)>.58:continue
        var resting:=absf(actor.last_motion.dot(global_basis.z))<.01
        figure.place_steps(-local.z,local.y,flight.rise,flight.run,flight.count,signf(facing),resting)
        return true
    return false

func build_stairs() -> void:
    for flight in 2:
        var x := 9.0+flight*3.0
        var count := 12 if flight==0 else 16
        var rise := 3.0/count
        var run := .25 if flight==0 else .3125
        var start := 0.0 if flight==0 else 2.0
        var surface:=stair_support(self,Vector3(x,0,start),2.0,rise,run,count,0,stair_layer)
        flights.append({"start":surface.position,"half_width":1.0,"rise":rise,"run":run,"count":count})
        for i in count:
            var y := (i+1)*rise
            var front := start-i*run
            block(Vector3(x,y*.5,front-run*.5),Vector3(2.0,y,run),CEMENT if i%2==0 else Color("92a099"),Basis.IDENTITY,true,surface)
            deco.box(Vector3(x,y-.025,front+.004),Vector3(1.99,.05,.01),ORANGE if i%4==3 else GRAPHITE)
            deco.box(Vector3(x,y+.002,front-.019),Vector3(1.99,.005,.033),YELLOW)
        for side in [-1,1]:
            var rail_x:float = x+1.05*side
            var delta := Vector3(0,3,-count*run)
            var foot := Vector3(rail_x,.96+rise*.55,start)
            var rot := Basis(Vector3.RIGHT,atan2(3.0,count*run))
            block(foot+delta*.5,Vector3(.055,.078,delta.length()),ORANGE,rot)
            for k in 5:
                var at := foot+delta*(k*.25)
                block(at-Vector3.UP*.50,Vector3(.062,1.0,.062),INK)
        var label := "250 / 250 mm" if flight==0 else "187.5 / 312.5 mm"
        var post := Vector3(x,3,-7.84)
        block(post+Vector3.UP*.624,Vector3(.066,1.25,.077),INK)
        placard(post+Vector3.UP*1.45,label,2.16)
        collider(solids,post+Vector3.UP*1.45,Vector3(2.16,.405,.071))
    block(Vector3(10.5,1.5,-5.5),Vector3(5.2,3,5),GRAPHITE)
    for i in 6:
        deco.box(Vector3(7.92+i*1.03,3.002,-5.5),Vector3(.024,.005,5),WHITE)
    # Freestanding isolated lips.
    for i in 3:
        var h:float = [.29,.31,.50][i]
        block(Vector3(15+i*1.57,h*.5,0),Vector3(1.25,h,1.55),GRAPHITE,Basis.IDENTITY,h<=S.STEP)
        sign3(Vector3(15+i*1.57,h*.5,.782),"%.2f m"%h,.127)

# Station 7 reproduces the exposed metre of the cottage entrance. Use plain
# static boxes with neither tread metadata nor a continuous support surface.
func build_cottage_steps() -> void:
    if has_node("CottageSteps"): return
    deco = Geo.new()
    var x:float = S.START[6].x
    flights.append({"start":Vector3(x,0,-5),"half_width":1.5,"rise":.25,"run":.25,"count":4})
    for i in 4:
        var top := (i+1)*.25
        var front := -5.0-i*.25
        block(Vector3(x,top*.5,front-.125),Vector3(3,top,.25),CEMENT)
        deco.box(Vector3(x,top-.026,front+.004),Vector3(3,.05,.01),GRAPHITE)
        deco.box(Vector3(x,top+.003,front-.024),Vector3(3,.005,.046),YELLOW)
    block(Vector3(x,.5,-8.5),Vector3(3,1,5),GRAPHITE)
    for side in [-1,1]:
        block(Vector3(x+side,2,-6.5),Vector3(1,2,1),CEMENT)
        deco.box(Vector3(x+side*.54,2,-5.985),Vector3(.08,2,.03),MINT)
        deco.box(Vector3(x+side*.46,1.005,-8.5),Vector3(.04,.007,5),MINT)
        deco.box(Vector3(x+side*.46,.006,-3.5),Vector3(.04,.006,3),WHITE)
    block(Vector3(x,3.32,-6.5),Vector3(3,.64,1),GRAPHITE)
    placard(Vector3(x,3.32,-5.95),"4 × 25 cm   /   1 m rise",2.84)
    # Same head clearance as the standalone 25 cm step regression.
    block(Vector3(x-2.5,.16,-6),Vector3(1.6,.32,2),ORANGE)
    block(Vector3(x-2.5,.55,-7),Vector3(.06,.46,.06),INK)
    placard(Vector3(x-2.5,.79,-6.9),"32 cm   /   Stop",1.58)
    block(Vector3(x+2.5,.125,-6),Vector3(1.6,.25,2),MINT)
    block(Vector3(x+2.5,2.05,-5.8),Vector3(1.6,.2,2.4),GRAPHITE)
    placard(Vector3(x+2.5,2.155,-4.55),"1.70 m   /   Ctrl",1.6)
    for dx in [1.745,3.255]:
        block(Vector3(x+dx,.975,-4.68),Vector3(.09,1.95,.09),INK)
    deco.attach(self,"CottageSteps",1.0,_field_material)
    deco = null

var ladder:StaticBody3D
var pool:MeshInstance3D
var underwater:Environment
const WATER_LEVEL:=2.30

func build_ladder() -> void:
    if ladder!=null:return
    const LADDER_MESH:="res://addons/structures/prefabs/ladder_model.tres"
    if not ResourceLoader.exists(LADDER_MESH):return
    deco=Geo.new()
    ladder=StaticBody3D.new()
    ladder.name="PracticeLadder"
    ladder.transform=Transform3D(Basis(Vector3.UP,PI),Vector3(-16,0,12.8))
    add_child(ladder)
    var model:=MeshInstance3D.new()
    model.mesh=load(LADDER_MESH)
    ladder.add_child(model)
    collider(ladder,Vector3(0,1.8,0),Vector3(.90,3.6,.12))
    block(Vector3(-16,2.85,14.4),Vector3(4,.3,3),GRAPHITE)
    for sign_x in [-1,1]:
        block(Vector3(-16+sign_x*1.72,1.35,13.2),Vector3(.16,2.7,.16),INK)
        deco.box(Vector3(-16+sign_x*.45,.007,11),Vector3(.04,.005,3.25),WHITE)
    for i in range(1,4):
        sign3(Vector3(-17.05,i,12.68),"%d m"%i,.16,WHITE,PI)
    block(Vector3(-16,3.67,15.75),Vector3(.08,1.34,.08),INK)
    placard(Vector3(-16,4.32,15.75),"08   /   3 m deck",2.5,PI)
    deco.attach(self,"LadderFrame",1.0,_field_material)
    deco=null

func ladder_transform(_source:Node3D,_rid:RID) -> Transform3D:
    return ladder.global_transform

func build_pool() -> void:
    if pool!=null:return
    deco=Geo.new()
    # Sloped floors let the same capsule walk into and out of the volume.
    for side in [-1,1]:
        var x:float=-8+side*2.6
        block(Vector3(x,1.2,12.5),Vector3(.2,2.4,11),GRAPHITE)
        deco.box(Vector3(x,2.41,12.5),Vector3(.21,.02,11),YELLOW)
        for i in 12:
            deco.box(Vector3(x,2.425,7+i),Vector3(.215,.012,.16),INK)
        block(Vector3(-8,1.2,12.5+side*5.25),Vector3(5,2.4,1.5),CEMENT)
        var rot:=Basis(Vector3.RIGHT,-side*atan2(2.4,3.0))
        var mid:=Vector3(-8,1.2,12.5+side*3.0)
        block(mid-rot.y*.1,Vector3(5,.2,Vector2(3,2.4).length()),CEMENT,rot)
        deco.box(mid+rot.y*.007,Vector3(.18,.01,Vector2(3,2.4).length()),INK,rot)
        block(Vector3(-8+side*.8,3.0,17.92),Vector3(.07,1.2,.07),INK)
    for i in 5:
        deco.box(Vector3(-10+i,.004,12.5),Vector3(.15,.006,3),INK)
    placard(Vector3(-8,3.65,17.92),"09   /   2.30 m deep",3,PI)
    deco.attach(self,"PoolDeck",1.0,_field_material)
    deco=null
    pool=MeshInstance3D.new()
    var plane:=PlaneMesh.new()
    plane.size=Vector2(5,9)
    var material:=StandardMaterial3D.new()
    material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    material.cull_mode=BaseMaterial3D.CULL_DISABLED
    material.albedo_color=Color("137fadc0")
    material.roughness=.24
    plane.material=material
    pool.mesh=plane
    pool.position=Vector3(-8,WATER_LEVEL,12.5)
    pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(pool)
    underwater=get_world_3d().environment.duplicate()
    underwater.fog_light_color=Color("256378")
    underwater.fog_density=.16

func depth_at(at:Vector3) -> float:
    if pool==null or absf(at.x+8)>2.5 or absf(at.z-12.5)>4.5 or at.y<0:return 0.0
    return maxf(0.0,WATER_LEVEL-at.y)

func build_rack(items:Array[Mesh],labels:Array[String]) -> void:
    if has_node("ToolRack"):return
    deco=Geo.new()
    block(Vector3(5,1.15,11.05),Vector3(3.7,2.3,.16),GRAPHITE)
    for i in range(1,items.size()):
        var x:float=5+(items.size()*.5-i)*.51
        deco.box(Vector3(x,1.38,10.94),Vector3(.39,.045,.095),ORANGE)
        var model:=MeshInstance3D.new()
        model.name="RackItem%d"%i
        model.mesh=items[i]
        if model.mesh==null:
            model.free()
            continue
        var bounds:=model.mesh.get_aabb()
        model.scale=Vector3.ONE*.39/maxf(.001,bounds.get_longest_axis_size())
        model.rotation.y=.35
        model.position=Vector3(x,1.6,10.72)-model.basis*bounds.get_center()
        add_child(model)
        sign3(Vector3(x,1.20,10.94),labels[i],.052,WHITE,PI)
    placard(Vector3(5,2.04,10.93),"Y   /   Change item",2.84,PI)
    deco.attach(self,"ToolRack",1.0,_field_material)
    deco=null

func build_slopes() -> void:
    for i in 4:
        var x := -15.5+i*3.0
        var angle:float = [20.,44.,46.,49.][i]
        var rot := Basis(Vector3.RIGHT,deg_to_rad(angle))
        var length := 5.0
        var crest := Vector3(x,0,0)+rot*Vector3(0,0,-length)
        var pos := Vector3(x,0,0)+rot*Vector3(0,-.1,-length*.5)
        var paint := [MINT,CEMENT,YELLOW,ORANGE][i] as Color
        block(pos,Vector3(2.5,.20,length),GRAPHITE,rot)
        for k in range(11):
            deco.box(Vector3(x,0,0)+rot*Vector3(0,.004,-k*.5),Vector3(2.48,.007,.028),paint,rot)
        for side in [-1,1]:
            deco.box(pos+rot*Vector3(side*1.17,.102,0),Vector3(.118,.006,length),paint,rot)
        block(crest+Vector3(0,-.10,-1),Vector3(2.5,.2,2),INK)
        sign3(crest+Vector3(0,.021,-1.5),"%d°"%int(angle),.47,WHITE).rotation.x = -PI*.5
        sign3(Vector3(x,.025,.69),"%d°"%int(angle),.47,WHITE).rotation.x = -PI*.5

func build_bench() -> void:
    for i in 9:
        deco.box(Vector3(8.0+i,.011,14.5),Vector3(.03,.01,7),YELLOW)
    for i in 8:
        deco.box(Vector3(12,.011,11.0+i),Vector3(8,.01,.03),YELLOW)
    block(Vector3(12,.43,18.55),Vector3(.12,.86,.12),INK)
    placard(Vector3(12,1,18.55),"06    /    BLOCK BENCH",3.9,PI)

static func ground(x:float,z:float) -> float:
    var border := maxf(absf(x)-20.0,maxf(-15.0-z,z-18.0))
    if border<=0:
        return -.06
    var u := clampf(border/5.0,0,1)
    var path := 1.65*sin((z-18)*.235)
    var away := smoothstep(1.3,6,absf(x-path))
    var bump := .10*sin(x*2+z*.55)+.046*sin(z*2.35-x*.72)
    var swell := 1.25+.92*sin((z-21)*.34)+.65*sin(x*.32)
    var hills := 1.15*sin(x*.28-z*.13)+.67*sin(x*.53+z*.37)+.19*cos(z*1.35+x)
    return u*(swell+bump+away*(1.4+hills))-.06*(1-u)

func land_vertex(grid:RefCounted,x:float,z:float) -> void:
    var y := ground(x,z)
    var at := Vector3(x,y,z)
    var normal := Vector3(ground(x-.2,z)-ground(x+.2,z),.4,ground(x,z-.2)-ground(x,z+.2)).normalized()
    var path := 1.65*sin((z-18)*.235)
    var c := Color("556c4b").lerp(Color("879555"),.43+.31*sin(x*.93+z*.53)+rng.randf_range(-.12,.12))
    if z>17:
        c = c.lerp(Color("ad8961"),1.0-smoothstep(1.05,1.8,absf(x-path)+rng.randf_range(-.14,.14)))
    c = c.lerp(Color("686f68"),smoothstep(.15,.43,1-normal.y))
    grid.v.append(at)
    grid.n.append(normal)
    grid.col.append(c)

# Group entire plants by their base. Each static mesh then has its own
# bounds. No per-frame visibility loop and no manual distance cutoff.
func _patch(patches:Dictionary,x:float,z:float) -> Geo:
    var cell:=Vector2i(floori(x/25.0),floori(z/25.0))
    if not patches.has(cell): patches[cell]=Geo.new()
    return patches[cell]

func _terrain_meshes(grid:Geo,field:Field) -> void:
    # Preserve the shared grid normals at tile seams. Every 40x40 patch
    # references the same vertex positions as the single collision surface.
    var indices:=PackedInt32Array()
    indices.resize(40*40*6)
    for z in 40:
        for x in 40:
            var i:=(z*40+x)*6
            var a:=z*41+x
            indices[i]=a
            indices[i+1]=a+1
            indices[i+2]=a+41
            indices[i+3]=a+1
            indices[i+4]=a+42
            indices[i+5]=a+41
    for z in 4:
        for x in 4:
            var part:=Geo.new()
            part.idx=indices
            for row in 41:
                var b:=(40*z+row)*161+40*x
                part.v.append_array(grid.v.slice(b,b+41))
                part.n.append_array(grid.n.slice(b,b+41))
                part.col.append_array(grid.col.slice(b,b+41))
            var mesh:=part.as_mesh(1.0,_field_material)
            mesh.resource_name="TrailGround_%d_%d"%[x,z]
            if _field_material==null: _field_material=mesh.surface_get_material(0)
            field.tiles.append(mesh)

func generate_field() -> Field:
    rng.seed = 1764
    var field:=Field.new()
    var geo := Geo.new()
    var faces := PackedVector3Array()
    var size := 161
    var vegetation:={}
    for j in size:
        for i in size:
            land_vertex(geo,(i-80)*.625,(j-80)*.625)
    for j in size-1:
        for i in size-1:
            var a := j*size+i
            var b := a+1
            var c := a+size
            var d := c+1
            faces.append(geo.v[a])
            faces.append(geo.v[b])
            faces.append(geo.v[c])
            faces.append(geo.v[b])
            faces.append(geo.v[d])
            faces.append(geo.v[c])
    _terrain_meshes(geo,field)
    field.surface=ConcavePolygonShape3D.new()
    field.surface.set_faces(faces)
    _plants(field,vegetation)
    field.horizon_state=rng.state
    return field

func landscape() -> void:
    var field:Field
    if ResourceLoader.exists(FIELD_PATH):
        field=load(FIELD_PATH) as Field
    from_bake=field!=null and field.ready_for_use()
    if not from_bake: field=generate_field()
    _field_material=field.tiles[0].surface_get_material(0)
    for mesh in field.tiles:
        var tile:=MeshInstance3D.new()
        tile.name=mesh.resource_name
        tile.mesh=mesh
        add_child(tile)
    var col := CollisionShape3D.new()
    col.shape=field.surface
    solids.add_child(col)
    for i in range(8):
        var z := 19.0+i*3.6
        var x := 1.65*sin((z-18)*.235)
        var at := Vector3(x+1.55,ground(x+1.55,z),z)
        block(at+Vector3.UP*.375,Vector3(.09,.86,.09),INK)
        deco.box(at+Vector3.UP*.69,Vector3(.102,.144,.102),ORANGE)
        if i in [0,3,7]:
            placard(at+Vector3.UP*.99,["04   /   TRAIL","10.8 m","25.2 m"][0 if i==0 else (1 if i==3 else 2)],1.48,PI)
    for i in range(0,field.trunks.size(),2):
        collider(solids,field.trunks[i],field.trunks[i+1])
    rng.state=field.horizon_state
    _horizon()

func _plants(field:Field,vegetation:Dictionary) -> void:
    for i in 550:
        var x := rng.randf_range(-49,49)
        var z := rng.randf_range(-49,49)
        if absf(x)<21.0 and z > -16 and z<19:
            continue
        if z>17 and absf(x-1.65*sin((z-18)*.235))<3:
            continue
        var p := Vector3(x,ground(x,z)-.23,z)
        var h := rng.randf_range(4.0,13.4)
        var r := h*.018
        var trees:=_patch(vegetation,x,z)
        trees.lathe([Vector4(0,r,r,0),Vector4(h*.86,r*.31,r*.31,.06)],Color("574939"),6,p)
        if absf(x)<42 and absf(z)<45:
            field.trunks.append(p+Vector3.UP*(h*.35))
            field.trunks.append(Vector3(r*1.65,h*.70,r*1.65))
        var tint := Color("1f4940").lerp(Color("426748"),rng.randf())
        for tier in 5:
            var base := p+Vector3.UP*h*(.183+.135*tier)
            var w := h*(.168-.022*tier)
            var a := rng.randf()*TAU
            var top := base+Vector3(.025,h*(.34-.015*tier),.045)
            for k in 8:
                var b := a+TAU*k/8
                var c := b+PI*.25
                var q := base+Vector3(cos(b),.125*sin(3*b+tier)-.04,sin(b))*w
                var t := base+Vector3(cos(c),.125*sin(3*c+tier)-.04,sin(c))*w
                var color := tint.lightened(tier*.021).darkened(rng.randf()*0.13)
                trees.tri(q,top,t,color)
                trees.tri(q,t,base+Vector3.DOWN*w*.23,color.darkened(.24))
    for k in 2200:
        var x := rng.randf_range(-34,34)
        var z := rng.randf_range(-28,46)
        if absf(x)<20 or absf(x)>33:
            if z>=-15 and z<=18: continue
        if z>17 and absf(x-1.65*sin((z-18)*.235))<1.38: continue
        var p := Vector3(x,ground(x,z)-.062,z)
        var w := rng.randf_range(.11,.38)
        var grass:=_patch(vegetation,x,z)
        for turn in 3:
            var sideways := Vector3(cos(turn*1.12),0,sin(turn*1.12))
            var tip := p+Vector3.UP*w+sideways*w*.4
            var c := Color("879855").lerp(Color("485e36"),rng.randf())
            grass.tri(p+sideways*w*.40,p-sideways*w*.42,tip,c)
            grass.tri(p-sideways*w*.42,p+sideways*w*.40,tip,c)
    for key in vegetation:
        var mesh:ArrayMesh=vegetation[key].as_mesh(1.0,_field_material)
        mesh.resource_name="Plants_%d_%d"%[key.x+2,key.y+2]
        field.tiles.append(mesh)

func _horizon() -> void:
    for i in 36:
        var a := i*TAU/36
        var t := Vector3(cos(a),0,sin(a))
        var base := t*65
        var side := Vector3(-t.z,0,t.x)
        var peak := base+Vector3.UP*rng.randf_range(8,24)
        deco.tri(base-side*16-Vector3.UP*5,base-Vector3.UP*5,peak,Color("667c74"))
        deco.tri(base-Vector3.UP*5,base+side*16-Vector3.UP*5,peak,Color("789084"))
