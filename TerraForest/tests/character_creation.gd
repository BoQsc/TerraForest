# SPDX-License-Identifier: 0BSD
extends SceneTree

const Body = preload("res://addons/addon_character_calibration/mannequin.gd")

func _initialize():
    run.call_deferred()

func measure(body):
    var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
    var memory := OS.get_static_memory_usage()
    var start := Time.get_ticks_usec()
    for i in 3000:
        body.advance_eyes(1.0/60, Vector2.ZERO, 2.5)
    print("3000 eye ticks us=", Time.get_ticks_usec()-start, " objects=", Performance.get_monitor(Performance.OBJECT_COUNT)-objects, " bytes=", OS.get_static_memory_usage()-memory, " peak=", OS.get_static_memory_peak_usage(), " head=", body.parts.Head.position)

func run():
    if "--write-uids" in OS.get_cmdline_user_args():
        for path in ["res://tests/character_creation.gd", "res://addons/addon_character_creation/creator.gd", "res://addons/addon_character_creation/studio.gd"]:
            if not FileAccess.file_exists(path+".uid"):
                var sidecar := FileAccess.open(path+".uid", FileAccess.WRITE)
                sidecar.store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
    var folder := ""
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--check-evidence-dir="):
            folder = arg.trim_prefix("--check-evidence-dir=")
    if folder.is_empty():
        quit(1)
        return
    if "--baseline" in OS.get_cmdline_user_args():
        var body := Body.new()
        root.add_child(body)
        body.construct()
        body.survivor_library = Body.STUDY
        body.study_gait = true
        if not body.use_survivor(true):
            quit(1)
            return
        body.pose(0,0,Vector3.ZERO,true,false,0,0)
        body.fit_skin()
        measure(body)
        print("CREATOR OK")
        quit()
        return
    var creator = load("res://addons/addon_character_creation/creator.tscn").instantiate()
    creator.profile_path = folder.path_join("profile.cfg")
    root.add_child(creator)
    if creator.rows.size() != 4:
        quit(1)
        return
    creator.studio.set_process(false)
    measure(creator.studio.body)
    if DisplayServer.get_name() != "headless":
        RenderingServer.viewport_set_measure_render_time(creator.studio.view.get_viewport_rid(), true)
    creator.field.text = "Mira"
    await process_frame
    await capture(folder, "full")
    if DisplayServer.get_name() != "headless":
        var viewport: SubViewport = creator.studio.view
        print("studio gpu_ms=", RenderingServer.viewport_get_measured_render_time_gpu(viewport.get_viewport_rid()), " cpu_ms=", RenderingServer.viewport_get_measured_render_time_cpu(viewport.get_viewport_rid()), " draws=", viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
        var click := InputEventMouseButton.new()
        click.position = Vector2(400,400)
        click.button_index = MOUSE_BUTTON_LEFT
        click.pressed = true
        root.push_input(click, true)
        var motion := InputEventMouseMotion.new()
        motion.position = Vector2(470,400)
        motion.relative = Vector2(70,0)
        motion.button_mask = MOUSE_BUTTON_MASK_LEFT
        var before: float = creator.studio.body.rotation.y
        root.push_input(motion, true)
        click.pressed = false
        root.push_input(click, true)
        click.button_index = MOUSE_BUTTON_WHEEL_UP
        click.pressed = true
        root.push_input(click, true)
        if creator.studio.body.rotation.y == before or creator.studio.frame != 1:
            print("Drag/zoom failed")
            quit(1)
            return
    creator.choose("Cap", 1)
    creator.choose("Trousers", 2)
    creator.choose("Sleeves", 1)
    creator.choose("Eyes", 1)
    creator.studio.focus_view(2, true)
    creator.save_profile()
    var expected = creator.choices.duplicate()
    await capture(folder, "portrait")
    creator.randomize_look()
    creator.reset_look()
    creator.field.text = "!!!"
    creator.save_profile()
    creator.load_profile()
    if creator.field.text != "Mira" or creator.choices != expected or creator.studio.body.parts.Head.get_surface_override_material(2) != creator.studio.hidden_cap:
        quit(1)
        return
    print("CREATOR OK")
    quit()

func capture(folder: String, label: String):
    if DisplayServer.get_name() == "headless":
        return
    for i in 6:
        await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    image.resize(1152,648,Image.INTERPOLATE_LANCZOS)
    var data := image.save_jpg_to_buffer(0.9)
    if data.size() < 300*1024:
        var file := FileAccess.open(folder.path_join(label+".jpg"), FileAccess.WRITE)
        file.store_buffer(data)
