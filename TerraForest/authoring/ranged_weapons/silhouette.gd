# SPDX-License-Identifier: 0BSD
# Compare a traced reference to a second, depth-tested pass of the actual
# hands. All comparisons use native reference pixels, before drawing / JPEG.
extends RefCounted

var target:=PackedByteArray()
var actual:=PackedByteArray()
var w:int
var h:int
var overlay:Image
var traced_reference:Image
var missing_source:=false

# Nail highlights are close to neutral. Dark creases carry more red than
# the olive handguard. Check channel differences before tracing connected
# components so the metal strip below the handguard stays outside.
func rifle_skin(r:int,g:int,b:int)->bool:
	if r>125 and r-g>8 and r-b>12:return true
	if r>=68:return 10*r>11*g and r-g>4 and 10*r>11*b+23 and 5*(r-g)>4*(g-b)
	return r>8 and 10*r>13*g and r-g>3 and 5*(r-g)>6*(g-b)

# Only the traced rifle photo has isolated highlights and crease specks.
# A pinhole must be fully enclosed and span at most 9 x 6 source pixels.
# Preserve open spaces and the long dark slits between touching fingers.
# Never clean up the rendered mask or the disagreement between masks.
func fill_pinholes()->void:
	var visited:=target.duplicate()
	for i in w*h:
		if visited[i]:continue
		var q:=PackedInt32Array([i])
		var head:=0
		var pinhole:=true
		var left:=i%w
		var right:=i%w
		visited[i]=1
		while head<q.size():
			var p:=q[head]
			head+=1
			if pinhole:
				left=mini(left,p%w)
				right=maxi(right,p%w)
				if q.size()>24 or right-left>=9 or int(p/w)-int(i/w)>=6:pinhole=false
				if left==0 or right==w-1 or p<w or p>=w*(h-1):pinhole=false
			for n:int in [p-w,p-1,p+1,p+w]:
				if n<0 or n>=w*h or visited[n] or absi(n%w-p%w)>1:continue
				visited[n]=1
				q.append(n)
		if pinhole:
			for p in q:target[p]=1

func trace(ref:Image,test:Image,ids:Image,seeds:Array)->void:
	w=ref.get_width()
	h=ref.get_height()
	var rgb:=ref.get_data()
	var mask:=ids.get_data()
	var pixels:=test.get_data()
	var skin:=PackedByteArray()
	skin.resize(w*h)
	target.resize(w*h)
	actual.resize(w*h)
	# Connected skin regions in these two supplied photos only. Seeds
	# exclude the optic reticle and warm metal highlights.
	for i in w*h:
		var j:=i*3
		var r:=rgb[j]
		var g:=rgb[j+1]
		var b:=rgb[j+2]
		if w==1536:
			if i>=w*554 and (i<w*558 or i%w in [766,767,768,769]):continue
			if rifle_skin(r,g,b):skin[i]=1
		elif r>23 and 10*r>11*g and r-g>4 and 10*r>11*b+23:skin[i]=1
		var green:=mask[j+1]
		if green>80 and green*5>mask[j]*8 and green*5>mask[j+2]*8:actual[i]=1
	for seed:Vector2i in seeds:
		var first:=seed.y*w+seed.x
		if not skin[first]:
			missing_source=true
			continue
		var q:=PackedInt32Array([first])
		target[first]=1
		var head:=0
		while head<q.size():
			var p:=q[head]
			head+=1
			for n:int in [p-w,p-1,p+1,p+w]:
				if n<0 or n>=w*h or target[n] or not skin[n] or absi(n%w-p%w)>1:continue
				target[n]=1
				q.append(n)
	if w==1536:fill_pinholes()
	# Preserve the color pass. Tint only the two disjoint differences.
	var border:=PackedInt32Array()
	for i in w*h:
		if target[i] and (i%w==0 or i%w==w-1 or i<w or i>=w*(h-1) or not target[i-1] or not target[i+1] or not target[i-w] or not target[i+w]):
			border.append(i)
		if target[i]==actual[i]:continue
		var j:=i*3
		pixels[j]=(pixels[j]*2+(0 if target[i] else 255))/3
		pixels[j+1]=(pixels[j+1]*2+(240 if target[i] else 0))/3
		pixels[j+2]=(pixels[j+2]*2+255)/3
	overlay=Image.create_from_data(w,h,false,Image.FORMAT_RGB8,pixels)
	# Stamp this exact source boundary on both views. The local review
	# uses a thin line so even the narrow spaces between fingers survive.
	if w==1536 and "--sculpt" in OS.get_cmdline_user_args():
		traced_reference=ref.duplicate()
		for i in border:traced_reference.set_pixel(i%w,int(i/w),Color("fff333"))
	var full:=Rect2i(0,0,w,h)
	for radius:int in [3,1]:
		var color:=Color("15161a") if radius==3 else Color("fff333")
		for i in border:
			var box:=Rect2i(i%w-radius,int(i/w)-radius,radius*2+1,radius*2+1)
			overlay.fill_rect(box.intersection(full),color)

func measure(label:String,area:Rect2i,log_result:=true)->Dictionary:
	var both:=0
	var missed:=0
	var extra:=0
	for y in range(area.position.y,area.end.y):
		var start:=y*w+area.position.x
		for i in range(start,start+area.size.x):
			if target[i] and actual[i]:both+=1
			elif target[i]:missed+=1
			elif actual[i]:extra+=1
	var warning:=""
	if missing_source or both+missed==0:warning="WARNING   REFERENCE OUTLINE UNAVAILABLE"
	elif both+extra==0:warning="WARNING   RENDERED HAND UNAVAILABLE"
	elif missed or extra:warning="WARNING   HAND SILHOUETTE MISMATCH"
	var iou:=100.*both/maxi(1,both+missed+extra)
	if log_result:print("PAIR ",label," ",warning," IoU=%.3f%% missed_px=%d extra_px=%d" % [iou,missed,extra])
	return {"warning":warning,"stats":"%s  %.1f%% IoU   -%d / +%d px" % [label,iou,missed,extra]}

func label(view:SubViewport,x:int,y:int,s:String,col:String,size:int)->void:
	var text:=Label.new()
	text.text=s
	text.position=Vector2(x,y)
	text.add_theme_font_size_override("font_size",size)
	text.add_theme_color_override("font_color",Color(col))
	view.add_child(text)

func caption(sheet:Image,metrics:Dictionary,details:Array,handling:=false,support:=false,whole:=false)->Image:
	var view:=SubViewport.new()
	view.size=Vector2i(sheet.get_width(),76+(34 if details else 0))
	view.disable_3d=true
	var bg:=ColorRect.new()
	bg.size=Vector2(view.size)
	bg.color=Color("111923")
	view.add_child(bg)
	var warning:String=metrics.warning
	for item:Dictionary in details:
		if item.warning and (not warning or "UNAVAILABLE" in item.warning):warning=item.warning
	label(view,16,3,warning if warning else "TRACED OUTLINES AGREE","ff995e" if warning else "87ffa2",23)
	label(view,int(view.size.x*.52),3,metrics.stats,"f7faff",21)
	var key:="LEFT   Reference       RIGHT   Render with overlay"
	if handling:key="LEFT   Player view       RIGHT   Registered crop"
	if support:key="K18 original     /     New pose     /     New with outline"
	if support and "--firm" in OS.get_cmdline_user_args():
		key="K20     /     Palm and thumb     /     With outline"
	if support and "--sculpt" in OS.get_cmdline_user_args():
		key="Previous mesh     /     Revised     /     Outline"
		if sheet.get_width()==1612:key="Reference   /   Previous   /   Revised   /   Outline"
	if whole:key="Reference     /     Godot     /     Godot with outline"
	if whole and sheet.get_width()==1936:key="Top   Thumb side       Bottom   Finger side"
	label(view,16,39,key,"e3ebf8",19)
	label(view,522,39,"Yellow   Traced outline","fff333",19)
	label(view,790,39,"Cyan   Missing (-)","57efff",19)
	label(view,1020,39,"Magenta   Excess (+)","ff82ee",19)
	for i in details.size():label(view,16+i*int(view.size.x/3),73,details[i].stats,"f7faff",20)
	var root:Window=(Engine.get_main_loop() as SceneTree).root
	root.add_child(view)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var strip:=view.get_texture().get_image()
	view.free()
	strip.convert(Image.FORMAT_RGB8)
	var result:=Image.create_empty(sheet.get_width(),sheet.get_height()+strip.get_height(),false,Image.FORMAT_RGB8)
	result.blit_rect(sheet,Rect2i(Vector2i.ZERO,sheet.get_size()),Vector2i.ZERO)
	result.blit_rect(strip,Rect2i(Vector2i.ZERO,strip.get_size()),Vector2i(0,sheet.get_height()))
	return result
