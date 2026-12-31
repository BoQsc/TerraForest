# SPDX-License-Identifier: 0BSD
# Keep every Humanoid57 rest, parent and joint ID. The world anatomy ABI
# resolves a handful of bones by name, while A's pose drivers use joints.
extends RefCounted

const Profile=preload("res://addons/addon_character_calibration/anatomy/humanoid_57.gd")
const Driver=preload("res://addons/addon_character_calibration/infected/driver.gd")
const Pressure=Driver.Pressure
const Injury=Driver.Injury

# The only mapping from yard actions to world clips and hit regions.
const ATTACKS:={
	"right":{"clip":"Zombie_Attack_Right","reach":Pressure.SWIPE_RANGE,"damage":Pressure.SWIPE_DAMAGE,"parts":["hand_r"],"angle":66.,
		"windup":Pressure.SWIPE_MARK,"contact_time_seconds":Pressure.SWIPE_MARK,"duration_seconds":Pressure.SWIPE_END},
	"left":{"clip":"Zombie_Attack_Left","reach":Pressure.SWIPE_RANGE,"damage":Pressure.SWIPE_DAMAGE,"parts":["hand_l"],"angle":66.,
		"windup":Pressure.SWIPE_MARK,"contact_time_seconds":Pressure.SWIPE_MARK,"duration_seconds":Pressure.SWIPE_END},
	"both":{"clip":"Zombie_Attack_Both","reach":Pressure.CLUTCH_RANGE,"damage":Pressure.BITE_DAMAGE,"parts":["head"],"angle":40.,
		"windup":Pressure.CLUTCH_MARK,"contact_time_seconds":Pressure.BITE_MARK,"duration_seconds":Pressure.CLUTCH_END},
	"bite":{"clip":"Zombie_Attack_Bite","alias":"both","reach":Pressure.BITE_RANGE,"damage":Pressure.BITE_DAMAGE,"parts":["head"],"angle":40.,
		"windup":Pressure.CLUTCH_MARK,"contact_time_seconds":Pressure.BITE_MARK,"duration_seconds":Pressure.CLUTCH_END},
	"crawl_bite":{"clip":"Zombie_Crawl_Bite","reach":Injury.REACH,"damage":Injury.BITE_DAMAGE,"parts":["head"],"angle":58.,
		"contact_time_seconds":Injury.STRIKE,"duration_seconds":Injury.BITE_DURATION}
}

static func aliases(actor:Skeleton3D)->bool:
	var labels:={"Pelvis":"Hips","Spine":"Spine1","Lumbar":"Spine","Chest":"Spine2"}
	for side in ["Left","Right"]:
		var suffix:="_L" if side=="Left" else "_R"
		var anatomy:={"Clavicle":"Shoulder","UpperArm":"Arm","Forearm":"ForeArm","Hand":"Hand","Thigh":"UpLeg","Shin":"Leg","Foot":"Foot","Toe":"ToeBase"}
		for k:String in anatomy:labels[k+suffix]=side+anatomy[k]
		for finger in ["Thumb","Index","Middle","Ring","Little"]:
			for n in range(1,4):
				labels[finger+str(n)+suffix]=side+"Hand"+("Pinky" if finger=="Little" else finger)+str(n)
	if actor.get_bone_count()!=Profile.BONE_COUNT:return false
	for key:String in labels:
		var id:=actor.find_bone(key)
		if id<0 or actor.find_bone(labels[key])>=0:return false
		actor.set_bone_name(id,labels[key])
	return true
