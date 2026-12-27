# SPDX-License-Identifier: 0BSD
# Pose data CC0-1.0. Shared by the authoring rig and the tool attachment.
extends RefCounted

# Put the shaft inside the palm arch, closer to the heel of the hand.
const SOCKET:=Vector3(-.0022,.0524,-.0223)
const MESH:="res://addons/addon_character_calibration/anatomy/hatchet_hand.res"

static func seat()->Basis:
	return Basis(Vector3.BACK,-.235)*Basis(Vector3.RIGHT,-.035)
