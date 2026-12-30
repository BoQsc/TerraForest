# SPDX-License-Identifier: 0BSD
# One transaction for a pair. No visible mesh or control is touched while
# solving. The same guard runs for manual edits, presets, mirror and imports.
extends Node3D
const Rig=preload("pose_rig.gd")
const C=preload("hand_controls.gd")
const Fitted=preload("res://authoring/lab_survivor/fitted.gd")
var reader:=Fitted.new()
var opened:Array[Rig]=[]
var closed:Array[Rig]=[]
var references:Array[Dictionary]=[]
var hands:Array[Rig]=[]
var history:Array=[]
var reason:=""
var bar:=false
var evaluations:=0

func serialize()->String:
	return JSON.stringify({"format":"survivor-fitted-pair-2","degrees":state(),"bar":bar},"",true,true)

func restore(data:String)->bool:
	var doc:Variant=JSON.parse_string(data)
	if doc is Dictionary and doc.get("format")=="survivor-fitted-pair-2" and doc.get("bar") is bool:
		var a:Variant=doc.get("degrees")
		if a is Array and a.size()==2 and a[0] is Array and a[1] is Array:
			return apply_pair(a,doc.bar)
	reason="Invalid hand pose file"
	return false

# The fingers surround a 20 mm shaft. Use the GLB's PowerGrip bind and
# open each finger just enough for the round cross-section. The thumb
# braces against the index rather than passing through it to touch wood.
func solve_bar()->Array:
	var rig:=closed[1]
	var a:=C.SHAFT.duplicate()
	var lo:=Vector4.ZERO
	var hi:=Vector4.ONE*12.
	evaluations=0
	for step in 11:
		var mid:=(lo+hi)*.5
		for d in 4:a[4+d*4]=C.SHAFT[4+d*4]-mid[d]
		var g:=rig.guard.gaps(rig.build(a).screen)
		evaluations+=1
		for d in 4:
			if g[1+d]<.035:lo[d]=mid[d]
			else:hi[d]=mid[d]
	for d in 4:a[4+d*4]=C.SHAFT[4+d*4]-hi[d]
	# Release the outside thumb only until the index clears. Leave a small
	# margin for floating-point rounding around the point of first contact.
	var lower:=0.
	var upper:=12.
	for step in 9:
		var turn:=(lower+upper)*.5
		a[20]=C.SHAFT[20]+turn
		var why:=rig.guard.self_contact(rig.build(a).screen)
		evaluations+=1
		if why.is_empty():upper=turn
		else:lower=turn
	a[20]=C.SHAFT[20]+upper+.09
	return a

func grasp()->bool:
	var a:=solve_bar()
	# Refuse to label a loose solution a fit if a later GLB changes the
	# palm or shaft. Manual edits may still open the hand around the bar.
	for rig in closed:
		var distances:=rig.guard.gaps(rig.build(a).screen)
		for slot in 5:
			if distances[slot]<0. or distances[slot]>.10:
				reason="Check the palm and shaft seat"
				return false
	return apply_pair([a,a],true)

func setup()->bool:
	reason="Fitted GLB or anatomical layout missing"
	if not reader.read_current():return false
	for side in 2:
		var right:=side==1
		var pick:=reader.grip_reference("FP_PickWide",38,right)
		if pick.is_empty() or pick.pose!="Slide":return false
		references.append(pick)
		for shaft in [false,true]:
			var rig:=Rig.new()
			add_child(rig)
			rig.hide()
			rig.position.x=.092 if right else -.092
			var mesh:=reader.hand(right,"PowerGrip" if shaft else "Relaxed")
			if not rig.bind_survivor(reader.data.hands,mesh,not right,shaft):return false
			if shaft:
				rig.basis=rig.guard.alignment
				closed.append(rig)
			else:opened.append(rig)
	hands=opened
	return apply_pair([C.REST,C.REST],false,false)

func state()->Array:
	return [hands[0].controls.duplicate(),hands[1].controls.duplicate()]

func remember()->void:
	history.append([state(),bar])
	if history.size()>48:history.pop_front()

func apply_pair(values:Array,with_bar:bool,record:=true)->bool:
	reason=""
	var target:=closed if with_bar else opened
	for angles in values:
		reason=C.reject(angles)
		if reason:return false
	var changes:={}
	var points:Array[PackedVector3Array]=[]
	for side in 2:
		var rig:=target[side]
		var p:=rig.displayed
		if values[side]!=rig.controls:
			var candidate:=rig.build(values[side])
			reason=rig.guard.reject(candidate,with_bar)
			if reason:return false
			changes[side]=candidate
			p=candidate.screen
		points.append(rig.transform*p)
	if target[0].guard.between(points[0],points[1]):
		reason="Hands intersect"
		return false
	if changes.is_empty() and bar==with_bar:return true
	if record:remember()
	for rig in hands:rig.hide()
	hands=target
	for side in changes:hands[side].accept(changes[side])
	for rig in hands:rig.show()
	bar=with_bar
	return true

func edit(side:int,values:Array,linked:bool,record:=true)->bool:
	var proposed:=state()
	proposed[side]=values
	if linked:proposed[1-side]=values
	return apply_pair(proposed,bar,record)

func undo()->bool:
	if history.is_empty():
		reason="No earlier pose"
		return false
	var last:Array=history.back()
	if not apply_pair(last[0],last[1],false):return false
	history.pop_back()
	return true
