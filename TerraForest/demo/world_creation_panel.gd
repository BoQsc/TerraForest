extends RefCounted
const TextInputFocus=preload("res://addons/player_runtime/text_input_focus.gd")
const INK:=Color("e6eee7")
const MUTED:=Color("9bafad")
const ACCENT:=Color("91d5b4")
const FRONTIER_EXPEDITION:=5
const INHABITED_ISLAND:=7
const STYLES:=[
 {"name":"Forest frontier","detail":"One civic settlement with a resident trader, town hall, church, school and warehouse, with woodland tracks.","values":[0,0,0,0,2,true]},
 {"name":"Connected countryside","detail":"A civic town with a resident trader and a market village with weathered homes and shops, linked through woodland, lakes and tracks.","values":[0,1,0,0,1,true]},
 {"name":"Market towns","detail":"A civic town with a resident trader, market shops and additional town districts, with alternative routes and trails.","values":[1,1,1,1,2,true]},
 {"name":"City region · experimental","detail":"Three connected districts around one center. Existing approved buildings; not a finished urban design.","values":[1,0,2,2,1,true]},
 {"name":"Regional belt · experimental","detail":"Nine terrain-fitted districts among woodland and clearings, linked by long roads and offroads. Some seeds may not fit.","values":[0,2,2,2,2,true]},
 {"name":"Frontier expedition","detail":"Six connected districts, a trader introduction and coal-mine expedition. Includes wilderness locations, sleepers, supplies, lakes and material veins.","values":[0,2,1,2,2,true]},
 {"name":"Metropolis & inhabited region","detail":"A 36-building city with Foundry Court, Saint Brigid Cathedral, Needle Street Tower and every medium building type. Three long lakes, six outlying communities, two large bridges and one small crossing are required; impossible sites fail the survey.","values":[1,3,3,2,1,true],"profile":1},
 {"name":"Inhabited island · living shores","detail":"A new island landscape with broad lowlands, asymmetric ridges, long lakes and an irregular coast. One city, two distant towns and four smaller communities share connected roads, bridges and trails. Meet the trader for a trip to Blackridge and explore its flooded lower workings.","values":[1,4,4,2,1,true],"profile":2}
]
static func apply_style(host:Control,index:int)->void:
 if index<0:return
 if index>=STYLES.size():
  if host.generation_profile in [1,2]:
   host.generation_profile=0;host.settlement_count.select(2);host.district_count.select(1)
   host.settlement_count.disabled=false;host.district_count.disabled=false;host.introduction.disabled=false;host.ocean.disabled=false;host.buildable_ground.disabled=false;host.invalidate_preview()
  return
 host.generation_profile=int(STYLES[index].get("profile",0))
 var values:Array=STYLES[index].values
 var controls:Array=[host.biome,host.settlement_count,host.district_count,host.road_network,host.offroads]
 for field in controls.size():controls[field].select(values[field])
 host.ocean.set_pressed_no_signal(values[5])
 host.introduction.set_pressed_no_signal(index in [FRONTIER_EXPEDITION,INHABITED_ISLAND])
 host.settlement_count.disabled=host.generation_profile in [1,2];host.district_count.disabled=host.generation_profile in [1,2]
 host.introduction.disabled=host.generation_profile==1
 host.ocean.disabled=host.generation_profile==2;host.buildable_ground.disabled=host.generation_profile==2
 if host.generation_profile==2:host.ocean.set_pressed_no_signal(true);host.buildable_ground.set_pressed_no_signal(true)
 host.invalidate_preview()
const Starts=preload("res://addons/world_runtime/introduction_spawn.gd")
static func refresh_starts(host:Control)->void:
 if host.start_choice==null:return
 var active:bool=host.preset.get_selected_id()==host.Launch.INTEGRATED_PRESET
 host.start_choice.visible=active
 host.start_note.visible=false
 if not active:return
 var generator:int=host.Launch.terrain_generator(host.ocean.button_pressed,host.buildable_ground.button_pressed,host.generation_profile)
 if host.start_id.is_empty():host.start_id=Starts.preferred(generator,host.selected_options())
 var pick:OptionButton=host.start_choice
 pick.clear()
 for item:Dictionary in Starts.choices(generator,host.generation_profile):
  var index:=pick.item_count
  var reason:String=item.get("reason","")
  pick.add_item("Starting location   ·   "+item.label)
  pick.set_item_metadata(index,item.id)
  pick.set_item_disabled(index,not reason.is_empty())
  pick.get_popup().set_item_tooltip(index,item.description if reason.is_empty() else reason)
  if host.start_id==item.id:
   pick.select(index)
   pick.tooltip_text=item.description+" Only used on first entry."
 var warning:=Starts.unavailable(host.start_id,generator,host.generation_profile)
 if not warning.is_empty():
  pick.select(-1)
  pick.text="Choose a starting location"
  host.start_note.text=warning
  host.start_note.visible=true

static func sync_style(host:Control)->void:
 if host.world_style==null:return
 var values:Array=[host.biome.selected,host.settlement_count.selected,host.district_count.selected,host.road_network.selected,host.offroads.selected,host.ocean.button_pressed]
 for index in STYLES.size():
  if values==STYLES[index].values and host.introduction.button_pressed==(index in [FRONTIER_EXPEDITION,INHABITED_ISLAND]) and host.generation_profile==int(STYLES[index].get("profile",0)):
   host.world_style.select(index);host.style_description.text=STYLES[index].detail;return
 host.world_style.select(STYLES.size())
 host.style_description.text="Custom recipe. Adjust landscape and settlement controls; the survey shows the actual result."
static func box(color:Color,border:Color=Color("2b4245"),radius:int=8)->StyleBoxFlat:
 var style:=StyleBoxFlat.new();style.bg_color=color;style.border_color=border
 style.set_border_width_all(1);style.set_corner_radius_all(radius)
 style.content_margin_left=16;style.content_margin_right=16;style.content_margin_top=10;style.content_margin_bottom=10
 return style
static func apply_theme(host:Control)->void:
 var theme:=Theme.new();theme.default_font_size=18
 for type:String in ["Label","Button","CheckBox","OptionButton","LineEdit","ItemList","TabContainer"]:theme.set_color("font_color",type,INK)
 theme.set_color("font_placeholder_color","LineEdit",MUTED)
 for type:String in ["Button","OptionButton","LineEdit","SpinBox"]:
  theme.set_stylebox("normal",type,box(Color("1b3035")))
  theme.set_stylebox("hover",type,box(Color("29484a"),ACCENT))
  theme.set_stylebox("pressed",type,box(Color("304f4e"),ACCENT))
  var focus:=box(Color.TRANSPARENT,ACCENT);focus.set_border_width_all(2);theme.set_stylebox("focus",type,focus)
 theme.set_stylebox("panel","TabContainer",box(Color("102126")))
 theme.set_stylebox("tab_selected","TabContainer",box(Color("22423f"),Color("577d6c")))
 theme.set_stylebox("tab_unselected","TabContainer",box(Color("15282d")))
 theme.set_stylebox("panel","ItemList",box(Color("14292e")))
 theme.set_color("font_unselected_color","TabContainer",MUTED)
 for state:String in ["normal","hover","pressed","hover_pressed","disabled"]:theme.set_stylebox(state,"CheckBox",box(Color.TRANSPARENT,Color.TRANSPARENT,0))
 theme.set_constant("separation","VBoxContainer",10);theme.set_constant("separation","HBoxContainer",12)
 host.theme=theme
static func label(parent:Node,text:String,size:int=18,color:Color=INK)->Label:
 var node:=Label.new();node.text=text;node.add_theme_font_size_override("font_size",size);node.add_theme_color_override("font_color",color);parent.add_child(node);return node
static func paragraph(parent:Node,text:String,size:int=16)->Label:
 var node:=label(parent,text,size,MUTED);node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;return node
static func section(parent:Node,number:String,title:String)->void:
 var row:=HBoxContainer.new();parent.add_child(row)
 label(row,number,16,ACCENT);label(row,title,21)
static func choice(parent:Node,title:String,items:Array)->OptionButton:
 var row:=HBoxContainer.new();parent.add_child(row)
 var caption:=label(row,title,16,MUTED);caption.custom_minimum_size.x=146
 var option:=OptionButton.new();option.custom_minimum_size.y=42;option.fit_to_longest_item=false;option.clip_text=true;option.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(option)
 for item:String in items:option.add_item(item);option.set_item_tooltip(option.item_count-1,item)
 return option
static func category(tabs:TabContainer,title:String)->VBoxContainer:
 var scroll:=ScrollContainer.new();scroll.name=title;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;tabs.add_child(scroll)
 var column:=VBoxContainer.new();column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;column.add_theme_constant_override("separation",12);scroll.add_child(column)
 return column
static func build(host:Control,tabs:Container)->void:
 var page:=VBoxContainer.new();page.name="Create world";page.add_theme_constant_override("separation",16);tabs.add_child(page)
 var header:=HBoxContainer.new();page.add_child(header)
 var intro:=VBoxContainer.new();intro.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(intro)
 label(intro,"Create your world",32)
 paragraph(intro,"Choose a character for your world, then refine the landscape and its connections.",16)
 label(header,"01  CONFIGURE    /    02  SURVEY    /    03  PLAY",14,ACCENT)
 var recipe_panel:=PanelContainer.new();recipe_panel.add_theme_stylebox_override("panel",box(Color("203637"),Color("496356")))
 var recipe_row:=VBoxContainer.new();recipe_panel.add_child(recipe_row)
 var recipe_label:=VBoxContainer.new();recipe_row.add_child(recipe_label);label(recipe_label,"STARTING RECIPE",13,ACCENT)
 host.world_style=OptionButton.new();host.world_style.custom_minimum_size=Vector2(290,40);recipe_label.add_child(host.world_style)
 for style:Dictionary in STYLES:host.world_style.add_item(style.name)
 host.world_style.add_item("Custom")
 host.style_description=paragraph(recipe_row,"",17);host.style_description.size_flags_horizontal=Control.SIZE_EXPAND_FILL;host.style_description.size_flags_vertical=Control.SIZE_SHRINK_CENTER
 host.world_style.item_selected.connect(func(index:int):apply_style(host,index))
 var body:=HBoxContainer.new();body.add_theme_constant_override("separation",24);body.size_flags_vertical=Control.SIZE_EXPAND_FILL;page.add_child(body)
 var left:=VBoxContainer.new();left.custom_minimum_size.x=470;left.add_theme_constant_override("separation",12);body.add_child(left)
 var categories:=TabContainer.new();categories.size_flags_vertical=Control.SIZE_EXPAND_FILL;left.add_child(categories)
 var settings:=category(categories,"World")
 settings.add_child(recipe_panel)
 section(settings,"","Name & seed")
 host.name_field=LineEdit.new();TextInputFocus.configure(host.name_field);host.name_field.placeholder_text="World name · or leave blank";host.name_field.max_length=48;host.name_field.custom_minimum_size.y=42;settings.add_child(host.name_field)
 var seed_row:=HBoxContainer.new();settings.add_child(seed_row)
 host.seed_field=SpinBox.new();host.seed_field.min_value=0;host.seed_field.max_value=2147483647;host.seed_field.step=1;host.seed_field.value=1703;host.seed_field.prefix="Seed ";host.seed_field.size_flags_horizontal=Control.SIZE_EXPAND_FILL;seed_row.add_child(host.seed_field)
 host.shuffle_button=Button.new();host.shuffle_button.text="Shuffle";host.shuffle_button.tooltip_text="Choose a new seed without changing your recipe.";seed_row.add_child(host.shuffle_button);host.shuffle_button.pressed.connect(func():host.seed_field.value=randi_range(0,2147483647))
 host.start_choice=OptionButton.new()
 host.start_choice.name="StartingLocation"
 host.start_choice.custom_minimum_size.y=36
 settings.add_child(host.start_choice)
 host.start_note=paragraph(settings,"",14)
 host.start_note.hide()
 host.start_choice.item_selected.connect(func(index:int):
  host.start_id=host.start_choice.get_item_metadata(index)
  host.invalidate_preview())
 settings=category(categories,"Landscape");section(settings,"","Landscape & biomes")
 host.preset=OptionButton.new();settings.add_child(host.preset)
 for identity:int in host.Launch.PRESETS:
  if identity==host.Launch.INTEGRATED_PRESET or "--developer-worlds" in OS.get_cmdline_user_args():host.preset.add_item(host.Launch.PRESETS[identity],identity)
 host.preset.visible="--developer-worlds" in OS.get_cmdline_user_args()
 host.biome=choice(settings,"Temperate vegetation",["Woodland","Forest & meadow mosaic","Grassland & scattered groves"])
 host.extend_biome_choices()
 paragraph(settings,"Controls real forest coverage and clearings. All three use the temperate biome; climate biomes are not yet generated.",15)
 host.ocean=CheckBox.new();host.ocean.text="Ocean coastline & beaches";host.ocean.button_pressed=true;settings.add_child(host.ocean)
 host.material_veins=CheckBox.new();host.material_veins.text="Material veins & surface stones";host.material_veins.button_pressed=true;settings.add_child(host.material_veins)
 host.material_veins.tooltip_text="New worlds: durable, mineable iron/copper stones identify real underground veins. Disabling omits these surface clues and map markers; existing underground geology remains unchanged."
 host.introduction=CheckBox.new();host.introduction.text="Trader introduction & coal-mine expedition";host.introduction.button_pressed=true;settings.add_child(host.introduction)
 host.introduction.toggled.connect(func(_value:bool):host.invalidate_preview())
 var grid_panel:=PanelContainer.new();grid_panel.name="BuildingGridFit";grid_panel.add_theme_stylebox_override("panel",box(Color("1b2b30")));settings.add_child(grid_panel)
 var grid_settings:=VBoxContainer.new();grid_panel.add_child(grid_settings)
 label(grid_settings,"Building-grid fit",20,ACCENT)
 paragraph(grid_settings,"Generation preferences · new worlds only",15)
 host.buildable_ground=CheckBox.new();host.buildable_ground.text="Terrain";host.buildable_ground.button_pressed=true;grid_settings.add_child(host.buildable_ground)
 host.buildable_ground.tooltip_text="Softly raise low ground and lower high ground toward shallow grid contact in eligible gentle terrain. Steep slopes and protected shores stay natural. The 1 m building grid, floating construction and terrain editing stay unchanged."
 host.buildable_roads=CheckBox.new();host.buildable_roads.text="Roads & shoulders";host.buildable_roads.button_pressed=true;grid_settings.add_child(host.buildable_roads)
 host.buildable_roads.tooltip_text="Plan roads and their support beds against building-block footprints before baking. Protect entrances and terrain-fit budgets. No terrain changes when placing blocks; gaps or deeper embedding can still occur on transitions."
 settings=category(categories,"Settlements");section(settings,"","Places & connections")
 host.settlement_count=choice(settings,"Settlements",["1 · isolated community","2 · linked communities","3 · regional network","7 · city and six communities","Island · city, 2 towns, 4 communities"]);host.settlement_count.select(2)
 host.district_count=choice(settings,"Settlement scale",["Village · 1 district each","Town · 2 districts each","City layout · 3 districts (experimental)","Metropolis · 3 city districts + 6 villages","Island · city quarters and separate towns"])
 host.district_count.select(1)
 host.road_network=choice(settings,"Regional roads",["Direct connections","One alternate route","Interconnected network"])
 host.road_network.select(2)
 host.offroads=choice(settings,"Unpaved offroads",["None","Up to 1 per district","Up to 2 per district"]);host.offroads.select(2)
 paragraph(settings,"All districts connect. Additional routes and trails depend on safe terrain. Roads remain editable; sidewalks remain individual flat plates.")
 var future:=PanelContainer.new();future.add_theme_stylebox_override("panel",box(Color("1b2b30")));settings.add_child(future)
 paragraph(future,"Metropolis includes all three grand buildings and the medium catalogs, with smaller homes and outlying villages. The survey must fit buildings, entrances and bridges together before publication; existing worlds stay unchanged.",15)
 var map_panel:=PanelContainer.new();map_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;map_panel.add_theme_stylebox_override("panel",box(Color("14282d")));body.add_child(map_panel)
 var map_column:=VBoxContainer.new();map_column.add_theme_constant_override("separation",14);map_panel.add_child(map_column)
 var map_heading:=HBoxContainer.new();map_column.add_child(map_heading)
 var title:=label(map_heading,"LIVE REGIONAL SURVEY",15,ACCENT);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 label(map_heading,"2 × 2 km",15,MUTED)
 label(map_heading,"N ↑",20)
 var map_space:=Control.new();map_space.custom_minimum_size=Vector2(320,100);map_space.size_flags_vertical=Control.SIZE_EXPAND_FILL;map_column.add_child(map_space)
 host.preview_view=TextureRect.new();host.preview_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);host.preview_view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;host.preview_view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;map_space.add_child(host.preview_view)
 host.preview_empty=Label.new();host.preview_empty.text="YOUR WORLD STARTS HERE\n\nChoose a seed and recipe. The preview updates automatically.\nTerrain, buildings, roads and water are planned together.";host.preview_empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;host.preview_empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;host.preview_empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;host.preview_empty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);host.preview_empty.add_theme_color_override("font_color",MUTED);map_space.add_child(host.preview_empty)
 var legend:=HFlowContainer.new();legend.add_theme_constant_override("h_separation",18);map_column.add_child(legend)
 label(legend,"■ Woodland",14,Color("4c6940"));label(legend,"■ Asphalt",14,Color("626669"));label(legend,"■ Dirt trails",14,Color("95856c"));label(legend,"■ Water",14,Color("76b8d0"))
 label(legend,"■ Roofs / rock",14,Color("99938a"))
 host.preview_metrics=label(map_column,"READY TO PLAN  ·  Native terrain fitting  ·  Cached generation",16,ACCENT);host.preview_metrics.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 host.preview_status=paragraph(map_column,"The preview uses the actual placement plan, not a decorative map. Existing worlds are never changed.",17)
 host.preparation_panel=load("res://addons/ui_sets/registry.gd").create("loading_panel");host.preparation_panel.embedded=true;page.add_child(host.preparation_panel)
 host.preparation_panel.show_idle()
 host.recipe_summary=host.preparation_panel.work
 host.generate_button=host.preparation_panel.action;host.generate_button.text="Generate & play"
 host.cancel_button=host.generate_button
 host.generate_button.pressed.connect(func():
  if host.preparation_pid>=0:host.cancel_preparation()
  else:host.launch_selected(true))
 var actions:HBoxContainer=host.generate_button.get_parent()
 host.preview_button=host.generate_button.duplicate(0);host.preview_button.text="Refresh preview";host.preview_button.pressed.connect(host.start_preview)
 actions.add_child(host.preview_button);actions.move_child(host.preview_button,host.generate_button.get_index())
 for option:OptionButton in [host.preset,host.biome,host.settlement_count,host.district_count,host.road_network,host.offroads]:option.item_selected.connect(func(_index:int):
  if host.settlement_count.selected==3 or host.district_count.selected==3:
   if host.generation_profile not in [1,2]:apply_style(host,6);return
  host.invalidate_preview())
 host.ocean.toggled.connect(func(_value:bool):host.invalidate_preview())
 host.material_veins.toggled.connect(func(_value:bool):host.invalidate_preview())
 host.buildable_ground.toggled.connect(func(_value:bool):host.invalidate_preview())
 host.buildable_roads.toggled.connect(func(_value:bool):host.invalidate_preview())
 host.seed_field.value_changed.connect(func(_value:float):host.invalidate_preview())
 host.preset.item_selected.connect(func(_index:int):
  var supported:bool=host.preset.get_selected_id()==host.Launch.INTEGRATED_PRESET
  host.world_style.disabled=not supported
  host.ocean.visible=supported;host.material_veins.visible=supported;grid_panel.visible=supported
  for option:OptionButton in [host.biome,host.settlement_count,host.district_count,host.road_network,host.offroads]:option.disabled=not supported)
 # Initialize the actual recipe and the preview together, just like a menu selection.
 apply_style(host,INHABITED_ISLAND)
