# SPDX-License-Identifier: 0BSD
extends RefCounted
const Session=preload("session_service.gd")
const Players=preload("player_bridge.gd")
var session:RefCounted
var players:RefCounted
func prepare(context:RefCounted)->bool:
	session=Session.new();players=Players.new()
	return session.prepare(context) and players.prepare(context)
func activate()->bool:return session!=null and session.activate()
func quiesce()->bool:return session==null or session.quiesce()
func deactivate()->void:
	if session!=null:session.deactivate()
	if players!=null:players.stop()
	session=null;players=null
