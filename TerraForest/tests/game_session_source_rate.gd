# SPDX-License-Identifier: 0BSD
extends "res://tests/game_session_process.gd"
func game_server()->void:source.frequency_hz=5;await super.game_server()
func game_client()->void:source.frequency_hz=5;await super.game_client()
func admitted_server(_writer:Dictionary,_observer:Dictionary)->void:
	var before:int=session.stats().sent_states
	for index in 60:await physics_frame
	var sent:int=session.stats().sent_states-before
	check(sent>=8 and sent<=12,"declared five-hertz source produces five state publications per peer over sixty physical steps")
