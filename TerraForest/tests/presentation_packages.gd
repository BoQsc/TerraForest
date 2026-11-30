# SPDX-License-Identifier: 0BSD
extends SceneTree
const Host=preload("res://addons/tf_runtime/engine/package_host.gd")
const Manifest=preload("res://addons/tf_runtime/engine/package_manifest.gd")
const Presenter=preload("res://addons/tf_ui/presentation_host.gd")
var failures:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func stage(host:RefCounted,identity:String,scene:String,trusted:bool=true)->bool:
	return host.stage_manifest(Manifest.normalize({"schema":2,"api":2,"id":identity,"version":"1.0.0","role":"client","activation":"live","entry":"","providers":[{"capability":"presentation.scene","id":identity+".menu","scene":scene}]},"res://tests/fixtures/menu_proof/module.json"),trusted).ok
func run()->void:
	var host:=Host.new();var service:=Node.new();root.add_child(service);var presenter:=Presenter.new();root.add_child(presenter)
	var fallbacks:Array=[];presenter.fallback_changed.connect(func(value:bool):fallbacks.append(value))
	check(presenter.bind(host,service) and not presenter.is_processing(),"scene host is event-owned with no per-frame discovery or proxy")
	check(stage(host,"example.menu","alternate.tscn") and presenter.choices().size()==1 and presenter.view==null,"ordinary manifest metadata discovers a completely independent scene without loading it")
	check(presenter.select("example.menu.menu") and presenter.view!=null and presenter.view.session.get_ref()==service and fallbacks==[false],"chosen package owns its arbitrary Control tree and the actual independent session service")
	await process_frame
	var previous:WeakRef=weakref(presenter.view);var old_button:WeakRef=weakref(presenter.view.action)
	presenter.view.action.pressed.emit();check(presenter.view.visits==1,"scene owns its real navigation signal and focusable controls")
	check(stage(host,"example.invalid","../alternate.tscn") and not presenter.select("example.invalid.menu") and previous.get_ref()==presenter.view,"invalid package-local scene path preserves the current scene")
	check(stage(host,"example.untrusted","alternate.tscn",false) and not presenter.select("example.untrusted.menu") and previous.get_ref()==presenter.view,"untrusted data cannot indirectly execute an attached scene script")
	check(stage(host,"example.wrong","wrong.tscn") and not presenter.select("example.wrong.menu") and previous.get_ref()==presenter.view,"non-Control scene refuses before replacing a working presentation")
	check(host.disable("example.menu").ok and presenter.view==null and fallbacks.back()==true and previous.get_ref()==null and old_button.get_ref()==null,"live disable frees scene controls and signals and restores the safe fallback")
	check(root.gui_get_focus_owner()==null,"removed scene cannot retain keyboard focus")
	check(host.activate("example.menu").ok and presenter.view!=null and presenter.selected=="example.menu.menu","reactivation restores the requested scene from its independent folder")
	check(presenter.select("") and presenter.view==null and fallbacks.back()==true,"explicit built-in selection clears replacement and returns ownership to fallback")
	presenter.free();host.close();service.free()
	var browser=load("res://demo/worlds.gd").new();browser.preview_mode=true;root.add_child(browser)
	check(browser.library==null and browser.presentation_context==null and browser.worlds!=null and not browser.is_processing(),"existing preview browser remains isolated from saves and addon execution")
	browser.free()
	var browser2=load("res://demo/worlds.gd").new();browser2.preview_mode=true;root.add_child(browser2)
	var h:=Host.new();stage(h,"example.menu","alternate.tscn");var p:=Presenter.new();browser2.presentation_host=p;browser2.add_child(p);p.bind(h,null);p.fallback_changed.connect(browser2._default_presentation)
	var original:Control=browser2.worlds
	check(p.select("example.menu.menu") and not browser2.default_visible and not original.is_visible_in_tree() and p.view.is_visible_in_tree(),"production browser fallback relinquishes its tree while independent scene is active")
	check(h.disable("example.menu").ok and browser2.default_visible and original==browser2.worlds and original.is_visible_in_tree(),"production fallback restores the original browser controls without copying or rebuilding world operations")
	p.close();h.close();browser2.free();await process_frame

	ProjectSettings.set_setting("terraforest/graphics_settings_path","")
	var directory:="res://addons/addon_menu_probe_%d"%OS.get_process_id()
	check(not DirAccess.dir_exists_absolute(directory) and DirAccess.make_dir_absolute(directory)==OK,"startup fixture owns a new tiny addon folder without replacing any source")
	var definition:={"schema":2,"api":2,"id":"example.presentation_startup","version":"1.0.0","role":"client","activation":"live","requires":{"terraforest.runtime":{"min":"2.0.0","before":"3.0.0"}},"entry":"","providers":[{"capability":"presentation.scene","id":"example.presentation_startup.menu","scene":"alternate.tscn"}]}
	var file:=FileAccess.open(directory.path_join("module.json"),FileAccess.WRITE);file.store_string(JSON.stringify(definition));file.close()
	var scene_bytes:=FileAccess.get_file_as_bytes("res://tests/fixtures/menu_proof/alternate.tscn")
	file=FileAccess.open(directory.path_join("alternate.tscn"),FileAccess.WRITE);file.store_buffer(scene_bytes);file.close()
	var actual=load("res://demo/worlds.gd").new();root.add_child(actual);await process_frame
	check(actual.presentation_host.selected=="example.presentation_startup.menu" and actual.ui_set==null and actual.library==null and actual.presentation_host.view.session.get_ref()==actual.session,"ordinary main-menu startup discovers the dropped folder and replaces the scene before building fixed browser controls")
	check(not actual.presentation_context.packages.is_active("example.boats") and not actual.presentation_context.packages.is_active("example.scene_workshop"),"menu selection activates its own dependency closure without starting world simulations or tools")
	check(actual.presentation_context.packages.disable("example.presentation_startup").ok and actual.default_visible and actual.worlds!=null and actual.library!=null,"normal startup owner falls back to the working browser when its scene package is disabled")
	check(actual.presentation_context.packages.activate("example.presentation_startup").ok and not actual.default_visible and actual.presentation_host.view!=null,"normal startup owner can restore the same independent scene live")
	var removed:WeakRef=weakref(actual.presentation_host.view);actual.free();await process_frame
	check(removed.get_ref()==null,"leaving the browser retires its separately selected scene and package callbacks")
	check(FileAccess.get_file_as_bytes(directory.path_join("alternate.tscn"))==scene_bytes and DirAccess.remove_absolute(directory.path_join("alternate.tscn"))==OK and DirAccess.remove_absolute(directory.path_join("module.json"))==OK and DirAccess.remove_absolute(directory)==OK,"startup proof removes only its exact disposable folder and leaves no pack activated on later runs")
	print("PRESENTATION_PACKAGES checks=",checks," failures=",failures);quit(int(failures>0))
