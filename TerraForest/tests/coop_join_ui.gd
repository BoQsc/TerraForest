# SPDX-License-Identifier: 0BSD
extends SceneTree
class Service extends RefCounted:
	signal changed
	var mode:="joined"
	func stats()->Dictionary:return {"view_ready":true}
	func join_progress()->Dictionary:return {"mode":mode,"received_bytes":1048576,"verified_bytes":524288}
class Loader extends "res://addons/world_runtime/world_session.gd":
	var cancellations:=0
	func _cancel_public_join(_reason:String)->void:cancellations+=1
class Client extends "res://addons/world_runtime/local_test_client.gd":
	var environment_seen:=""
	var arguments_seen:=PackedStringArray()
	func _spawn(_executable:String,args:PackedStringArray)->int:
		environment_seen=OS.get_environment("APPDATA");arguments_seen=args;return -1
class ActualClient extends "res://addons/world_runtime/local_test_client.gd":
	func _spawn(executable:String,args:PackedStringArray)->int:
		var command:=args.duplicate();var separator:=command.find("--")
		for argument:String in ["--headless","--script","res://tests/coop_join_ui.gd"]:
			command.insert(separator,argument);separator+=1
		command.append("--local-client-probe")
		return super._spawn(executable,command)
var failures:=0
var assertions:=0
func _initialize()->void:
	if "--local-client-probe" in OS.get_cmdline_user_args():probe.call_deferred()
	else:run.call_deferred()
func probe()->void:
	var lease:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var acquired:bool=lease.acquire(ProjectSettings.globalize_path("user://local_test_client"))
	if acquired:lease.release()
	var output:=FileAccess.open(OS.get_environment("APPDATA").path_join("child_proof.json"),FileAccess.WRITE)
	output.store_string(JSON.stringify({"userdata":OS.get_user_data_dir(),"profile_lease_held":not acquired,"scene":current_scene.scene_file_path if current_scene!=null else ""}));output.close()
	await create_timer(0.5).timeout
	quit()
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func run()->void:
	var loader:=Loader.new();root.add_child(loader);loader.show_join_dialog()
	var service:=Service.new();loader._joining_service=service
	if "_join_pending" in loader:loader.set("_join_pending",true)
	if loader.has_method("_public_join_state_changed"):loader.call("_public_join_state_changed")
	check(not loader._join_dialog.visible,"successful admission closes the actual join dialog")
	check(loader._join_timer.is_stopped() and not loader._join_dialog.get_ok_button().disabled,"successful admission stops progress work and resets dialog controls")
	loader._join_dialog.canceled.emit()
	check(loader.cancellations==0,"Cancel/X after admission cannot disconnect an active session")
	service.mode="world_downloading"
	loader.cancellations=0
	if "_join_pending" in loader:loader.set("_join_pending",true)
	loader._set_join_busy(true)
	check(loader._join_progress.value==2 and "1.0 MiB received" in loader._join_message.text and "0.5 MiB verified" in loader._join_message.text,"download progress shows existing received/verified counters instead of a fabricated percentage")
	check(not loader._join_timer.is_stopped() and loader._join_dialog.get_ok_button().disabled,"only an unfinished join updates progress and prevents duplicate submission")
	loader.cancel_public_join()
	check(loader.cancellations==1,"cancelling an unfinished join still invokes cleanup")
	loader._set_join_busy(false)
	var client:=Client.new();var original:=OS.get_environment("APPDATA")
	client.profile_root=original.path_join("local_client_control")
	var result:Dictionary=client.open()
	check(not result.ok and OS.get_environment("APPDATA")==original,"failed child startup restores the host process environment")
	check(client.environment_seen==client.profile_root and client.environment_seen!=original,"only the local child receives its independent userdata root")
	check("res://demo/worlds.tscn" in client.arguments_seen and "--local-test-client" in client.arguments_seen and not "--continue-last" in client.arguments_seen,"local test client opens a browser without opening or generating a saved world")
	var command:=preload("res://addons/world_runtime/local_test_client.gd").arguments(PackedStringArray(["--main-pack","C:/Example/game.pck"]))
	check(command[0]=="--main-pack" and command[1]=="C:/Example/game.pck","child launch preserves the actual source or exported pack prefix")
	var actual:=ActualClient.new();actual.profile_root=original.path_join("actual_local_client")
	result=actual.open()
	check(result.ok and actual.pid>0 and OS.get_environment("APPDATA")==original,"real child creation succeeds and immediately restores the host environment")
	if result.ok:
		check(not actual.open().ok,"a second click cannot spawn another owned client while it is running")
		var deadline:=Time.get_ticks_msec()+15000
		while OS.is_process_running(actual.pid) and Time.get_ticks_msec()<deadline:await process_frame
		check(not OS.is_process_running(actual.pid),"the isolated lifecycle probe exits normally without killing any game")
		var facts:Variant=JSON.parse_string(FileAccess.get_file_as_string(actual.profile_root.path_join("child_proof.json")))
		check(facts is Dictionary and str(facts.userdata).replace("\\","/").begins_with(actual.profile_root.replace("\\","/")) and facts.profile_lease_held and facts.scene=="res://demo/worlds.tscn","actual child opens the browser with its own userdata and exclusive profile lease")
	loader.queue_free();await process_frame
	print("COOP_JOIN_UI assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)
