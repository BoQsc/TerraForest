# SPDX-License-Identifier: 0BSD
# Compare rigid and distributed IP flexion on the actual 35 saved endpoints.
# No weapon-specific input, desktop interaction, playback or file writes.
extends SceneTree
const Reader=preload("../lab_survivor/fitted.gd")
const Thumb=preload("thumb_fit.gd")
const Strain=preload("hand_strain.gd")
const Joint=preload("rigid_thumb.gd")

class Bench:
	extends "../hand_rig/pose_rig.gd"
	var hinged:=false
	var ip:=Vector3.ZERO
	func rotations(a:Array)->Array[Basis]:
		var out:=super.rotations(a)
		out[19]=Basis(ip,deg_to_rad(a[23]-rest_angles[23]))
		return out
	func frame(r:Array[Basis],base:int,k:float)->Basis:
		if base==17 and hinged:return Joint.frame(r,k)
		return super.frame(r,base,k)

var reader:=Reader.new()
var checks:=0
var failures:=0
var samples:=0
var old_mm:=0.
var new_mm:=0.
var link_mm:=0.
var normal_error:=0.
var envelope:=Vector3(1.,1.,1.)

func verify(condition:bool,what:String)->void:
	checks+=1
	if condition:return
	if failures<8:print("FAIL ",what)
	failures+=1

func _initialize()->void:
	call_deferred("test")

func endpoint(name:String,left:bool)->ArrayMesh:
	var hand:=reader.hand(not left,name)
	if name!="Slide":return hand
	var arr:=hand.surface_get_arrays(0)
	var feed:=reader.vertices(reader.data.hands.feed,left)
	for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:arr[slot]=feed[slot]
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	mesh.surface_set_material(0,hand.surface_get_material(0))
	return mesh

func residual(bench:Bench,pose:Dictionary,rigid:bool)->float:
	var bind:PackedVector3Array=bench.original[Mesh.ARRAY_VERTEX]
	var p:PackedVector3Array=pose.arrays[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=pose.arrays[Mesh.ARRAY_NORMAL]
	var chain:=bench.layout.centers(p,4)
	var rotation:Basis=pose.basis[19]
	var peak:=0.
	var before:PackedVector3Array=bench.chains[4]
	for k in range(1,chain.size()):
		var dl:=absf(chain[k-1].distance_to(chain[k])-before[k-1].distance_to(before[k]))
		if rigid:link_mm=maxf(link_mm,1000.*dl)
	for k in range(9,16):
		for i in bench.layout.rings[4][k]:
			var expected:Vector3=chain[9]+rotation*(bind[i]-before[9])
			peak=maxf(peak,p[i].distance_to(expected)*1000.)
			if rigid:
				var target:Vector3=rotation*bench.original[Mesh.ARRAY_NORMAL][i]
				normal_error=maxf(normal_error,n[i].distance_to(target))
	return peak

func screen(name:String,left:bool)->void:
	var bench:=Bench.new()
	if not bench.bind_survivor(reader.data.hands,endpoint(name,left),left,name in ["PowerGrip","Slide"]):
		verify(false,"bind "+name)
		bench.free()
		return
	var axes:=Thumb.hinges(bench.layout,bench.original[Mesh.ARRAY_VERTEX])
	verify(axes.size()==2,"measured hinges "+name)
	if axes.size()!=2:
		bench.free()
		return
	bench.ip=Vector3(axes[1].x,axes[1].y,axes[1].z)
	var a:=bench.rest_angles.duplicate()
	for offset in [0.,-8.,8.]:
		a[23]=bench.rest_angles[23]+offset
		bench.hinged=false
		var original:=bench.build(a)
		bench.hinged=true
		var pose:=bench.build(a)
		if offset==0.:
			verify(var_to_bytes(original.arrays)==var_to_bytes(pose.arrays),"zero "+name)
			continue
		samples+=1
		old_mm=maxf(old_mm,residual(bench,original,false))
		new_mm=maxf(new_mm,residual(bench,pose,true))
		verify(bench.layout.sealed(pose.arrays),"seams "+name)
		var strain:=Strain.measure(bench.layout,bench.original,pose.arrays[Mesh.ARRAY_VERTEX])
		verify(not strain.is_empty() and strain.review.is_empty(),"strain "+name)
		if not strain.is_empty():
			var s:Dictionary=strain.regions.thumb
			envelope=Vector3(minf(envelope.x,s.edge_min),maxf(envelope.y,s.edge_max),minf(envelope.z,s.area_min))
	bench.free()

func test()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--temporary" in args or not "--hinge" in args or not reader.read_current():
		quit(2)
		return
	var names:Array=["Relaxed","PowerGrip","Slide"]+reader.data.hands.poses.keys()
	for name in names:
		for left in [false,true]:screen(name,left)
	verify(samples==140,"registered poses")
	verify(old_mm>.1,"reproduce distributed distal motion")
	verify(new_mm<.001 and link_mm<.001 and normal_error<.00001,"rigid link")
	print("ITEM IP sample count ",samples," old max mm ",old_mm," new max mm ",new_mm,
		" link mm ",link_mm," normal error ",normal_error," edge min/max, area min ",envelope)
	print("CONTROL ",checks," checks, ",failures," failures")
	if failures==0:print("CONTROL PASS")
	quit(1 if failures else 0)
