# SPDX-License-Identifier: 0BSD
extends RefCounted
## Opt-in static comparison. Authored action clips remain authoritative.
const DATA_PATH := "res://addons/characters/runtime/assets/px9_grip_preview.json"
const Mount = preload("res://addons/characters/runtime/px9/item_mount.gd")
var enabled := false
var skeleton: Skeleton3D
var item: Node3D
var attachment: BoneAttachment3D
var original_mount := Transform3D.IDENTITY
var baseline_hand := Transform3D.IDENTITY
var targets: Dictionary = {}
var applied := false

func matrix(rows: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(rows[0][0],rows[1][0],rows[2][0]),Vector3(rows[0][1],rows[1][1],rows[2][1]),Vector3(rows[0][2],rows[1][2],rows[2][2])),Vector3(rows[0][3],rows[1][3],rows[2][3]))

func prepare(adapter: Node) -> void:
	clear()
	attachment = adapter.attachment
	skeleton = attachment.get_parent() as Skeleton3D
	item = adapter.item
	original_mount = item.transform
	targets.clear()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	baseline_hand = matrix(data.baseline.RightHand)
	for bone_name: String in data.candidate:
		var bone := skeleton.find_bone(bone_name)
		if bone >= 0: targets[bone] = matrix(data.candidate[bone_name])

func clear() -> void:
	if not applied: return
	if is_instance_valid(skeleton):
		for bone: int in targets:
			skeleton.set_bone_global_pose_override(bone,Transform3D.IDENTITY,0.0,false)
		skeleton.force_update_all_bone_transforms()
	if is_instance_valid(item): item.transform = original_mount
	if is_instance_valid(attachment): Mount.synchronize(attachment)
	applied = false

func apply(action: String, aiming: bool, aim_weight: float, third_person: bool) -> void:
	# No migration of firing/reload/aim/movement poses before visual acceptance.
	if not enabled or third_person or aiming or aim_weight > 0.0 or action not in ["idle","idle_empty"]: return
	if not is_instance_valid(skeleton) or not is_instance_valid(item): return
	var weapon_world := item.global_transform
	var alignment := skeleton.get_bone_global_pose(skeleton.find_bone("RightHand"))*baseline_hand.affine_inverse()
	for bone: int in targets:
		skeleton.set_bone_global_pose_override(bone,alignment*targets[bone],1.0,true)
	skeleton.force_update_all_bone_transforms()
	Mount.synchronize(attachment)
	# Keep the existing weapon/camera trajectory while the hands change.
	item.global_transform = weapon_world
	applied = true
