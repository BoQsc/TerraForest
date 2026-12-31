# SPDX-License-Identifier: 0BSD
# One rig configuration for the calibration yard, the sampler and world
# residents. Does not construct a body, a navigator or a second skeleton.
extends RefCounted

const Gait=preload("struggle.gd")
const Strike=preload("actions.gd")
const Injury=preload("injury.gd")
const Impact=preload("impact.gd")
const Pressure=preload("pressure.gd")

var gait:Gait
var strike:Strike
var injury:Injury
var impact:Impact
var pressure:Pressure

func _init(actor:Skeleton3D,seed_value:int,sample_strikes:=true,classic:=false,injured:=true,physical:=true,resistant:=true,upright:=true)->void:
	gait=Gait.new(actor)
	if sample_strikes:strike=Strike.new(actor)
	if not classic:
		pressure=Pressure.new(seed_value)
		gait.weighted=true
		if injured:
			injury=Injury.new()
			if physical:impact=Impact.new()
	gait.physical_hits=impact!=null
	gait.resistant=resistant and gait.physical_hits
	gait.upright_build=gait.resistant and upright
	if gait.upright_build:
		for solver in [gait,strike]:
			if solver==null:continue
			for id in [gait.joints.Lumbar,gait.joints.Spine,gait.joints.Chest]:
				solver.rest[id].origin.y+=.012
			for leg in solver.legs:
				solver.rest[leg.clavicle].origin.x+=.027*leg.s
