# SPDX-License-Identifier: 0BSD
extends RefCounted
## Memory-only verification. This script never runs in normal gameplay.
const Registry=preload("../runtime/registry.gd")
const Clips=preload("res://addons/characters/runtime/assets/Zombie.sleepers.res")
const World=preload("res://addons/characters/runtime/zombie_world.gd")
var tree:SceneTree
var report:Dictionary
var phases:={}

func plan(turn:int)->Dictionary:
	var placed:={}
	var index:=0
	for entry:Dictionary in Registry.Index.ENTRIES:
		if not entry.site.ENABLED:continue
		placed[entry.id]={"origin":Vector3i(200+index%6*280,48,200+floori(index/6.)*280),"rotation":turn}
		index+=1
	return {"placed_sites":placed}

func envelope(state:String)->AABB:
	var box:=AABB(Vector3(-.25,.002,-.25),Vector3(.5,1.74,.5))
	phases[state]=[box]
	if state=="awake":return box
	var current:AnimationLibrary=load("res://addons/characters/runtime/assets/ZombieA.res").get_meta("sleepers")
	for library:AnimationLibrary in [Clips,current]:
		var count:=0
		for name:String in library.get_animation_list():
			if not name.contains(state.capitalize()):continue
			var samples:PackedVector3Array=library.get_animation(name).get_meta("skin_envelopes")
			count+=1
			for i in range(0,samples.size(),2):
				var sample:=AABB(samples[i],samples[i+1])
				phases[state].append(sample)
				box=box.merge(sample)
		tree.check(count==3,"sleep, wake and crawl animations for "+state)
	# Bounds can extend a few centimetres into the supporting floor.
	box.size.y=box.end.y-.002
	box.position.y=.002
	return box

func clearance(entry:Dictionary,boxes:Dictionary)->int:
	var site:Script=entry.site
	var group:Array=site.DATA.get("encounters",{}).get("residents",[])
	if group.is_empty():return 0
	var asset:Resource=site.asset()
	var props:Dictionary={}
	if entry.props:props=load(site.PATH+"props.res").get_meta("meshes")
	var obstacles:=[]
	for attachment:Dictionary in asset.model_attachments:
		var name:String=attachment.model.get_slice("/",1)
		var key:String=site.DATA.get("aliases",{}).get(name,name)
		var shape:AABB=props[key].get_aabb()
		var tx:Transform3D=attachment.transform
		var bounds:=tx*shape
		if site.DATA.get("hinges",{}).has(name):
			var hinge:Array=site.DATA.hinges[name]
			var pivot:=Vector3(hinge[0],0,0)
			for i in range(1,10):
				var b:=Basis(Vector3.UP,deg_to_rad(hinge[1]*i/9.))
				bounds=bounds.merge(tx*Transform3D(b,pivot-b*pivot)*shape)
		obstacles.append([name,bounds])
	var cells:PackedInt32Array=asset.records
	var occupied:={}
	for i in range(0,cells.size(),4):
		occupied[Vector3i(cells[i],cells[i+1],cells[i+2])]=cells[i+3]
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld")
	var others:=[]
	var path:String=site.PATH+"reservations.json"
	if FileAccess.file_exists(path):
		var reserved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
		for item:Dictionary in reserved.clearances:
			obstacles.append([item.name,AABB(Vector3(item.min[0],item.min[1],item.min[2]),Vector3(item.size[0],item.size[1],item.size[2]))])
	for r:Dictionary in group:
		var label:String=entry.key+" "+r.area
		var p:=Vector3(r.at[0],r.at[1],r.at[2])
		var pose:=Transform3D(Basis(Vector3.UP,deg_to_rad(r.yaw)),p)
		var volume:AABB=pose*boxes[r.state]
		for item:Array in obstacles:
			if not volume.intersects(item[1]):continue
			# Test each baked motion interval at its actual height. Merging
			# a prone limb with a standing head can falsely hit a wall lamp.
			for sample:AABB in phases[r.state]:
				if (pose*sample).intersects(item[1]):
					tree.check(false,label+" intersects "+str(item[0])+" at "+str(pose*sample))
					break
		for other:AABB in others:
			if volume.intersects(other):tree.check(false,label+" wake overlaps another resident")
		others.append(volume)
		for x in range(floori(volume.position.x),ceili(volume.end.x)):
			for z in range(floori(volume.position.z),ceili(volume.end.z)):
				var floor_word:int=occupied.get(Vector3i(x,int(p.y)-1,z),0)
				if floor_word==0 or blocks.decode_block(floor_word).get("shape",0) not in [1,8]:
					tree.check(false,label+" unsupported footprint "+str(Vector2i(x,z)))
				for y in range(int(p.y),ceili(volume.end.y)):
					if occupied.has(Vector3i(x,y,z)):tree.check(false,label+" blocked "+str(Vector3i(x,y,z)))
	blocks.free()
	return group.size()

func fresh()->RefCounted:
	var store:RefCounted=ClassDB.instantiate("NativeZombiePopulation")
	tree.check(store.initialize(1703,Vector3.ZERO),"population initialisation")
	return store

func persistence(store:RefCounted,layout:Dictionary)->void:
	var snap:PackedByteArray=store.capture_snapshot()
	var copy:RefCounted=ClassDB.instantiate("NativeZombiePopulation")
	if not tree.check(copy.restore_snapshot(snap) and copy.capture_snapshot()==snap,"initial population round trip"):return
	var awake:=0
	var asleep:=0
	for id in range(2501,copy.statistics().slots+1):
		var row:Dictionary=copy.resident(id)
		if row.sleep.is_empty():awake=id
		else:asleep=id
	if asleep:
		var sleeper:Dictionary=copy.resident(asleep)
		tree.check(copy.update_resident(asleep,sleeper.position,sleeper.yaw,sleeper.vitals,PackedByteArray()),"store completed wake")
	if awake:
		var walker:Dictionary=copy.resident(awake)
		var vitals:PackedByteArray=walker.vitals.duplicate()
		vitals.encode_float(0,0.)
		tree.check(copy.update_resident(awake,walker.position,walker.yaw,vitals,PackedByteArray()),"store resident death")
	var changed:PackedByteArray=copy.capture_snapshot()
	tree.check(store.restore_snapshot(changed),"restore changed population")
	var repeat:=Registry.publish_encounters(store,layout,1703)
	tree.check(repeat.ok and repeat.added==0 and store.capture_snapshot()==changed,"no duplicate, resurrection or sleep reset")
	if asleep:tree.check(store.resident(asleep).sleep.is_empty(),"woken resident stayed awake")
	if awake:tree.check(store.resident(awake).state==2,"death persisted")
	report.persistence={"awakened":asleep,"dead":awake,"bytes":snap.size()}

func pressure(layout:Dictionary)->void:
	var store:=fresh()
	var legacy:=[]
	for i in 255:legacy.append({"key":i+1,"position":Vector3(45,0,45),"yaw":0.,"pose":1})
	if not tree.check(store.register_sleepers(legacy).ok,"legacy population fixture"):return
	var original:Dictionary=store.resident(2755)
	var expected:=Registry.encounter_plan(layout,1703).size()
	var result:=Registry.publish_encounters(store,layout,1703)
	tree.check(result.ok and result.capacity==maxi(0,expected-1) and store.resident(2755)==original
			and store.statistics().slots==2755+mini(1,expected),"respect shared capacity and earlier IDs")
	report.pressure=result
	var protected_store:RefCounted=ClassDB.instantiate("NativeZombiePopulation")
	var batch:=Registry.encounter_plan(layout,1703)
	if not batch.is_empty():
		protected_store.initialize(1703,batch[0].position)
		var guarded:=Registry.publish_encounters(protected_store,layout,1703)
		tree.check(guarded.ok and guarded.sanctuary>0,"respect spawn sanctuary")
		report.sanctuary=guarded.sanctuary

func exercise()->RefCounted:
	var last:RefCounted
	var metrics:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	report.runs=[]
	var original:=Registry.encounter_plan(plan(0),1703)
	for turn in 4:
		var layout:=plan(turn)
		var anchors:=Registry.encounter_plan(layout,1703)
		tree.check(anchors.size()==original.size(),"rotation independent chance")
		for i in anchors.size():
			var first:Dictionary=original[i]
			var offset:=Vector3.ZERO
			for site:Dictionary in layout.placed_sites.values():
				if Vector3(site.origin).distance_to(first.position)<130:offset=Vector3(site.origin);break
			var pos:Vector3=first.position-offset
			for j in turn:pos=Vector3(1.-pos.z,pos.y,pos.x)
			tree.check(first.key==anchors[i].key and (pos+offset).distance_to(anchors[i].position)<.003
					and is_equal_approx(anchors[i].yaw,first.yaw-turn*PI*.5),"half-cell rotation and heading")
		var store:=fresh()
		var memory:=OS.get_static_memory_usage()
		var start:PackedInt64Array=metrics.thread_work()
		var began:=Time.get_ticks_usec()
		var result:=Registry.publish_encounters(store,layout,1703)
		var elapsed:=Time.get_ticks_usec()-began
		var end:PackedInt64Array=metrics.thread_work()
		report.runs.append([turn,elapsed,end[0]-start[0],end[1]-start[1],OS.get_static_memory_usage()-memory,OS.get_static_memory_peak_usage()])
		tree.check(result.ok and result.added==anchors.size(),"registered selected positions")
		for i in anchors.size():
			var row:Dictionary=store.resident(2501+i)
			var a:Dictionary=anchors[i]
			tree.check(row.anchor==a.key and row.position.is_equal_approx(a.position) and is_equal_approx(row.yaw,a.yaw)
					and (row.sleep.is_empty() if a.awake else row.sleep.decode_u32(0)==a.pose),"published resident identity and pose")
		if turn==0:
			report.published=result
			last=store
	return last

# Exercise the real resident host on isolated flat supports. Geometry in the
# authored rooms is checked separately against the clip and prop envelopes.
func live(store:RefCounted)->void:
	var stage:=Node3D.new()
	tree.root.add_child(stage)
	var ground:=StaticBody3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(32,1,32)
	var collider:=CollisionShape3D.new()
	collider.shape=shape
	stage.add_child(ground)
	ground.position.y=-.5
	ground.add_child(collider)
	var target:=Node3D.new()
	stage.add_child(target)
	target.position=Vector3(0,0,25)
	var host:=World.new()
	host.target=target
	host.enabled=true
	host.population_enabled=false
	host.readiness=func(_bounds:AABB):return true
	stage.add_child(host)
	for i in 3:await tree.physics_frame
	var observed:={}
	var pending:=[]
	for id in range(2501,store.statistics().slots+1):
		var r:Dictionary=store.resident(id)
		var pose:int=0 if r.sleep.is_empty() else r.sleep.decode_u32(0)
		if observed.has(pose):continue
		var point:=Vector3(6*(pose-1),.002,0)
		var actor:CharacterBody3D=host.spawn_at(point,pose!=0,true,id,1703)
		if not tree.check(actor!=null,"real resident admission "+str(pose)):continue
		actor.global_rotation.y=r.yaw
		var profile:Dictionary=store.encounter(id)
		profile.ambusher=true
		var sleep:PackedByteArray=r.sleep.duplicate()
		if pose!=0:
			for axis in 3:sleep.encode_float(12+4*axis,point[axis])
		if not tree.check(host.configure_encounter(actor,profile) and actor.restore_population_vitals(r.vitals)
				and host.restore_sleep(actor,sleep) and actor.sleeper_active()==(pose!=0),"live state restore "+str(pose)):continue
		observed[pose]=id
		if pose!=0:pending.append(actor)
	for actor:CharacterBody3D in pending:
		host.hear_noise(actor.global_position+Vector3(0,0,1.5),4.)
		tree.check(host.awareness.status(actor.get_instance_id()).state=="waking","native noise wake")
	var frames:=0
	while frames<360 and pending.any(func(actor):return actor.sleeper_active()):
		host.update(1./60.,Vector3.ZERO,true)
		await tree.physics_frame
		frames+=1
	for actor:CharacterBody3D in pending:
		tree.check(not actor.sleeper_active() and host.capture_sleep(actor).is_empty(),"finished wake to standing")
	report.live_poses=observed
	report.wake_frames=frames
	host.clear()
	stage.queue_free()
	await tree.process_frame

func run(owner:SceneTree)->void:
	tree=owner
	report=owner.report
	var boxes:={}
	report.envelopes={}
	for state:String in ["awake","lying","seated"]:
		boxes[state]=envelope(state)
		report.envelopes[state]=str(boxes[state])
	report.slots={}
	for entry:Dictionary in Registry.Index.ENTRIES:
		if entry.site.ENABLED:report.slots[entry.id]=clearance(entry,boxes)
	tree.check(Registry.encounter_plan({},1703).is_empty(),"no site, no residents")
	var layout:=plan(0)
	var empty:=fresh()
	var legacy:PackedByteArray=empty.capture_snapshot()
	tree.check(Registry.publish_encounters(empty,{},1703).added==0 and empty.capture_snapshot()==legacy,"absent lots preserve original population")
	var store:=exercise()
	pressure(layout)
	await live(store)
	persistence(store,layout)
