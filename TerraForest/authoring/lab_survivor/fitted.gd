# SPDX-License-Identifier: 0BSD
# Read wrist-local assets from the checkpoint without invoking the fit,
# loading the MeshLibrary or running the original item and hand solvers.
extends RefCounted

const Packet = preload("construction.gd")
const ShaderSource = preload("res://addons/addon_character_calibration/anatomy/grip.gdshader")
const CURRENT := "res://authoring/lab_survivor/survivor.glb"
var performance:Dictionary
var data:Dictionary
var blob:PackedByteArray
var material:ShaderMaterial

func bytes(ref:Array) -> PackedByteArray:
	return blob.slice(int(ref[0]),int(ref[0])+int(ref[1]))

static func view(glb:PackedByteArray,doc:Dictionary,i:int) -> PackedByteArray:
	var entry:Dictionary = doc.bufferViews[i]
	var start := 28+glb.decode_u32(12)+int(entry.byteOffset)
	return glb.slice(start,start+int(entry.byteLength))

static func texture(png:PackedByteArray) -> ImageTexture:
	var image := Image.new()
	if image.load_png_from_buffer(png)!=OK:return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

# New item studies should fail closed on a construction-only file. The
# construction rings, editable skin and closed shaft have different indices.
func read_current(glb:=PackedByteArray()) -> bool:
	if glb.is_empty():glb = FileAccess.get_file_as_bytes(CURRENT)
	if glb.size()<28 or glb.decode_u32(0)!=0x46546c67:return false
	if not read(glb):return false
	var shapes:Dictionary = data.hands
	return int(shapes.base.v[1])==3087*12 and int(shapes.closed.v[1])==2170*12 \
		and int(shapes.feed.v[1])==int(shapes.closed.v[1]) \
		and performance.get("takes",{}).get("FP_AxeChopStone",{}).has("joints")

# A wrist-local reference for a new item, with the original chart, grip
# surface and joint parameters. This does not fit the new item for the user.
func grip_reference(action:String,tick:int,right:bool) -> Dictionary:
	var frame := pose(action,tick)
	if frame.is_empty():return {}
	var take:Dictionary = performance.takes[action]
	if not take.has("joints"):return {}
	var i := int(right)
	var at := int(take.joints[0])+136*tick+68*i
	if (tick+1)*136>int(take.joints[1]):return {}
	var q := blob.slice(at,at+32).to_float32_array()
	var label:String = take.poses[i]
	if label.is_empty():label = "Relaxed"
	return {"mesh":hand(right,label),"pose":label,"wrist":frame.HandR if right else frame.HandL,
		"feed":frame.feed[i],"mount":frame.Tool,
		"joint_turn":Vector4(q[0],q[1],q[2],q[3]),"joint_end":Vector4(q[4],q[5],q[6],q[7])}

func read(glb:PackedByteArray) -> bool:
	var size := glb.decode_u32(12)
	var doc:Dictionary = JSON.parse_string(glb.slice(20,20+size).get_string_from_utf8())
	var spec:Dictionary = doc.get("extras",{}).get("terraForest",{})
	if spec.get("version")!=1:return false
	var raw := view(glb,doc,int(spec.fittedZlib)).decompress_dynamic(32*1024*1024,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()<4 or Packet.digest(raw)!=spec.fittedSHA256:return false
	var start := 4+raw.decode_u32(0)
	data = JSON.parse_string(raw.slice(4,start).get_string_from_utf8())
	blob = raw.slice(start)
	performance = {}
	if spec.has("performanceZlib"):
		var previous := view(glb,doc,int(spec.previous))
		if Packet.digest(previous)!=spec.previousSHA256:return false
		var extra := view(glb,doc,int(spec.performanceZlib)).decompress_dynamic(96*1024*1024,FileAccess.COMPRESSION_DEFLATE)
		if extra.size()<4 or Packet.digest(extra)!=spec.performanceSHA256:return false
		var begin := 4+extra.decode_u32(0)
		performance = JSON.parse_string(extra.slice(4,begin).get_string_from_utf8())
		if int(performance.cut)!=blob.size():return false
		blob.append_array(extra.slice(begin))
	var skin := texture(view(glb,doc,int(doc.images[1].bufferView)))
	var palm := texture(bytes(data.palm))
	if not skin or not palm:return false
	material = ShaderMaterial.new()
	material.shader = ShaderSource
	material.set_shader_parameter("cloth_or_skin",skin)
	material.set_shader_parameter("palm",palm)
	return true

func vertices(shape:Dictionary,reflect:bool) -> Array:
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	var points := bytes(shape.v).to_vector3_array()
	var normals := bytes(shape.n).to_vector3_array()
	result[Mesh.ARRAY_VERTEX] = Transform3D.FLIP_X*points if reflect else points
	result[Mesh.ARRAY_NORMAL] = Transform3D.FLIP_X*normals if reflect else normals
	return result

func hand(right:bool,pose:="Relaxed") -> ArrayMesh:
	if pose not in ["Relaxed","PowerGrip","Slide"] and not data.hands.poses.has(pose):
		push_error("Unknown survivor hand pose "+pose)
		return null
	var shaft := pose in ["PowerGrip","Slide"]
	var source:Dictionary = data.hands.closed if shaft else data.hands.base
	var geometry:Dictionary = data.hands.poses.get(pose,source)
	var arrays := vertices(geometry,right==geometry.get("left",false))
	var faces := bytes(source.i).to_int32_array()
	if not right:faces.reverse()
	arrays[Mesh.ARRAY_INDEX] = faces
	arrays[Mesh.ARRAY_TEX_UV] = bytes(source.uv).to_vector2_array()
	arrays[Mesh.ARRAY_TEX_UV2] = bytes(source.uv2).to_vector2_array()
	arrays[Mesh.ARRAY_COLOR] = bytes(geometry.get("c",source.c)).to_color_array()
	var targets := []
	var mesh := ArrayMesh.new()
	if pose=="Slide":
		mesh.add_blend_shape("Feed")
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		targets.append(vertices(data.hands.feed,not right))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,targets)
	var mat := material
	if pose=="Relaxed":
		mat = material.duplicate()
		mat.set_shader_parameter("free_fingers",true)
	mesh.surface_set_material(0,mat)
	return mesh

# Returns the two solved arm chains, the equipment mount and finger release.
# First-person transforms include the sample lens, so keep its frame intact.
func sample(action:String,tick:int,first_person:bool) -> Dictionary:
	if not data.tools.has(action):return {}
	var clip:Dictionary = data.tools[action]
	var ref:Array = clip.view if first_person else clip.body
	var offset := 344*tick
	if tick<0 or offset+344>int(ref[1]):return {}
	var p := blob.slice(int(ref[0])+offset,int(ref[0])+offset+344)
	return decode_pose(p)

# Access captured arm, mount and lens motion before glTF interpolation.
# The expanded FP takes use camera-space arms, with the tool wrist-local.
func pose(action:String,tick:int) -> Dictionary:
	if not performance.get("takes",{}).has(action):return {}
	var take:Dictionary = performance.takes[action]
	if not take.has("frames") or tick<0 or (tick+1)*356>int(take.frames[1]):return {}
	var offset := int(take.frames[0])+tick*356
	var p := blob.slice(offset,offset+356)
	var result := decode_pose(p)
	result.camera = Vector2(p.decode_float(344),p.decode_float(348))
	result.equipped = p.decode_float(352)>.5
	return result

func decode_pose(p:PackedByteArray) -> Dictionary:
	var frame := {}
	var keys := ["UpperArmL","ForearmL","HandL","UpperArmR","ForearmR","HandR","Tool"]
	for i in keys.size():
		var v := p.slice(i*48,i*48+48).to_vector3_array()
		frame[keys[i]] = Transform3D(v[0],v[1],v[2],v[3])
	frame.feed = Vector2(p.decode_float(336),p.decode_float(340))
	return frame
