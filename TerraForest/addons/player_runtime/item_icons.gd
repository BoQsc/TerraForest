# SPDX-License-Identifier: 0BSD
extends RefCounted
# Offline 128px tiles; one shared GPU texture and cached regions, no live viewports.
const KEYS=["1","2","3","4","101","102","103","104","201","202","203","204","205","206","207","208","209","210","301","302","303","Metal beam","Floor panel","Doorway","Wooden table","Wooden chair","Wooden shelf","Wooden ladder","Wooden storage chest (E open)","211","Wood framed window","Wooden door (E open / close)","Metal guardrail","Wooden fence","212","501","5","6","214","215","216","217","218","219","304","305","306"]
const FALLBACK_ICONS:={
	"224":"res://addons/player_runtime/art/salvage/224.svg",
	"225":"res://addons/player_runtime/art/salvage/225.svg",
	"226":"res://addons/player_runtime/art/salvage/226.svg",
	"227":"res://addons/player_runtime/art/salvage/227.svg",
	"9":"res://addons/player_runtime/art/px9.svg",
	"228":"res://addons/player_runtime/art/cartridge.svg",
	"8":"res://addons/player_runtime/art/ranger.svg",
	"223":"res://addons/player_runtime/art/ranger_cartridges.svg",
	"7":"res://addons/player_runtime/art/carbine.svg",
	"221":"res://addons/player_runtime/art/cartridge.svg",
	"222":"res://addons/player_runtime/art/explosive_barrel.svg",
	"220":"res://addons/player_runtime/art/coal.svg",
	"229":"res://addons/player_runtime/art/consumables/apple.svg",
	"213":"res://addons/player_runtime/art/lockpick.svg",
	"601":"res://addons/player_runtime/art/coins.svg",
}
static var atlas: ImageTexture
static var regions: Dictionary={}
static var bucket_icon:ImageTexture
static var bottle_icon:ImageTexture

# Original CC0-1.0 vector tile. Rasterize once on first use like the pail.
static func _bottle()->Texture2D:
	if bottle_icon==null:
		var image:=Image.new()
		var vector:="""<svg width="128" height="128" xmlns="http://www.w3.org/2000/svg">
<g transform="rotate(18 64 64)" stroke="#162b35" stroke-width="3" stroke-linejoin="round">
<path fill="#317f90" d="M53 28h22v7l9 9 2 7v61q0 7-7 7H49q-7 0-7-7V51l2-7 9-9Z"/>
<path fill="#d2dfd8" d="M58 19V8h12v11Z"/>
<path fill="#1c4153" d="M51 19h26v12H51Z"/>
<path fill="#f3c556" stroke="none" d="M52 22h24v4H52ZM43 63h42v22H43Z"/>
<path fill="#f5efdd" stroke="none" d="M43 66h42v16H43Z"/>
<path fill="#164359" stroke="none" d="M44 106h40v7l-4 4H48l-4-4Z"/>
<path d="M44 55h40M44 95h40" stroke="#154d61"/>
<path d="M57 39l-8 9v54" stroke="#bce6e2" fill="none" opacity=".6" stroke-width="4"/>
</g></svg>"""
		if image.load_svg_from_string(vector)!=OK:return null
		bottle_icon=ImageTexture.create_from_image(image)
	return bottle_icon

const Assets=preload("res://addons/tf_content/asset_library.gd")
static func texture(key: Variant) -> Texture2D:
	if str(key).is_valid_int():
		var icon:=Assets.role(Assets.key_for(int(key)),"icon")
		if not icon.is_empty():
			if not regions.has(icon):regions[icon]=load(icon)
			return regions[icon]
	var pack_icon: Texture2D=preload("res://addons/structures/pack_registry.gd").icon(key)
	if pack_icon!=null: return pack_icon
	var fallback:String=FALLBACK_ICONS.get(str(key),"")
	if not fallback.is_empty():
		if not regions.has(fallback):regions[fallback]=load(fallback)
		return regions[fallback]
	if str(key)=="230":return _bottle()
	if str(key) in preload("res://addons/structures/mine_rail_catalog.gd").PARTS.values():return preload("res://addons/player_runtime/art/mine_rail.svg")
	if str(key).is_valid_int() and int(key)>=401 and int(key)<=411:
		if bucket_icon==null:
			var image:=Image.new()
			if image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://addons/volumetric_water/bucket_icon.trtex"))!=OK:return null
			bucket_icon=ImageTexture.create_from_image(image)
		return bucket_icon
	var name:=str(key)
	var objects=preload("res://addons/player_runtime/carried_object_catalog.gd")
	if name.is_valid_int() and objects.ITEMS.has(int(name)):
		name="Wooden ladder" if int(name)==705 else objects.TITLES[int(name)]
	var index:=KEYS.find(name)
	if index<0:return null
	if regions.has(name):return regions[name]
	if atlas==null:
		var image:=Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://addons/player_runtime/art/item_icons.trtex"))!=OK:return null
		atlas=ImageTexture.create_from_image(image)
	var tile:=AtlasTexture.new();tile.atlas=atlas;tile.region=Rect2((index%8)*128,(index/8)*128,128,128);tile.filter_clip=true
	regions[name]=tile
	return tile
