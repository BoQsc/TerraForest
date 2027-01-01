# SPDX-License-Identifier: 0BSD
extends RefCounted
## The two published pages belong to the counter only. Inventory/drag icons
## and the rendered world keep their ordinary bindings.
const Library = preload("res://addons/tf_content/asset_library.gd")
const GOODS := {217:4, 218:5, 219:6, 229:7, 230:8, 102:9, 226:10, 220:11,
		216:12, 2:13, 224:14, 214:15}
var sprites: Array[Texture2D] = []
var contours: Texture2D
var paper: Texture2D
var amber: Texture2D
var green: Texture2D
var action: Texture2D
var coin: Texture2D
var pine: Texture2D
var heading: FontVariation
var body: Font
var medium: Font
var caps: FontVariation

func _init() -> void:
	var items: Texture2D = load(Library.role("ui.trader.items", "illustrations"))
	for cell in 16:
		sprites.append(_cut(items, Rect2(112*(cell%4), 112*floori(cell/4.0), 112, 112)))
	var sheet: Texture2D = load(Library.role("ui.trader.print", "controls"))
	contours = load(Library.role("ui.trader.print", "contours"))
	paper = _cut(sheet, Rect2(0,0,600,288))
	amber = _cut(sheet, Rect2(0,292,592,116))
	green = _cut(sheet, Rect2(0,412,592,116))
	action = _cut(sheet, Rect2(0,532,556,76))
	coin = _cut(sheet, Rect2(560,532,40,40))
	pine = _cut(sheet, Rect2(562,578,36,56))
	var available := OS.get_system_fonts()
	body = _typeface(available, ["Bahnschrift", "Arial Narrow", "Segoe UI"], 400)
	medium = _typeface(available, ["Bahnschrift", "Arial Narrow", "Segoe UI"], 600)
	caps = FontVariation.new()
	caps.base_font = medium
	caps.spacing_glyph = 2
	heading = FontVariation.new()
	heading.base_font = _typeface(available, ["Impact", "Bahnschrift Condensed"], 400)
	if heading.base_font == ThemeDB.fallback_font:
		heading.variation_embolden = 1.8
		heading.variation_transform = Transform2D(Vector2(.72, 0), Vector2.DOWN, Vector2.ZERO)
	else:
		heading.spacing_glyph = 1
		heading.variation_embolden = .35

func _typeface(available: PackedStringArray, families: Array, weight: int) -> Font:
	for family: String in families:
		if family in available:
			var face := SystemFont.new()
			face.font_names = PackedStringArray([family])
			face.font_weight = weight
			return face
	return ThemeDB.fallback_font

func _cut(page: Texture2D, region: Rect2) -> AtlasTexture:
	var sprite := AtlasTexture.new()
	sprite.atlas = page
	sprite.region = region
	sprite.filter_clip = true
	return sprite

func illustration(item: int, fallback: Texture2D) -> Texture2D:
	return sprites[GOODS[item]] if GOODS.has(item) else fallback

func paint(art: Texture2D, tint := Color.WHITE) -> StyleBoxTexture:
	var surface := StyleBoxTexture.new()
	surface.texture = art
	surface.modulate_color = tint
	return surface
