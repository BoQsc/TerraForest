# Separate Vulkan rendering: minimal shutdown failure

Status: reproduced locally on Windows, Godot 4.7.2 Steam commit
`ed1daf0bf001b61586d9930840f2f1394092c079`, RTX 4050 Laptop GPU.
No upstream report has been sent.

The source is [render_texture_handoff.gd](../../tests/render_texture_handoff.gd).
Put it under `tests/` in an otherwise empty Godot project. It needs no addons,
autoloads, assets, worker code or saved world. Run each command in a fresh process:

```text
godot --path MINIMAL_PROJECT --rendering-method forward_plus --rendering-driver vulkan --render-thread safe --script res://tests/render_texture_handoff.gd
godot --path MINIMAL_PROJECT --rendering-method forward_plus --rendering-driver vulkan --render-thread separate --script res://tests/render_texture_handoff.gd
```

Both modes pass exact GPU pixel readbacks for 48 textures across RGBA8, R8 and
RGBAF, using retained images and short-lived immutable images. Safe mode exits
cleanly. Separate mode then reports `finalize` called outside the render thread
at `servers/rendering/rendering_device.cpp:8862`, followed by two leaked ObjectDB
instances. The process exit code is zero, so checking only exit status misses it.

Clean-project receipts:

- Safe: `reports/checks/20261202T155628274346Z/run.json`.
- Separate: `reports/checks/20261202T155643082106Z/run.json`.

The receipts record the tiny hash-reused fixture, exact command, engine/script
hashes, logs and process ownership. The same test inside TerraForest also gives
clean safe shutdown and the separate-mode failure (`20261202T155448718605Z`,
`20261202T155500216247Z`). No performance conclusion follows from this fixture.

The actual world's separate-thread control additionally emits empty-image
updates during startup (`20261202T154637102341Z`). That error is **not reproduced
by this minimal test** and remains a separate investigation. Keep safe rendering
as the project default. Fixing this shutdown defect alone would not demonstrate
61 FPS or resolve the safe renderer's measured frame-time failures.
