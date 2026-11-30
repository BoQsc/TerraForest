# SPDX-License-Identifier: 0BSD
extends Control
var session:WeakRef
var action:Button
var visits:=0
func bind_session(value:Node)->bool:
	session=weakref(value) if value!=null else null;return true
func _ready()->void:
	var box:=VBoxContainer.new();add_child(box)
	var title:=Label.new();title.text="Independent scene proof";box.add_child(title)
	action=Button.new();action.text="Inspect session";box.add_child(action)
	action.pressed.connect(func():visits+=1)
	action.grab_focus.call_deferred()
