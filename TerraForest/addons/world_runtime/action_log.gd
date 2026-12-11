# SPDX-License-Identifier: 0BSD
extends RefCounted
## Discrete actions use Godot's existing console/rotating log. No polling or files.
static var _redaction:RegEx

static func line(event:String,details:Dictionary={})->String:
	if _redaction==null:
		_redaction=RegEx.new();_redaction.compile("(?i)[0-9a-f]{64,}")
	var safe:Dictionary={}
	for key:Variant in details:
		if safe.size()>=8:break
		var label:=str(key).to_lower()
		if label in ["token","invitation","password","credential","nonce","secret"]:continue
		var value:Variant=details[key]
		if value is String or value is StringName:safe[str(key).left(32)]=str(value).left(384)
		elif value==null or value is bool or value is int or value is float:safe[str(key).left(32)]=value
	var result:=JSON.stringify({"elapsed_ms":Time.get_ticks_msec(),"pid":OS.get_process_id(),"event":event.left(64),"details":safe})
	return "PLAYER_ACTION "+_redaction.sub(result,"[credential redacted]",true)

static func record(event:String,details:Dictionary={})->void:
	print(line(event,details))
