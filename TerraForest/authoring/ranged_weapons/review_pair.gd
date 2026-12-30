# SPDX-License-Identifier: 0BSD
# Local review only. The supplied images are never bound to the scene.
extends RefCounted

const Outline=preload("silhouette.gd")
const Distances=preload("static_distances.gd")
const MATCHED:=["voran-eye","korven_holo-eye","korven_holo-index","korven_holo-support"]
var ids:={}
var hardware:={}
var shots:={}
var inspections:={}
var clay:={}
var output:String

func check_warning()->bool:
	if not Distances.verify():return false
	var probe:=Outline.new()
	probe.w=3
	probe.h=1
	var roi:=Rect2i(0,0,3,1)
	probe.target=PackedByteArray([0,1,1])
	probe.actual=probe.target.duplicate()
	if probe.measure("",roi,false).warning:return false
	probe.actual[0]=1
	if "MISMATCH" not in probe.measure("",roi,false).warning:return false
	probe.actual=PackedByteArray([0,1,0])
	if "MISMATCH" not in probe.measure("",roi,false).warning:return false
	probe.actual.fill(0)
	if "RENDERED HAND UNAVAILABLE" not in probe.measure("",roi,false).warning:return false
	probe.target.fill(0)
	probe.actual[1]=1
	if "REFERENCE OUTLINE UNAVAILABLE" not in probe.measure("",roi,false).warning:return false
	print("PAIR warning checks passed: identical, one missing, one extra, empty render, absent reference")
	return true

func record(label:String,img:Image)->void:
	if label in MATCHED:
		shots[label]=img.duplicate()
	if "-primary-only-" in label or "-both-hands-" in label:
		inspections[label]=img.duplicate()

func put(label:String,img:Image,kib:int,inspection:=false)->bool:
	# Measure the real encoder output in memory before allocating a file.
	# Only inspection sheets may use smaller tiles. Keep the aligned
	# reference, raw ID masks and every warning at their original scale.
	var sizes:=[1.,.88,.75,.66] if inspection else [1.]
	var bytes:=0
	if inspection and label=="both-hands" and kib>95:
		# Recheck the rejected full sheet at the previous final quality.
		print("JPEG full inspection at 0.23 bytes=",img.save_jpg_to_buffer(.23).size()," old_limit=",95*1024)
	for scale in sizes:
		var sheet:=img
		if scale!=1.:
			sheet=img.duplicate()
			sheet.resize(roundi(img.get_width()*scale),roundi(img.get_height()*scale),Image.INTERPOLATE_LANCZOS)
		var q:=.95
		var minimum:=.48 if inspection and scale!=sizes.back() else .2
		while q>=minimum:
			var data:=sheet.save_jpg_to_buffer(q)
			bytes=data.size()
			if bytes<4 or data[0]!=255 or data[1]!=216:
				print("PAIR JPEG encoder error ",label)
				return false
			if bytes<=kib*1024:
				var dest:=FileAccess.open(output.path_join(label+".jpg"),FileAccess.WRITE)
				if not dest or not dest.store_buffer(data):
					print("PAIR write failed ",label," bytes=",bytes)
					return false
				dest.flush()
				if dest.get_length()!=bytes:
					print("PAIR incomplete write ",label," bytes=",dest.get_length()," expected=",bytes)
					return false
				print("JPEG ",label," ",sheet.get_size()," quality=",snappedf(q,.01)," bytes=",bytes)
				return true
			q-=.04
	print("PAIR JPEG oversized ",label," bytes=",bytes," limit=",kib*1024)
	return false

func pair(label:String,ref:Image,outline:Outline,area:Rect2i,kib:int)->bool:
	var test:=outline.overlay
	if ref.get_size()!=test.get_size():return unavailable()
	var sheet:=Image.create_empty(area.size.x*2+4,area.size.y,false,Image.FORMAT_RGB8)
	sheet.fill(Color("e5e9ec"))
	sheet.blit_rect(ref,area,Vector2i.ZERO)
	sheet.blit_rect(test,area,Vector2i(area.size.x+4,0))
	if "--pairs" in OS.get_cmdline_user_args() and label.ends_with("-pair"):
		var w:int={"wrist-pair":1320,"thumb-pair":1360,"voran-pair":1920,"korven-pair":2048}[label]
		sheet.resize(w,roundi(float(w)*sheet.get_height()/sheet.get_width()),Image.INTERPOLATE_LANCZOS)
	var metrics:=outline.measure(label.trim_suffix("-pair").to_upper(),area)
	var details:=[]
	if label=="korven-pair":
		details.append(outline.measure("FPV",Rect2i(0,0,1536,554)))
		details.append(outline.measure("PRIMARY",Rect2i(0,558,766,466)))
		details.append(outline.measure("SUPPORT",Rect2i(770,558,766,466)))
	sheet=await outline.caption(sheet,metrics,details)
	return put(label,sheet,kib)

func handling_sheet(outline:Outline,player:Image)->bool:
	# All three clean views come from the same captures as the diagnostic
	# boards. Only the registered centre band has a matching reference.
	var sheet:=Image.create_empty(2564,1444,false,Image.FORMAT_RGB8)
	sheet.fill(Color("111923"))
	var frame:=Rect2i(0,0,1280,720)
	if player.get_size()!=frame.size:player.resize(frame.size.x,frame.size.y,Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(player,frame,Vector2i.ZERO)
	var crop:=Rect2i(0,0,1536,554)
	var trace:=outline.overlay.get_region(crop)
	trace.resize(1280,462,Image.INTERPOLATE_LANCZOS)
	trace=await outline.caption(trace,outline.measure("FPV",crop,false),[],true)
	sheet.blit_rect(trace,Rect2i(Vector2i.ZERO,trace.get_size()),Vector2i(1284,129))
	for side in 2:
		var key:="korven_holo-both-hands-"+str(side)
		if not inspections.has(key):return unavailable()
		var panel:Image=inspections[key]
		if panel.get_size()!=frame.size:
			panel=panel.duplicate()
			panel.resize(frame.size.x,frame.size.y,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(panel,frame,Vector2i(side*1284,724))
	return put("korven-handling",sheet,410,true)

func inspection_sheet(tag:String,kib:int)->bool:
	var segment:="--opposition" in OS.get_cmdline_user_args()
	var detail:=tag=="both-hands" and "--refined" in OS.get_cmdline_user_args()
	var stride:=683 if segment else 454
	var sheet:=Image.create_empty(1604,stride*2-4+(454 if detail else 0),false,Image.FORMAT_RGB8)
	sheet.fill(Color("e5e9ec"))
	for row in 2:
		for side in 2:
			var key:String=["voran","korven_holo"][row]+"-"+tag+"-"+str(side)
			if not inspections.has(key):return unavailable()
			var panel:Image=inspections[key]
			panel.resize(800,450,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(panel,Rect2i(0,0,800,450),Vector2i(side*804,row*stride))
			if segment:
				if not inspections.has(key+"-segment"):return unavailable()
				var full:Image=inspections[key+"-segment"]
				# The overview camera validates every arm vertex inside
				# this central strip, including both forearm ends.
				full.resize(800,450,Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(full,Rect2i(0,112,800,225),Vector2i(side*804,row*stride+454))
	if detail:
		for i in 2:
			var key:String="korven_holo-both-hands-0-"+["fixed","oblique"][i]+"-detail"
			if not inspections.has(key):return unavailable()
			var panel:Image=inspections[key]
			panel.resize(800,450,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(panel,Rect2i(0,0,800,450),Vector2i(i*804,stride*2))
	return put(tag,sheet,kib,segment)

# Keep the two wrist contours separate where the colour mask merges
# them. Include occluded edges so depth overlap is explicit in the log.
func wrist_bounds(camera:Camera3D,hand:MeshInstance3D,side:int)->void:
	var arrays:=hand.mesh.surface_get_arrays(0)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var index:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	# Clip whole triangles before projecting, including the newly exposed
	# edge along the camera near plane. A forearm can extend behind the eye.
	var local:=camera.global_transform.affine_inverse()*hand.global_transform*points
	var lines:=PackedVector2Array()
	var scale_xy:=Vector2(1672,941)/camera.get_viewport().get_visible_rect().size
	for t in range(0,index.size(),3):
		var polygon:=PackedVector2Array()
		for i in 3:
			var a:=local[index[t+i]]
			var b:=local[index[t+(i+1)%3]]
			var inside:=a.z<=-camera.near
			if inside:polygon.append(camera.unproject_position(camera.global_transform*a)*scale_xy)
			if inside!=(b.z<=-camera.near):
				var edge:=a.lerp(b,inverse_lerp(a.z,b.z,-camera.near))
				polygon.append(camera.unproject_position(camera.global_transform*edge)*scale_xy)
		for i in polygon.size():
			lines.append(polygon[i-1])
			lines.append(polygon[i])
	var intervals:={}
	for y in [725,800,875,930]:
		var lo:=INF
		var hi:=-INF
		for i in range(0,lines.size(),2):
			var a:=lines[i]
			var b:=lines[i+1]
			if (a.y<y)==(b.y<y):continue
			var x:=lerpf(a.x,b.x,inverse_lerp(a.y,b.y,y))
			lo=minf(lo,x)
			hi=maxf(hi,x)
		if is_finite(lo):intervals[y]=Vector2i(roundi(lo),roundi(hi))
	print("PAIR voran side=",side," projected_x_px=",intervals)

func align(source:Dictionary)->Array[Image]:
	var pistol:Image=source.get("voran-eye")
	if pistol!=null:pistol.resize(1672,941,Image.INTERPOLATE_LANCZOS)
	var top:Image=source["korven_holo-eye"]
	top.resize(1536,864,Image.INTERPOLATE_LANCZOS)
	var rifle:=Image.create_empty(1536,1024,false,Image.FORMAT_RGB8)
	rifle.fill(Color("e5e9ec"))
	rifle.blit_rect(top,Rect2i(0,155,1536,554),Vector2i.ZERO)
	var i:=0
	for key in ["korven_holo-index","korven_holo-support"]:
		var detail:Image=source[key]
		detail.resize(828,466,Image.INTERPOLATE_LANCZOS)
		rifle.blit_rect(detail,Rect2i(31,0,766,466),Vector2i(i*770,558))
		i+=1
	return [pistol,rifle]

func unavailable()->bool:
	print("WARNING   REFERENCE OR RENDER UNAVAILABLE. No valid outline.")
	return false

# Read the retained native control only after recording the new frame.
# All three panels show the same window around the user's marked area.
func support_review(rifle:Outline,player:Image,prop:Image,ref:Image)->bool:
	var path:=ProjectSettings.globalize_path("res://reports/ranged_weapons/20261230T082855758867Z/korven-eye.jpg")
	var expected:="2411f748aeb9f83a79aa6b07957b4d0573b363c6287c133bc49b24fcf5cf18f0"
	if "--sculpt" in OS.get_cmdline_user_args():
		path=ProjectSettings.globalize_path("res://reports/ranged_weapons/20261230T114914466757Z/korven-eye.jpg")
		expected="ad8e9b5b8441283cca28ac240b2d86772476c055820be9b0350b1f02d0b9ed6c"
	elif "--firm" in OS.get_cmdline_user_args():
		path=ProjectSettings.globalize_path("res://reports/ranged_weapons/20261230T090949525520Z/korven-eye.jpg")
		expected="aae9b39334478536854ad37d05e4819575d2cb3cf008c42fb67dc005e9e9e4b5"
	if FileAccess.get_sha256(path)!=expected:return unavailable()
	var before:=Image.load_from_file(path)
	if before==null:return unavailable()
	before.convert(Image.FORMAT_RGB8)
	if "--sculpt" in OS.get_cmdline_user_args():
		# Use the same registered rays in both 1920 x 1080 frames. The
		# reference is the centre band of the original 1536 x 864 eye.
		if before.get_size()!=player.get_size():return unavailable()
		var thumb:=Rect2i(700,137,128,128)
		var scale_eye:=Vector2(player.get_size())/Vector2(1536,864)
		var raw:=Rect2i(Vector2i((Vector2(thumb.position+Vector2i(0,155))*scale_eye).round()),Vector2i((Vector2(thumb.size)*scale_eye).round()))
		var closeup:=Image.create_empty(1612,400,false,Image.FORMAT_RGB8)
		closeup.fill(Color("e5e9ec"))
		var tiles:=[ref.get_region(thumb),before.get_region(raw),player.get_region(raw),rifle.overlay.get_region(thumb)]
		for i in tiles.size():
			tiles[i].resize(400,400,Image.INTERPOLATE_LANCZOS)
			closeup.blit_rect(tiles[i],Rect2i(0,0,400,400),Vector2i(404*i,0))
		closeup=await rifle.caption(closeup,rifle.measure("THUMB",thumb),[],false,true)
		if not put("thumb-review",closeup,76):return false
	var area:=Rect2i(528,88,400,384)
	if "--firm" in OS.get_cmdline_user_args():area=Rect2i(616,105,275,264)
	# Include the heel and use the exact same crop as the matte comparison.
	if "--sculpt" in OS.get_cmdline_user_args():area=Rect2i(652,135,256,308)
	var height:=roundi(500.*area.size.y/area.size.x)
	var sheet:=Image.create_empty(1508,height,false,Image.FORMAT_RGB8)
	sheet.fill(Color("e5e9ec"))
	for panel in 3:
		var tile:Image
		if panel==2:tile=rifle.overlay.get_region(area)
		else:
			var source:=before if panel==0 else player
			var scale:=Vector2(source.get_size())/Vector2(1536,864)
			var start:=Vector2(area.position+Vector2i(0,155))*scale
			tile=source.get_region(Rect2i(Vector2i(start.round()),Vector2i((Vector2(area.size)*scale).round())))
		tile.resize(500,height,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(tile,Rect2i(0,0,500,height),Vector2i(504*panel,0))
	# Count clear background between the support hand and the handguard.
	# Do not count the space under the arm or the background above the tip.
	var pixels:=prop.get_data()
	var sky:=0
	for y in range(198,312):
		var seen:=false
		var gap:=0
		for x in range(655,854):
			var i:=y*1536+x
			if rifle.actual[i]:
				seen=true
			elif maxi(pixels[3*i],pixels[3*i+2])>2*pixels[3*i+1]:
				if seen:sky+=gap
				break
			elif seen:gap+=1
	print("PAIR support daylight_px=",sky)
	if sky:print("WARNING   BACKGROUND BETWEEN SUPPORT HAND AND RIFLE")
	sheet=await rifle.caption(sheet,rifle.measure("SUPPORT HAND",area),[],false,true)
	return put("support-change",sheet,78 if "--sculpt" in OS.get_cmdline_user_args() else 56)

# Do not rescale individual hands to fit a reference. Use the same
# registration as the full overlay, including the complete far-side crop.
func whole_hand(rifle:Outline,ref:Image,render:Image)->bool:
	var sheet:=Image.create_empty(2306,994,false,Image.FORMAT_RGB8)
	sheet.fill(Color("e5e9ec"))
	var upper:=Rect2i(190,30,766,524)
	var lower:=Rect2i(770,558,766,466)
	var panels:=[ref,render,rifle.overlay]
	for i in panels.size():
		sheet.blit_rect(panels[i],upper,Vector2i(i*770,0))
		sheet.blit_rect(panels[i],lower,Vector2i(i*770,528))
	var top:=rifle.measure("WHOLE HAND",upper)
	var bottom:=rifle.measure("FINGERS",lower,false)
	sheet=await rifle.caption(sheet,top,[bottom],false,true,true)
	return put("whole-hand",sheet,142 if "--firm" in OS.get_cmdline_user_args() else 110 if "--sculpt" in OS.get_cmdline_user_args() else 204)

# The 256 × 308 crop maps to (652,135) in the original eye panel.
# Compare masks before scaling. Don't let a good forearm score hide the web.
func palm_review(rifle:Outline,ref:Image,render:Image)->bool:
	if rifle.traced_reference==null or rifle.missing_source:return unavailable()
	var palm:=Rect2i(652,135,256,308)
	var pads:=Rect2i(974,631,384,324)
	if not clay.has_all(["korven_holo-eye","korven_holo-support"]):return unavailable()
	# Reuse the registered crops. Only the two support-hand shots need
	# a matte pass, and the unused index panel is outside both crops.
	clay["korven_holo-index"]=Image.create_empty(828,466,false,Image.FORMAT_RGB8)
	var neutral:=align(clay)[1]
	for area:Rect2i in [palm,pads]:
		if neutral.get_region(area).get_data()==render.get_region(area).get_data():return unavailable()
	var views:=[ref,rifle.traced_reference,render,neutral,rifle.overlay]
	var width:=388*views.size()-4
	var view:=SubViewport.new()
	view.size=Vector2i(width,44)
	view.disable_3d=true
	var bg:=ColorRect.new()
	bg.size=Vector2(view.size)
	bg.color=Color("111923")
	view.add_child(bg)
	var titles:=["Reference","Reference outline","Reworked mesh","Untextured mesh","Mesh vs. reference"]
	for i in views.size():rifle.label(view,i*388+14,6,titles[i],"f6f7fa",22)
	var tree:SceneTree=Engine.get_main_loop()
	tree.root.add_child(view)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var header:=view.get_texture().get_image()
	view.free()
	header.convert(Image.FORMAT_RGB8)
	var sheet:=Image.create_empty(width,834,false,Image.FORMAT_RGB8)
	sheet.fill(Color("e5e9ec"))
	sheet.blit_rect(header,Rect2i(Vector2i.ZERO,header.get_size()),Vector2i.ZERO)
	for i in views.size():
		var region:Image=views[i].get_region(palm)
		region.resize(384,462,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(region,Rect2i(0,0,384,462),Vector2i(388*i,44))
		sheet.blit_rect(views[i],pads,Vector2i(388*i,510))
	var top:=rifle.measure("PALM + THUMB",palm)
	var bottom:=rifle.measure("FINGER PADS",pads)
	sheet=await rifle.caption(sheet,top,[bottom],false,false,true)
	return put("palm-review",sheet,266)

func build(args:PackedStringArray,folder:String)->bool:
	output=folder
	var refs:Array[Image]=[]
	for arg in args:
		if not arg.begins_with("--reference="):continue
		var ref:=Image.load_from_file(arg.trim_prefix("--reference="))
		if ref==null or ref.is_empty():return unavailable()
		ref.convert(Image.FORMAT_RGB8)
		refs.append(ref)
	var seated:="--seated" in args or "--wrap" in args or "--firm" in args or "--sculpt" in args
	var count:=3 if seated else 4
	if refs.size()!=2 or shots.size()!=count or ids.size()!=count or hardware.size()!=count:return unavailable()
	if refs[0].get_size()!=Vector2i(1672,941) or refs[1].get_size()!=Vector2i(1536,1024):return unavailable()
	var player:Image=shots["korven_holo-eye"]
	# align() resizes its inputs. Keep the original frame for inspection.
	if "--candidate" in args or seated:player=player.duplicate()
	var aligned:=align(shots)
	var masks:=align(ids)
	var props:=align(hardware)
	var pistol:=Outline.new()
	var rifle:=Outline.new()
	if not seated:pistol.trace(refs[0],aligned[0],masks[0],[Vector2i(1030,720),Vector2i(1140,740)])
	rifle.trace(refs[1],aligned[1],masks[1],[Vector2i(700,400),Vector2i(230,835),Vector2i(1050,837)])
	# Check the registered trace independently of any pose. In particular
	# the lower edge of the olive handguard and the red reticle are metal
	# and glass. A bright thumbnail highlight still belongs to the hand.
	if rifle.target[757*1536+815] or rifle.target[82*1536+981] or not rifle.target[158*1536+783]:
		rifle.missing_source=true
	print("PAIR reference pixels VORAN=",pistol.target.count(1)," KORVEN=",rifle.target.count(1))
	if not seated:edges("VORAN",pistol,props[0],Rect2i(0,0,1672,941))
	edges("FPV",rifle,props[1],Rect2i(0,0,1536,554))
	edges("PRIMARY",rifle,props[1],Rect2i(0,558,766,466))
	edges("SUPPORT",rifle,props[1],Rect2i(770,558,766,466))
	var reduced:="--pairs" in args
	if seated:
		if not await support_review(rifle,player,props[1],refs[1]):return false
		if "--sculpt" in args and not await palm_review(rifle,refs[1],aligned[1]):return false
		if "--seated" not in args and not await whole_hand(rifle,refs[1],aligned[1]):return false
		return await pair("korven-pair",refs[1],rifle,Rect2i(0,0,1536,1024),144 if "--wrap" in args else 82)
	if not await pair("voran-pair",refs[0],pistol,Rect2i(0,0,1672,941),47 if reduced else 245):return false
	if not await pair("korven-pair",refs[1],rifle,Rect2i(0,0,1536,1024),104 if reduced else 455):return false
	if "--candidate" in args:
		if not await handling_sheet(rifle,player):return false
	if not await pair("wrist-pair",refs[0],pistol,Rect2i(816,423,722,518),48 if reduced else 155):return false
	if not await pair("thumb-pair",refs[1],rifle,Rect2i(321,0,806,554),52 if reduced else 185):return false
	if "--contact-static" in args:
		var extra:="--refined" in args
		if not inspection_sheet("both-hands",240 if extra else 95):return false
		if not inspection_sheet("primary-only",170 if extra else 70):return false
	return true

func edges(tag:String,outline:Outline,prop:Image,area:Rect2i)->void:
	var rgb:=prop.get_data()
	var over:=0
	var slide:=0
	var magazine:=0
	var exposed:=0
	for y in range(area.position.y,area.end.y):
		var first:=y*outline.w+area.position.x
		for i in range(first,first+area.size.x):
			if not outline.target[i]:continue
			var red:=rgb[3*i]
			var green:=rgb[3*i+1]
			var blue:=rgb[3*i+2]
			if maxi(red,blue)<128 or maxi(red,blue)<2*green:continue
			over+=1
			if not outline.actual[i]:exposed+=1
			if mini(red,blue)>128:magazine+=1
			elif blue>red:slide+=1
	var missed:=Distances.peak(outline.target,outline.actual,outline.w,area)
	var extra:=Distances.peak(outline.actual,outline.target,outline.w,area)
	print("EDGE ",tag," missing_x_y_px=",missed," extra_x_y_px=",extra,
		" over_prop=",over," exposed=",exposed," slide_sights=",slide," magazine=",magazine)
