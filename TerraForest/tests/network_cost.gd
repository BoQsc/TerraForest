# SPDX-License-Identifier: 0BSD
extends "res://tests/network_document.gd"
## Five paired equivalent native workloads. The launcher brackets each phase
## with process CPU/memory counters; setup and retirement are outside that phase.
const Replica=preload("res://addons/addon_network_peer/document_replica.gd")
const EDITS:=10000
func dispatch_edits(context:RefCounted,document:RefCounted,actor:RefCounted,first:int,count:int,position:Vector3)->bool:
	var ok:=true
	for index in count:
		var result:Dictionary=context.commands.execute(actor,Command.new(first+index,&"building.edit",[position,33 if index%2==0 else 0],document.revision()))
		ok=ok and result.get("ok",false) and result.get("changed",false)
	return ok
func run()->void:
	role="cost"
	var allowed:=ProjectSettings.globalize_path("res://.build/network_document/").replace("\\","/")
	if output.is_empty() or not output.replace("\\","/").begins_with(allowed) or output.contains(".."):
		check(false,"admitted owned cost fixture supplied");finish();return
	var phase:=0
	for pair in 5:
		var asset:Resource=ClassDB.instantiate("NativeBlockPrefab") if pair==0 else load("res://addons/structures/prefabs/brick_cottage.tres").duplicate(true)
		if pair>=2:asset.set_meta("cost_unknown",{"value":71,"text":"retained ".repeat((pair-1)*512)})
		var expected:=""
		var order:Array=[false,true] if pair%2==0 else [true,false]
		for active:bool in order:
			var context:=create_context("server")
			check(context!=null,"paired native context exists")
			if context==null:finish();return
			var document:RefCounted=context.packages.entries("editor.tool")[0].value
			check(document.open_asset(1,asset,{"id":"cost_fixture_"+str(pair)}).ok,"paired modes open the same native source and metadata")
			var current:=Replica.digest(document.capture_state())
			if expected.is_empty():expected=current
			check(current==expected,"paired mode native inputs are byte-identical")
			var provider:RefCounted
			var nodes:=root.get_child_count()
			if active:
				check(context.packages.stage("res://addons/addon_network_peer/module.json",true).ok and context.packages.activate("example.network_peer").ok,"candidate activates the actual optional addon")
				provider=context.packages.entries("transport.adapter")[0].value
				check(provider._socket==null and provider._pump==null and root.get_child_count()==nodes,"active idle addon creates no sockets, nodes or recurring polling")
			var actor:=RefCounted.new()
			check(context.commands.register(document.edit,document.revision,&"building") and context.commands.bind_actor(actor,1),"both modes use the same reflected native command dispatcher")
			var position:=Vector3(20+pair,0,20)
			check(dispatch_edits(context,document,actor,1,64,position),"equivalent warm-up completes before CPU bracketing")
			phase+=1
			write("phase_ready_"+str(phase),{"phase":phase,"pair":pair,"active":active,"input_hash":expected,"edits":EDITS})
			check(await wait_until(func()->bool:return not read("phase_go_"+str(phase)).is_empty()),"launcher starts the measured process CPU phase")
			var started:=Time.get_ticks_usec()
			var valid:=dispatch_edits(context,document,actor,65,EDITS,position)
			var elapsed:=Time.get_ticks_usec()-started
			var exact:bool=Replica.digest(document.capture_state())==expected
			write("phase_done_"+str(phase),{"phase":phase,"pair":pair,"active":active,"wall_usec":elapsed,"edits":EDITS,"valid":valid,"native_unchanged":exact,"idle_nodes_unchanged":root.get_child_count()==nodes})
			check(await wait_until(func()->bool:return not read("phase_next_"+str(phase)).is_empty()),"launcher finishes the exact process CPU phase")
			check(valid and exact,"all measured native edits commit and restore exact starting data")
			provider=null;document=null;context.close();await process_frame
	write("cost_result",{"checks":checks,"failures":failures,"phases":phase,"scope":"Five paired identical local native dispatch scenarios, addon absent versus active/idle; no socket work in the local baseline and no whole-game FPS/capacity claim."})
	finish()
