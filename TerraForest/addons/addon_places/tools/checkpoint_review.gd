# SPDX-License-Identifier: 0BSD
extends RefCounted
## Load the same game scene at a pre-library checkpoint without copying the
## world, opening a player slot, regenerating content or saving changes.
const Session=preload("res://addons/world_runtime/session_options.gd")
const Review=preload("site_review.gd")
const Travel=preload("route_review.gd")

var tree:SceneTree
var game:Node
var report:Dictionary
var entry:Dictionary
var request:Dictionary
var site_frame:Transform3D

func check(ok:bool,reason:String)->bool:
	return tree.check(ok,reason)

func run(owner:SceneTree)->void:
	tree=owner
	entry=tree.entry
	report=tree.report
	request=tree.request
	var fixture:Dictionary=request.checkpoint
	var folder:String=ProjectSettings.globalize_path("res://"+fixture.region)
	if not check(fixture.region.begins_with(".build/yew_banks/") and
			FileAccess.get_sha256(folder+"/region.trw")==fixture.archive and
			FileAccess.get_sha256(folder+"/region.trw.regions/catalog.tfrc")==fixture.index,
			"verified regional checkpoint"):return
	Session.set_arguments(PackedStringArray(["--temporary","--snapshot-readonly","--world-slot=region",
		"--world-generator="+str(int(request.generator)),"--world-seed="+str(int(request.seed)),
		"--no-derived-cache","--no-audio","--ground-cover","--gameplay-construction",
		"--actors","--vehicle-fleet"]),true)
	tree.root.content_scale_size=Vector2i(1920,1080)
	tree.root.size=Vector2i(1920,1080)
	var gate:=Review.point(fixture.marker)
	var packed:PackedScene=load("res://demo/world.tscn")
	if not check(packed!=null,"checkpoint scene"):return
	game=packed.instantiate()
	game.temporary_world=true
	game.terrain.storage_directory=folder
	game._initial_generation_spawn=gate+Vector3(4,0,0)
	game.max_fps=60
	game.background_fps=60
	tree.root.add_child(game)
	await settled(gate)
	game.shutdown_requested=true
	check(await game.terrain.shutdown_after_edits(),"close read-only checkpoint")
	game.free()
	await tree.process_frame
	check(FileAccess.get_sha256(folder+"/region.trw")==fixture.archive and
			FileAccess.get_sha256(folder+"/region.trw.regions/catalog.tfrc")==fixture.index,
			"region and catalogue unchanged")

func settled(gate:Vector3)->void:
	var until:=Time.get_ticks_msec()+360000
	while Time.get_ticks_msec()<until:
		await tree.process_frame
		if game.shutdown_requested or not game.terrain.snapshot_restore_ok:break
		if game.startup_complete and game.terrain.world_ready and not game.loading_active and not game.needs_floor_spawn:break
	if not check(game.startup_complete and game.terrain.world_ready and game.terrain.snapshot_restore_ok
			and game.terrain.backend.readonly_snapshot and game.terrain.backend.world_generator==int(request.generator)
			and not game.loading_active and not game.needs_floor_spawn and not game.shutdown_requested,
			"checkpoint restore "+str(game.terrain.latest_error)):return
	game.session_menu.set_open(false)
	if not check(game.generated_region.store.get_place_position(entry.marker).is_equal_approx(gate),"same entrance"):return
	var garden:Node3D=game.ground_cover.get_node_or_null(entry.key.to_pascal_case()+"Grounds")
	if not check(garden!=null,"checkpoint grounds"):return
	until=Time.get_ticks_msec()+90000
	while Time.get_ticks_msec()<until and not garden.ready_for_view:await tree.process_frame
	if not check(garden.ready_for_view and garden.placed>0,"checkpoint landscaping"):return
	site_frame=garden.frame
	if not check((site_frame*Vector3(0,0,entry.site.PROFILE[7])).distance_to(gate)<.02,"site coordinates"):return
	report.models=game.structures.model_collections().size()
	report.instances={}
	report.props=0
	for kind:String in entry.site.KEYS:
		var id:String=entry.key+"/"+kind+"/v1"
		var collection:Node3D=game.structures.model(id)
		if not check(collection!=null,"checkpoint model "+id):return
		var ids:PackedInt64Array=collection.get_ids()
		report.instances[kind]=Array(ids)
		report.props+=ids.size()
	report.horizon=game.structures.model_horizon_stats()
	if not check(report.horizon.active and report.horizon.ready and report.props==int(request.checkpoint.props),
			"streamed records and prop populations"):return
	print("PLACES REPLAY ",request.checkpoint.phase," ",report.props," objects ",garden.placed," plants")
	await Travel.run(self,garden)
