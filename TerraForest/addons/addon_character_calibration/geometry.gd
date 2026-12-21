# SPDX-License-Identifier: 0BSD
extends RefCounted
# Build static, vertex-coloured surfaces in batches. Face points use outward cross products.
var v := PackedVector3Array()
var n := PackedVector3Array()
var col := PackedColorArray()
var idx := PackedInt32Array()
var tint := Color.WHITE

func tri(a:Vector3,b:Vector3,c:Vector3,paint:Color) -> void:
    var j := v.size()
    var normal := (b-a).cross(c-a).normalized()
    for point in [a,b,c]:
        v.append(point)
        n.append(normal)
        col.append(paint * tint)
    idx.append(j)
    idx.append(j+2)
    idx.append(j+1)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,paint:Color) -> void:
    var j := v.size()
    var normal := (b-a).cross(c-a).normalized()
    for point in [a,b,c,d]:
        v.append(point)
        n.append(normal)
        col.append(paint*tint)
    for k in [0,2,1,0,3,2]:
        idx.append(j+k)

func box(at:Vector3,size:Vector3,paint:Color,rot:=Basis.IDENTITY) -> void:
    var axes := [rot.x*size.x*.5,rot.y*size.y*.5,rot.z*size.z*.5]
    for i in 3:
        var w:Vector3 = axes[i]
        var a:Vector3 = axes[(i+1)%3]
        var b:Vector3 = axes[(i+2)%3]
        quad(at+w-a-b,at+w+a-b,at+w+a+b,at+w-a+b,paint)
        quad(at-w-a-b,at-w-a+b,at-w+a+b,at-w+a-b,paint)

# Local Y profiles are (height, half width, half depth, depth shift).
func lathe(profile:Array,paint:Color,sides:=10,center:=Vector3.ZERO,rot:=Basis.IDENTITY) -> void:
    var first := v.size()
    var last := profile.size()-1
    for i in profile.size():
        var ring:Vector4 = profile[i]
        var before:Vector4 = profile[maxi(0,i-1)]
        var after:Vector4 = profile[mini(last,i+1)]
        for k in sides:
            var x := cos(TAU*k/sides)
            var z := sin(TAU*k/sides)
            var up := Vector3((after.y-before.y)*x,after.x-before.x,(after.z-before.z)*z+after.w-before.w)
            var around := Vector3(-ring.y*z,0,ring.z*x)
            v.append(center+rot*Vector3(ring.y*x,ring.x,ring.z*z+ring.w))
            n.append(rot*up.cross(around).normalized())
            col.append(paint*tint)
            if i<last:
                var a := first+i*sides+k
                var b := first+i*sides+(k+1)%sides
                for j in [a,b,a+sides,b,b+sides,a+sides]:
                    idx.append(j)
    for end in [0,last]:
        var j:int = first+end*sides
        for k in range(1,sides-1):
            idx.append(j)
            idx.append(j+k+(1 if end==0 else 0))
            idx.append(j+k+(0 if end==0 else 1))

func ellipsoid(center:Vector3,r:Vector3,paint:Color,sides:=10,steps:=6,rot:=Basis.IDENTITY) -> void:
    var rings := []
    for i in steps+1:
        var a := lerpf(-1.49,1.49,float(i)/steps)
        rings.append(Vector4(sin(a)*r.y,r.x*cos(a),r.z*cos(a),0))
    lathe(rings,paint,sides,center,rot)

func as_mesh(alpha:=1.0,shared:StandardMaterial3D=null) -> ArrayMesh:
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX] = v
    data[Mesh.ARRAY_NORMAL] = n
    data[Mesh.ARRAY_COLOR] = col
    data[Mesh.ARRAY_INDEX] = idx
    var m := ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
    if shared!=null:
        m.surface_set_material(0,shared)
        return m
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.vertex_color_is_srgb = true
    mat.roughness = .86
    if alpha<1.0:
        mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        mat.albedo_color.a = alpha
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.surface_set_material(0,mat)
    return m

func attach(parent:Node,title:String,alpha:=1.0,shared:StandardMaterial3D=null) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.mesh = as_mesh(alpha,shared)
    node.name = title
    parent.add_child(node)
    return node
