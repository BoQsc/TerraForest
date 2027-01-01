# SPDX-License-Identifier: 0BSD
extends "res://addons/player_runtime/trader_panel.gd"
## Compact presentation. The parent owns permission checks, trade revisions,
## party/solo quest actions, ride booking, inventory moves and HUD restoration.
const Listing = preload("res://addons/player_runtime/trade_list.gd")
const Art = preload("res://addons/player_runtime/trader_counter_art.gd")
const Consumables = preload("res://addons/player_runtime/consumables.gd")
const PINE := Color("#0c211bf0")
const LEAF := Color("#203931")
const CREAM := Color("#fff4d9")
const HONEY := Color("#ffcd70")
const SAGE := Color("#c0c6b7")
const DARK := Color("#19291e")
const EDGE := Color("#465648")
const WIDTH := 640
const SPACE_BELOW := 128

var art: Art
var heading: FontVariation
var description: Label
var price_labels := {}
var footer_action: Label
var footer_move: Label
var footer_exit: Button
var find_button: Button
var purse: HBoxContainer
var divider: ColorRect
var intro: VBoxContainer
var travel: VBoxContainer
var buy_tab: Button
var sell_tab: Button
var title: Label
var detail: Label
var count_label: Label
var stock_label: Label
var buying := true
var stack_amount := 1
var on_left := false
var peeking := false
var former_focus: Control
signal looking(active: bool)
signal look_motion(event: InputEventMouseMotion)

# Keep the existing drag source, drop validation and row input. One canvas item
# paints each row, so switching selection does not rebuild a tree of labels.
class CounterRow extends "res://addons/player_runtime/trade_row.gd":
	var image: Texture2D
	func setup(owner_list: Node, row_index: int, text: String, icon: Texture2D,
			detail: String, price: String, stock: String) -> void:
		list = owner_list
		index = row_index
		item_text = text
		detail_text = detail
		price_text = price.get_slice(" ", 0)
		stock_text = stock.get_slice(" ", stock.count(" "))
		image = icon
		custom_minimum_size.y = 74
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func set_selected(value: bool) -> void:
		if selected != value:
			selected = value
			queue_redraw()

	func set_tint(color: Color) -> void:
		tint = color
		queue_redraw()

	func _draw() -> void:
		var skin: Art = list.trade.art
		var hover := get_viewport().gui_get_hovered_control() == self
		var ink := DARK if selected else (SAGE if stock_text=="0" else CREAM)
		var price_ink := DARK if selected else HONEY
		var brush := skin.amber if selected else skin.green
		var wash := Color.WHITE if selected else (Color(1.55,1.42,1.34) if hover else Color(1,1,1,.76))
		draw_texture_rect(brush, Rect2(8,-1,size.x-28,76), false, wash)
		var icon := skin.illustration(list.get_item_metadata(index), image)
		if icon:
			draw_texture_rect(icon, Rect2(29,7,60,60), false)
		var end := size.x - 50
		var amount := skin.medium.get_string_size(price_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		draw_string(skin.medium, Vector2(102,45), item_text, HORIZONTAL_ALIGNMENT_LEFT, end-288, 24, ink)
		draw_string(skin.body, Vector2(end-188,44), stock_text, HORIZONTAL_ALIGNMENT_CENTER, 72, 22, DARK if selected else SAGE)
		draw_texture_rect(skin.coin, Rect2(end-amount-29,26,21,21), false, price_ink)
		draw_string(skin.medium, Vector2(end-amount,45), price_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, DARK if selected else CREAM)

func _ready() -> void:
	layer = 30
	art = Art.new()
	heading = art.heading
	backdrop = ColorRect.new()
	backdrop.color = Color.TRANSPARENT
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	panel = PanelContainer.new()
	var frame := _style(PINE, Color("#c6b27550"), 3, 1, 22)
	_pad(frame, 24)
	frame.content_margin_top = 21
	frame.border_width_top = 3
	frame.border_color = Color("#d3b575")
	frame.border_width_left = 0
	frame.border_width_right = 0
	frame.border_width_bottom = 0
	panel.add_theme_stylebox_override("panel", frame)
	panel.hide()
	add_child(panel)
	var pattern := _picture(art.contours, Vector2.ZERO)
	pattern.stretch_mode = TextureRect.STRETCH_SCALE
	pattern.modulate.a = .12
	panel.add_child(pattern)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	panel.add_child(column)
	_header(column)
	divider = _line(Color("#c6c6a93d"), 2)
	column.add_child(divider)
	_services(column)
	_market(column)
	_jobs(column)
	_rides(column)
	_footer(column)
	_hints()
	get_viewport().size_changed.connect(_layout)
	panel.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)
	get_window().focus_exited.connect(_end_look)
	closed.connect(_end_look)

func _picture(texture: Texture2D, extent: Vector2, tint := Color.WHITE) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.texture = texture
	image.modulate = tint
	image.custom_minimum_size = extent
	return image

func _text(value: String, size: int, color: Color, face: Font, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := _label(value, size, color, align)
	label.add_theme_font_override("font", face)
	return label

func _gap(parent: Control, width := 0, height := 0) -> void:
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.custom_minimum_size = Vector2(width, height)
	if width == 0 and height == 0:
		space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(space)

func _action(text: String, callback: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font", heading)
	button.add_theme_font_size_override("font_size", 19)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var active: bool = state in ["pressed", "hover_pressed"] or (primary and state != "disabled")
		var bg := HONEY if active else (EDGE if state == "hover" else LEAF)
		button.add_theme_stylebox_override(state, _style(bg, bg, 2, 0))
		button.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",
			DARK if active else (MUTED if state == "disabled" else CREAM))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, CREAM, 2, 2))
	button.pressed.connect(callback)
	return button

func _plain(text: String, callback: Callable, width: int, point_size: int) -> Button:
	var button := _action(text, callback)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size.x = width
	button.add_theme_font_size_override("font_size", point_size)
	for state: String in ["normal","hover","pressed","hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", SAGE)
	button.add_theme_color_override("font_hover_color", CREAM)
	button.add_theme_color_override("font_pressed_color", HONEY)
	button.add_theme_color_override("font_hover_pressed_color", HONEY)
	return button

func _header(parent: Control) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	parent.add_child(line)
	intro = VBoxContainer.new()
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(intro)
	var district := HBoxContainer.new()
	district.add_theme_constant_override("separation", 12)
	intro.add_child(district)
	var forest := Control.new()
	forest.custom_minimum_size = Vector2(62,40)
	forest.draw.connect(func():
		for tree: Rect2 in [Rect2(0,16,16,23), Rect2(10,7,21,33), Rect2(22,0,26,40), Rect2(43,11,19,29)]:
			forest.draw_texture_rect(art.pine, tree, false, HONEY))
	district.add_child(forest)
	district.add_child(_text("CIVIC DISTRICT",18,HONEY,art.caps))
	var rule := _line(Color("#887646"), 1)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	district.add_child(rule)
	modes = HBoxContainer.new()
	modes.custom_minimum_size.y = 74
	modes.add_theme_constant_override("separation", 21)
	modes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(modes)
	var back := _plain("", show_choices, 56, 26)
	back.tooltip_text = "Back to the counter"
	back.draw.connect(func():
		var p := back.size * .5
		back.draw_line(p-Vector2(10,0),p+Vector2(11,0),HONEY,2.4,true)
		back.draw_polyline([p-Vector2(2,9),p-Vector2(11,0),p+Vector2(-2,9)],HONEY,2.4,true))
	modes.add_child(back)
	_gap(modes, 2)
	for mode: String in ["Trade", "Quests", "Rides"]:
		var tab := _plain(mode.to_upper(), select_mode.bind(mode), 112 if mode=="Quests" else 96, 30)
		tab.toggle_mode = true
		tab.draw.connect(func():
			if tab.button_pressed:
				tab.draw_texture_rect(art.amber, Rect2(0,tab.size.y-2,tab.size.x,5), false))
		mode_buttons[mode] = tab
		modes.add_child(tab)
	line.add_child(_picture(art.sprites[3], Vector2(43,38)))
	balance = _text("", 26, CREAM, art.medium, HORIZONTAL_ALIGNMENT_RIGHT)
	line.add_child(balance)
	_gap(line, 6)

func _service(cell: int, text: String, subtitle: String, mode: String) -> Button:
	var button := _action("", select_mode.bind(mode))
	button.custom_minimum_size.y = 114
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.tooltip_text = text.capitalize()
	choice_panel.add_child(button)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	row.add_theme_constant_override("separation", 20)
	button.add_child(row)
	var picture := TextureRect.new()
	picture.texture = art.sprites[cell]
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size.x = 100
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	var nameplate := _label(text, 32, CREAM)
	nameplate.add_theme_font_override("font", heading)
	words.add_child(nameplate)
	var subtitle_label := _text(subtitle, 20, SAGE, art.body)
	words.add_child(subtitle_label)
	var arrow := _label("›  ", 33, HONEY)
	row.add_child(arrow)
	var update := func():
		var active := button.has_focus() or button.is_hovered()
		button.add_theme_stylebox_override("normal", art.paint(art.amber if active else art.green))
		nameplate.add_theme_color_override("font_color", DARK if active else CREAM)
		subtitle_label.add_theme_color_override("font_color", DARK if active else SAGE)
		arrow.add_theme_color_override("font_color", DARK if active else HONEY)
	button.add_theme_stylebox_override("hover", art.paint(art.amber))
	button.add_theme_stylebox_override("pressed", art.paint(art.amber))
	button.add_theme_stylebox_override("disabled", art.paint(art.green, Color(1,1,1,.6)))
	update.call()
	button.focus_entered.connect(update)
	button.focus_exited.connect(update)
	button.mouse_entered.connect(button.grab_focus)
	button.mouse_exited.connect(update)
	return button

func _services(parent: Control) -> void:
	choice_panel = VBoxContainer.new()
	choice_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	choice_panel.add_theme_constant_override("separation", 11)
	choice_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(choice_panel)
	var signboard := _label("TRADING POST", 77, CREAM)
	signboard.add_theme_font_override("font", heading)
	choice_panel.add_child(signboard)
	var greeting := _label("“Road’s rough past here. What do you need?”", 24, CREAM)
	var italic := FontVariation.new()
	italic.base_font = art.body
	italic.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-.19, 1), Vector2.ZERO)
	greeting.add_theme_font_override("font", italic)
	greeting.custom_minimum_size.y = 49
	choice_panel.add_child(greeting)
	choice_trade = _service(0, "TRADE", "Buy and sell supplies", "Trade")
	choice_quest = _service(1, "QUESTS", "Jobs and expeditions", "Quests")
	_service(2, "GET A RIDE", "Travel to a nearby town", "Rides")

func _market(parent: Control) -> void:
	trade_panel = VBoxContainer.new()
	trade_panel.add_theme_constant_override("separation", 0)
	trade_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(trade_panel)
	_gap(trade_panel, 0, 21)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 0)
	trade_panel.add_child(tools)
	_gap(tools, 11)
	for merchant in [true, false]:
		var tab := _action("BUY" if merchant else "SELL", _set_side.bind(merchant))
		tab.toggle_mode = true
		tab.custom_minimum_size = Vector2(109,50)
		tab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tab.add_theme_font_override("font", art.caps)
		tab.add_theme_font_size_override("font_size", 20)
		for state in ["normal","pressed","hover","hover_pressed"]:
			var active: bool = state in ["pressed","hover_pressed"]
			tab.add_theme_stylebox_override(state, _style(HONEY if active else (EDGE if state=="hover" else DARK), Color("#5d674a"),0))
		var side := "player" if merchant else "merchant"
		tab.set_drag_forwarding(Callable(), _can_drop.bind(side), _drop.bind(side))
		tab.tooltip_text = "Drop stock here to buy" if merchant else "Drop goods here to sell"
		tools.add_child(tab)
		if merchant: buy_tab = tab
		else: sell_tab = tab
	_gap(tools, 12)
	find_button = _plain("", _toggle_search, 42, 18)
	find_button.tooltip_text = "Search supplies  /"
	find_button.draw.connect(func():
		var ink := HONEY if find_button.is_hovered() or search.visible else SAGE
		find_button.draw_arc(Vector2(19,22),7,0,TAU,24,ink,2,true)
		find_button.draw_line(Vector2(24,27),Vector2(30,33),ink,2,true))
	tools.add_child(find_button)
	search = LineEdit.new()
	TextInputFocus.configure(search)
	search.placeholder_text = "Search supplies"
	search.clear_button_enabled = true
	search.text_changed.connect(func(_value: String): refresh())
	search.text_submitted.connect(func(_value: String): _set_side(buying))
	_style_line_edit(search)
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.add_theme_font_size_override("font_size", 19)
	search.add_theme_font_override("font", art.body)
	search.hide()
	tools.add_child(search)
	purse = HBoxContainer.new()
	purse.add_theme_constant_override("separation", 10)
	purse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	purse.alignment = BoxContainer.ALIGNMENT_END
	purse.add_child(_text("Trader", 20, SAGE, art.medium))
	purse.add_child(_picture(art.coin,Vector2(21,21),HONEY))
	trader_purse = _text("", 23, CREAM, art.medium, HORIZONTAL_ALIGNMENT_RIGHT)
	purse.add_child(trader_purse)
	tools.add_child(purse)
	_gap(tools, 10)
	_gap(trade_panel, 0, 15)
	var labels := HBoxContainer.new()
	labels.custom_minimum_size.y = 34
	labels.add_theme_constant_override("separation", 0)
	trade_panel.add_child(labels)
	_gap(labels, 24)
	count_label = _text("", 17, SAGE, art.caps)
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_child(count_label)
	stock_label = _text("", 17, SAGE, art.caps, HORIZONTAL_ALIGNMENT_CENTER)
	stock_label.custom_minimum_size.x = 100
	labels.add_child(stock_label)
	_gap(labels, 54)
	labels.add_child(_text("EACH", 17, SAGE, art.caps))
	_gap(labels, 49)
	for side: String in ["merchant", "player"]:
		var listing := Listing.new()
		listing.row_script = CounterRow
		listing.trade = self
		listing.side = side
		listing.size_flags_vertical = Control.SIZE_EXPAND_FILL
		listing.custom_minimum_size.y = 148
		listing.item_selected.connect(func(_index: int): _selection_changed())
		trade_panel.add_child(listing)
		listing.content.add_theme_constant_override("separation", 0)
		listing.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var bar := listing.get_v_scroll_bar()
		bar.custom_minimum_size.x = 20
		for state in ["grabber","grabber_highlight","grabber_pressed","scroll","scroll_focus"]:
			var track: bool = state in ["scroll","scroll_focus"]
			var style := _style(Color("#535d48") if track else Color("#d2bd86"), Color.TRANSPARENT, 0, 0)
			style.expand_margin_left = -8
			style.expand_margin_right = -8
			style.content_margin_top = 9 if not track else 0
			style.content_margin_bottom = style.content_margin_top
			bar.add_theme_stylebox_override(state,style)
		if side == "merchant": rows = listing
		else: selling = listing
	_gap(trade_panel, 0, 16)
	_receipt(trade_panel)

func _toggle_search() -> void:
	search.visible = not search.visible
	purse.visible = not search.visible
	if search.visible:
		search.grab_focus()
		search.select_all()
	else:
		if not search.text.is_empty():
			search.clear()
			refresh()
		_set_side(buying)

func _receipt(parent: Control) -> void:
	var paper := PanelContainer.new()
	var surface := art.paint(art.paper)
	surface.content_margin_left = 29
	surface.content_margin_right = 29
	surface.content_margin_top = 27
	surface.content_margin_bottom = 27
	paper.custom_minimum_size.y = 286
	paper.add_theme_stylebox_override("panel", surface)
	parent.add_child(paper)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 3)
	paper.add_child(body)
	var top := HBoxContainer.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 14)
	body.add_child(top)
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 6)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(copy)
	detail = _text("", 16, Color("#80532c"), art.caps)
	detail.clip_text = true
	copy.add_child(detail)
	title = _text("", 35, DARK, heading)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	copy.add_child(title)
	description = _text("", 20, DARK, art.body)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.max_lines_visible = 2
	description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	description.mouse_filter = Control.MOUSE_FILTER_PASS
	copy.add_child(description)
	var number := VBoxContainer.new()
	number.add_theme_constant_override("separation", 10)
	top.add_child(number)
	_gap(number, 0, 0)
	number.add_child(_text("QUANTITY", 16, DARK, art.caps, HORIZONTAL_ALIGNMENT_CENTER))
	var field := PanelContainer.new()
	field.add_theme_stylebox_override("panel", _style(Color("#efe2c066"), Color("#8a795b"), 0))
	number.add_child(field)
	var stepper := HBoxContainer.new()
	stepper.add_theme_constant_override("separation", 0)
	field.add_child(stepper)
	quantity = SpinBox.new()
	quantity.min_value = 1
	quantity.max_value = 999
	quantity.custom_minimum_size = Vector2(64, 51)
	quantity.alignment = HORIZONTAL_ALIGNMENT_CENTER
	quantity.value_changed.connect(func(_value: float): _selection_changed())
	quantity.add_theme_constant_override("buttons_width", 0)
	for icon in ["up","down","up_hover","down_hover","up_pressed","down_pressed","up_disabled","down_disabled","updown"]:
		quantity.add_theme_icon_override(icon, PlaceholderTexture2D.new())
	var editor := quantity.get_line_edit()
	editor.add_theme_font_override("font", art.medium)
	editor.add_theme_font_size_override("font_size", 24)
	editor.add_theme_color_override("font_color", DARK)
	editor.add_theme_color_override("font_uneditable_color", DARK)
	editor.add_theme_color_override("caret_color", DARK)
	for state in ["normal","read_only","focus"]:
		editor.add_theme_stylebox_override(state, _style(Color("#fff3d455") if state=="focus" else Color.TRANSPARENT, Color.TRANSPARENT,0,0))
	for step in [-1,1]:
		var control := _plain("−" if step<0 else "+", _step_quantity.bind(step), 41, 29)
		control.add_theme_font_override("font", art.medium)
		control.add_theme_color_override("font_color", DARK)
		control.add_theme_color_override("font_hover_color", Color("#86521d"))
		control.add_theme_stylebox_override("hover", _style(Color("#a0723322"), Color.TRANSPARENT, 0, 0))
		stepper.add_child(control)
		if step < 0: stepper.add_child(quantity)
	buy_button = _order(body, true)
	sell_button = _order(body, false)
	selection_info = _text("", 19, Color("#455136"), art.medium, HORIZONTAL_ALIGNMENT_CENTER)
	selection_info.clip_text = true
	body.add_child(selection_info)

func _order(parent: Control, merchant: bool) -> Button:
	var button := _action("", _trade_selected.bind(merchant))
	button.custom_minimum_size.y = 70
	var side := "player" if merchant else "merchant"
	button.set_drag_forwarding(Callable(), _can_drop.bind(side), _drop.bind(side))
	for state in ["normal","hover","pressed","disabled"]:
		var tint := Color.WHITE
		if state=="hover": tint = Color(1.38,1.3,1.28)
		elif state=="pressed": tint = Color(.8,.8,.8)
		elif state=="disabled": tint = Color(.91,.91,.91,.69)
		button.add_theme_stylebox_override(state, art.paint(art.action, tint))
	parent.add_child(button)
	var contents := HBoxContainer.new()
	contents.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contents.alignment = BoxContainer.ALIGNMENT_CENTER
	contents.add_theme_constant_override("separation", 10)
	button.add_child(contents)
	contents.add_child(_text("BUY FOR" if merchant else "SELL FOR", 28, CREAM, heading))
	contents.add_child(_picture(art.coin,Vector2(26,26),HONEY))
	var price := _text("",27,HONEY,art.medium)
	price_labels[merchant] = price
	contents.add_child(price)
	return button

func _step_quantity(direction: int) -> void:
	if not quantity.editable: return
	quantity.apply()
	quantity.value += direction

func _can_drop(_at: Vector2, data: Variant, side: String) -> bool:
	if side == "player" and accepts_belt_drop(side, data): return false
	return accepts_drop(side, data)

func _drop(_at: Vector2, data: Variant, side: String) -> void:
	drop_data(side, data)

func _jobs(parent: Control) -> void:
	quest_panel = VBoxContainer.new()
	quest_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	quest_panel.add_theme_constant_override("separation", 12)
	parent.add_child(quest_panel)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	quest_panel.add_child(scroll)
	quest_text = _label("No jobs available here.", 18, CREAM)
	quest_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(quest_text)
	quest_offers = ItemList.new()
	quest_offers.custom_minimum_size.y = 217
	_style_list(quest_offers)
	quest_panel.add_child(quest_offers)
	full_reset = CheckBox.new()
	full_reset.text = "Full reset at ? · Replace terrain, buildings and stored items"
	full_reset.add_theme_font_size_override("font_size", 15)
	full_reset.toggled.connect(func(_value: bool):
		quest_error = ""
		refresh_quests())
	quest_panel.add_child(full_reset)
	quest_button = _action("Accept quest", quest_action, true)
	free_ride = _action("Free ride", _book_expedition)
	quest_abandon = _action("Abandon quest", abandon_quest)
	for control in [quest_button, free_ride, quest_abandon]:
		quest_panel.add_child(control)
	for control in [quest_offers, full_reset, quest_button, free_ride, quest_abandon]:
		control.hide()

func _rides(parent: Control) -> void:
	travel = VBoxContainer.new()
	travel.alignment = BoxContainer.ALIGNMENT_CENTER
	travel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	travel.add_theme_constant_override("separation", 16)
	parent.add_child(travel)
	var vehicle := TextureRect.new()
	vehicle.texture = art.sprites[2]
	vehicle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vehicle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vehicle.custom_minimum_size.y = 125
	travel.add_child(vehicle)
	var signboard := _label("GET A RIDE", 39, CREAM)
	signboard.add_theme_font_override("font", heading)
	travel.add_child(signboard)
	var routes := VBoxContainer.new()
	routes.add_theme_constant_override("separation", 16)
	travel.add_child(routes)
	towns = OptionButton.new()
	_style_option(towns)
	towns.fit_to_longest_item = false
	towns.item_selected.connect(func(_index: int): _travel_quote())
	routes.add_child(towns)
	travel_info = _label("", 19, SAGE)
	travel_info.custom_minimum_size.x = WIDTH - 60
	travel_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	travel.add_child(travel_info)
	reserve = _action("Reserve ride", _reserve, true)
	cancel = _action("Cancel reservation", _cancel)
	travel.add_child(reserve)
	travel.add_child(cancel)

func _key(parent: Control, glyph: String, point_size := 16) -> void:
	var cap := _text(glyph, point_size, CREAM, art.medium, HORIZONTAL_ALIGNMENT_CENTER)
	var border := _style(Color("#fff4d90a"), Color("#fff4d99e"), 3)
	border.content_margin_left = 7
	border.content_margin_right = 7
	cap.add_theme_stylebox_override("normal", border)
	cap.custom_minimum_size = Vector2(30, 30)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(cap)

func _footer(parent: Control) -> void:
	_gap(parent, 0, 13)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 8)
	parent.add_child(keys)
	_gap(keys, 2)
	_key(keys, "↑", 19)
	_key(keys, "↓", 19)
	footer_move = _text("", 19, SAGE, art.medium)
	keys.add_child(footer_move)
	_gap(keys)
	_key(keys, "ENTER")
	footer_action = _text("", 19, SAGE, art.medium)
	keys.add_child(footer_action)
	_gap(keys)
	_key(keys, "ESC")
	footer_exit = _plain("Leave", _back, 56, 19)
	footer_exit.custom_minimum_size.y = 34
	footer_exit.add_theme_font_override("font", art.medium)
	keys.add_child(footer_exit)
	_gap(keys, 4)

func _back() -> void:
	if choice_panel.visible: close()
	else: show_choices()

func _hints() -> void:
	brand_root = Control.new()
	brand_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_root.hide()
	add_child(brand_root)
	var strip := PanelContainer.new()
	var bg := _style(Color("#071711c9"), Color("#e3c48499"), 0, 0)
	bg.border_width_left = 2
	bg.content_margin_left = 23
	bg.content_margin_right = 23
	strip.add_theme_stylebox_override("panel", bg)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.custom_minimum_size = Vector2(0,64)
	brand_root.add_child(strip)
	var hints := HBoxContainer.new()
	hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hints.add_theme_constant_override("separation", 10)
	strip.add_child(hints)
	var eye := Control.new()
	eye.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eye.custom_minimum_size.x = 31
	eye.draw.connect(func():
		var p := eye.size*.5
		eye.draw_polyline([p-Vector2(14,0),p-Vector2(7,8),p-Vector2(0,10),p+Vector2(7,-8),p+Vector2(14,0),p+Vector2(7,8),p+Vector2(0,10),p+Vector2(-7,8),p-Vector2(14,0)], HONEY, 2, true)
		eye.draw_circle(p,4,HONEY))
	hints.add_child(eye)
	hints.add_child(_text("Hold", 21, CREAM, art.medium))
	_key(hints,"SPACE")
	hints.add_child(_text("Look around", 21, CREAM, art.medium))
	_gap(hints, 12)
	_key(hints,"F")
	hints.add_child(_text("Switch side", 21, CREAM, art.medium))
	notice = _text("", 19, HONEY, art.medium)
	notice.add_theme_constant_override("outline_size",5)
	notice.add_theme_color_override("font_outline_color", Color("#081a16"))
	notice.position = Vector2(0,-39)
	brand_root.add_child(notice)

func _layout() -> void:
	if not opened or not is_inside_tree(): return
	var area := get_viewport().get_visible_rect().size
	var height := 734 if choice_panel.visible else (682 if travel.visible else 966)
	var width := 608 if choice_panel.visible else WIDTH
	# Keep the real belt accessible to drag sources in the HUD.
	var bottom := area.y - SPACE_BELOW if is_instance_valid(hud) else area.y
	var minimum := panel.get_combined_minimum_size()
	var factor := minf(1, minf((bottom-30)/maxf(height, minimum.y), (area.x-40)/maxf(width, minimum.x)))
	var edge := roundf(52.0 * factor)
	panel.scale = Vector2.ONE * factor
	panel.size = Vector2(width, height)
	panel.position = Vector2(edge if on_left else area.x-edge-panel.size.x*factor, (bottom-panel.size.y*factor)*.5).round()
	var tips := brand_root.get_child(0) as Control
	var hints_scale := minf(factor,(area.x-panel.size.x*factor-3*edge)/maxf(1,tips.get_combined_minimum_size().x))
	brand_root.scale = Vector2.ONE * maxf(.5,hints_scale)
	brand_root.position = Vector2(area.x-edge-tips.get_combined_minimum_size().x*brand_root.scale.x if on_left else edge,
			bottom-(110 if is_instance_valid(hud) else 115)*factor).round()

func show_choices() -> void:
	super.show_choices()
	intro.show()
	travel.hide()
	notice.hide()
	choice_trade.grab_focus()
	divider.hide()
	footer_move.text = "Navigate"
	footer_action.text = "Select"
	footer_exit.text = "Leave"
	_layout()

func select_mode(mode: String) -> void:
	if mode not in mode_buttons: return
	_end_look()
	intro.hide()
	choice_panel.hide()
	modes.show()
	trade_panel.visible = mode == "Trade"
	quest_panel.visible = mode == "Quests"
	travel.visible = mode == "Rides"
	for key in mode_buttons:
		mode_buttons[key].set_pressed_no_signal(key == mode)
	notice.text = ""
	notice.visible = not quest_panel.visible
	divider.show()
	footer_move.text = "Navigate"
	footer_action.text = "Select"
	footer_exit.text = "Back"
	if trade_panel.visible:
		_set_side(buying)
		footer_move.text = "Item"
	elif quest_panel.visible:
		refresh_quests()
		if quest_offers.visible: quest_offers.grab_focus()
		elif quest_button.visible: quest_button.grab_focus()
	else:
		_refresh_travel()
		if towns.item_count: towns.grab_focus()
	_layout()

func _refresh_travel() -> void:
	super._refresh_travel()
	towns.get_parent().visible = towns.item_count > 0
	travel_info.show()
	reserve.visible = towns.item_count > 0

func _set_side(merchant: bool) -> void:
	buying = merchant
	footer_action.text = "Buy" if buying else "Sell"
	rows.visible = merchant
	selling.visible = not merchant
	buy_button.visible = merchant
	sell_button.visible = not merchant
	buy_tab.set_pressed_no_signal(merchant)
	sell_tab.set_pressed_no_signal(not merchant)
	var active = rows if merchant else selling
	active.grab_focus()
	active.call_deferred("ensure_current_is_visible")
	_selection_changed()

func refresh(preserve_scroll := false) -> void:
	super.refresh(preserve_scroll)
	if not preserve_scroll: notice.text = ""
	trader_purse.text = trader_purse.text.trim_suffix(" coins")
	balance.text = balance.text.trim_suffix(" coins")
	for listing in [rows, selling]:
		if listing.item_count > 0 and listing.selected < 0: listing.select(0)
		for index in listing.item_count:
			var entry: Dictionary = listing.entries[index]
			var target := "BUY" if listing == rows else "SELL"
			listing.set_item_tooltip(index, entry.text+"  ·  "+entry.price+" each\nDrag to "+target+".")
	_selection_changed()

func _selection_changed() -> void:
	if not opened: return
	var listing = rows if buying else selling
	var button := buy_button if buying else sell_button
	count_label.text = ("GOODS" if buying else "YOUR PACK") + " · " + str(listing.item_count)
	stock_label.text = "STOCK" if buying else "OWNED"
	var item: int = listing.get_item_metadata(listing.selected)
	quantity.editable = item != 0
	button.disabled = true
	if item == 0:
		title.text = "NO MATCHES" if not search.text.is_empty() else "NO GOODS"
		detail.text = ""
		title.tooltip_text = ""
		description.text = ""
		description.tooltip_text = ""
		price_labels[buying].text = "—"
		selection_info.text = "Try another search." if not search.text.is_empty() else "There’s nothing in your pack to sell."
		return
	# A single tool or bucket can be the default selection when switching
	# inventories. Keep the requested stack size for the next stackable item.
	var single := Trade.metadata_item(item)
	quantity.editable = not single
	if single != (quantity.max_value == 1):
		if single: stack_amount = int(quantity.value)
		quantity.set_block_signals(true)
		quantity.max_value = 1 if single else 999
		quantity.value = 1 if single else stack_amount
		quantity.set_block_signals(false)
		# SpinBox.apply() reads its editor before the next redraw on a fast swap.
		quantity.get_line_edit().text = str(int(quantity.value))
	var amount := int(quantity.value)
	var owned := Trade.count(inventory, item)
	var price := Trade.price(item, buying) * amount
	var wallet := Trade.count(inventory, Trade.CURRENCY)
	var stock := Trade.count(trader.stock, item) if buying else owned
	title.text = Trade.name_of(item).to_upper()
	title.tooltip_text = title.text
	var kind := _item_detail(item)
	detail.text = "%s   /   %d IN PACK" % [kind.get_slice(" · ",0).to_upper(), owned]
	description.text = _description(item, kind)
	description.tooltip_text = description.text
	price_labels[buying].text = _coin_text(price)
	if stock < amount:
		selection_info.text = "Out of stock" if stock == 0 else "Only %d available" % stock
	elif buying and wallet < price:
		selection_info.text = "You need %d more coins." % (price-wallet)
	elif not buying and Trade.count(trader.stock, Trade.CURRENCY) < price:
		selection_info.text = "The trader can’t afford that quantity."
	else:
		button.disabled = false
		selection_info.text = "You’ll have %s coins." % _coin_text(wallet-price if buying else wallet+price)

func _description(item: int, kind: String) -> String:
	var info: Dictionary = Consumables.ITEMS.get(item, {})
	if not info.is_empty():
		if info.food > 0 and info.effect:
			var effect: Dictionary = Consumables.EFFECTS[info.effect]
			return "Restores %d%% food. Deal %d%% more damage for %d minutes." % [
					info.food, int(effect.damage/10.0), int(info.seconds/60.0)]
		return Consumables.description(item)
	if Trade.metadata_item(item):
		return "Traded one at a time."
	return "%s. %d coins each to buy, %d to sell." % [kind.get_slice(" · ",1).capitalize(),
			Trade.price(item,true), Trade.price(item,false)]

func _end_look() -> void:
	if not peeking: return
	peeking = false
	looking.emit(false)
	if opened:
		panel.show()
		brand_root.show()
		if is_instance_valid(former_focus) and former_focus.is_visible_in_tree():
			former_focus.grab_focus()
	former_focus = null

func _input(event: InputEvent) -> void:
	if not opened: return
	if peeking and event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		return
	if peeking and event is InputEventMouseMotion:
		look_motion.emit(event)
		get_viewport().set_input_as_handled()
		return
	if event is not InputEventKey: return
	var focus := get_viewport().gui_get_focus_owner()
	if towns.get_popup().visible: return
	if focus == search and event.pressed and event.physical_keycode == KEY_ESCAPE:
		_toggle_search()
		get_viewport().set_input_as_handled()
		return
	if focus is LineEdit:
		super._input(event)
		return
	var key: int = event.physical_keycode
	if key == KEY_SPACE and not event.echo:
		if event.pressed and not get_viewport().gui_is_dragging():
			former_focus = focus
			panel.hide()
			brand_root.hide()
			peeking = true
			looking.emit(true)
		else: _end_look()
	elif not event.pressed or peeking:
		super._input(event)
		return
	elif key == KEY_F and not event.echo:
		on_left = not on_left
		_layout()
	elif key == KEY_SLASH and trade_panel.visible and not event.echo:
		_toggle_search()
	elif key in [KEY_LEFT, KEY_ESCAPE] and not choice_panel.visible and not event.echo:
		show_choices()
	elif trade_panel.visible and focus in [rows, selling] and key in [KEY_UP, KEY_DOWN]:
		var listing = rows if buying else selling
		if listing.item_count:
			listing.activate(clampi(listing.selected + (1 if key == KEY_DOWN else -1), 0, listing.item_count-1))
			listing.ensure_current_is_visible()
	elif trade_panel.visible and focus in [rows, selling] and key in [KEY_ENTER, KEY_KP_ENTER] and not event.echo:
		if not (buy_button if buying else sell_button).disabled: _trade_selected(buying)
	else:
		super._input(event)
		return
	get_viewport().set_input_as_handled()
