# SPDX-License-Identifier: 0BSD
extends SceneTree
## Pack compiler and headless round trip. --icons only refreshes the inventory grid.
const Kit=preload("res://addons/structures/packs/woodcraft/author.gd")
const Packs=preload("res://addons/structures/pack_registry.gd")
const DIR=Kit.DIR
const ROWS:=int((Kit.COUNT+4)/5)
const STOCK="res://addons/structures/packs/woodcraft/woodcraft.res"

func _initialize()->void:call_deferred("run")

func reject(reason:String)->void:
	printerr("WOODCRAFT FAILURE ",reason)
	quit(1)

func icons(kit:RefCounted)->bool:
	var vp:=SubViewport.new()
	vp.size=Vector2i(1280,256*ROWS)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.transparent_bg=true
	vp.msaa_3d=Viewport.MSAA_4X
	vp.own_world_3d=true
	root.add_child(vp)
	var eye:=Camera3D.new()
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.size=2*ROWS
	eye.position=Vector3(0,0,12)
	eye.current=true
	vp.add_child(eye)
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.79
	eye.environment=env
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-39,-28,0)
	sun.light_energy=2.1
	vp.add_child(sun)
	for i in kit.rows.size():
		var entry:Dictionary=kit.rows[i]
		var piece:=MeshInstance3D.new()
		piece.mesh=kit.library[entry.id]
		var tilt:=Basis(Vector3.RIGHT,.32)*Basis(Vector3.UP,-.37)
		var bounds:AABB=Transform3D(tilt,Vector3.ZERO)*piece.mesh.get_aabb()
		var scale_factor:=1.80/maxf(bounds.size.x,bounds.size.y)
		piece.basis=tilt.scaled(Vector3.ONE*scale_factor)
		piece.position=Vector3(i%5*2-4,ROWS-1-int(i/5)*2,0)-bounds.get_center()*scale_factor
		vp.add_child(piece)
	for i in 5:await process_frame
	await RenderingServer.frame_post_draw
	var pixels:=vp.get_texture().get_image()
	vp.queue_free()
	if not stocked(pixels):return false
	var f:=FileAccess.open(DIR+"icons.trtex",FileAccess.WRITE)
	if not f:return false
	f.store_buffer(pixels.save_png_to_buffer())
	f.close()
	return true

func stocked(grid:Image)->bool:
	if not grid or grid.get_size()!=Vector2i(1280,256*ROWS):return false
	for i in Kit.COUNT:
		var region:=Rect2i((i%5)*256,int(i/5)*256,256,256)
		var used:=grid.get_region(region).get_used_rect()
		if used.get_area()<1000 or used.size.x>=256 or used.size.y>=256:
			printerr("Icon ",i," missing or clipped ",used)
			return false
	return true

func run()->void:
	var args:=OS.get_cmdline_user_args()
	var meshes:bool="--bake" in args
	var writing:bool=meshes or "--icons" in args
	if not "--temporary" in args or (writing and DisplayServer.get_name()=="headless"):
		reject("Use the protected runner with isolated rendering for a bake");return
	if meshes:
		for path in [DIR+"author.gd","res://tests/woodcraft.gd","res://addons/addon_places/kits/woodcraft.gd"]:
			if not FileAccess.file_exists(path+".uid"):
				var uid:=FileAccess.open(path+".uid",FileAccess.WRITE)
				uid.store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
				uid.close()
		var img:=Image.new()
		if img.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR+"art/smoke.png"))!=OK:
			reject("Missing source sheet");return
		img.generate_mipmaps()
		var sheet:=ImageTexture.create_from_image(img)
		if ResourceSaver.save(sheet,STOCK,ResourceSaver.FLAG_COMPRESS)!=OK:
			reject("Texture publication");return
		var rock:=Image.new()
		if rock.load_png_from_buffer(FileAccess.get_file_as_bytes(Kit.TRIM_SOURCE))!=OK:
			reject("Missing dressed stone source");return
		rock.generate_mipmaps()
		if ResourceSaver.save(ImageTexture.create_from_image(rock),Kit.TRIM,ResourceSaver.FLAG_COMPRESS)!=OK:
			reject("Stone publication");return
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR+"models"))
	if not FileAccess.file_exists(STOCK):reject("Bake the texture");return
	var stock:=load(STOCK) as Texture2D
	var kit:=Kit.new()
	var stone:=load(Kit.TRIM) as Texture2D
	if not stone:reject("Bake the stone");return
	kit.construct(stock,stone)
	var manifest:={"schema":1,"id":Kit.ID,"name":"Woodcraft","name_prefix":"Woodcraft ",
		"asset_license":"CC0-1.0","code_license":"0BSD","version":"1.1.0","objects":kit.rows}
	if kit.rows.size()!=Kit.COUNT or kit.library.size()!=Kit.COUNT or not Packs.validate(manifest,"woodcraft").is_empty():
		reject("Invalid part set or manifest");return
	var faces:=0
	var parts:=0
	for row in kit.rows:
		var path:String=DIR+"models/"+row.id+".tres"
		var mesh:Mesh=kit.library[row.id]
		if meshes and ResourceSaver.save(mesh,path)!=OK:reject("Save "+row.id);return
		var copy:=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE) as Mesh
		if not copy or not copy.get_aabb().is_equal_approx(mesh.get_aabb()) or copy.get_surface_count()!=mesh.get_surface_count():
			reject("Incorrect mesh "+row.id);return
		var boxes:Array=copy.get_meta("collision_boxes",[])
		if boxes.is_empty() or boxes.size()!=mesh.get_meta("collision_boxes").size():
			reject("Collision "+row.id);return
		for i in boxes.size():
			if not boxes[i].is_equal_approx(mesh.get_meta("collision_boxes")[i]):reject("Bad proxy "+row.id);return
		parts+=boxes.size()
		for i in mesh.get_surface_count():
			var a:Array=copy.surface_get_arrays(i)
			var b:Array=mesh.surface_get_arrays(i)
			if a[Mesh.ARRAY_VERTEX]!=b[Mesh.ARRAY_VERTEX] or a[Mesh.ARRAY_INDEX]!=b[Mesh.ARRAY_INDEX] or a[Mesh.ARRAY_TEX_UV]!=b[Mesh.ARRAY_TEX_UV]:
				reject("Mesh attributes "+row.id);return
			faces+=int(a[Mesh.ARRAY_INDEX].size()/3)
			var mat:=copy.surface_get_material(i) as StandardMaterial3D
			var ref:=mesh.surface_get_material(i) as StandardMaterial3D
			if not mat or mat.albedo_texture!=ref.albedo_texture or (mat.albedo_texture and mat.albedo_texture.resource_path not in [STOCK,Kit.TRIM]):
				reject("Unshared surface "+row.id);return
	if writing:
		if not await icons(kit):reject("Icon atlas");return
	if meshes:
		var file:=FileAccess.open(DIR+"pack.json",FileAccess.WRITE)
		if not file:reject("Manifest");return
		file.store_string(JSON.stringify(manifest,"  ")+"\n")
		file.close()
	var grid:=Image.new()
	if grid.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR+"icons.trtex"))!=OK or not stocked(grid):reject("Empty inventory cells");return
	if FileAccess.get_file_as_string(DIR+"pack.json")!=JSON.stringify(manifest,"  ")+"\n":
		reject("Manifest no longer matches the source");return
	if not Packs.discover():reject(str(Packs.errors));return
	for row in kit.rows:
		var key:String="packs/woodcraft/"+row.id+"/v1"
		if not Packs.objects.has(key) or Packs.by_item.get(row.item,{}).get("key")!=key or not Packs.icon(row.item):
			reject("Missing stock identity "+key);return
	if not writing:
		const Published=preload("res://addons/tf_content/asset_library.gd")
		if Published.role("pack.woodcraft","manifest")!=DIR+"pack.json":reject("Missing published manifest");return
		if Published.role("pack.woodcraft","stone")!=Kit.TRIM:reject("Missing published masonry");return
		for row in kit.rows:
			if Published.role("pack.woodcraft",row.id)!=DIR+"models/"+row.id+".tres":reject("Missing role "+row.id);return
	print("WOODCRAFT PASS parts=",kit.rows.size()," triangles=",faces," proxies=",parts," peak=",OS.get_static_memory_peak_usage())
	quit(0)
