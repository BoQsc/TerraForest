# SPDX-License-Identifier: 0BSD
extends PopupPanel
## One click renders one shared package mesh; no steady preview frame loop.
var view:SubViewport
var model:MeshInstance3D
func _ready()->void:
	var box:=VBoxContainer.new();add_child(box)
	var title:=Label.new();title.text="Item preview";box.add_child(title)
	var container:=SubViewportContainer.new();container.custom_minimum_size=Vector2(360,300);box.add_child(container)
	view=SubViewport.new();view.size=Vector2i(360,300);view.own_world_3d=true;view.render_target_update_mode=SubViewport.UPDATE_DISABLED;container.add_child(view)
	model=MeshInstance3D.new();view.add_child(model)
	var camera:=Camera3D.new();view.add_child(camera);camera.position=Vector3(.4,.2,.6);camera.look_at(Vector3.ZERO);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=.5
	var light:=DirectionalLight3D.new();view.add_child(light);light.rotation_degrees=Vector3(-40,-30,0)
	var environment:=WorldEnvironment.new();environment.environment=Environment.new();environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color(.035,.055,.065);environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=.6;view.add_child(environment)
func show_mesh(mesh:Mesh)->void:
	if mesh==null:return
	model.mesh=mesh;var bounds:=mesh.get_aabb();model.position=-bounds.get_center();view.get_camera_3d().size=maxf(.2,bounds.size.length()*1.3)
	popup_centered();view.render_target_update_mode=SubViewport.UPDATE_ONCE
