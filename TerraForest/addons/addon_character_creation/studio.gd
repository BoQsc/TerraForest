# SPDX-License-Identifier: 0BSD
extends SubViewportContainer

const Body = preload("../addon_character_calibration/mannequin.gd")
const FRAMES := [Vector2(0.86, 3.82), Vector2(1.43, 1.61), Vector2(1.65, 0.79)]
var body := Body.new()
var camera := Camera3D.new()
var view := SubViewport.new()
var frame := 0
var dragging := false
var cap: StandardMaterial3D
var hidden_cap := StandardMaterial3D.new()
var dyes := {}

func setup() -> bool:
    stretch = true
    view.own_world_3d = true
    view.gui_disable_input = true
    view.msaa_3d = Viewport.MSAA_2X
    add_child(view)
    view.add_child(camera)
    camera.fov = 34
    camera.rotation.y = PI
    camera.environment = Environment.new()
    var env := camera.environment
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("414c48")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("d7e4f0")
    env.ambient_light_energy = 0.57
    env.fog_enabled = true
    env.fog_mode = Environment.FOG_MODE_DEPTH
    env.fog_depth_begin = 4.2
    env.fog_depth_end = 10
    env.fog_density = 1.0
    env.fog_light_color = env.background_color
    env.fog_sky_affect = 1.0
    _light(Vector3(2, 3, -3), Color("ffebce"), 1.65)
    _light(Vector3(-2, 2, 2), Color("c2e0ff"), 2.1)
    var floor_mesh := MeshInstance3D.new()
    floor_mesh.mesh = PlaneMesh.new()
    floor_mesh.mesh.size = Vector2(80, 80)
    var ground := StandardMaterial3D.new()
    ground.albedo_color = Color("303a36")
    ground.roughness = 1
    floor_mesh.material_override = ground
    view.add_child(floor_mesh)
    var backdrop := MeshInstance3D.new()
    backdrop.mesh = PlaneMesh.new()
    backdrop.mesh.size = Vector2(80, 80)
    backdrop.rotation.x = -PI/2
    backdrop.position.z = 11
    backdrop.material_override = ground
    backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    view.add_child(backdrop)
    view.add_child(body)
    body.construct()
    body.survivor_library = Body.STUDY
    body.study_gait = true
    if not body.use_survivor(true):
        return false
    body.pose(0, 0, Vector3.ZERO, true, false, 0, 0)
    body.fit_skin()
    var head: MeshInstance3D = body.parts.Head
    if head.mesh.get_surface_count() != 3:
        return false
    cap = head.mesh.surface_get_material(2).duplicate()
    hidden_cap.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    hidden_cap.albedo_color = Color.TRANSPARENT
    if not _dye("Eyes", [head.get_node("EyeL"), head.get_node("EyeR")]):
        return false
    if not _dye("Sleeves", [body.parts.UpperArmL, body.parts.UpperArmR]):
        return false
    if not _dye("Trousers", [body.parts.Pelvis]):
        return false
    focus_view(0, true)
    gui_input.connect(_interact)
    return true

func _light(at: Vector3, colour: Color, power: float):
    var light := DirectionalLight3D.new()
    view.add_child(light)
    light.look_at_from_position(at, Vector3.ZERO)
    light.light_color = colour
    light.light_energy = power
    light.shadow_enabled = at.z < 0
    light.directional_shadow_max_distance = 8

# Retain the study's vertex deformation and shader parameters. Only the
# preview instance gets the extra colour uniform, never the cached library.
func _dye(key: String, nodes: Array) -> bool:
    var source := nodes[0].get_active_material(0) as ShaderMaterial
    if not source:
        return false
    var code := source.shader.code
    var start := code.find("void fragment()")
    var end := code.find("vec3 colour =") if key == "Eyes" else code.rfind("}")
    if start < 0 or end <= start:
        return false
    var target := "iris" if key == "Eyes" else "ALBEDO"
    var tint := "%s = mix(%s, dot(%s, vec3(.213,.715,.072)) * dye.rgb, dye.a);\n" % [target,target,target]
    var shader := Shader.new()
    shader.code = code.insert(end, tint).insert(start, "uniform vec4 dye : source_color;\n")
    var material := source.duplicate() as ShaderMaterial
    material.shader = shader
    for param in source.shader.get_shader_uniform_list():
        var value = source.get_shader_parameter(param.name)
        if value != null:
            material.set_shader_parameter(param.name, value)
    for node in nodes:
        node.material_override = material
    dyes[key] = material
    return true

func apply(key: String, index: int, colour: Color):
    if key == "Cap":
        cap.albedo_color = Color.WHITE if index == 0 else colour
        body.parts.Head.set_surface_override_material(2, hidden_cap if index == 1 else cap)
    else:
        var dye := colour.lightened(0.1)
        dye.a = 0 if index == 0 else 0.89
        dyes[key].set_shader_parameter("dye", dye)

func focus_view(index: int, instant := false):
    frame = clampi(index, 0, FRAMES.size()-1)
    if instant:
        camera.position = Vector3(0, FRAMES[frame].x, -FRAMES[frame].y)
        body.rotation.y = -0.18

func _process(delta: float):
    if not body.human:
        return
    var goal: Vector2 = FRAMES[frame]
    camera.position = camera.position.lerp(Vector3(0,goal.x,-goal.y), 1-exp(-12*delta))
    body.advance_eyes(delta, Vector2.ZERO, -camera.position.z)

func _interact(event: InputEvent):
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            dragging = event.pressed
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
            focus_view(frame+1)
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            focus_view(frame-1)
    elif event is InputEventMouseMotion and dragging:
        body.rotation.y += event.relative.x * 0.009
