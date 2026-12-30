# SPDX-License-Identifier: 0BSD
"""Reproduce the original and revised providers and one repaired attachment.

Treat each selection as a complete source file with exactly one recognized
spelling of every change. Refuse a partial, stale or unrelated input.
"""

PROVIDERS = {
    "existing": (
        "if _busy or restoring or components.is_empty() or providers.size() + components.size() > 127: return false",
        "if _section_count(staged, _retained) > _section_limit(): return false",
    ),
    "archive": (
        "if _busy or restoring or components.is_empty(): return false\n"
        "\tvar limit:=_section_limit()\n"
        "\tif providers.size()+components.size()>limit:return false",
        "if _section_count(staged, _retained) > limit: return false",
    ),
    "counted": (
        "if _busy or restoring or components.is_empty(): return false\n"
        "\tvar limit:=_section_limit()\n"
        "\tif providers.size()+_states.size()+components.size()>limit:return false",
        "if not _retained.is_empty() and _section_count(staged, _retained)>limit:return false",
    ),
    "world": (
        "if providers.size() + components.size() > 127: return false\n"
        "\treturn register_world_components(components)\n\n"
        "## The regional world owns model and door sections independently of legacy\n"
        "## setup. Live owners and additions must be disjoint. Only dormant names\n"
        "## can overlap, so build a union only when some were actually restored.\n"
        "func register_world_components(components: Array[Dictionary]) -> bool:\n"
        "\tif _busy or restoring or components.is_empty(): return false\n"
        "\tvar limit:=_section_limit()\n"
        "\tif providers.size()+_states.size()+components.size()>limit:return false",
        "if not _retained.is_empty() and _section_count(staged, _retained)>limit:return false",
    ),
}

# Match the declaration along with the first line. This distinguishes the
# older counted trial from the shared implementation behind the legacy API.
_SIGNATURE = "func register_components(components: Array[Dictionary]) -> bool:\n\t"
PROVIDERS = {key: (_SIGNATURE + body, end) for key,(body,end) in PROVIDERS.items()}
RECEIVER = {
    "existing": ("return _terrain == null and store.register_components(components)",),
    "world": ("return _terrain == null and store.register_world_components(components)",),
}

# Only the headless renderer needs to serialize the resource allocations.
_THREADS = """		retained.append(resource);independent_completed+=1
	while independent_cursor<independent_queue.size() and independent_pending.size()<mini(independent_limit,PREFETCH_LIMIT-occupied):"""
_SINGLE = """		retained.append(resource);independent_completed+=1
	# Headless worlds have no render thread to serialize texture IDs.
	# Keep one file in flight. Once it drains, consume small imported icons
	# in the same time slice used for ordered delivery. Larger textures
	# stay on the loader, which owns and drains their handles normally.
	if _headless and independent_cursor<independent_queue.size():
		if not independent_pending.is_empty() or occupied>=PREFETCH_LIMIT:return true
		var deadline:=Time.get_ticks_usec()+8000
		while independent_cursor<independent_queue.size():
			var path:=independent_queue[independent_cursor];independent_cursor+=1
			if ResourceLoader.has_cached(path):continue
			if not independent_started or not path.ends_with(".svg"):
				if ResourceLoader.load_threaded_request(path)!=OK:independent_ok=false;return false
				independent_started+=1
				independent_pending[path]=Time.get_ticks_usec()
				peak_pending=maxi(peak_pending,1+occupied)
				return true
			var icon:=load(path)
			if icon==null:independent_ok=false;return false
			independent_started+=1;independent_completed+=1
			retained.append(icon)
			if Time.get_ticks_usec()>=deadline:break
		return true
	while independent_cursor < independent_queue.size() and independent_pending.size()<mini(independent_limit,PREFETCH_LIMIT-occupied):"""
_ORDERED = """		# The headless texture store cannot allocate RIDs concurrently.
		# Deliver these small inputs in order on the main thread. A barrier
		# also drains any preceding mesh before its material can race us.
		if _headless and target.get_extension().to_lower() in ["svg","png","webp","jpg","jpeg","ctex","trtex"]:
			break
		if not pending.is_empty() and _exclusive_model(target):
			break
		if not pending.has(target):"""
_SERIAL = """		if _exclusive_model(target):
			if not pending.is_empty():
				break
		elif _headless and target.get_extension().to_lower() in ["svg","png","webp","jpg","jpeg","ctex","trtex"]:
			# The headless texture store cannot allocate RIDs concurrently.
			# Stop here, let earlier models drain, then load on delivery.
			break
		if not pending.has(target):"""
_POLL = """		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		if status!=ResourceLoader.THREAD_LOAD_LOADED:independent_ok=false;return false"""
_JOIN = """		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			# Only headless readers join here. Their next job can allocate
			# textures too, even when it is preparing a model surface.
			if not _headless:continue
		elif status!=ResourceLoader.THREAD_LOAD_LOADED:independent_ok=false;return false"""
_RENDER = """	if cancelled or render_cursor>=render_sources.size():return"""
_BARRIER = """	if cancelled or render_cursor>=render_sources.size() or (_headless and not independent_pending.is_empty()):return"""
_OWNER = """		retained.append(resource);independent_completed+=1
	# On the dummy renderer, keep one cancellable initial request. After
	# the join use the same timed slices as ordered loading. A pending
	# model must finish before the texture queue can advance again.
	if _headless and independent_cursor<independent_queue.size():
		if occupied>0:return true
		var deadline:=Time.get_ticks_usec()+8000
		while independent_cursor<independent_queue.size():
			var path:=independent_queue[independent_cursor];independent_cursor+=1
			if ResourceLoader.has_cached(path):continue
			if independent_started==0:
				if ResourceLoader.load_threaded_request(path)!=OK:independent_ok=false;return false
				independent_started+=1
				independent_pending[path]=Time.get_ticks_usec()
				peak_pending=maxi(peak_pending,1)
				return true
			var asset:=load(path)
			if asset==null:independent_ok=false;return false
			independent_started+=1;independent_completed+=1
			retained.append(asset)
			if Time.get_ticks_usec()>=deadline:break
		return true
	while independent_cursor < independent_queue.size() and independent_pending.size()<mini(independent_limit,PREFETCH_LIMIT-occupied):"""
STARTUP = {
    "existing": (_THREADS, _POLL, _RENDER, """		if _exclusive_model(target) and not pending.is_empty():
			break
		if not pending.has(target):"""),
    "ordered": (_THREADS, _POLL, _RENDER, _ORDERED),
    "guarded": (_SINGLE, _POLL, _RENDER, _ORDERED),
    "serialized": (_SINGLE, _POLL, _RENDER, _SERIAL),
    "owner": (_OWNER, _JOIN, _BARRIER, _SERIAL),
}

COAL = {"existing": ("Vector3(4,0,59)",), "revised": ("Vector3(5,0,57.5)",)}


def bind(data, profiles, name):
    text = data.decode().replace("\r\n","\n")
    for columns, selected in zip(zip(*profiles.values(), strict=True), profiles[name], strict=True):
        choices = [item for item in set(columns) if item in text]
        # An early match must not be a prefix of a different alternative.
        if len(choices) != 1 or text.count(choices[0]) != 1:
            raise ValueError(f"Unrecognized or ambiguous {name} comparison input")
        text = text.replace(choices[0], selected)
    return text.encode()


# A narrow source-only control for the original Place recipe/attack mismatch.
# Compiled rows must keep the original three fields in both cases.
OBJECTS = {
    "original": (
        'func define(key:String,profiles:Dictionary,world:Node3D,hinges:Dictionary={}) -> bool:\n'
        '\tfor kind:String in profiles:\n\t\tvar id:=key+"/"+kind+"/v1"',
        '\t\tvar material:String=row[1]\n\t\tvar id:=key+"/"+kind+"/v1"\n'
        '\t\tvar definition:={"name":row[0],"durability":{"health":row[2],"material":material},',
    ),
    "compiled": (
        'func define(_key:String,profiles:Dictionary,world:Node3D,hinges:Dictionary={}) -> bool:\n'
        '\tfor kind:String in profiles:\n\t\tvar id:String=profiles[kind][4]',
        '\t\tvar material:String=row[1]\n\t\tvar id:String=row[4]\n'
        '\t\tvar definition:={"name":row[0],"durability":{"health":row[2],"material":row[3]},',
    ),
}
