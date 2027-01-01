# SPDX-License-Identifier: 0BSD
# Map the existing garment art's ten named attachments (+Z) into the
# player's posed shell frames (-Z). The inventory still owns all slots.
extends Skeleton3D

var actor:Node3D
var clothes:Node
var rest:Dictionary
var cap:Material
var equipped:=false

func bind(source:Node3D,wardrobe:Node,names:Array)->void:
	actor=source
	clothes=wardrobe
	var rest_frames:={
		"Hips":Vector3(0,.98,0),"Spine":Vector3(0,.98,0),
		"Spine1":Vector3(0,.98,0),"Spine2":Vector3(0,.98,0),
		"Neck":Vector3(0,1.68,0),"Head":Vector3(0,1.68,0),
		# The wearable patterns point along +Z. Bind to the ankle
		# section and the centre of the cuff, not the sole centre.
		"LeftLeg":Vector3(.143,.09,-.060),"LeftFoot":Vector3(.151,.09,-.046),
		"RightLeg":Vector3(-.137,.09,-.060),"RightFoot":Vector3(-.145,.09,-.046)}
	for label:String in names:
		var id:=add_bone(label)
		rest[label]=id
		set_bone_rest(id,Transform3D(Basis.IDENTITY,rest_frames[label]))
	if source.get("unarmed_only"):
		# Suppress the covered cap with the existing invisible surface. Avoid
		# building a transparent material variant on first resident admission.
		var mask:=ShaderMaterial.new()
		mask.shader=preload("res://addons/characters/runtime/hidden_surface.gdshader")
		cap=mask
	else:
		var transparent:=StandardMaterial3D.new()
		transparent.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		transparent.albedo_color=Color.TRANSPARENT
		cap=transparent

func sync()->void:
	var body:Node3D=actor.body
	var p:Dictionary=body.parts
	var worn:PackedInt32Array=clothes.worn
	var shown:bool=body.human and not body.local_view
	if visible!=shown:visible=shown
	if body.human:
		var face:MeshInstance3D=p.Head
		var hidden:Material=cap if shown and worn[0] else null
		if face.get_surface_override_material(2)!=hidden:face.set_surface_override_material(2,hidden)
	for foot:Node3D in [p.BootL,p.BootR]:foot.visible=not (shown and worn[2])
	equipped=(worn[0]!=0 or worn[1]!=0 or worn[2]!=0)
	if not shown or not equipped:return
	var turn:=Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
	if worn[0] or worn[1]:
		var torso:Transform3D=p.Torso.transform*turn
		for label:String in ["Hips","Spine","Spine1","Spine2"]:set_bone_pose(rest[label],torso)
		var head:Transform3D=body.global_transform.affine_inverse()*p.Head.global_transform*turn
		set_bone_pose(rest.Head,head)
		set_bone_pose(rest.Neck,head)
	if worn[2]:
		for side:String in ["Left","Right"]:
			var tag:=side.left(1)
			var boot:Transform3D=p["Boot"+tag].transform
			set_bone_pose(rest[side+"Foot"],boot*turn)
			var axis:Vector3=-p["Shin"+tag].basis.y
			set_bone_pose(rest[side+"Leg"],Transform3D(Basis(Quaternion(Vector3.UP,axis)),boot.origin)*turn)
