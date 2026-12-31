# SPDX-License-Identifier: 0BSD
# Inspect a freshly imported survivor in isolation. No lab character, preview
# adjustments, weapon alignment or input actions participate in this playback.
extends SceneTree

const Snapshot=preload("../lab_survivor/snapshot.gd")
const Reader=preload("../lab_survivor/fitted.gd")
const CANDIDATE="res://.build/survivor_hand_release/survivor.glb"

var receipt:=""
var checks:=0
var failures:=0
var stage:=SubViewport.new()

func _initialize()->void:
	call_deferred("run")

func check(success:bool,what:String)->void:
	checks+=1
	if success:return
	if failures<12:print("FAIL ",what)
	failures+=1

func save_sheet(name:String,img:Image,limit:int)->void:
	var bytes:=img.save_jpg_to_buffer(.91)
	if bytes.size()>limit*1024:bytes=img.save_jpg_to_buffer(.78)
	check(bytes.size()<=limit*1024,"capture cap "+name)
	if failures:return
	var file:=FileAccess.open(receipt.path_join(name+".jpg"),FileAccess.WRITE)
	check(file!=null and file.store_buffer(bytes),"save "+name)
	if file:file.close()

func playback(source:String,capture:bool)->void:
	var bytes:=FileAccess.get_file_as_bytes(source)
	var job:=Snapshot.new()
	job.suite=self
	check(job.hand_source(bytes),"read authored hands for subsequent captures")
	job.fitted=job.authored
	if failures:return
	check(job.blob==job.fitted.blob.slice(0,job.blob.size()),"motion capture preserves the authored block")
	job.info=job.fitted.data.duplicate()
	job.info.performance=job.fitted.performance
	job.blob=job.fitted.blob
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	check(doc.append_from_buffer(bytes,"",state)==OK,"self-contained GLB")
	if failures:return
	print("ITEM disk ",Reader.Packet.digest(bytes))
	bytes=PackedByteArray()
	job.actor=doc.generate_scene(state,60.,false,false) as Node3D
	check(job.actor!=null,"scene")
	if failures:return
	stage.add_child(job.actor)
	var skeletons:=job.actor.find_children("*","Skeleton3D",true,false)
	check(skeletons.size()==1,"unique skeleton")
	if failures:return
	var skeleton:Skeleton3D=skeletons.front()
	check(skeleton.get_bone_count()==57,"57 imported joints")
	# Compare imported binds against the saved rest skeleton, independently
	# of the skin's joint numbering and of the gameplay scene.
	var reference:=Skeleton3D.new()
	for joint in job.info.bones:
		var i:=reference.add_bone(joint[0])
		reference.set_bone_parent(i,int(joint[1]))
		reference.set_bone_rest(i,Transform3D(Basis.IDENTITY,Vector3(joint[2],joint[3],joint[4])))
	job.rig=reference
	var weighted:={}
	for part in job.actor.find_children("*","MeshInstance3D",true,false):
		if not part.skin:continue
		check(part.get_node(part.skeleton)==skeleton,"same imported rig")
		job.inspect_skin(skeleton,part.skin)
		for surface in part.mesh.get_surface_count():
			var a:Array=part.mesh.surface_get_arrays(surface)
			var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
			var bones:PackedInt32Array=a[Mesh.ARRAY_BONES]
			for j in a[Mesh.ARRAY_VERTEX].size():
				var total:=0.
				for i in range(4*j,4*j+4):
					total+=weights[i]
					if weights[i]>0.:weighted[bones[i]]=true
				check(absf(total-1.)<.0002,"weights normalised")
	reference.free()
	check(weighted.size()==56,"all deform bones")
	var player:=job.actor.get_node_or_null("AnimationPlayer") as AnimationPlayer
	check(player!=null and player.get_animation_list().size()==133,"full clip set")
	if failures:return
	player.speed_scale=0.
	job.check_body(player)
	job.check_performance(player)
	if failures or not capture:return
	var lens:=Camera3D.new()
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	lens.far=10.
	lens.environment=Environment.new()
	lens.environment.background_mode=Environment.BG_COLOR
	lens.environment.background_color=Color(.18,.21,.23)
	lens.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	lens.environment.ambient_light_color=Color.WHITE
	lens.environment.ambient_light_energy=.53
	stage.add_child(lens)
	lens.current=true
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-46.,138.,0.)
	light.light_energy=.84
	stage.add_child(light)
	save_sheet("imported",await job.pairs(lens,player),530)
	save_sheet("body",await job.actions(lens,player),580)
	save_sheet("first",await job.optical(lens,player,["Punch","Shove","PickWide","AxeChop","ShovelDig","Scoop","Use214","Use229"]),970)

func run()->void:
	var args:=OS.get_cmdline_user_args()
	var source:=Reader.CURRENT
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):receipt=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--hand-glb="):source=arg.trim_prefix("--hand-glb=")
	var staged:="--roundtrip" in args
	root.add_child(stage)
	if receipt=="" or not "--temporary" in args or (not staged and not "--published" in args) \
			or source!=(CANDIDATE if staged else Reader.CURRENT):
		quit(2)
		return
	stage.size=Vector2i(336,320)
	stage.own_world_3d=true
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await playback(source,staged)
	print("CONTROL ",checks," checks, ",failures," failures")
	if failures==0:print("CONTROL PASS")
	quit(1 if failures else 0)
