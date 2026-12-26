# SPDX-License-Identifier: 0BSD
extends SceneTree
const Stream=preload("res://addons/volumetric_terrain/terrain_stream.gd")
var failures:=0
func check(value: bool, label: String) -> void:
	print(("PASS " if value else "FAIL ")+label)
	if not value: failures+=1
func _initialize() -> void:
	var stream=Stream.new()
	var old:=Vector3i(0,0,128)
	var target:=Vector3i(1280,1248,16)
	var background: Dictionary={"data":{"kind":"mesh","key":old},"piece_at":17}
	stream.preparation=background
	stream.staging.assign([{"kind":"mesh","key":Vector3i(256,0,128)},{"kind":"mesh","key":target}])
	stream.activation_keys[target]=true
	stream._select_preparation_work()
	check(stream.preparation.is_empty() and stream.staging.front().key==target,"ready target bypasses unrelated scene uploads")
	check(stream.paused_preparations.size()==1 and stream.paused_preparations[0].piece_at==17,"background partial progress retained")
	stream.preparation={"data":stream.staging.pop_front(),"piece_at":2}
	stream.pending_edit=true
	stream._select_preparation_work()
	check(stream.preparation.is_empty() and stream.paused_preparations.size()==2,"edit can interrupt urgent preparation without losing earlier suspended work")
	check(stream._has_paused_preparation(old) and stream._has_paused_preparation(target),"suspended jobs remain protected from duplicate scheduling")
	stream.pending_edit=false
	stream._select_preparation_work()
	check(stream.preparation.data.key==target and stream.preparation.piece_at==2,"target resumes before unrelated background work")
	stream.preparation={}
	stream.activation_keys.clear()
	stream._select_preparation_work()
	check(stream.preparation.data.key==old and stream.preparation.piece_at==17,"background resumes without rebuilding completed pieces")
	# Turn back while work on another mesh is in progress. No new reply
	# will arrive for the required mesh because it is already suspended.
	var returning := {"data":{"kind":"mesh","key":target},"piece_at":2}
	stream.paused_preparations.append(returning)
	stream.activation_keys[target]=true
	stream._select_preparation_work()
	check(is_same(stream.preparation,returning) and stream.preparation.piece_at==2,"turning back resumes the required mesh without a new reply")
	check(stream.paused_preparations.size()==1 and is_same(stream.paused_preparations[0],background),"displaced owner keeps its partial upload")
	stream.preparation=background
	stream.paused_preparations.clear()
	var older:Array[Dictionary]=[]
	for i in 3:
		older.append({"data":{"kind":"mesh","key":Vector3i(i*64,64,64)},"piece_at":4+i})
	stream.paused_preparations.assign(older)
	stream.paused_preparations.insert(1,returning)
	stream._select_preparation_work()
	check(is_same(stream.preparation,returning) and stream.paused_preparations.size()==4,"a full suspension queue can exchange owners in place")
	stream.activation_keys.clear()
	older.append(background)
	for expected in older:
		stream.preparation={}
		stream._select_preparation_work()
		check(is_same(stream.preparation,expected),"background FIFO and progress survive the exchange")
	stream.preparation={}
	stream.staging.assign([{"kind":"relight","key":target},{"kind":"mesh","key":old},
		{"kind":"partition_child","key":target},{"kind":"mesh","key":target}])
	check(stream._urgent_staging_index()==-1,"without activation the original staging order stands")
	stream.activation_keys[target]=true
	check(stream._urgent_staging_index()==3,"only a mesh reply satisfies an activation")
	stream.activation_keys[old]=true
	check(stream._urgent_staging_index()==1,"eligible mesh replies keep their arrival order")
	stream.staging.clear()
	stream.free()
	quit(1 if failures else 0)
