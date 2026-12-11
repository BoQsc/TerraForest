# SPDX-License-Identifier: 0BSD
extends RefCounted
## Explicit developer action: one child browser, same project, separate userdata.
var pid:=0
var profile_root:=""
static func arguments(prefix:PackedStringArray)->PackedStringArray:
	return prefix+PackedStringArray(["--windowed","--resolution","1280x720","--max-fps","60","res://demo/worlds.tscn","--","--local-test-client"])
func open()->Dictionary:
	if OS.get_name()!="Windows":return {"ok":false,"reason":"Local test client currently supports Windows"}
	if pid>0 and OS.is_process_running(pid):return {"ok":false,"reason":"The local test client is already open"}
	var location:=profile_root if not profile_root.is_empty() else OS.get_environment("LOCALAPPDATA").path_join("TerraForest/LocalMultiplayer/Client")
	if not location.is_absolute_path() or DirAccess.make_dir_recursive_absolute(location)!=OK:return {"ok":false,"reason":"Local client profile could not be prepared"}
	var had_appdata:=OS.has_environment("APPDATA");var previous:=OS.get_environment("APPDATA")
	# No yield: only the newly created child inherits this temporary environment.
	OS.set_environment("APPDATA",location)
	pid=_spawn(OS.get_executable_path(),arguments(preload("res://demo/world_launch.gd").engine_prefix()))
	if had_appdata:OS.set_environment("APPDATA",previous)
	else:OS.unset_environment("APPDATA")
	var ok:=pid>0
	preload("action_log.gd").record("session.local_client_opened",{"ok":ok,"pid":pid})
	return {"ok":ok,"reason":"Local test client opened; join this host at 127.0.0.1" if ok else "Local test client could not be opened"}
func _spawn(executable:String,args:PackedStringArray)->int:return OS.create_process(executable,args)
