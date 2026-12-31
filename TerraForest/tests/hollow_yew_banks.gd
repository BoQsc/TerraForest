# SPDX-License-Identifier: 0BSD
extends "hollow_yew_game.gd"
# Private test switches affect only the reviewed process. An existing TRW
# is never opened for writing, even when producing a second archive.
const BANK_ROOT:="res://.build/yew_banks/"
const FRAME:=Transform3D(Basis(Vector3(0,0,-1),Vector3.UP,Vector3.RIGHT),Vector3(1767,50,1011))
var mode:=""
var work:=""
var bank_world:=""
var pairs:=PackedStringArray()
var codec:Script
var review:Script
var core:RefCounted

func checkpoint()->String:
	return FOLDER if bank_world.is_empty() else BANK_ROOT+bank_world

func mount(_with_site:bool=true)->bool:
	var paths:Array[String]=["world_runtime/world_runtime","player_runtime/player_runtime","structures/structures"]
	if mode in ["places","survey","grade","after","measure","bankcost","expedition","fullgrade","walk","newroute"]:
		paths.append("volumetric_terrain/terrain_core")
	for addon in paths:
		var path:="res://addons/"+addon+".gdextension"
		if GDExtensionManager.is_extension_loaded(path):
			if not check(GDExtensionManager.unload_extension(path)==GDExtensionManager.LOAD_STATUS_OK,"private detach "+addon):return false
	if not check(ProjectSettings.load_resource_pack(work+"/bindings.zip",true),"private bank bindings"):return false
	paths.reverse()
	for addon in paths:
		var path:="res://addons/"+addon+".gdextension"
		var descriptor:=FileAccess.get_file_as_string(path)
		if not check(descriptor.contains("res://.build/"),"private "+addon):return false
		if not check(GDExtensionManager.load_extension(path)==GDExtensionManager.LOAD_STATUS_OK,"load "+addon):return false
	if mode!="places":target=load(SITE)
	review=load("res://addons/addon_places/tools/site_review.gd")
	codec=load("res://addons/volumetric_terrain/mesh_codec.gd")
	return mode=="places" or check(target!=null and target.ENABLED,"private candidate only")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--banks="):mode=arg.get_slice("=",1)
		if arg.begins_with("--bank-world="):bank_world=arg.get_slice("=",1)
		if arg.begins_with("--bank-pairs="):pairs=arg.get_slice("=",1).split(",")
		if arg.begins_with("--check-evidence-dir="):output=arg.get_slice("=",1)
	var stamp:=output.get_file()
	work=BANK_ROOT+stamp
	if stamp.length()!=22 or not FileAccess.file_exists(work+"/owner.json") or not args.has("--temporary") or not args.has("--yew-readonly"):
		quit(2)
		return
	report.mode=mode
	for path:String in [get_script().resource_path,"res://addons/addon_places/runtime/registry.gd",
			"res://addons/addon_places/runtime/world_index.gd","res://addons/addon_places/runtime/recipe.gd",
			"res://addons/addon_places/runtime/roadside.gdshaderinc",
			"res://addons/addon_places/runtime/landscape.gd","res://addons/addon_places/tools/site_review.gd",
			"res://addons/addon_places/tools/verify_sites.gd","res://addons/addon_places/tools/route_capture.gd",
			"res://addons/addon_places/tools/planting.gd",
			"res://addons/addon_places/next/hollow_yew/planting.gd"]:
		if FileAccess.file_exists(path) and not FileAccess.file_exists(path+".uid"):
			FileAccess.open(path+".uid",FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	if mode in ["control","before","after","measure","walk","oldroute","newroute"]:
		var protected_mode:=DisplayServer.get_name()=="headless" if mode=="walk" else args.has("--isolated-render")
		if not protected_mode or (not bank_world.is_empty() and (bank_world.length()!=22 or bank_world!=bank_world.get_file())):
			quit(2)
			return
		await super.run()
		return
	if mode not in ["places","original","grade","survey","basecost","bankcost","expedition","fullbase","fullgrade"] or DisplayServer.get_name()!="headless" or not mount():
		quit(2)
		return
	if mode in ["expedition","fullbase","fullgrade"]:
		await generate_expedition(args)
		finish_cost()
		return
	if mode in ["basecost","bankcost"]:
		grade_cost()
		finish_cost()
		return
	if mode in ["survey","grade"]:validate_planting()
	var launch:Script=load("res://addons/world_runtime/session_options.gd")
	launch.set_arguments(PackedStringArray(["--temporary","--no-derived-cache","--no-audio"]),true)
	var experiment:Script=load("res://tests/hollow_yew_native.gd")
	var host:Node=experiment.Host.new()
	root.add_child(host)
	host.add_child(host.terrain)
	host.structures.collision_only=true
	host.structures.generation_only=true
	var services:Script=load("res://addons/world_runtime/world_services.gd")
	var catalog:Dictionary=await services.prepare_catalog(host,host.structures,null,PROJECT+"scene_review/no_mods.cfg",
		func(_stage:String):await process_frame,
		func()->bool:
			host.doors.collection=host.structures.model("architecture/wooden_door/v1")
			return host.doors.collection!=null)
	if check(catalog.structures_ready and host.structures.seal(),"world catalog"):
		if mode=="places":await pipeline(host)
		else:await generate(host)
	host.free()
	await process_frame
	finish_cost()

func finish_cost()->void:
	report.peak=OS.get_static_memory_peak_usage()
	report.failures=failures
	FileAccess.open(output.path_join("results.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	if not failures:print("HOLLOW YEW BANK PLAN PASS")
	quit(int(failures!=0))

func measured_thread(meter:RefCounted)->PackedInt64Array:
	return meter.thread_work()

func grade_cost()->void:
	# The full planning run already checks every ordinary command, building
	# and affected mesh. Isolate the site's stamps on the pristine field
	# here, to avoid charging the other 6,339 operations to the entrance.
	var ops:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	if not check(meter!=null and meter.has_method("thread_work"),"thread counter"):return
	var seed_cmd:PackedByteArray=codec.command(6,[1703,35])
	var start_mem:=memory()
	core=ClassDB.instantiate("TerrainCore")
	if not check(codec.reply_ok(core.execute(seed_cmd)),"seed"):return
	var inputs:=PackedVector3Array([Vector3(1767,3,1010)])
	var plan:Dictionary=target.plan(core,target.asset(),inputs,[])
	if not check(plan.ok and plan.origin==Vector3i(1767,50,1010) and plan.rotation==3,"survey exact site"):return
	var ordered:Array=ops.compile(plan.segments,[])
	if mode=="bankcost":
		var planner:Script=load("res://addons/world_runtime/custom_world_plan.gd")
		var options:Script=load("res://addons/world_runtime/world_recipe.gd")
		var region:Dictionary=planner.build(1703,35,options.DEFAULTS,"",0,null,false,[],{})
		if not check(region.get("ok",false) and region.get("placed_sites",{}).has("place.next.hollow_yew"),"live grade workload"):return
		var site:Dictionary=region.placed_sites["place.next.hollow_yew"]
		if not check(site.edits==60 and site.origin==plan.origin and site.rotation==plan.rotation,"matching approach"):return
		var applied:Array=ops.compile(region.works.segments.slice(-site.edits),[])
		if not check(applied.size()==60 and applied[2].decode_u32(48)==19,"actual roadside commands"):return
		var without_verge:=applied.duplicate()
		without_verge.remove_at(2)
		if not check(without_verge==ordered,"only the road landing is additional"):return
		ordered=applied
	if not check(ordered.size()==(59 if mode=="basecost" else 60),"grade workload"):return
	report.packet_digest=sha(var_to_bytes(ordered))
	var packet_path:=output.path_join("packets.bin")
	var stream:=FileAccess.open(packet_path,FileAccess.WRITE)
	for packet:PackedByteArray in ordered:
		stream.store_32(packet.size())
		stream.store_buffer(packet)
	stream.close()
	report.packet_file=FileAccess.get_sha256(packet_path)
	report.commands=ordered.size()
	report.samples=[]
	report.before=start_mem
	if mode=="bankcost":
		check_verge()
		var valid:PackedByteArray=ordered[0]
		if not check(valid.size()==56 and valid.decode_u32(52)==0x4b4e4142 and ordered[1].size()==56,"bank packet"):return
		var initial:PackedByteArray=core.execute(codec.command(4))
		# Neither malformed command 28 extensions nor invalid mixed phases
		# may mutate the terrain or be accepted as legacy road profiles.
		for change:Array in [[52,0],[48,7],[48,1],[48,17],[48,23],[40,4],[36,0],[44,0],[44,0x41100000],[20,0x42000000]]:
			var bad:=valid.duplicate()
			bad.encode_u32(change[0],change[1])
			check(not codec.reply_ok(core.execute(bad)),"reject malformed packet "+str(change))
		for key:String in ["cut_only","arched","coefficients"]:
			var incompatible:Dictionary=plan.segments[0].duplicate()
			incompatible[key]=true
			check(ops.compile([incompatible],[]).is_empty(),"reject incompatible "+key)
		var truncated:=valid.slice(0,51)
		check(not codec.reply_ok(core.execute(truncated)) and core.execute(codec.command(4))==initial,"unchanged after bad command")
	var reference:=PackedByteArray()
	var timers:=PackedInt64Array()
	# Keep cold separately. Each repetition has a fresh core, identical
	# commands and no shared mutation. Cloning and hashing are off the timer.
	for i in 25:
		core=ClassDB.instantiate("TerrainCore")
		if not check(codec.reply_ok(core.execute(seed_cmd)),"fresh field"):return
		var used:=OS.get_static_memory_usage()
		var before:=measured_thread(meter)
		var elapsed:=Time.get_ticks_usec()
		var stamp:Dictionary=core.bake_generated_earthworks(ordered)
		elapsed=Time.get_ticks_usec()-elapsed
		var after:=measured_thread(meter)
		var delta:=OS.get_static_memory_usage()-used
		if not check(stamp.ok and stamp.completed==ordered.size(),"bank replay"):return
		var raw:PackedByteArray=core.execute(codec.command(4)).slice(12)
		if i==0:reference=raw
		if not check(raw==reference,"bank replay determinism"):return
		report.samples.append({"us":elapsed,"thread_cycles":after[0]-before[0],"thread_cpu_us":after[1]-before[1],"worker_ms":stamp.worker_ms,"godot_delta":delta})
		timers.append(elapsed)
	report.after=memory()
	report.terrain=sha(reference)
	report.bytes=reference.size()
	report.pages=reference.decode_u32(12)
	timers.sort()
	print("BANK WORK ",report.commands," edits, median ",timers[12]," us, pages ",report.pages)
	# Exercise the game's mutable in-memory brush after generation and verify
	# a separate core can restore each state with no file or player slot.
	var p:=FRAME*Vector3(5,0,23)
	var old_height:=bank_height(core,p)
	var cut:PackedByteArray=core.execute(codec.brush(p+Vector3.UP*old_height,p+Vector3.UP*old_height,1.42,0,false,1))
	if not check(codec.reply_ok(cut) and cut.decode_u32(16)>0,"bank dig"):return
	var new_height:=bank_height(core,p)
	var dug:PackedByteArray=core.execute(codec.command(4)).slice(12)
	check(dug!=reference and old_height-new_height>1.0,"bank dig geometry")
	for raw:PackedByteArray in [dug,reference]:
		var restored:RefCounted=ClassDB.instantiate("TerrainCore")
		var packet:PackedByteArray=codec.command(5)
		packet.append_array(raw)
		check(codec.reply_ok(restored.execute(packet)),"bank import")
		check(restored.execute(codec.command(4)).slice(12)==raw,"bank round trip")
		check(is_equal_approx(bank_height(restored,p),new_height if raw==dug else old_height),"restored contact")
	report.dig=[old_height,new_height]
	check_headings()

# Verify the existing three placement seeds and all four half-cell pivots.
# This is outside the seed-1703 timing window. The slope here is a sampled
# height difference, separate from the collision-triangle measurements.
func check_headings()->void:
	var ops:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
	var house:Resource=target.asset()
	var rows:=[]
	for input_seed in review.recipe(target).seeds:
		var seed_id:=int(input_seed)
		for turn in 4:
			var field:RefCounted=ClassDB.instantiate("TerrainCore")
			if not check(codec.reply_ok(field.execute(codec.command(6,[seed_id,19]))),"heading seed"):return
			var pool:=PackedVector3Array()
			for x in [736,984,1224,620,1140,890,1360,460]:
				for z in [1220,680,1060,875,1470,530,1140,760]:
					pool.append(Vector3(x,turn,z))
			var plan:Dictionary=target.plan(field,house,pool,[])
			if not check(plan.ok and plan.rotation==turn,"heading site "+str([seed_id,turn])):return
			var packets:Array=ops.compile(plan.segments,[])
			var outcome:Dictionary=field.bake_generated_earthworks(packets)
			if not check(packets.size()==plan.segments.size() and packets.size()>11 and outcome.ok and outcome.completed==packets.size(),"heading edits "+str([seed_id,turn,packets.size(),outcome])):return
			var sampled:Dictionary=review.deck(field,review.frame(plan),target.PROFILE)
			if not check(sampled.ok,"approach height probes"):return
			var deck:float=sampled.flat
			var row:=[seed_id,turn,str(plan.origin),sampled.probes,deck,sampled.slope,sampled.bank,packets.size()]
			rows.append(row)
			if mode=="bankcost":check(deck<.02,"level drive "+str(row))
	report.headings=rows
	print("BANK HEADINGS ",rows.size()," x 1271 rays")

func bank_height(field:RefCounted,p:Vector3)->float:
	var h:float=review.height(field,p)
	if not check(is_finite(h),"contact on bank"):return INF
	return h

func sha(data:PackedByteArray)->String:
	var ctx:=HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish().hex_encode()

func check_verge()->void:
	var author:Script=load("res://addons/addon_places/tools/compile_yew_planting.gd")
	var old:Resource=author.new().bake()
	var verge_sheet:Resource=author.new().bake(true)
	var layout:RefCounted=ClassDB.instantiate("NativePlaceGrounds")
	var roots:PackedVector3Array=layout.configure(FRAME,verge_sheet)
	var a:PackedVector3Array=old.get_meta("positions")
	var b:PackedVector3Array=verge_sheet.get_meta("positions")
	for key:StringName in old.get_meta_list():
		if key!=&"positions":check(old.get_meta(key)==verge_sheet.get_meta(key),"unaltered plant species and pose")
	if not check(roots.size()==1859 and b.size()==a.size(),"all verge candidates"):return
	var moved:=0
	var farthest:=0.0
	for i in a.size():
		if a[i]==b[i]:continue
		moved+=1
		farthest=maxf(farthest,a[i].distance_to(b[i]))
		check(a[i].z>17.2 and b[i].z>17.2 and absf(b[i].x)>=2.38 and absf(b[i].x)<18.0 and b[i].z<32.0,"entrance-only planting")
	var path:=output.path_join("verge.res")
	check(ResourceSaver.save(verge_sheet,path,ResourceSaver.FLAG_COMPRESS)==OK,"save authored planting")
	report.verge={"count":moved,"distance":farthest,"digest":sha(roots.to_byte_array()),"sha256":FileAccess.get_sha256(path)}
	print("BANK VERGE ",report.verge)

func validate_planting()->void:
	var path:="res://addons/addon_places/tools/compile_yew_planting.gd"
	var baker:Script=load(path)
	if not check(baker!=null,"authoring recipe"):return
	if not FileAccess.file_exists(path+".uid"):
		FileAccess.open(path+".uid",FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	var instance:RefCounted=baker.new()
	var sheet:Resource=instance.bake(true)
	var repeat:Resource=instance.bake(true)
	for key:StringName in sheet.get_meta_list():check(repeat.get_meta(key)==sheet.get_meta(key),"repeat bake "+str(key))
	var layout:RefCounted=ClassDB.instantiate("NativePlaceGrounds")
	var roots:PackedVector3Array=layout.configure(FRAME,sheet)
	var digest:=sha(roots.to_byte_array())
	if not check(roots.size()==1859 and digest=="3f362f9451017a7bab81a8768f3e22a3fc1f5ed90024a74809d1cc9ab2f81631","plant locations "+digest):return
	var stored:String=target.PATH+"planting.res"
	if FileAccess.file_exists(stored):
		var baked:Resource=load(stored)
		for key:StringName in sheet.get_meta_list():check(baked.get_meta(key)==sheet.get_meta(key),"plant recipe "+str(key))
	else:
		stored=output.path_join("planting.res")
		check(ResourceSaver.save(sheet,stored,ResourceSaver.FLAG_COMPRESS)==OK,"bounded layout")
	report.layout={"digest":digest,"sheet":FileAccess.get_sha256(stored),"samples":0,"batches":0}
	# Exercise the exact contact path on a flat field, with no exclusions.
	for attempt in 40:
		var positions:PackedVector3Array=layout.samples()
		if positions.is_empty():break
		check(positions.size()<=512,"bounded root samples")
		report.layout.samples+=positions.size()
		report.layout.batches+=1
		var field:=PackedFloat32Array()
		for q:Vector3 in positions:field.append(q.y-FRAME.origin.y)
		var contacts:Array=layout.contact(field)
		var masks:=PackedByteArray()
		masks.resize(contacts.size())
		check(layout.accept(masks,masks,masks)>0,"contact advancement")
	var n:=0
	var draws:Dictionary=layout.batches()
	for kind:int in draws:n+=draws[kind].size()/12
	check(n==1859 and draws.size()==7,"contact placements")
	layout.restart()
	check(layout.batches().is_empty(),"clear contact output")
	var batch:PackedVector3Array=layout.samples()
	check(layout.contact(PackedFloat32Array([0])).is_empty() and layout.accept(PackedByteArray(),PackedByteArray(),PackedByteArray())<0 and batch==layout.samples(),"reject stale results")
	print("BANK LAYOUT ",report.layout)

func generate(host:Node)->void:
	var planner:Script=load("res://addons/world_runtime/custom_world_plan.gd")
	var options:Script=load("res://addons/world_runtime/world_recipe.gd")
	var task:Script=load("res://addons/world_runtime/generate_world_task.gd")
	var context:={}
	report.start=memory()
	var started:=Time.get_ticks_usec()
	var plan:Dictionary=planner.build(1703,35,options.DEFAULTS,"",0,null,false,[],context)
	report.planner_us=Time.get_ticks_usec()-started
	if not check(plan.get("ok",false) and plan.get("placed_sites",{}).has("place.next.hollow_yew"),"expedition "+str(plan.get("reason",""))):return
	var site:Dictionary=plan.placed_sites["place.next.hollow_yew"]
	if not check(site.entrance.is_equal_approx(GATE) and site.rotation==3 and site.max_cut<=3.0 and site.max_fill<=2.0,"survey and gate"):return
	report.site=site
	report.plan_digest=plan.plan_digest
	var homes:Array=[]
	for district:Dictionary in plan.sites:homes.append_array(district.lots)
	var lots:Array=task.building_publication(homes,plan)
	if not check(lots.size()==51 and lots[-1].label=="Hollow Yew","51 lots"):return
	var ops:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
	var packets:Array=ops.compile(plan.works.segments,plan.material_deposits)
	report.commands=packets.size()
	# Inspect the actual nearest road. The published centreline is
	# independent of the width and shoulder used by the grading commands.
	report.street=[]
	for piece:Dictionary in plan.works.segments:
		if int(piece.get("material",0))!=4:continue
		var distance:=Geometry3D.get_closest_point_to_segment(FRAME*Vector3(0,-2,49),piece.start,piece.finish).distance_to(FRAME*Vector3(0,-2,49))
		if distance>12:continue
		var street:=[piece.start,piece.finish,piece.half_width,piece.shoulder,piece.depth,piece.clearance,piece.get("curve_index",-1)]
		if piece.has("coefficients"):
			var ix:=int(piece.curve_index)*4
			street.append(piece.coefficients.slice(ix,ix+4))
		report.street.append(street)
	for street:Array in report.street:print("BANK STREET ",street)
	var site_packets:Array=ops.compile(plan.works.segments.slice(-site.edits),[])
	report.grade_digest=sha(var_to_bytes(site_packets))
	var crossing:bool=site.edits==60
	if crossing:
		report.lip=plan.works.segments[-1]
		print("BANK LIP ",report.lip)
		if not check(site_packets[2].size()==56 and site_packets[2].decode_u32(48)==19,"bounded road landing"):return
	if not check(packets.size()==6339+site.edits and site.edits==(59 if mode=="original" else 60),"complete grading and minerals"):return
	var ordinary:Array=ops.compile(plan.works.segments.slice(0,plan.works.segments.size()-site.edits),[])
	report.ordinary=sha(var_to_bytes(ordinary))
	report.packet_digest=sha(var_to_bytes(packets))
	report.command_bytes=var_to_bytes(packets).size()
	if mode in ["original","survey"]:
		# The native meter consumes the actual ordered packets, including
		# all neighbouring road/soil supports and final mineral deposits.
		var path:=ProjectSettings.globalize_path(work+"/regional.bin")
		if not check(report.command_bytes<=2*1024*1024 and not FileAccess.file_exists(path),"bounded command capture"):return
		var stream:=FileAccess.open(path,FileAccess.WRITE)
		for packet:PackedByteArray in packets:
			stream.store_32(packet.size())
			stream.store_buffer(packet)
		stream.close()
		report.regional=FileAccess.get_sha256(path)
	core=context.core
	print("BANK PLAN ",report.site," ",report.planner_us)
	report.pre_bake=memory()
	started=Time.get_ticks_usec()
	var baked:Dictionary=core.bake_generated_earthworks(packets)
	report.bake_us=Time.get_ticks_usec()-started
	report.bake=baked
	report.post_bake=memory()
	if not check(baked.ok and baked.completed==packets.size(),"native bake "+str(baked)):return
	host.terrain.backend.native=core
	host.terrain.density_revision=core.execute(codec.command(0)).decode_u32(12)
	var publisher:RefCounted=ClassDB.instantiate("NativeGenerationBuildings")
	if not check(publisher.start(host,lots),"native admission"):return
	while not publisher.advance():await process_frame
	var result:Dictionary=publisher.get_result()
	if not check(result.ok and result.buildings==lots.size(),"all buildings "+str(result.reason)):return
	report.placement=result.profile
	report.footprint=result.checks[-1]
	report.buildings=result.buildings
	report.cells=result.cells
	report.published=sha(host.structures.capture_snapshot())
	check(result.cells==84573 and report.footprint.get("soil_cover",0)==2640,"roof soil and cells")
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var saved:Dictionary=archive.decode(FileAccess.get_file_as_bytes(FOLDER+"/region.trw"))
	if not check(saved.ok,"baseline checkpoint integrity"):return
	var parts:Dictionary=saved.sections
	var region:RefCounted=ClassDB.instantiate("NativeGeneratedRegion")
	if not check(region.set_plan(1703,35,plan.navigation.places,plan.navigation.roads) and region.capture_snapshot()==parts.generated_region,"unchanged roads and marker"):return
	var field:PackedByteArray=core.execute(codec.command(4)).slice(12)
	report.terrain=sha(field)
	report.structure=sha(parts.structures)
	report.density_size=field.size()
	print("BANK BAKE ",report.bake_us," ",report.terrain)
	compare_fields(parts.terrain,field)
	var epoch:int=core.execute(codec.command(13)).decode_u32(12)
	sample_banks(epoch)
	await mesh_check(epoch)
	if mode=="original":check(field==parts.terrain,"original generator reproduces the pinned field")
	if mode=="grade" and not failures:
		# Only the field is allowed to change. Reuse the published, inline
		# cemetery, navigation and recipe sections for matched gameplay.
		parts.terrain=field
		var raw:PackedByteArray=archive.encode(parts)
		var filename:=ProjectSettings.globalize_path(work+"/region.trw")
		if not check(not raw.is_empty() and raw.size()<=41*1024*1024 and not FileAccess.file_exists(filename),"bounded new fixture"):return
		if not check(archive.acquire(filename),"private fixture lease"):return
		check(archive.publish(filename,raw)==OK,"fixture publication")
		archive.release()
		report.file_sha256=sha(raw)
		report.archive_size=raw.size()
		bank_world=work.get_file()
		prepare_region_index()

func compare_fields(a:PackedByteArray,b:PackedByteArray)->void:
	var by_page:={}
	var changes:=0
	var outside:=0
	var roadway:=0
	var buried:=0
	var altered:={}
	var stride:=4+4096*3
	for data:PackedByteArray in [a,b]:
		for i in data.decode_u32(12):
			var offset:=32+stride*i
			var key:=data.decode_u32(offset)-1
			var pair:Array=by_page.get(key,[])
			pair.append(data.slice(offset+4,offset+stride))
			by_page[key]=pair
	for key:int in by_page:
		var rows:Array=by_page[key]
		if rows.size()==2 and rows[0]==rows[1]:continue
		var p:=Vector3i(key%126,key/(126*126),(key/126)%126)*16
		var d:=0
		var m:=0
		if rows.size()==1:
			if p.x<1728 or p.x>1792 or p.z<976 or p.z>1024 or p.y<32 or p.y>48:outside+=1
		else:
			var first:PackedByteArray=rows[0]
			var second:PackedByteArray=rows[1]
			for i in 4096:
				var dv:=first.decode_s16(2*i)!=second.decode_s16(2*i)
				var mv:=first[8192+i]!=second[8192+i]
				if not dv and not mv:continue
				d+=int(dv)
				m+=int(mv)
				var cell:=p+Vector3i(i%16,i/256,(i/16)%16)
				var q:=FRAME.affine_inverse()*Vector3(cell)
				var landing:=absf(q.x)<=8 and q.z>=37 and q.z<=47 and q.y>=-9 and q.y<=7
				if not landing and (absf(q.x)>23 or q.z< -33 or q.z>34 or q.y< -10 or q.y>14):outside+=1
				if first[8192+i]==4 or second[8192+i]==4:roadway+=1
				if first[8192+i] in [8,9] or second[8192+i] in [8,9]:
					# The old shoulder compressed the solid distance field
					# under the pad. Verify material and burial explicitly.
					if mv or landing or maxi(first.decode_s16(2*i),second.decode_s16(2*i))> -3584:outside+=1
					buried+=1
				changes+=1
		altered[str(p)]=[rows.size(),d,m]
	report.pages={"all":by_page.size(),"changed":altered,"samples":changes,"outside":outside}
	report.buried_ore=buried
	report.pavement=roadway
	check(outside==0 and roadway==0,"unrelated terrain change "+str([outside,roadway]))
	print("BANK PAGES ",altered.size()," samples ",changes," outside ",outside)

func sample_banks(epoch:int)->void:
	# Observations only. Inspect the signed field after publication.
	var heights:=PackedFloat32Array()
	var misses:=0
	var start:=Time.get_ticks_usec()
	for z in range(13,36):
		for x in range(-23,24):
			var pos:=FRAME*Vector3(x,0,z)
			var hit:Dictionary=codec.decode_density_ray(core.execute(codec.density_ray_command(pos+Vector3.UP*7,pos-Vector3.UP*7,96,epoch,true)))
			if hit.status!="hit":misses+=1
			heights.append(snappedf(hit.position.y-50.0,.001) if hit.status=="hit" else -100.0)
	report.heights=heights
	report.ray_us=Time.get_ticks_usec()-start
	check(misses==0,"density holes "+str(misses))
	var file:=FileAccess.open(output.path_join("bank.f32"),FileAccess.WRITE)
	file.store_buffer(heights.to_byte_array())

func mesh_check(epoch:int)->void:
	var faces:=PackedVector3Array()
	var tiles:={}
	var elapsed:=0
	var bytes:=0
	var start_mem:=memory()
	for x in range(1712,1840,16):
		for z in range(960,1072,16):
			for y in [0,32,64]:
				var start:=Time.get_ticks_usec()
				var raw:PackedByteArray=core.build_owned_region(x,z,16,1,y,y+32,epoch)
				var region:Dictionary=codec.decode_mesh(raw)
				elapsed+=Time.get_ticks_usec()-start
				if not check(not region.has("error"),"terrain region "+str(region.get("error",""))):return
				tiles[str(Vector3i(x,y,z))]=[raw.size(),region.faces.size(),sha(raw)]
				bytes+=raw.size()
				faces.append_array(region.faces)
	report.mesh={"tiles":tiles,"us":elapsed,"bytes":bytes,"faces":faces.size()/3,"before":start_mem,"after":memory()}
	var shape:=ConcavePolygonShape3D.new()
	var start:=Time.get_ticks_usec()
	shape.set_faces(faces)
	var body:=StaticBody3D.new()
	var collision:=CollisionShape3D.new()
	collision.shape=shape
	body.add_child(collision)
	root.add_child(body)
	report.collision_us=Time.get_ticks_usec()-start
	await physics_frame
	await physics_frame
	var space:=body.get_world_3d().direct_space_state
	var misses:=0
	var steepest:=0.0
	var approach:=0.0
	var hits:=0
	for z in range(36,67):
		for x in range(-20,21):
			var surface:=FRAME*Vector3(x*.5,0,z*.5)
			var q:=PhysicsRayQueryParameters3D.create(surface+Vector3.UP*7,surface+Vector3.DOWN*7,1)
			var hit:=space.intersect_ray(q)
			if hit.get("collider")!=body:
				misses+=1
				continue
			hits+=1
			var angle:=rad_to_deg(acos(clampf(hit.normal.y,-1.0,1.0)))
			steepest=maxf(steepest,angle)
			if absi(x)<=4:approach=maxf(approach,angle)
	# Separate the road crossing from the apron. Keep the first 1,271
	# rays identical to the earlier measurements, including on failures.
	var slope:=0.0
	var shoulder:=0.0
	var roadside:=0
	var centre:=[]
	for z in range(66,101):
		for x in range(-4,5):
			var surface:=FRAME*Vector3(x*.5,0,z*.5)
			var q:=PhysicsRayQueryParameters3D.create(surface+Vector3.UP*7,surface+Vector3.DOWN*7,1)
			var hit:=space.intersect_ray(q)
			if hit.get("collider")!=body:continue
			roadside+=1
			var incline:=rad_to_deg(acos(clampf(hit.normal.y,-1.0,1.0)))
			shoulder=maxf(shoulder,incline)
			if absi(x)<=2:slope=maxf(slope,incline)
			if x==0:centre.append(snappedf(hit.position.y-50.0,.001))
	report.road_crossing={"hits":roadside,"centre":centre,"max_slope":shoulder,"walk_slope":slope}
	print("BANK STREET COLLISION ",roadside," ",slope," ",shoulder)
	check(roadside==315,"crossing collision holes")
	if mode=="original":
		check(slope>45.0,"reproduce steep road cut")
	else:
		check(slope<27.0 and shoulder<32.0,"steep road crossing")
	body.free()
	report.collision={"hits":hits,"misses":misses,"max_slope":steepest,"walk_slope":approach}
	print("BANK MESH ",elapsed," us ",report.collision)
	check(misses==0,"collision holes")
	if mode in ["grade","survey"]:check(approach<10 and steepest<25,"steep approach")

func tree_audit()->Dictionary:
	var trees:={}
	var near:={}
	var total:=0
	for sample:Dictionary in scene.ecosystem._samples.values():
		var ids:PackedInt64Array=sample.active
		if not check(ids.size()==sample.active_transforms.size(),"published root alignment"):return {}
		for i in ids.size():
			var id:int=ids[i]
			var pose:Transform3D=sample.active_transforms[i]
			var p:=FRAME.affine_inverse()*pose.origin
			if not check(not trees.has(id),"unique tree id"):return {}
			trees[id]=pose
			if absf(p.x)<=24 and p.z>=-34 and p.z<=50:
				near[str(id)]=[p.x,p.y,p.z,sha(var_to_bytes(pose))]
			total+=1
	var ordered:=trees.keys()
	ordered.sort()
	var rows:=[]
	for id:int in ordered:
		if not near.has(str(id)):rows.append([id,trees[id]])
	return {"outside":sha(var_to_bytes(rows)),"count":total,"near":near}

# The two-way road checks include the final hill. Camera height is shared
# by A and B. The movement motor test uses the real collision underfoot.
func street_pose(t:float)->Vector3:
	var z:=49.0-44.0*t
	var w:=smoothstep(25.0,33.0,z)
	var lateral:=lerpf(.34*sin(6.283185*t),.79*sin((z-34.0)*.27)+.13*sin(z*.91),w)
	return Vector3(lateral,1.81+.24*w-1.94*smoothstep(40.0,47.0,z),z)

# Precompute the exact approach and return views outside timed intervals.
# The sweep reverses in place, the last frame faces the gate again.
func bank_views()->Array[Transform3D]:
	var path:Array[Transform3D]=[]
	for i in 608:
		var t:=clampf(float(i if i<304 else 543-i)/239.0,0.0,1.0)
		var pos:=street_pose(t)
		var phase:=smoothstep(239,303,i)+smoothstep(543,607,i)
		var direction:=Basis(Vector3.UP,PI*phase)*Vector3(0,.91-pos.y,-9)
		path.append(Transform3D(FRAME.basis*Basis.looking_at(direction),FRAME*pos))
	return path

func travel_probe(cam:Camera3D,garden:Node3D)->void:
	var path:=bank_views()
	var capture:Script=load("res://addons/addon_places/tools/route_capture.gd")
	if not check(capture!=null and capture.can_instantiate(),"route recorder"):return
	report.trees=tree_audit()
	report.route_sha=sha(var_to_bytes(path))
	cam.fov=69
	var revised:=mode=="newroute"
	var revision:int=scene.terrain.published_revision
	var region:=scene.ecosystem.coverage_status() as Dictionary
	if not check(region.ready and garden.visible and root.get_camera_3d()==cam and not root.use_occlusion_culling,"travel setup"):return
	var counters:Node3D=garden if revised else null
	if OS.get_cmdline_user_args().has("--bank-headroom"):
		var timing:Dictionary=await capture.both(self,scene,cam,path,memory,counters)
		report.motion=capture.archive(timing,output.path_join("route.deflate"))
		if not check(not report.motion.is_empty(),"both gameplay and uncapped route samples"):return
	else:
		report.laps=await capture.capture(self,scene,cam,path,memory,counters)
		if not check(report.laps.size()==4,"complete route"):return
	if not check(scene.ecosystem.coverage_status()==region and scene.terrain.published_revision==revision,"stable trip"):return
	# Inspect renderer state after timing. Exercise small moves that reuse a
	# previous visibility decision, large direction changes and zoom.
	if revised:
		var original:={}
		var beds:Dictionary=garden.contacts.batches()
		for kind:int in [1,2]:
			var inst:=MultiMesh.new()
			inst.transform_format=MultiMesh.TRANSFORM_3D
			inst.mesh=scene.ground_cover.preview_meshes[kind]
			inst.instance_count=beds[kind].size()/12
			inst.buffer=beds[kind]
			original[kind]=inst
		report.guard=[]
		for n in [0,1,7,9,25,90,183,235,240,244,249,254,260,266,272,278,284,290,297,303,310,342,360,382,391,413,432,441,461,480,500,541,545,586,595,603,607]:
			cam.global_transform=path[n]
			cam.fov=56.0 if n in [9,25,90,391] else 69.0
			for i in 2:await RenderingServer.frame_post_draw
			report.guard.append(validate_bands(garden,original,cam))
	# Reissue one local vegetation invalidation without writing the world.
	# Verify publication after a refresh, including retries, rejected batches
	# and the full population. Retired nodes must leave the scene.
	var n:int=garden.get_child_count()
	var initial_count:int=garden.placed
	var probes:int=garden.checks
	var first_batches:Dictionary=garden.contacts.batches() if revised else {}
	var initial_hash:=sha(var_to_bytes(first_batches))
	var slot:=AABB(FRAME*Vector3(7,0,22)-Vector3.ONE,Vector3.ONE*2.0)
	garden._refresh(slot)
	if not check(not garden.ready_for_view,"refresh accepted"):return
	for i in 450:
		await process_frame
		if garden.ready_for_view:break
	for i in 4:await process_frame
	report.renewed={"count":garden.placed,"requests":garden.checks,"patches":garden.get_child_count(),
		"main_us":garden.surface_usec,"worker_us":garden.worker_usec,"publish_us":garden.publish_usec}
	check(garden.ready_for_view and garden.placed==initial_count and garden.checks==probes and garden.get_child_count()==n,"repeat placement")
	if revised:check(sha(var_to_bytes(garden.contacts.batches()))==initial_hash,"repeat pose integrity")
	report.forest_end=scene.ecosystem.coverage_status()
	check(report.trees==tree_audit() and report.forest_end.ready and scene.terrain.published_revision==revision,"unchanged trees and grade")

func pictures()->void:
	var garden:Node3D=scene.ground_cover.get_node_or_null("HollowYewGrounds")
	if not check(garden!=null,"missing grounds owner"):return
	var deadline:=Time.get_ticks_msec()+90000
	while (not garden.ready_for_view or not scene.ecosystem.coverage_status().ready) and Time.get_ticks_msec()<deadline:await process_frame
	if not check(garden.ready_for_view and garden.frame.is_equal_approx(FRAME) and scene.ecosystem.coverage_status().ready,"settled cemetery"):return
	var species:={}
	for patch:MultiMeshInstance3D in garden.get_children():
		var kind:int=scene.ground_cover.preview_meshes.find(patch.multimesh.mesh)
		species[kind]=int(species.get(kind,0))+patch.multimesh.instance_count
	if mode in ["measure","after","newroute"]:species=garden.population.duplicate()
	report.forest=scene.ecosystem.coverage_status()
	report.landscape={"planted":garden.placed,"candidates":garden.places.size(),"species":species,"groups":species.size(),"patches":garden.get_child_count(),
		"queries":garden.checks,"setup_usec":garden.setup_usec,"surface_usec":garden.surface_usec,"worker_usec":garden.worker_usec,
		"publish_usec":garden.publish_usec,"positions":sha(garden.places.to_byte_array())}
	if mode in ["measure","after","newroute"]:
		report.landscape.request_usec=garden.request_usec
		if garden.get("road_access")!=null:
			report.landscape.road_access=garden.road_access
			report.landscape.trail=[garden.path_checked,garden.path_cleared,garden.path_usec]
			check(garden.road_access,"detected road and clear walking route")
		report.landscape.max_callback_usec=garden.max_callback_usec
	print("BANK GROUNDS ",report.landscape)
	check(garden.placed>1400 and garden.placed<=garden.places.size() and garden.places.size()<=2048,"plant coverage")
	var cam:=Camera3D.new()
	scene.add_child(cam)
	cam.current=true
	var was_visible:bool=scene.player.visible
	scene.player.visible=false
	scene.ground_cover.camera=cam
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	if mode in ["oldroute","newroute"]:
		await travel_probe(cam,garden)
		scene.ground_cover.camera=scene.camera
		scene.player.visible=was_visible
		scene.camera.current=true
		cam.queue_free()
		return
	report.timings={}
	report.pairs={}
	report.viewpoints={}
	var start_revision:int=scene.terrain.published_revision
	var source:=""
	if mode=="after":
		var previous:=FileAccess.get_file_as_string(work+"/before.txt")
		if not check(previous.length()==22 and previous==previous.get_file(),"verified reference"):return
		source=output.get_base_dir().path_join(previous)
	var extended:=source.is_empty() or FileAccess.file_exists(source.path_join("street.jpg"))
	var angles:Array=review.views(target,extended)
	if not pairs.is_empty():
		if not check(mode=="after" and extended and pairs.size()<=3,"bounded camera selection"):return
		for requested:String in pairs:
			if not check(angles.any(func(shot:Array)->bool:return shot[0]==requested),"unknown camera "+requested):return
	for shot:Array in angles:
		var label:String=shot[0]
		review.aim(cam,FRAME,shot)
		report.viewpoints[label]=[str(cam.global_transform),cam.fov]
		for i in 75:await RenderingServer.frame_post_draw
		var results:=[]
		# Reverse the measurement order in the second half of each sequence
		# to distinguish material work, vegetation and clock drift.
		for state:String in ["full","surface","plain","plain","surface","full"]:
			if (state=="plain")!=(garden.terrain.material.shader==garden.source):garden.show_finish(state!="plain")
			garden.visible=state=="full"
			var first:=int(Time.get_unix_time_from_system()*1000)
			var row:Dictionary=await sample_view()
			row.window_ms=[first,int(Time.get_unix_time_from_system()*1000)]
			if mode in ["measure","after"] and garden.foliage!=null:row.bands=garden.foliage.statistics()
			row.state=state
			results.append(row)
		report.timings[label]=results
		check(cam==root.get_camera_3d() and start_revision==scene.terrain.published_revision,"camera and terrain stay fixed")
		if mode in ["before","after"] and (pairs.is_empty() or pairs.has(label)):
			var image:=root.get_texture().get_image()
			if not check(image.get_size()==Vector2i(1920,1080),"HD viewport"):return
			store_shot(image,label,428 if extended else 520)
			if not source.is_empty():
				var before:=Image.load_from_file(source.path_join(label+".jpg"))
				if not check(before!=null and before.get_size()==image.get_size(),"before image "+label):return
				if before.get_format()!=image.get_format():before.convert(image.get_format())
				var pair:=Image.create(3840,1080,false,image.get_format())
				var rect:=Rect2i(Vector2i.ZERO,image.get_size())
				pair.blit_rect(before,rect,Vector2i.ZERO)
				pair.blit_rect(image,rect,Vector2i(1920,0))
				store_shot(pair,label+"_pair",626 if extended else 875)
		print("BANK VIEW ",label)
	await cross_approach(cam)
	if mode in ["measure","after"] and garden.foliage!=null:
		report.landscape.lod_updates=garden.foliage.statistics()
		report.landscape.update_usec=garden.update_usec
		report.landscape.max_update_usec=garden.max_update_usec
		check(report.landscape.lod_updates.counts.size()==2,"two active detail groups")
		await measure_beds(cam,garden)
	scene.ground_cover.camera=scene.camera
	scene.player.visible=was_visible
	scene.camera.current=true
	cam.queue_free()
	check(not root.use_occlusion_culling and scene.terrain.published_revision==start_revision,"unchanged review world")

func store_shot(rgb:Image,label:String,limit:int)->void:
	for q in [.96,.94,.92,.89,.86,.81,.76,.69,.61,.53,.44,.35]:
		var data:=rgb.save_jpg_to_buffer(q)
		if data.size()>0 and data.size()<=limit*1024:
			FileAccess.open(output.path_join(label+".jpg"),FileAccess.WRITE).store_buffer(data)
			report.views[label]={"size":str(rgb.get_size()),"hash":sha(data),"bytes":data.size()}
			return
	check(false,"bounded photo "+label)

func cross_approach(cam:Camera3D,street:bool=false)->void:
	# A fixed camera replay, independent of the physics player's footing.
	var view:=root.get_viewport_rid()
	cam.fov=69
	cam.global_position=FRAME*(street_pose(0) if street else Vector3(0,2.3,34))
	cam.look_at(FRAME*Vector3(0,.63,0))
	for i in 90:await RenderingServer.frame_post_draw
	var row:={"before":memory(),"cpu":[],"gpu":[],"draws":[],"triangles":[],"frame_usec":[]}
	row.first_ms=int(Time.get_unix_time_from_system()*1000)
	var last:=Time.get_ticks_usec()
	for i in 240:
		var t:=float(i)/239.0
		var pos:=street_pose(t) if street else Vector3(.34*sin(6.283185*t),1.81+.52*(1.0-smoothstep(0.0,.38,t)),34-29*t)
		cam.global_position=FRAME*pos
		cam.look_at(FRAME*Vector3(0,.91,pos.z-9.0))
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		row.frame_usec.append(now-last)
		last=now
		row.cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view))
		row.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		row.draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		row.triangles.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	row.last_ms=int(Time.get_unix_time_from_system()*1000)
	row.after=memory()
	report.approach=row
	report.forest_end=scene.ecosystem.coverage_status()
	check(report.forest_end.ready and report.forest_end.rejected==0,"finish full coverage")

# Probe the very same poses in the current game viewport after capture.
# Both MultiMesh sets are resident throughout. Filter the camera layers,
# never the gameplay renderer or quality settings. The HUD, environment,
# projection and collection of plant materials are common to every pass.
func measure_beds(cam:Camera3D,garden:Node3D)->void:
	var original_mask:=cam.cull_mask
	var whole_layer:=1<<18
	var split_layer:=1<<19
	var whole:=Node3D.new()
	scene.add_child(whole)
	var batches:Dictionary=garden.contacts.batches()
	var reference:={}
	report.plant_probe={"views":{},"before":memory()}
	for kind:int in batches:
		var inst:=MultiMesh.new()
		inst.transform_format=MultiMesh.TRANSFORM_3D
		inst.mesh=scene.ground_cover.preview_meshes[kind]
		inst.instance_count=batches[kind].size()/12
		inst.buffer=batches[kind]
		var patch:=MultiMeshInstance3D.new()
		patch.multimesh=inst
		patch.layers=whole_layer
		patch.visibility_range_end=154.0
		patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		whole.add_child(patch)
		reference[kind]=inst
	for patch:MultiMeshInstance3D in garden.get_children():patch.layers=split_layer
	report.plant_probe.resident=memory()
	var vp:=root.get_viewport_rid()
	for shot:Array in review.views(target,false):
		var label:String=shot[0]
		cam.global_position=FRAME*shot[1]
		cam.look_at(FRAME*shot[2],FRAME.basis.x if label=="overhead" else Vector3.UP)
		cam.fov=shot[3]
		cam.cull_mask=whole_layer
		for i in 25:await RenderingServer.frame_post_draw
		var results:=[]
		var guard:Dictionary=validate_bands(garden,reference,cam)
		# Two original samples, then alternate in opposite directions.
		for state:String in ["all","all","split","all","all","split","split","all"]:
			var first:=int(Time.get_unix_time_from_system()*1000)
			cam.cull_mask=whole_layer if state=="all" else split_layer
			for i in 12:await RenderingServer.frame_post_draw
			var sample:={"state":state,"cpu":[],"gpu":[],"draws":[],"primitives":[]}
			for i in 30:
				await RenderingServer.frame_post_draw
				sample.cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
				sample.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
				sample.draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
				sample.primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			sample.window_ms=[first,int(Time.get_unix_time_from_system()*1000)]
			results.append(sample)
		report.plant_probe.views[label]={"samples":results,"guard":guard,"bands":garden.foliage.statistics()}
		print("BANK BEDS ",label," ",guard)
	compare_authored_tiers(garden)
	if mode=="measure" and not failures:await replay_bands(cam,original_mask,whole_layer,split_layer)
	cam.cull_mask=original_mask
	for patch:MultiMeshInstance3D in garden.get_children():patch.layers=1
	whole.free()
	report.plant_probe.end=memory()


# A second matched replay uses exactly the same terrain and placements.
# Only the draw organization changes. Keep both sets resident throughout.
func replay_bands(cam:Camera3D,original_mask:int,whole_layer:int,split_layer:int)->void:
	var initial:Dictionary=report.approach
	var common:=original_mask&~(whole_layer|split_layer)
	report.banded_approach=[]
	for state:String in ["all","all","split","all","all","split"]:
		cam.cull_mask=common|(whole_layer if state=="all" else split_layer)
		await cross_approach(cam,true)
		report.approach.road=true
		report.approach.state=state
		report.banded_approach.append(report.approach)
		print("BANK MATCHED APPROACH ",state)
	report.approach=initial

func compare_authored_tiers(garden:Node3D)->void:
	# Verification-only readback. The game retains the compact authored
	# channels once and never downloads a render buffer during placement.
	report.tiers={}
	for kind:int in [1,2]:
		var source:Mesh=scene.ground_cover.preview_meshes[kind]
		if not source.has_meta("surface_lod_middle"):continue
		var middle:Mesh=source.get_meta("surface_lod_middle")
		var base:Array=source.surface_get_arrays(0)
		var lower:Array=middle.surface_get_arrays(0)
		var old:PackedInt32Array=garden.foliage.low_indices(base[Mesh.ARRAY_INDEX],base[Mesh.ARRAY_TEX_UV2])
		var subset:PackedInt32Array=lower[Mesh.ARRAY_INDEX]
		if not check(not old.is_empty() and old.size()==subset.size() and middle.surface_get_material(0)==source.surface_get_material(0),"tier triangles and material"):return
		var differences:=0
		for i in old.size():
			for channel:int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
				if lower[channel][subset[i]]!=base[channel][old[i]]:differences+=1
			for c in 4:
				if lower[Mesh.ARRAY_TANGENT][subset[i]*4+c]!=base[Mesh.ARRAY_TANGENT][old[i]*4+c]:differences+=1
		report.tiers[kind]={"indices":old.size(),"retained_vertices":lower[Mesh.ARRAY_VERTEX].size(),"original":base[Mesh.ARRAY_VERTEX].size(),"different":differences}
		check(differences==0,"mesh changed "+str(kind)+" "+str(differences))

func validate_bands(garden:Node3D,reference:Dictionary,cam:Camera3D)->Dictionary:
	# Ask the renderer which transforms are actually submitted. At every
	# transition both neighbours must still be available to the shader.
	var validated:=0
	var high:=0
	var middle:=0
	var distant:=0
	var missed:=0
	var extra:=0
	var metric:float=scene.ground_cover._lod_metric
	var outside:=0
	var planes:=cam.get_frustum()
	var clipped:bool=garden.foliage.statistics().get("frustum",false)
	for kind:int in [1,2]:
		var expected:MultiMesh=reference[kind]
		var mesh:Mesh=expected.mesh
		var material:ShaderMaterial=mesh.surface_get_material(0)
		var transition:Vector2=material.get_shader_parameter("proxy_lod_edges")
		var detail:=.0198
		if kind==1:
			var edges:Vector4=material.get_shader_parameter("cover_lod_edges")
			detail=edges.y
		var source:={}
		for i in expected.instance_count:source[expected.get_instance_transform(i)]=0
		check(source.size()==expected.instance_count,"unique plant transforms")
		var layers:=[mesh.get_meta("surface_lod_near"),garden.lower[kind],mesh.get_meta("surface_lod_far")]
		for patch:MultiMeshInstance3D in garden.get_children():
			var inst:MultiMesh=patch.multimesh
			var group:=layers.find(inst.mesh)
			if group<0:continue
			var mask:=1<<group
			for i in inst.visible_instance_count:
				var pose:=inst.get_instance_transform(i)
				if not source.has(pose) or (int(source[pose])&mask)!=0:
					extra+=1
					continue
				source[pose]=int(source[pose])|mask
		for pose:Transform3D in source:
			var bits:int=source[pose]
			# Every root that could touch the view must keep every tier
			# required by the original material, including overlap.
			if clipped:
				var clear:=false
				var radius:=1.6*pose.basis.x.length()
				for plane:Plane in planes:
					if plane.distance_to(pose.origin)>radius:
						clear=true
						break
				if clear:
					outside+=1
					continue
			var d:=pose.origin.distance_to(cam.global_position)
			var detail_needed:=d<=detail*metric
			var opaque_needed:=d<=transition.y*metric
			var proxy_needed:=d>=transition.x*metric
			if detail_needed:high+=1
			if opaque_needed:middle+=1
			if proxy_needed:distant+=1
			if (bits&3)==3 or (detail_needed and (bits&1)==0) or (opaque_needed and (bits&3)==0) or (proxy_needed and (bits&4)==0):missed+=1
			validated+=1
	check(missed==0 and extra==0 and (validated>0 or mode=="newroute") and validated+outside==1457,"detail tiers "+str([missed,extra,validated]))
	return {"checked":validated,"off_camera":outside,"near":high,"opaque":middle,"proxy":distant,"missed":missed,"extra":extra,"metric":metric}

# Exercise the standard temporary world task, not the small review checkpoint.
# Observe the published field before the task relinquishes its gameplay scene.
var current_stage:=""
func generate_expedition(args:PackedStringArray)->void:
	var slot:=""
	for arg in args:
		if arg.begins_with("--world-slot=check_"):slot=arg
	if not check(not slot.is_empty() and args.has("--temporary"),"temporary expedition"):return
	var launch:Script=load("res://addons/world_runtime/session_options.gd")
	var recipe:Script=load("res://addons/world_runtime/world_recipe.gd")
	launch.set_arguments(PackedStringArray(["--temporary","--no-derived-cache","--no-audio",
		"--world-seed=1703","--world-generator=35",slot,"--world-recipe="+Marshalls.raw_to_base64(recipe.encode(recipe.DEFAULTS)),
		"--preparation-output="+ProjectSettings.globalize_path(work),"--actors","--ground-cover","--vehicle-fleet","--gameplay-construction"]),true)
	var expedition:Node=load("res://addons/world_runtime/generate_world_task.gd").new()
	expedition.private_preparation=true
	expedition.progress_changed.connect(observe_expedition)
	report.stages={}
	report.before=memory()
	var started:=Time.get_ticks_msec()
	root.add_child(expedition)
	var code:int=await expedition.finished
	check(code==0 and report.get("published",false),"generation stopped at "+current_stage)
	report.elapsed_ms=Time.get_ticks_msec()-started
	expedition.queue_free()
	await process_frame

func observe_expedition(stage:String,_done:int,_total:int,_details:Dictionary)->void:
	if stage==current_stage:return
	current_stage=stage
	report.stages[stage]=[Time.get_ticks_usec(),OS.get_static_memory_usage(),Performance.get_monitor(Performance.OBJECT_COUNT)]
	print("BANK EXPEDITION ",Time.get_ticks_msec()," ",stage)
	if stage!="World generation complete":return
	for game:Node in root.get_children():
		if game.scene_file_path!="res://demo/world.tscn":continue
		report.published=true
		report.props=0
		for key in target.KEYS:
			var collection:Node3D=game.structures.model("hollow_yew/"+key+"/v1")
			if not check(collection!=null,"missing "+key):return
			report.props+=collection.get_ids().size()
		check(report.props==103 and game.temporary_world and not root.use_occlusion_culling,"temporary publication")
		var plan:Dictionary=game.generated_region.store.get_plan()
		var places:Array=plan.places.filter(func(item):return item.id!=7200)
		var survey:Script=load("res://addons/world_runtime/survey_cache.gd")
		report.ordinary_map=survey.digest(var_to_bytes([plan.roads,places])).hex_encode()
		var marker:Vector3=game.generated_region.store.get_place_position(7200)
		report.marker=str(marker)
		check(places.size()==plan.places.size()-1 and marker.is_equal_approx(GATE),"arrival marker")
		report.places=game.world_map.places.size()
		report.roads=game.world_map.roads.size()
		report.models=game.structures.model_collections().size()
		check(report.places==18 and report.roads==3608,"regional navigation")
		core=game.terrain.backend.native
		sample_banks(core.execute(codec.command(13)).decode_u32(12))
		report.published_heights=sha(FileAccess.get_file_as_bytes(output.path_join("bank.f32")))
		if mode!="expedition" and not failures:archive_expedition(game)
		core=null
		return

func archive_expedition(game:Node)->void:
	# Leave the player's world and the first comparison untouched. Use
	# the four supported inline sections of the existing review format.
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var terrain:PackedByteArray=core.execute(codec.command(4))
	if not check(codec.reply_ok(terrain),"capture whole expedition terrain"):return
	var recipe:Script=load("res://addons/world_runtime/world_recipe.gd")
	var parts:={"terrain":terrain.slice(12),"structures":game.structures.capture_snapshot(),
		"generated_region":game.generated_region.store.capture_snapshot(),"world_recipe_v1":recipe.encode(recipe.DEFAULTS)}
	report.sections={}
	for key:String in parts:report.sections[key]=[parts[key].size(),sha(parts[key])]
	report.terrain=report.sections.terrain[1]
	report.structure=report.sections.structures[1]
	if not check(parts.structures.size()>490000,"full settlement and cemetery"):return
	var raw:PackedByteArray=archive.encode(parts)
	var filename:=ProjectSettings.globalize_path(work+"/region.trw")
	if not check(not raw.is_empty() and raw.size()<=41*1024*1024 and not FileAccess.file_exists(filename),"bounded expedition fixture"):return
	if not check(archive.acquire(filename),"private expedition fixture lease"):return
	check(archive.publish(filename,raw)==OK,"fixture publication")
	archive.release()
	report.file_sha256=sha(raw)
	report.archive_size=raw.size()
	bank_world=work.get_file()
	prepare_region_index()
	print("BANK ARCHIVE ",report.sections)

# Run through the normal world loader. The generation-only catalog cannot
# restore all optional model registrations from a populated expedition.
func settled(timeout:int)->bool:
	var ready:=await super.settled(timeout)
	if ready and mode=="walk":
		scene.session_menu.set_open(false)
		scene.benchmark_enabled=true
		await traverse(scene)
		scene.benchmark_enabled=false
		await process_frame
	return ready

# The regular capsule, ordinary structure masks and native locomotion motor
# follow a route over both shoulders, into the crypt and back to the meadow.
func traverse(host:Node)->void:
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var saved:Dictionary=archive.decode(FileAccess.get_file_as_bytes(checkpoint()+"/region.trw"))
	if not check(saved.ok,"read-only traversal archive"):return
	var parts:Dictionary=saved.sections
	core=ClassDB.instantiate("TerrainCore")
	var packet:PackedByteArray=codec.command(5)
	packet.append_array(parts.terrain)
	if not check(codec.reply_ok(core.execute(packet)),"load graded world"):return
	report.terrain=sha(parts.terrain)
	report.structure=sha(parts.structures)
	# Only use the independent field for reference heights. Movement runs
	# against the restored game scene's own streamed collision, with no proxy.
	if not check(host.terrain.backend.readonly_snapshot and host.terrain.snapshot_restore_ok,"read-only gameplay world"):return
	var world:Node3D=host.structures.blocks
	var bounds:=AABB(GATE-Vector3(4,2,4),Vector3(8,6,8))
	var player:CharacterBody3D=host.player
	var motor:RefCounted=host.movement
	report.cells=world.stats().cells
	if not check(motor!=null and player.is_inside_tree() and (player.collision_mask&15)==15,"live player capsule"):return
	# Start on the asphalt and cross the terrain verge in both
	# directions. The read-only reference core supplies height hints only.
	var access:Dictionary=review.crossing(core,FRAME,target,host.generated_region.store)
	if not check(access.ok,str(access.get("reason","crossing"))):return
	var origin:Vector3=access.origin
	report.access=access.access
	player.velocity=Vector3.ZERO
	player.position=FRAME*origin+Vector3.UP*.08
	host.terrain.focus=player.position
	for i in 300:
		await physics_frame
		if i>3 and host.terrain.player_region_ready(player.position) and host.structures.is_collision_region_ready(bounds):break
	if not check(host.terrain.player_region_ready(player.position) and host.structures.is_collision_region_ready(bounds),"entrance ready"):return
	var stops:Array[Vector3]=access.stops
	var walked:Dictionary=await review.walk(self,player,motor,FRAME,stops)
	report.route=walked.route
	if not check(walked.ok,str(walked.get("reason","route"))):return
	var ticks:int=walked.ticks
	report.motion_us=walked.motion_us
	report.ticks=ticks
	check(player.is_on_floor() and absf(player.position.y-FRAME.origin.y-origin.y)<.06,"return to the road")
	# Leave the player on the bank while moving only structure focus. Resume
	# ordinary focus management after collision has retired and returned.
	host.set_process(false)
	host.structures.set_model_focus(FRAME.origin+Vector3.RIGHT*650)
	world.set_focus(FRAME.origin+Vector3.RIGHT*650)
	for i in 120:
		await physics_frame
		if not host.structures.is_collision_region_ready(bounds):break
	check(not host.structures.is_collision_region_ready(bounds),"distant cemetery retired")
	host.structures.set_model_focus(FRAME.origin)
	world.set_focus(FRAME.origin)
	for i in 180:
		await physics_frame
		if host.structures.is_collision_region_ready(bounds):break
	host.set_process(true)
	report.reloaded=host.structures.is_collision_region_ready(bounds)
	check(report.reloaded,"returned cemetery collision")
	check(not host.terrain.pending_edit and host.terrain.backend.readonly_snapshot,"no edits during movement")
	print("BANK WALK ",ticks," ticks, ",stops.size()," targets, restored ",report.reloaded)



func pipeline(host:Node)->void:
	var capture:Script=load("res://addons/addon_places/tools/route_capture.gd")
	if not check(capture!=null and capture.can_instantiate(),"route recorder"):return
	var registry:Script=load("res://addons/addon_places/runtime/registry.gd")
	var verifier:Script=load("res://addons/addon_places/tools/verify_sites.gd")
	var request:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://addons/addon_places/test/request.json"))
	var entries:Array=registry.select_sites(request.generator)
	if not check(entries.size()==request.sites.size() and registry.select_sites(28).is_empty(),"selection and generator floor"):return
	for i in entries.size():
		if not check(entries[i].id==request.sites[i],"stable selection order"):return
	if entries.size()>1:
		if not check(registry.cache_key(entries)!=registry.cache_key(entries.slice(0,-1)),"cache follows recipe selection"):return
	var assets:Script=load("res://addons/volumetric_terrain/runtime_assets.gd")
	var layers:PackedStringArray=registry.ground_paths()
	if not layers.is_empty():
		var single:=layers.slice(0,1)
		if not check(assets.place_finishes(single)==FileAccess.get_file_as_string(single[0]),"single finish unchanged"):return
		var paired:String=assets.place_finishes(single+single)
		if not check(paired.count("#define PLACE_GROUND")==1 and paired.contains("plot_1_origin") and paired.contains("vec4 place_layer_1("),"independent finish uniforms"):return
	var result:Dictionary=await verifier.probe(entries,int(request.seed),int(request.generator),self,host)
	report.pipeline=result
	if not check(result.ok,str(result.get("reason","multi-place publication"))):return
	check(result.published==entries.size() and result.skipped==entries.size(),"accepted and blocked counts")
	if "kiosk" in request.fixtures:check(result.sites["place.test.kiosk"].cover==0,"surface ownership")
	if "cellar" in request.fixtures:check(result.sites["place.test.cellar"].cover==360,"stock roof ownership")
	if result.sites.has("place.next.hollow_yew"):check(result.sites["place.next.hollow_yew"].cover==2640,"underground ownership")
	print("PLACES PIPELINE ",result)
