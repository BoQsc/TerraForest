# SPDX-License-Identifier: 0BSD
extends SceneTree

var textures:Array[ImageTexture]=[]

func _initialize()->void:
 run.call_deferred()

func run()->void:
 # Immutable images and textures stay referenced until the rendering queue is
 # drained. No project world, worker, streaming system or native code is used.
 var images:Array[Image]=[]
 for format in [Image.FORMAT_RGBA8,Image.FORMAT_R8,Image.FORMAT_RGBAF]:
  for index in 16:
   var image:=Image.create_empty(32,32,false,format)
   image.fill(Color(float(index)/16.0,0.3,0.7,1.0))
   images.append(image)
   textures.append(ImageTexture.create_from_image(image))
 for mode in ["retained","temporary"]:
  for frame in 8:
   for index in textures.size():
    var image:Image=images[index] if mode=="retained" else images[index].duplicate()
    textures[index].update(image)
   await RenderingServer.frame_post_draw
  for index in textures.size():
   var image:=textures[index].get_image()
   if image==null or image.is_empty() or image.get_data()!=images[index].get_data():
    push_error("Texture handoff content mismatch: "+mode)
    quit(1)
    return
  print("RENDER_TEXTURE_STAGE ",mode," passed")
 print("RENDER_TEXTURE_HANDOFF failures=0 textures=",textures.size()," engine=",Engine.get_version_info().string)
 textures.clear();images.clear()
 await process_frame
 quit()
