# SPDX-License-Identifier: 0BSD
extends RefCounted
## Bounded prepared ZIP intake. This worker never loads scripts or publishes a
## provider. ZIP decompression stays in Godot; paths/sizes are checked first.
const Manifest = preload("package_manifest.gd")
const MAX_ARCHIVE := 64*1024*1024
const MAX_FILE := 64*1024*1024
const MAX_BYTES := 256*1024*1024
const MAX_FILES := 2048
const RECEIPT := ".tf_install.json"
var _mutex := Mutex.new()
var _cancelled := false
func cancel() -> void:
	_mutex.lock(); _cancelled=true; _mutex.unlock()
func cancelled() -> bool:
	_mutex.lock(); var value := _cancelled; _mutex.unlock(); return value
static func failure(reason: String) -> Dictionary: return {"ok":false,"reason":reason}
static func sha(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new(); hash.start(HashingContext.HASH_SHA256); hash.update(bytes); return hash.finish().hex_encode()
static func valid_hash(value: Variant) -> bool:
	if not value is String or value.length()!=64:return false
	for c: String in value:
		if not c in "0123456789abcdef":return false
	return true
static func local_path(path: String) -> bool:
	if path.length()>240 or not Manifest.local_path(path):return false
	for part: String in path.split("/"):
		if part.is_empty() or part.begins_with(".") or part.ends_with(".") or part.ends_with(" "):return false
		for c: String in part:
			if not c in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._- ":return false
		var stem := part.get_slice(".",0).to_upper()
		if stem in ["CON","PRN","AUX","NUL","COM1","COM2","COM3","COM4","COM5","COM6","COM7","COM8","COM9","LPT1","LPT2","LPT3","LPT4","LPT5","LPT6","LPT7","LPT8","LPT9"]:return false
	return true
static func ordinary(path: String) -> bool:
	var current := ProjectSettings.globalize_path(path).simplify_path()
	while not current.is_empty():
		var parent := current.get_base_dir()
		if parent==current or parent.is_empty():break
		var directory := DirAccess.open(parent)
		if directory!=null and directory.is_link(current):return false
		current=parent
	return true
func inspect(path: String, expected: String) -> Dictionary:
	if not valid_hash(expected) or not ordinary(path):return failure("Invalid hash or linked package input")
	var input := FileAccess.open(path,FileAccess.READ)
	if input==null or input.get_length()<22 or input.get_length()>MAX_ARCHIVE:return failure("Package archive size")
	var data := input.get_buffer(input.get_length()); input.close()
	if cancelled():return failure("Cancelled")
	if sha(data)!=expected:return failure("Package hash mismatch")
	# ZIP32 central directory preflight prevents read_file() allocating an
	# unbounded advertised output. ZIP64, split/encrypted archives are rejected.
	var end := -1
	for index in range(data.size()-22,maxi(-1,data.size()-65558),-1):
		if data.decode_u32(index)==0x06054b50 and index+22+data.decode_u16(index+20)==data.size():end=index; break
	if end<0 or data.decode_u16(end+4)!=0 or data.decode_u16(end+6)!=0:return failure("Unsupported ZIP directory")
	var count := data.decode_u16(end+10); var cursor := data.decode_u32(end+16)
	if count<1 or count>MAX_FILES or count!=data.decode_u16(end+8) or cursor+data.decode_u32(end+12)!=end:return failure("ZIP directory bounds")
	var files := {}; var names := {}; var prefix := ""; var total := 0; var native := false
	for index in count:
		if cancelled():return failure("Cancelled")
		if cursor+46>end or data.decode_u32(cursor)!=0x02014b50:return failure("ZIP entry bounds")
		var flags := data.decode_u16(cursor+8); var method := data.decode_u16(cursor+10)
		var packed := data.decode_u32(cursor+20); var size := data.decode_u32(cursor+24)
		var length := data.decode_u16(cursor+28); var extra := data.decode_u16(cursor+30); var comment := data.decode_u16(cursor+32)
		var offset := data.decode_u32(cursor+42); var mode := (data.decode_u32(cursor+38)>>16)&0xf000
		if flags&~0x0808 or method not in [0,8] or size>MAX_FILE or packed>MAX_ARCHIVE or cursor+46+length+extra+comment>end or data.decode_u16(cursor+34)!=0 or mode not in [0,0x8000,0x4000]:return failure("Unsupported or oversized ZIP member")
		var path_bytes := data.slice(cursor+46,cursor+46+length); var name := path_bytes.get_string_from_utf8()
		var directory := name.ends_with("/"); var clean := name.trim_suffix("/") if directory else name
		if not local_path(clean) or name.to_utf8_buffer()!=path_bytes or names.has(clean.to_lower()):return failure("Unsafe or duplicate ZIP path")
		names[clean.to_lower()]=true
		var top := clean.get_slice("/",0)
		if not top.begins_with("addon_") and not top.begins_with("tf_"):return failure("Expected one prefixed addon folder")
		if prefix.is_empty():prefix=top
		if top!=prefix or (not directory and clean==top):return failure("Expected one addon folder")
		if offset+30>data.decode_u32(end+16) or data.decode_u32(offset)!=0x04034b50 or data.decode_u16(offset+6)!=flags or data.decode_u16(offset+8)!=method:return failure("ZIP local header mismatch")
		var local_length := data.decode_u16(offset+26); var local_extra := data.decode_u16(offset+28)
		if local_length!=length or offset+30+local_length+local_extra+packed>data.decode_u32(end+16) or data.slice(offset+30,offset+30+local_length)!=path_bytes:return failure("ZIP payload bounds")
		if (flags&8)==0 and (data.decode_u32(offset+18)!=packed or data.decode_u32(offset+22)!=size):return failure("ZIP size disagreement")
		if not directory:
			var relative := clean.trim_prefix(prefix+"/")
			if relative==RECEIPT:return failure("Reserved installer receipt")
			total+=size
			if total>MAX_BYTES:return failure("Expanded package size")
			files[relative]={"zip":name,"bytes":size}
			native=native or relative.get_extension().to_lower() in ["dll","so","dylib","gdextension"]
		elif size!=0:return failure("Nonempty ZIP directory")
		cursor+=46+length+extra+comment
	if cursor!=end or not files.has("module.json") or files["module.json"].bytes>Manifest.MAX_BYTES:return failure("Missing or oversized package manifest")
	for name: String in files:
		var parent := name.get_base_dir()
		while not parent.is_empty():
			if files.has(parent):return failure("File/directory collision")
			parent=parent.get_base_dir()
	return {"ok":true,"files":files,"prefix":prefix,"bytes":total,"sha256":expected,"native":native}
func prepare(path: String, expected: String, destination: String, reserved: Array = []) -> Dictionary:
	var result := _extract(path,expected,destination,reserved)
	if not result.ok and DirAccess.dir_exists_absolute(destination):
		var receipt := read_receipt(destination)
		if receipt.is_empty() or not remove_owned(destination,receipt):result["retained_folder"]=destination
	return result
func _extract(path: String, expected: String, destination: String, reserved: Array = []) -> Dictionary:
	var result := inspect(path,expected)
	if not result.ok:return result
	if not ordinary(destination) or DirAccess.dir_exists_absolute(destination) or FileAccess.file_exists(destination):return failure("Staging path already exists or is linked")
	var reader := ZIPReader.new()
	if reader.open(path)!=OK:return failure("ZIP open failed")
	var manifest_bytes := reader.read_file(result.files["module.json"].zip)
	var parsed := Manifest.normalize(JSON.parse_string(manifest_bytes.get_string_from_utf8()))
	if not parsed.ok:reader.close(); return parsed
	if parsed.manifest.id in reserved:reader.close(); return failure("Package identity already installed or staged")
	var platform: Variant = parsed.manifest.source.get("platforms",[])
	if not platform is Array or (not platform.is_empty() and OS.get_name() not in platform):reader.close(); return failure("Package platform unavailable")
	if result.native and parsed.manifest.activation!="restart":reader.close(); return failure("Native package requires restart")
	if DirAccess.make_dir_recursive_absolute(destination)!=OK:reader.close(); return failure("Cannot create staging folder")
	var recorded := {}
	var receipt := {"schema":1,"id":parsed.manifest.id,"sha256":expected,"folder":result.prefix+"_"+expected.substr(0,16),"files":recorded,"native":result.native,"trusted":true}
	if not store_receipt(destination,receipt):reader.close(); return failure("Cannot write staging receipt")
	for name: String in result.files:
		if cancelled():reader.close(); return failure("Cancelled; unpublished staging retained")
		var bytes := reader.read_file(result.files[name].zip)
		if bytes.size()!=result.files[name].bytes:reader.close(); return failure("ZIP payload size mismatch")
		var target := destination.path_join(name)
		if not ordinary(target) or DirAccess.make_dir_recursive_absolute(target.get_base_dir())!=OK:reader.close(); return failure("Cannot create package directory")
		var output := FileAccess.open(target,FileAccess.WRITE)
		if output==null:reader.close(); return failure("Package write failed")
		output.store_buffer(bytes); output.flush(); var error := output.get_error(); output.close()
		var hash := sha(bytes)
		if error!=OK or FileAccess.get_sha256(target)!=hash:reader.close(); return failure("Package write verification failed")
		recorded[name]={"bytes":bytes.size(),"sha256":hash}
		if not store_receipt(destination,receipt):reader.close(); return failure("Cannot update staging receipt")
	reader.close()
	return {"ok":true,"receipt":receipt,"staging":destination,"manifest":parsed.manifest}
static func verify(folder: String, receipt: Dictionary) -> bool:
	if not ordinary(folder) or receipt.size()!=7 or receipt.get("schema")!=1 or not valid_hash(receipt.get("sha256")) or not receipt.get("files") is Dictionary or receipt.files.size()>MAX_FILES:return false
	if not Manifest.valid_id(receipt.get("id")) or not receipt.get("folder") is String or not receipt.get("native") is bool or not receipt.get("trusted") is bool or not receipt.trusted:return false
	var label: String=receipt.folder
	if not local_path(label) or label.contains("/") or (not label.begins_with("addon_") and not label.begins_with("tf_")) or not label.ends_with("_"+receipt.sha256.substr(0,16)):return false
	# JSON has one numeric type; normalize the cached form before equality.
	if _read_control(folder)!=JSON.parse_string(JSON.stringify(receipt)):return false
	var directories := {}
	for name: String in receipt.files:
		var parent := name.get_base_dir()
		while not parent.is_empty():directories[parent]=true; parent=parent.get_base_dir()
	var found := {}; var pending: Array[String] = [""]; var total := 0
	while not pending.is_empty():
		var relative: String = pending.pop_back(); var directory := DirAccess.open(folder.path_join(relative))
		if directory==null:return false
		directory.include_hidden=true; directory.include_navigational=false
		for name: String in directory.get_files():
			var path := relative.path_join(name)
			if path==RECEIPT:
				if directory.is_link(name):return false
				continue
			if not local_path(path) or directory.is_link(name) or not receipt.files.has(path):return false
			var row: Variant = receipt.files[path]
			if not row is Dictionary or row.size()!=2 or not valid_hash(row.get("sha256")):return false
			var amount: Variant=row.get("bytes")
			if not (amount is int or amount is float) or not is_finite(float(amount)) or amount<0 or amount>MAX_FILE or amount!=int(amount):return false
			var file := FileAccess.open(folder.path_join(path),FileAccess.READ)
			if file==null or file.get_length()>MAX_FILE or file.get_length()!=row.get("bytes",-1):return false
			total+=file.get_length(); file.close()
			if total>MAX_BYTES or FileAccess.get_sha256(folder.path_join(path))!=row.sha256:return false
			found[path]=true
		for name: String in directory.get_directories():
			var path := relative.path_join(name)
			if not directories.has(path) or not local_path(path) or directory.is_link(name) or pending.size()+found.size()>MAX_FILES:return false
			pending.append(path)
	return found.size()==receipt.files.size()
static func read_receipt(folder: String) -> Dictionary:
	var value := _read_control(folder)
	return value if verify(folder,value) else {}
static func _read_control(folder: String) -> Dictionary:
	if not ordinary(folder) or not ordinary(folder.path_join(RECEIPT)):return {}
	var file := FileAccess.open(folder.path_join(RECEIPT),FileAccess.READ)
	if file==null or file.get_length()>1024*1024:return {}
	var value: Variant = JSON.parse_string(file.get_as_text()); file.close()
	return value if value is Dictionary else {}
static func remove_owned(folder: String, receipt: Dictionary) -> bool:
	if not verify(folder,receipt):return false
	var directories := {}
	for name: String in receipt.files:
		if DirAccess.remove_absolute(folder.path_join(name))!=OK:return false
		var parent := name.get_base_dir()
		while not parent.is_empty():directories[parent]=true; parent=parent.get_base_dir()
	if DirAccess.remove_absolute(folder.path_join(RECEIPT))!=OK:return false
	var ordered: Array = directories.keys(); ordered.sort_custom(func(a: String,b: String):return a.length()>b.length())
	for name: String in ordered:
		if DirAccess.remove_absolute(folder.path_join(name))!=OK:return false
	return DirAccess.remove_absolute(folder)==OK

static func store_receipt(folder: String, receipt: Dictionary) -> bool:
	var file := FileAccess.open(folder.path_join(RECEIPT),FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify(receipt)); file.flush(); var error := file.get_error(); file.close()
	return error==OK

## Before allocating another transaction, retire only exact owned remnants.
## A torn/edited/unknown remnant stops new allocation and reports its path.
## Thus interruption cannot accumulate unbounded stages or downloads.
static func recover_work(work: String) -> Dictionary:
	for name: String in DirAccess.get_directories_at(work):
		if not name.begins_with("stage_") and not name.begins_with("removed_"):continue
		var path := work.path_join(name); var receipt := read_receipt(path)
		if receipt.is_empty() or not remove_owned(path,receipt):return {"ok":false,"reason":"Interrupted package files retained; inspect "+path,"retained_folder":path}
	for name: String in DirAccess.get_files_at(work):
		if name.ends_with(".zip.request") and name.begins_with("download_"):
			var path := work.path_join(name.trim_suffix(".request"))
			if not retire_download(path):return {"ok":false,"reason":"Changed download receipt retained; inspect "+path,"retained_folder":path}
	for name: String in DirAccess.get_files_at(work):
		if name.begins_with("download_") or name.begins_with("preferences_"):return {"ok":false,"reason":"Interrupted package file retained; inspect "+work.path_join(name),"retained_folder":work.path_join(name)}
	return {"ok":true}

## Download spools are explicitly disposable cache, declared before HTTP starts.
## This receipt grants no ownership over installed packages, source or saves.
static func download_name(name: String) -> bool:
	if not local_path(name) or name.contains("/") or not name.begins_with("download_") or not name.ends_with(".zip"):return false
	var parts := name.trim_prefix("download_").trim_suffix(".zip").split("_")
	if parts.size()!=3:return false
	for part: String in parts:
		if not part.is_valid_int() or int(part)<=0:return false
	return true
static func declare_download(path: String, expected: String) -> bool:
	if not ordinary(path) or not ordinary(path+".request") or not download_name(path.get_file()) or not valid_hash(expected):return false
	if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path) or FileAccess.file_exists(path+".request") or DirAccess.dir_exists_absolute(path+".request"):return false
	var file := FileAccess.open(path+".request",FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify({"schema":1,"kind":"download","file":path.get_file(),"sha256":expected,"disposable":true})); file.flush(); var error := file.get_error(); file.close()
	return error==OK
static func retire_download(path: String) -> bool:
	if not ordinary(path) or not ordinary(path+".request") or not download_name(path.get_file()):return false
	var marker := FileAccess.open(path+".request",FileAccess.READ)
	if marker==null or marker.get_length()>1024:return false
	var value: Variant=JSON.parse_string(marker.get_as_text()); marker.close()
	if not value is Dictionary or value.size()!=5 or value.get("schema")!=1 or value.get("kind")!="download" or value.get("file")!=path.get_file() or value.get("disposable")!=true or not valid_hash(value.get("sha256")):return false
	if DirAccess.dir_exists_absolute(path):return false
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path,FileAccess.READ)
		if file==null or file.get_length()>MAX_ARCHIVE:return false
		file.close()
		if DirAccess.remove_absolute(path)!=OK:return false
	return DirAccess.remove_absolute(path+".request")==OK
