# SPDX-License-Identifier: 0BSD
extends Node3D
# Run as its own scene. No autoload or project-wide InputMap installation.
const S = preload("scale.gd")
const Course = preload("course.gd")
const Motor = preload("motor.gd")
const PlayerScene=preload("player_view.tscn")
var character=PlayerScene.instantiate()
const Bench = preload("bench.gd")
@export var prefer_terraforest_motor := false
@export var comparison_scene:PackedScene
## Inspect the local authoring bake on both the player and the reference.
@export var survivor_study:=false
## Standalone lab visits use the latest local human when available.
## Embedded fixtures choose their own reference via survivor_study.
@export var prefer_local_survivor:=true
@export var study_gait:=false
@export var use_soft_steps := true
signal pose_updated(sample:Dictionary)
var course := Course.new()
var player := Motor.new()
var body:Node3D:
    get: return character.body
var presentation:Node3D:
    get: return character.presentation
var view:Camera3D:
    get: return character.view
var bench := Bench.new()
var _equipped:=false
var meter := false
var probe := {}
# Only the player uses the stair support surface. Ground rays still see
# the modeled treads. No global layer names or project settings are edited.
@export_range(3,32,1) var stair_support_layer:int=31
var soft := false:
    set(enabled):
        soft=enabled
        if _ready_done:
            _sync_stair_mask()
var eye_actual:float:
    get: return character.eye_actual
var blocked := false
var toast := ""
var toast_time := 0.0
var selected := 0
var distance_index := 0
const RANGES := [3.0,1.0,6.0]
var keys := {}
var action := ""
var travel := -1
const CHANGE_DISTANCE := -2
const ITEMS:=[0,1,2,3,4,5,6,401]
const MODEL_SOURCE:="res://addons/player_runtime/item_models.gd"
var sample_models:Array[Mesh]=[]
var sample_names:Array[String]=[]

func _load_items() -> bool:
    if not sample_models.is_empty():return true
    if not ResourceLoader.exists(MODEL_SOURCE):
        say("Install TerraForest for the item rack")
        return false
    var source=load(MODEL_SOURCE)
    for id:int in ITEMS:
        sample_models.append(source.model(id) if id!=0 else null)
        sample_names.append(source.Items.item_name(id))
    return true

var sample_index:=0

func _chest_depth() -> float:
    return course.depth_at(player.global_position+Vector3.UP*1.1)

func _swim_axis() -> float:
    return float(keys.has(KEY_SPACE))-float(keys.has(KEY_CTRL))

func _select_sample(index:int) -> void:
    if not _load_items():return
    sample_index=index
    character.hold_item(ITEMS[index],sample_models[index])
var start_height := 0.0
var air_ticks := 0
var peak_vertical_tick := 0.0
var _headless := false
var _hud_tick := 0.0
var _old_mouse := Input.MOUSE_MODE_VISIBLE
var _ready_done := false
var paused := false
var hud := Label.new()
var interactive := false
const FOREGROUND:="res://addons/player_runtime/first_person_parts.gd"
var _foreground:RefCounted

func _ready() -> void:
    _headless = DisplayServer.get_name()=="headless"
    soft = use_soft_steps
    course.name = "ScaleCourse"
    add_child(course)
    course.stair_layer=1 << (stair_support_layer-1)
    course.build(comparison_scene)
    var standalone:=get_tree().current_scene==self
    if course.witness!=null and (survivor_study or (standalone and prefer_local_survivor)):
        if ResourceLoader.exists(course.witness.STUDY):
            course.witness.survivor_library=course.witness.STUDY
        elif survivor_study:
            push_warning("Missing lab survivor study. Using the installed survivor.")
    bench.name = "BlockBench"
    add_child(bench)
    bench.stair_layer=course.stair_layer
    bench.setup()
    player.name = "Feet"
    add_child(player)
    player.configure(prefer_terraforest_motor)
    _sync_stair_mask()
    interactive = not _headless and standalone
    # First visit to the playable yard. A saved choice wins on later mounts.
    if interactive:character.survivor=true
    character.mount(player, interactive, 1, course.witness)
    if survivor_study:
        character.step_provider=course.place_feet
        body.study_gait=study_gait
    if character.survivor:_show_survivor()
    if interactive: equip()
    # Both yards can use the host's foreground depth. Keep the standalone
    # lab runnable when installed without the optional host renderer.
    if not character.first_person_parts().is_empty() and ResourceLoader.exists(FOREGROUND):
        _foreground=load(FOREGROUND).new(character)
        RenderingServer.frame_pre_draw.connect(_sync_foreground)
    var layer := CanvasLayer.new()
    add_child(layer)
    layer.add_child(hud)
    hud.position = Vector2(22, 18)
    var panel := StyleBoxFlat.new()
    panel.bg_color = Color("122626e8")
    panel.set_content_margin_all(12)
    panel.border_width_left = 4
    panel.border_color = Course.MINT
    hud.add_theme_stylebox_override("normal",panel)
    hud.add_theme_constant_override("line_spacing",4)
    hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var centre := Label.new()
    centre.text = "+"
    centre.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(centre)
    _ready_done = true
    if interactive:
        _old_mouse = Input.mouse_mode
        pause_lab(false)
    travel = 0

func refresh_readouts() -> void:
    var station := zone()
    var model:="H01"
    if character.survivor:model="Study survivor" if character.study_hands else "Installed survivor"
    var info := "%d  %s     %s     %s     Eye %.2f m     FOV %.0f°" % [(station+1)%10, S.STATIONS[station], model, player.backend, eye_actual, view.fov]
    if meter and probe.has("range_m"):
        info += "     Range %.2f m     Slope %.1f°" % [probe.range_m, probe.incline_deg]
    if meter:
        var state:="Grounded" if player.supported else "In air"
        if player.swimming:state="Swimming   Chest %.2f m deep"%player.depth
        elif player.climbing:state="Climbing"
        info += "\n%.2f m/s     Rise %+.2f m     Peak vertical travel %.0f mm/tick     %s     Airborne %d ticks" % [
            player.stride_speed, player.position.y-start_height, peak_vertical_tick*1000.0,
            state, air_ticks]
        if station==7 or station==8:info+="\nVertical speed %+.2f m/s"%player.last_motion.y
    if sample_index>0:
        info+="\n"+sample_names[sample_index]+("   /   Stowed" if player.climbing or player.swimming else "   /   Right hand")
    hud.text = info + "\n" + S.BRIEF[station] + "\nP   Human / H01     V   View     1–6   Stations     7   Steps     8   Ladder     9   Swim     0   Items     T   Restart     M   Meter     H   HUD     Esc   Pause"
    if toast_time > 0: hud.text += "\n" + toast
    if paused: hud.text += "\nPaused     Click or press Esc to resume"

func equip() -> void:
    _equipped=true
    meter=true
    bench.enabled=true

func _show_survivor() -> void:
    course.show_survivor(character.survivor)
    if character.survivor:
        body.enable_neck_motion()
        if course.survivor_datum!=null:course.survivor_datum.enable_neck_motion()

func _sync_foreground() -> void:
    _foreground.sync(_foreground.wanted())

func _exit_tree() -> void:
    if _foreground:
        RenderingServer.frame_pre_draw.disconnect(_sync_foreground)
        _foreground.dispose()
        _foreground=null
    if interactive: Input.mouse_mode = _old_mouse

func pause_lab(value:bool) -> void:
    keys.clear()
    character.jump_requested = false
    action = ""
    paused = value
    if paused: hud.show()
    refresh_readouts()
    if interactive:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED

func _notification(what:int) -> void:
    if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and _ready_done and interactive:
        pause_lab(true)

func zone() -> int:
    var p := player.position
    if p.x< -12 and p.z>7 and course.ladder!=null:return 7
    if absf(p.x+8)<3 and p.z>6 and course.pool!=null:return 8
    if absf(p.x-5)<2 and p.z>6 and course.has_node("ToolRack"):return 9
    if p.x>=13.6 and p.z<=-1.0 and course.has_node("CottageSteps"): return 6
    if p.z>10.9 or p.z>7.5 and p.x>7: return 5 if p.x>=7 and p.z<=18.7 else 3
    if p.x<-6: return 4
    if p.x>5 and (p.x>7 or p.z> -4): return 2
    if p.z<-.9: return 1
    return 0

func say(message:String) -> void:
    toast = message
    toast_time = 2.25
    refresh_readouts()

func warp(index:int) -> void:
    var mark:Vector4 = S.START[index]
    selected = index
    toast_time = 0.0
    if index==0: distance_index = 0
    travel = -1
    character.look_yaw = deg_to_rad(mark.w)
    character.look_pitch = deg_to_rad(-32.0 if index==5 else 0.0)
    if index==2: character.look_pitch = deg_to_rad(-7)
    if index==6:
        course.build_cottage_steps()
        character.look_pitch = deg_to_rad(-5)
    if index==7:
        course.build_ladder()
        if course.ladder==null:say("Install TerraForest for the wooden ladder")
        character.look_pitch=deg_to_rad(6)
    if index==8:
        course.build_pool()
        character.look_pitch=deg_to_rad(-19)
    if index==9 and _load_items():
        course.build_rack(sample_models,sample_names)
        if sample_index==0:_select_sample(1)
    if index in [7,8]:
        character.configure_traversal(course.ladder,course.ladder_transform,_chest_depth,_swim_axis)
    if index==3: character.look_pitch = deg_to_rad(-8)
    keys.clear()
    action = ""
    player.reset_at(Vector3(mark.x,mark.y,mark.z),character.look_yaw)
    start_height = player.position.y
    air_ticks = 0
    peak_vertical_tick = 0.0
    character.jump_requested = false
    if not _equipped or index==5: bench.enabled=index==5
    character.reset_pose()
    refresh_readouts()

func command(k:int) -> void:
    if k==KEY_ESCAPE:
        pause_lab(not paused)
        return
    if k>=KEY_0 and k<=KEY_9:
        travel = 9 if k==KEY_0 else k-KEY_1
        pause_lab(false)
        return
    if paused: return
    if character.command(k):
        if k==KEY_I: say("Camera motion   /   "+("Interpolated" if character.interpolate_motion else "Physics ticks only"))
        if k==KEY_E: say("Standing eye   %.2f m"%character.eye_target)
        if k==KEY_J: say("Ledge jump   /   "+("100 ms grace" if character.allow_ledge_jump else "Ground contact only"))
        return
    match k:
        KEY_P:
            if character.change_model(not character.survivor):
                _show_survivor()
                character.save_settings()
                say("Human survivor" if character.survivor else "H01 mannequin")
            else:say("Cannot switch the current model")
        KEY_J: say("Jump timing belongs to the TerraForest native motor")
        KEY_C: travel = CHANGE_DISTANCE
        KEY_X:
            if player.position.distance_to(course.HINGE)<=6.0: course.toggle_door()
            else: say("Door control   /   Move closer to the 1 m cottage door")
        KEY_T: travel = selected
        KEY_Y: _select_sample((sample_index+1)%ITEMS.size())
        KEY_M: meter = not meter
        KEY_G:
            soft = not soft
            say("Station 3   /   "+("Continuous support" if soft else "Individual treads")+"     Cottage steps always use boxes")
        KEY_H: hud.visible = not hud.visible
        KEY_B:
            bench.enabled = not bench.enabled
            if bench.enabled and zone()!=5: say("Building enabled   /   6 to reach the block bench")
        KEY_Q:
            if bench.enabled: bench.piece = (bench.piece+1)%3
        KEY_R:
            if bench.enabled: bench.turns = (bench.turns+1)%4
        KEY_Z:
            if bench.enabled: action = "undo"

func _input(event:InputEvent) -> void:
    if not interactive: return
    if event is InputEventKey and not event.echo:
        if event.alt_pressed and event.keycode==KEY_F4: return
        var k:int = event.physical_keycode if event.physical_keycode!=0 else event.keycode
        if event.pressed:
            keys[k] = true
            command(k)
        else:
            keys.erase(k)
    elif event is InputEventMouseMotion:
        if not paused and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
            character.look(event.screen_relative)
    elif event is InputEventMouseButton and event.pressed:
        if paused or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
            pause_lab(false)
        elif event.button_index==MOUSE_BUTTON_WHEEL_UP: character.adjust(1,-1)
        elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN: character.adjust(1,1)
        elif bench.enabled:
            if event.button_index==MOUSE_BUTTON_LEFT: action = "place"
            elif event.button_index==MOUSE_BUTTON_RIGHT: action = "remove"
        elif event.button_index==MOUSE_BUTTON_LEFT: character.command(KEY_F)

func _sync_stair_mask() -> void:
    player.set_collision_mask_value(stair_support_layer,soft)

func advance(dt:float,dir:Vector3,fast:bool,jump:bool,low:bool) -> void:
    course.swing(dt,player.global_position)
    if study_gait and survivor_study:
        # Scale the standalone walking motor only. Other models and
        # traversal modes keep the yard's existing controls and speeds.
        player.walk_scale=1.0
        if body.human and body.plant_boots and (not fast or low):
            var pace:float=body.walk_pace()
            player.walk_scale=minf(.80,pace)/S.DUCK if low else pace/S.WALK
    character.jump_requested=jump
    character.simulate(dt,dir,fast,low)
    if not player.supported and not player.swimming and not player.climbing: air_ticks += 1
    peak_vertical_tick = maxf(peak_vertical_tick,absf(player.delta_y))
    if player.global_position.y < -4 or absf(player.position.x)>47 or absf(player.position.z)>47:
        warp(selected)
        say("Returned to station")
        return
    blocked = player.duck and not low
    if pose_updated.has_connections() and not character.pose_updated.is_connected(pose_updated.emit):
        character.pose_updated.connect(pose_updated.emit)
    var eye:Vector3=character.sample(dt)
    # A nearby observer can inspect eye contact on the clothed reference.
    var figure=course.survivor_datum
    if figure!=null and figure.visible and eye.distance_squared_to(figure.global_position)<72:
        # Measure in the body's neutral frame. A moving skull as the
        # reference would feed the turn back into the next target.
        var local:Vector3=figure.to_local(eye)-figure.parts.Head.position-Vector3(0,-.001,-.0755)
        var target:=Vector2.ZERO
        if local.z<-.1:
            target=Vector2(clampf(atan2(local.x,-local.z),-.86,.86),
                clampf(atan2(local.y,Vector2(local.x,local.z).length()),-.46,.36))
        figure.advance_eyes(dt,target,local.length())
    var aim:Vector3=-(player.global_basis*Basis(Vector3.RIGHT,character.look_pitch)).z
    if meter:
        probe = player.ray(eye,eye+aim*40.0)
        if not probe.is_empty():
            probe["range_m"] = eye.distance_to(probe.position)
            probe["rise_m"] = probe.position.y-player.global_position.y
            probe["incline_deg"] = rad_to_deg(acos(clampf(probe.normal.y,-1.0,1.0)))
    bench.trace(player,eye,aim)
    if not action.is_empty() and bench.enabled:
        say(bench.edit(action,player))
    action = ""

func _process(_delta:float) -> void:
    if not paused: character.present(Engine.get_physics_interpolation_fraction())
    if course.pool!=null:
        var wet:=course.depth_at(view.global_position)>.01
        if wet!=(view.environment==course.underwater):view.environment=course.underwater if wet else null

func _physics_process(dt:float) -> void:
    if paused: return
    if travel==CHANGE_DISTANCE:
        var next := (distance_index+1)%RANGES.size() if selected==0 else 0
        warp(0)
        distance_index = next
        player.reset_at(Vector3(0,0,RANGES[next]),0)
        say("Eye line   /   %.0f m from H01"%RANGES[next])
    elif travel>=0: warp(travel)
    var move := Vector3(int(keys.has(KEY_D))-int(keys.has(KEY_A)),0,int(keys.has(KEY_S))-int(keys.has(KEY_W)))
    advance(dt,move,keys.has(KEY_SHIFT),character.jump_requested,keys.has(KEY_CTRL))
    if toast_time>0.0:
        toast_time = maxf(0.0,toast_time-dt)
    _hud_tick += dt
    if _hud_tick>=.075:
        refresh_readouts()
        _hud_tick = 0
