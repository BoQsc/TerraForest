# SPDX-License-Identifier: 0BSD
extends SceneTree
## Pure native fixture: no world, imported art, user files or capture output.
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func native()->RefCounted:return ClassDB.instantiate("NativeAuthoringDocument")
func same(host:RefCounted,view:RefCounted)->bool:
	var a:Dictionary=host.stats();var b:Dictionary=view.stats()
	return host.capture_state()==view.capture_state() and host.capture_blocks()==view.capture_blocks() and host.revision()==view.revision() and a.undo_steps==b.undo_steps and a.redo_steps==b.redo_steps and a.history_bytes==b.history_bytes
func project(host:RefCounted,view:RefCounted)->bool:
	var stats:Dictionary=host.stats()
	return view.restore_projection(host.capture_state(),host.revision(),stats.undo_steps,stats.redo_steps,stats.history_bytes)
func _initialize()->void:
	var host:=native();var view:=native()
	var asset:Resource=ClassDB.instantiate("NativeBlockPrefab")
	asset.configure(PackedInt32Array([-2,0,0,1,3,-1,2,33]))
	asset.configure_model_attachments([{"model":"fixture/chest/v1","transform":Transform3D(Basis.IDENTITY,Vector3(4,.5,0))}])
	asset.configure_attachment_envelope(AABB(Vector3(3.5,0,-.5),Vector3.ONE))
	asset.set_meta("retained_metadata",{"future_field":"retained ".repeat(8192),"pivot":Vector3(-2,3,4)})
	var source:Dictionary={"id":"fixture.composite","revision":"original","future_identity":[71,true],"model_bounds":{"fixture/chest/v1":AABB(-Vector3.ONE*.5,Vector3.ONE)}}
	check(host.configure_changes(131072) and view.configure_changes(131072) and host.open_source(asset,source).ok,"bounded native journal is opt-in before opening an existing source")
	check(project(host,view) and same(host,view) and view.stats().projected,"initial native projection preserves signed cells, model pose, opaque metadata and history flags")
	var baseline:PackedByteArray=host.capture_state();var previous:int=host.revision()
	check(host.capture_change(previous).is_empty(),"opening a source requires a snapshot, never an old journal entry")
	var moved:Dictionary=asset.get_model_attachments()[0].duplicate(true);moved.transform.origin+=Vector3(1,.25,0)
	check(host.apply(PackedInt32Array([-2,0,0,65,0,-2,-3,97]),[{"index":0,"value":moved}],previous).ok,"authority commits a compound signed-cell and model edit")
	var delta:PackedByteArray=host.capture_change(previous)
	check(not delta.is_empty() and delta.size()<baseline.size()/8,"ordinary native delta excludes the unchanged large metadata/state payload")
	check(view.apply_change(delta,previous).ok and same(host,view),"projection applies the original native journal once with authoritative history availability")
	var exact:PackedByteArray=view.capture_state();var revision:int=view.revision()
	check(not view.apply_change(delta,revision).ok and view.capture_state()==exact and view.revision()==revision,"duplicate or stale native delta cannot be applied twice")
	check(not view.apply(PackedInt32Array([1,0,0,1]),[]).ok and not view.undo().ok and not view.redo().ok and not view.open_source(asset,source).ok and view.capture_state()==exact,"projected state refuses local edits, local history and arbitrary source replacement")
	previous=host.revision();check(host.undo(previous).ok,"authority undo uses the original compound journal")
	delta=host.capture_change(previous)
	check(view.apply_change(delta).ok and same(host,view) and view.capture_state()==baseline and view.stats().redo_steps==1,"native undo delta restores exact state and exposes host redo")
	previous=host.revision();check(host.redo(previous).ok and view.apply_change(host.capture_change(previous)).ok and same(host,view),"native redo delta restores matching state and history flags")
	previous=host.revision()
	var added:Dictionary={"model":"fixture/lamp/v1","transform":Transform3D(Basis.IDENTITY,Vector3(-3,.5,0))}
	check(host.apply(PackedInt32Array(),[{"index":-1,"value":added}],previous,{"fixture/lamp/v1":AABB(-Vector3.ONE*.25,Vector3.ONE*.5)}).ok and view.apply_change(host.capture_change(previous)).ok and same(host,view),"committed model insertion carries its bounded native dependency addition")
	previous=host.revision();check(host.undo(previous).ok and view.apply_change(host.capture_change(previous)).ok and same(host,view),"undo removes an added dependency exactly without changing source identity anchor")
	previous=host.revision();host.redo(previous);delta=host.capture_change(previous)
	var corrupted:PackedByteArray=delta.duplicate();corrupted[corrupted.size()-1]^=1
	exact=view.capture_state();revision=view.revision()
	check(not view.apply_change(corrupted).ok and view.capture_state()==exact and view.revision()==revision,"bad journal checksum retains the last valid projection")
	corrupted=delta.duplicate();corrupted[48]^=1
	check(not view.apply_change(corrupted).ok and view.capture_state()==exact,"same revision from a different source identity is refused")
	corrupted=delta.duplicate();corrupted.encode_u32(24,129)
	check(not view.apply_change(corrupted).ok and view.capture_state()==exact,"impossible authoritative history flags are refused before publication")
	check(view.apply_change(delta).ok and same(host,view),"valid retry still succeeds after malformed packets")
	previous=host.revision();host.apply(PackedInt32Array([1,0,0,1]),[],previous)
	var missed:PackedByteArray=host.capture_change(previous)
	previous=host.revision();host.apply(PackedInt32Array([2,0,0,33]),[],previous)
	check(not view.apply_change(host.capture_change(previous)).ok and view.apply_change(missed).ok and view.apply_change(host.capture_change(previous)).ok and same(host,view),"revision gap cannot partially advance; contiguous committed deltas converge")
	var saved:PackedByteArray=host.capture_state();var saved_revision:int=host.revision()
	check(not view.restore_projection(saved,-1,0,0) and not view.restore_projection(saved,saved_revision,128,1) and not view.restore_projection(PackedByteArray([1,2,3]),saved_revision,0,0) and same(host,view),"invalid snapshot/history combinations preserve an existing projection")
	check(project(host,view) and same(host,view) and view.stats().undo_steps>0,"late join restores authoritative undo availability without building a fake local journal")
	check(not host.configure_changes(-1) and not host.configure_changes(200) and not view.configure_changes(131072),"configuration refuses invalid limits and mutation of a live projection mode")
	check(host.configure_changes(4096),"authority can tighten the frame budget while idle")
	var oversized:=PackedInt32Array();oversized.resize(1000*4)
	for i:int in 1000:oversized[i*4]=i;oversized[i*4+1]=20;oversized[i*4+2]=0;oversized[i*4+3]=1
	saved=host.capture_state();saved_revision=host.revision()
	check(not host.apply(oversized,[],saved_revision).ok and host.capture_state()==saved and host.revision()==saved_revision,"oversized committed change refuses before native state/history publication")
	var local:=native();local.open_source(asset,source)
	check(local.apply(oversized,[]).ok and local.capture_change(1).is_empty(),"default local editor retains its original edit limit without replication overhead")
	check(host.configure_changes(0) and host.apply(oversized,[]).ok,"disabling journal export restores the ordinary local edit path")
	check(view.restore_state(baseline) and not view.stats().projected and view.apply(PackedInt32Array([9,0,0,1]),[]).ok,"explicit local restore leaves projection mode and restores ordinary local editing")
	var reserved:=native();reserved.open_source(asset,source)
	var initial:PackedByteArray=reserved.capture_state();var initial_revision:int=reserved.revision()
	check(not reserved.configure_state_budget(initial.size()-1) and not reserved.configure_state_budget(1048577) and reserved.capture_state()==initial,"aggregate reservation cannot lower below current bytes or widen the native maximum")
	check(reserved.configure_state_budget(initial.size()+128),"authority reserves the exact remaining aggregate bytes at an operation boundary")
	check(not reserved.apply(oversized,[]).ok and reserved.capture_state()==initial and reserved.revision()==initial_revision,"reserved aggregate budget refuses an ordinary edit before geometry or history publication")
	check(not reserved.open_source(local.capture_asset(),source).ok and reserved.capture_state()==initial,"opening a different source obeys the same aggregate reservation")
	check(reserved.configure_state_budget(1048576) and reserved.apply(oversized,[]).ok,"returning the reservation retains the original native local limit")
	print("SHARED_BUILDING_AUTHORING checks=",checks," failures=",failures)
	quit(int(failures>0))
