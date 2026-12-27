extends RefCounted
const Buffers = preload("res://addons/tf_runtime/engine/model_buffers.gd")
const Source=preload("res://addons/vegetation/source.gd")
var source=Source.new()
var meshes: Array[ArrayMesh]=[]
var materials: Array[ShaderMaterial]=[]
var bytes_views: int=0
var color_views: Texture2DArray
var normal_views: Texture2DArray
var outline: ImageTexture
var depth_views: Texture2DArray
var previous_normal_views: Texture2DArray
var previous_revision: bool=false
var proxy_materials: Array[ShaderMaterial]=[]
var gpu_optimized: bool=false
var compact_materials: bool=true
# Slots match source wood/foliage, middle, far, source shadow wood/foliage, proxy shadow.
const GPU5_SHADERS=["res://addons/vegetation/gpu5_bark.gdshader","res://addons/vegetation/gpu5_surface.gdshader","res://addons/vegetation/gpu5_middle.gdshader","res://addons/vegetation/gpu5_far.gdshader","res://addons/vegetation/gpu5_bark_shadow.gdshader","res://addons/vegetation/gpu5_surface_shadow.gdshader","res://addons/vegetation/gpu5_shadow.gdshader"]
const RC4_SHADERS=["res://addons/vegetation/bark.gdshader","res://addons/vegetation/surface.gdshader","res://addons/vegetation/proxy.gdshader","res://addons/vegetation/proxy.gdshader","res://addons/vegetation/bark.gdshader","res://addons/vegetation/surface.gdshader","res://addons/vegetation/proxy.gdshader"]

func set_gpu_optimized(value: bool)->bool:
	if previous_revision and not set_previous(false):return false
	gpu_optimized=value
	if materials.size()!=7:return false
	for i in range(materials.size()):
		var path: String=GPU5_SHADERS[i] if value else RC4_SHADERS[i]
		var shader: Shader=load(path) as Shader
		if shader==null:return false
		materials[i].shader=shader
	_uniform_cache.clear()
	return true


# RC6 compares channel-compacted source maps against the original maps. Both use
# the RC4 proxy/caster shaders; RC5 remains an explicit internal regression path.
func set_compact_materials(value: bool)->bool:
	if not source.set_compact_source(value):return false
	if not set_gpu_optimized(false):return false
	compact_materials=value
	for i in [0,1,4,5]:
		var prefix: String="Bark" if i==0 or i==4 else "Needles"
		var m: ShaderMaterial=materials[i]
		m.set_shader_parameter("base_tex",source.maps[prefix+"BaseColor"])
		m.set_shader_parameter("normal_tex",source.maps[prefix+"Normal"])
		m.set_shader_parameter("orm_tex",source.maps[prefix+"ORM"])
		if value and prefix=="Needles" and source.constant_needles_orm:
			m.shader=load("res://addons/vegetation/surface6.gdshader") as Shader
	_uniform_cache.clear()
	return true

func material_path()->String:
	return "RC6" if compact_materials else "RC4"

func material_payload()->Dictionary:
	return {"path":material_path(),"source_map_bytes":source.source_payload_bytes,"view_array_bytes":bytes_views,"source_map_info":source.source_map_info,"scope":"Image payload, not measured driver VRAM, frame bandwidth, or watts. Both source variants stay resident during A/B only."}

# All three channels address the same view. Bytes include authored mips.
const VIEW_SIZE := Vector2i(128, 256)
const VIEW_COUNT := 320
const VIEWS := {
	"color": ["views.color.bin", "F11V", 43728, true, Image.FORMAT_DXT5],
	"normal": ["views.normals.565", "F12N", 87382, true, Image.FORMAT_RGB565],
	"depth": ["views.depth.r8", "F12D", 32768, false, Image.FORMAT_R8],
}
const DATA := "res://addons/vegetation/data/"
var prepared_images: Dictionary = {}

static func _outline() -> Image:
	var file := FileAccess.open(DATA + "views.outline.bin", FileAccess.READ)
	var bytes := 13 * VIEW_COUNT * 16
	if file == null or file.get_length() != 12 + bytes or file.get_buffer(4).get_string_from_ascii() != "F11E":
		return null
	if file.get_32() != 13 or file.get_32() != VIEW_COUNT:
		return null
	var pixels := file.get_buffer(bytes)
	if pixels.size() != bytes:
		return null
	return Image.create_from_data(13, VIEW_COUNT, false, Image.FORMAT_RGBAF, pixels)

# Both startup paths use the same schema. The worker keeps CPU images
# private until take(). Synchronous loading uploads one channel at a time.
func _read_views(deferred: bool) -> Dictionary:
	var packet := {}
	var payload := 0
	for key: String in VIEWS:
		var spec: Array = VIEWS[key]
		var file := FileAccess.open(DATA + spec[0], FileAccess.READ)
		var images := Buffers.views(file, spec[1], VIEW_SIZE, VIEW_COUNT, spec[2], spec[3], spec[4])
		if images.is_empty():
			return {}
		payload += VIEW_COUNT * int(spec[2])
		if deferred:
			packet[key] = images
		else:
			packet[key] = Buffers.upload(images)
			if packet[key] == null:
				return {}
	var profile := _outline()
	if profile == null:
		return {}
	packet.outline = profile if deferred else ImageTexture.create_from_image(profile)
	bytes_views = payload
	return packet

static func grid() -> Array:
	var v: PackedVector3Array=PackedVector3Array();var normals: PackedVector3Array=PackedVector3Array();var ix: PackedInt32Array=PackedInt32Array()
	for y in range(13):
		for x in range(9):v.append(Vector3((float(x)/8.0-0.5)*10.0,(float(y)/12.0-0.5)*20.0,-1));normals.append(Vector3(0,0,1))
	for y in range(12):
		for x in range(8):
			var a: int=y*9+x;ix.append_array(PackedInt32Array([a,a+9,a+1,a+1,a+9,a+10]))
	var a: Array=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_INDEX]=ix;return a

static func polygon() -> Array:
	var v: PackedVector3Array=PackedVector3Array();var n: PackedVector3Array=PackedVector3Array();var ix: PackedInt32Array=PackedInt32Array()
	for i in range(13):v.append(Vector3(0,0,i));n.append(Vector3(0,0,1))
	for i in range(12):ix.append_array(PackedInt32Array([12,(i+1)%12,i]))
	var a: Array=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=n;a[Mesh.ARRAY_INDEX]=ix;return a

func prepare_data() -> bool:
	if not prepared_images.is_empty() or not meshes.is_empty() or not source.open(true):
		return false
	prepared_images = _read_views(true)
	if prepared_images.is_empty():
		# A synchronous retry must not see the abandoned CPU-only maps.
		source = Source.new()
		return false
	return true

func publish_data() -> bool:
	if prepared_images.is_empty():
		return false
	var packet := prepared_images
	prepared_images = {}
	if not source.publish_maps():
		return false
	for key in VIEWS:
		packet[key] = Buffers.upload(packet[key])
		if packet[key] == null:
			return false
	packet.outline = ImageTexture.create_from_image(packet.outline)
	return _install(packet)

func set_previous(value: bool)->bool:
	# Legacy comparison assets are intentionally excluded from the runtime package.
	return not value

func build() -> bool:
	if not meshes.is_empty() or not prepared_images.is_empty() or not source.open():
		return false
	return _install(_read_views(false))

func _install(packet: Dictionary) -> bool:
	if packet.is_empty() or packet.outline == null:
		return false
	color_views = packet.color
	normal_views = packet.normal
	depth_views = packet.depth
	outline = packet.outline
	# Choose the final material before binding maps or constructing surfaces.
	# RC4 and GPU5 still use the explicit comparison switches above.
	if compact_materials != source.compact_source and not source.set_compact_source(compact_materials):
		return false
	var needles: String = RC4_SHADERS[1]
	if compact_materials and source.constant_needles_orm:
		needles = "res://addons/vegetation/surface6.gdshader"
	var proxy_shader := load(RC4_SHADERS[2]) as Shader
	if proxy_shader == null:
		return false
	var silhouette := polygon()
	for kind in 5:
		var mesh: ArrayMesh
		if kind == 0 or kind == 3:
			var parts: Array[ShaderMaterial] = [source.material(RC4_SHADERS[0], 0), source.material(needles, 1)]
			for part in parts:
				if part.shader == null:
					return false
				part.set_shader_parameter("shadow_only", kind == 3)
				materials.append(part)
			mesh = source.mesh(parts)
		else:
			var m := ShaderMaterial.new()
			m.shader = proxy_shader
			m.set_shader_parameter("color_views", color_views)
			m.set_shader_parameter("normal_depth_views", normal_views)
			m.set_shader_parameter("depth_views", depth_views)
			m.set_shader_parameter("outline_texture", outline)
			m.set_shader_parameter("depth_shape", kind == 1)
			m.set_shader_parameter("distant", kind == 2)
			m.set_shader_parameter("shadow_only", kind == 4)
			materials.append(m)
			proxy_materials.append(m)
			mesh = ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, grid() if kind == 1 else silhouette)
			mesh.surface_set_material(0, m)
			mesh.custom_aabb = AABB(Vector3(-13, -4, -13), Vector3(26, 28, 26))
		meshes.append(mesh)
	return true

## The renderer and falling trees keep their meshes. Once both accept
## them, only the material maps are needed for later shader changes.
func release_upload_geometry() -> void:
	if meshes.size() == 5:
		var empty: Array[Array] = []
		source.arrays = empty

var _uniform_cache: Dictionary={}
var uniform_writes: int=0

func _set_shared(name: String,value: Variant)->void:
	if _uniform_cache.has(name) and _uniform_cache[name]==value:return
	_uniform_cache[name]=value
	for m in materials:
		m.set_shader_parameter(name,value)
		uniform_writes+=1

func uniforms(eye: Vector3,sun: Vector3,t: float,wind: float,range_m: float,animate: bool=true)->void:
	_set_shared("eye_world",eye)
	_set_shared("sun_direction",sun)
	_set_shared("wind_amount",wind)
	_set_shared("far_distance",range_m)
	if animate or wind!=0.0 or not _uniform_cache.has("clock_seconds"):
		_set_shared("clock_seconds",fposmod(t,4096.0))
