# SPDX-License-Identifier: 0BSD
extends ShaderMaterial
## Keep the bake's original pixels serializable even with the headless renderer.
## GPU arrays are recreated while the resource loads, before actor admission.
@export var texture_images:Dictionary={}:
	set(value):
		texture_images=value
		for parameter:String in texture_images:
			var images:Array[Image]=[];images.assign(texture_images[parameter])
			var texture:=Texture2DArray.new()
			if texture.create_from_images(images)!=OK:push_error("Character texture array failed: "+parameter);continue
			set_shader_parameter(parameter,texture)

func prepare_for_bake_save()->void:
	# Dynamic shader properties bypass Object._validate_property. Explicitly
	# remove their GPU overrides before saving; the exported CPU images rebuild
	# those overrides on load, including when a headless bake created the asset.
	for parameter:String in texture_images:set_shader_parameter(parameter,null)
