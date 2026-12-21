# SPDX-License-Identifier: 0BSD
extends Node3D
const Geo = preload("geometry.gd")
const Course = preload("course.gd")
const TYPES := ["Cube 1 m", "Slab 0.5 m", "Stair 4 × 0.25 m"]
const EMPTY := Vector3i(-99,-99,-99)
var piece := 0
var turns := 0
var cells := {}
var history := []
var ghost:MeshInstance3D
var target := EMPTY
var remove_target := EMPTY
var variants := {}
var message := ""
var enabled := false
var stair_layer:=1<<30

func setup() -> void:
    var solid:StandardMaterial3D
    var highlight:StandardMaterial3D
    for kind in 3:
        for turn in 4:
            for status in 3:
                var g := Geo.new()
                for box in boxes(kind,turn):
                    var c:Color = [Color("59837b"),Color("c97b45"),Color("84928b")][kind]
                    if status>0: c = Color("7df4b1") if status==1 else Color("f9674a")
                    g.box(box.get_center(),box.size-Vector3.ONE*.002,c)
                    if status==0:
                        var p:Vector3 = box.get_center()
                        p.y = box.end.y
                        for axis in [0,2]:
                            var slice:Vector3 = box.size
                            slice[axis] = .022
                            slice.y = .003
                            for edge in [-1,1]:
                                var at := p
                                at[axis] += edge*(box.size[axis]*.5-.017)
                                g.box(at,slice,Color("d8c789"))
                var mesh:=g.as_mesh(1.0 if status==0 else .44,solid if status==0 else highlight)
                if status==0: solid=mesh.surface_get_material(0)
                else: highlight=mesh.surface_get_material(0)
                variants[Vector3i(kind,turn,status)] = mesh
    ghost = MeshInstance3D.new()
    ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    ghost.hide()
    add_child(ghost)
    reset()

func reset() -> void:
    for key in cells.keys(): erase(key)
    history.clear()
    insert(Vector3i(9,0,15),0,0)
    insert(Vector3i(10,0,15),1,0)
    insert(Vector3i(13,0,15),2,2)
    insert(Vector3i(13,0,16),0,0)
    insert(Vector3i(14,0,16),0,0)
    insert(Vector3i(14,1,16),0,0)

func boxes(kind:int,turn:int) -> Array[AABB]:
    var out:Array[AABB] = []
    if kind<2:
        out.append(AABB(Vector3.ZERO,Vector3(1,1 if kind==0 else .5,1)))
    else:
        for i in 4:
            var h := (i+1)*.25
            var p := Vector3(.5,h*.5,.875-i*.25)
            var q := Vector3(.5,0,.5)
            p = q+Basis(Vector3.UP,turn*PI*.5)*(p-q)
            var size := Vector3(1,h,.25) if turn%2==0 else Vector3(.25,h,1)
            out.append(AABB(p-size*.5,size))
    return out

func insert(cell:Vector3i,kind:int,turn:int) -> void:
    var body := StaticBody3D.new()
    body.position = Vector3(cell)
    body.set_meta("bench_cell",cell)
    var visual := MeshInstance3D.new()
    visual.mesh = variants[Vector3i(kind,turn,0)]
    body.add_child(visual)
    var flight:StaticBody3D
    if kind==2:
        var front:=Vector3(.5,0,.5)+Basis(Vector3.UP,turn*PI*.5)*Vector3(0,0,.5)
        flight=Course.stair_support(body,front,1.0,.25,.25,4,turn,stair_layer)
    for box in boxes(kind,turn):
        Course.collider(body,box.get_center(),box.size,Basis.IDENTITY,kind==2,flight)
    add_child(body)
    cells[cell] = [body,kind,turn]

func erase(cell:Vector3i) -> void:
    if cells.has(cell):
        var node:Node = cells[cell][0]
        remove_child(node)
        node.queue_free()
        cells.erase(cell)

func safe(cell:Vector3i,actor:CharacterBody3D,kind:int=-1,turn:int=-1) -> bool:
    if cell.x<8 or cell.x>=16 or cell.z<11 or cell.z>=18 or cell.y<0 or cell.y>=4 or cells.has(cell):
        return false
    var feet := actor.global_position
    var hull := AABB(feet-Vector3(.35,.008,.35),Vector3(.7,actor.capsule.shape.height+.016,.7))
    if hull.intersects(AABB(Vector3(cell),Vector3.ONE)): return false
    # The approach meets the floor 25 cm before the first riser.
    # An undo can restore a different piece and orientation than the preview.
    if (piece if kind<0 else kind)==2:
        var front:Vector3=[Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT][turns if turn<0 else turn]
        var size:=Vector3(1,.25,1)-front.abs()*.75
        var center:=Vector3(cell)+Vector3(.5,.125,.5)+front*.625
        if hull.intersects(AABB(center-size*.5,size)): return false
    return true

func preview_mesh(valid:bool) -> Mesh:
    # Each shape, orientation and tint shares the transparent material and
    # vertex layout. Loading and normal targeting use the same resource.
    return variants[Vector3i(piece,turns,1 if valid else 2)]

func trace(actor:CharacterBody3D,origin:Vector3,aim:Vector3) -> void:
    target = EMPTY
    remove_target = EMPTY
    if not enabled:
        if ghost.visible: ghost.hide()
        return
    var hit:Dictionary = actor.ray(origin,origin+aim*4.0)
    if hit.is_empty():
        if ghost.visible: ghost.hide()
        return
    var key := Vector3i((hit.position+hit.normal*.007).floor())
    if hit.collider.has_meta("bench_cell"):
        remove_target = hit.collider.get_meta("bench_cell")
        key = remove_target + Vector3i(hit.normal.round())
    if key.x<8 or key.x>=16 or key.z<11 or key.z>=18 or key.y<0 or key.y>=4:
        if ghost.visible: ghost.hide()
        return
    var valid := safe(key,actor)
    if valid: target = key
    var wanted:=preview_mesh(valid)
    if ghost.mesh!=wanted: ghost.mesh=wanted
    if ghost.position!=Vector3(key): ghost.position=Vector3(key)
    if not ghost.visible: ghost.show()

func edit(action:String,actor:CharacterBody3D) -> String:
    if action=="undo":
        if history.is_empty(): return "Nothing to undo"
        var h:Array = history.back()
        if h[0]=="place": erase(h[1])
        elif safe(h[1],actor,h[2],h[3]): insert(h[1],h[2],h[3])
        else: return "Move clear to undo"
        history.pop_back()
        return "Undone"
    if action=="place" and target!=EMPTY and safe(target,actor):
        insert(target,piece,turns)
        history.append(["place",target,piece,turns])
        return "Placed   /   "+TYPES[piece]
    if action=="remove" and remove_target!=EMPTY and cells.has(remove_target):
        var data:Array = cells[remove_target]
        history.append(["remove",remove_target,data[1],data[2]])
        erase(remove_target)
        return "Removed"
    return "Aim at the yellow grid or a block within 4 m"
