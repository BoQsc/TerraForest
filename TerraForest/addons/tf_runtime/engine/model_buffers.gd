# SPDX-License-Identifier: 0BSD
extends RefCounted

## Private CPU preparation for baked models. All dimensions and formats
## come from the provider. Files describe data, never resource paths.
## Read one planar surface of float32 vertex attributes and int32 indices.
static func surface(file: FileAccess, vertices: int, indices: int) -> Array:
	if file == null or vertices <= 0 or indices < 3 or indices % 3 != 0:
		return []
	var remaining := file.get_length() - file.get_position()
	if vertices > remaining / 64 or indices > (remaining - vertices * 64) / 4:
		return []
	var positions := file.get_buffer(vertices * 12).to_vector3_array()
	var normals := file.get_buffer(vertices * 12).to_vector3_array()
	var tangents := file.get_buffer(vertices * 16).to_float32_array()
	var uvs := file.get_buffer(vertices * 8).to_vector2_array()
	var colors := file.get_buffer(vertices * 16).to_color_array()
	var order := file.get_buffer(indices * 4).to_int32_array()
	if positions.size() != vertices or normals.size() != vertices or uvs.size() != vertices \
			or tangents.size() != vertices * 4 or colors.size() != vertices or order.size() != indices:
		return []
	for index in order:
		if index < 0 or index >= vertices:
			return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	return arrays

## Validate the whole view set before constructing its first image.
## Each layer is a complete image, including its authored mip chain.
static func views(file: FileAccess, magic: String, size: Vector2i, count: int,
		stride: int, mipmaps: bool, format: Image.Format) -> Array[Image]:
	if file == null or count < 1 or stride < 1 or file.get_length() != 20 + count * stride:
		return []
	if file.get_buffer(4).get_string_from_ascii() != magic or file.get_32() != size.x \
			or file.get_32() != size.y or file.get_32() != count or file.get_32() != stride:
		return []
	var images: Array[Image] = []
	images.resize(count)
	for i in count:
		var image := Image.create_from_data(size.x, size.y, mipmaps, format, file.get_buffer(stride))
		if image == null or image.get_data_size() != stride:
			return []
		images[i] = image
	return images

## Consume an owned CPU image array on the rendering owner. Release it
## before uploading the next channel, even on a failed upload.
static func upload(images: Array[Image]) -> Texture2DArray:
	if images.is_empty():
		return null
	var texture := Texture2DArray.new()
	var result := texture.create_from_images(images)
	images.clear()
	return texture if result == OK else null
