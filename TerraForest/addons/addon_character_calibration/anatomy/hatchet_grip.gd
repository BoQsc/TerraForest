# SPDX-License-Identifier: 0BSD
# Pose data CC0-1.0. Shared by the authoring rig and the tool attachment.
extends RefCounted

const SOCKET:=Vector3(0,.063,-.032)
const MESH:="res://addons/addon_character_calibration/anatomy/hatchet_hand.res"

static func seat()->Basis:
	return Basis(Vector3.BACK,-.15)*Basis(Vector3.RIGHT,-.16)
