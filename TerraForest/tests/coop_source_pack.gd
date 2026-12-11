# SPDX-License-Identifier: 0BSD
extends RefCounted
## Tiny original trusted addon fixtures. Real native owners supply their own
## descriptions/codecs; no new native codec or replicated-field list is defined.
const PACKAGE="example.coop_required"
const SOURCE=PACKAGE+".simulation"
const FOLDER="addon_coop_required"
static func prepare(owned:String,incompatible:bool=false)->Dictionary:
	if not owned.is_absolute_path():return {"ok":false,"reason":"Explicit owned fixture directory required"}
	var directory:=owned.path_join("coop_source_export")
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:return {"ok":false,"reason":"Owned source fixture directory unavailable"}
	var path:=directory.path_join("required_incompatible.zip" if incompatible else "required_native.zip")
	if FileAccess.file_exists(path):return {"ok":true,"archive":path}
	var owner:="NativePlayerReplica" if incompatible else "NativeReplicatedValues"
	var entry:="""# SPDX-License-Identifier: 0BSD
extends RefCounted
var source:RefCounted
func prepare(context:RefCounted)->bool:
	source=preload("res://addons/tf_runtime/api/replication_source.gd").new()
	source.required=true;source.frequency_hz=1
	var owner:RefCounted=ClassDB.instantiate("%s")
	return owner!=null and source.bind_owner(owner) and source.register_source(context,context.package_id+".simulation")
func activate()->bool:return source!=null
func quiesce()->bool:return true
func deactivate()->void:
	if source!=null:source.stop()
	source=null
"""%owner
	var manifest:={"schema":2,"api":2,"id":PACKAGE,"version":"1.0.0","role":"shared","activation":"live","requires":{"terraforest.runtime":{"min":"2.2.0","before":"3.0.0"}},"entry":"entry.gd","providers":[],"code_license":"0BSD"}
	var provenance:={"creator":"TerraForest contributors; original AI-assisted test fixture","source":"tests/coop_source_pack.gd","licenses":{"entry.gd":"0BSD","module.json":"CC0-1.0","SOURCE.json":"CC0-1.0"},"dedication":"The original package manifest and provenance metadata are dedicated to the public domain under CC0-1.0. Original entry code is provided under 0BSD.","license_url":"https://creativecommons.org/publicdomain/zero/1.0/"}
	var files:={"module.json":JSON.stringify(manifest),"entry.gd":entry,"SOURCE.json":JSON.stringify(provenance)}
	var zip:=ZIPPacker.new()
	if zip.open(path)!=OK:return {"ok":false,"reason":"Owned required-source archive unavailable"}
	var ok:=true
	for name:String in files:
		if zip.start_file(FOLDER+"/"+name)!=OK:ok=false;break
		if zip.write_file(String(files[name]).to_utf8_buffer())!=OK:ok=false
		if zip.close_file()!=OK:ok=false
	if zip.close()!=OK:ok=false
	if not ok or FileAccess.get_file_as_bytes(path).size()>8192:return {"ok":false,"reason":"Bounded required-source fixture refused"}
	return {"ok":true,"archive":path}
static func install(context:RefCounted,owner:Node,archive:String)->Dictionary:
	if context.downloads==null or not FileAccess.file_exists(archive):return {"ok":false,"reason":"Owned installer or archive unavailable"}
	var manager:Node=context.downloads;var observed:={"result":{}}
	var listener:=func(result:Dictionary):observed.result=result
	manager.finished.connect(listener)
	var started:Dictionary=manager.install_zip(archive,FileAccess.get_sha256(archive),true)
	var deadline:=Time.get_ticks_msec()+15000
	while started.get("ok",false) and observed.result.is_empty() and Time.get_ticks_msec()<deadline:await owner.get_tree().process_frame
	manager.finished.disconnect(listener)
	return observed.result if not observed.result.is_empty() else {"ok":false,"reason":started.get("reason","Owned required-source installation timed out")}
