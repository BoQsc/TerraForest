# SPDX-License-Identifier: 0BSD
extends RefCounted
const Session=preload("shared_session.gd")
var session:RefCounted
func prepare(context:RefCounted)->bool:
	session=Session.new()
	return session.prepare(context)
func activate()->bool:return session!=null and session.activate()
func quiesce()->bool:return session==null or session.quiesce()
func deactivate()->void:
	if session!=null:session.deactivate()
	session=null
