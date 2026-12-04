# SPDX-License-Identifier: 0BSD
extends "res://tests/game_session_process.gd"
func game_server()->void:
	Engine.physics_ticks_per_second=120
	var wrong_clock:Dictionary=session.host(root,port,2)
	check(not wrong_clock.ok,"fixed-step native source refuses an incompatible actual engine clock before player admission")
	if wrong_clock.ok:session.stop()
	Engine.physics_ticks_per_second=60
	source.frequency_hz=21
	var wrong_rate:Dictionary=session.host(root,port,2)
	check(not wrong_rate.ok,"unsupported source publication rate refuses explicitly instead of silently publishing at another rate")
	if wrong_rate.ok:session.stop()
	source.frequency_hz=20;source.authority_only=false
	var wrong_authority:Dictionary=session.host(root,port,2)
	check(not wrong_authority.ok,"unsupported client-owned state policy cannot enter the authoritative stream")
	if wrong_authority.ok:session.stop()
	source.authority_only=true
	await super.game_server()
