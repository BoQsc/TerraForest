# SPDX-License-Identifier: 0BSD
# A level-floor movement score for the lab. Original motion data CC0-1.0.
# World displacement is the stage's responsibility, independent of the skeleton.
extends RefCounted

const LENGTH := 12.
const START := -1.50
const END := .20
const SPRINT := 2.35

# Integral of a cubic smoothstep. Evaluate the same path for the actor,
# foot targets and the reference run, including through speed changes.
static func ramp(t:float, a:float, b:float) -> float:
	var u := clampf((t-a)/(b-a),0.,1.)
	return (b-a)*u*u*u*(1.-.5*u) + maxf(0.,t-b)

static func path(t:float) -> Transform3D:
	var approach := .70*(t-ramp(t,1.35,1.91))
	var run := SPRINT*(ramp(t,3.15,4.16)-ramp(t,5.75,6.53))
	var follow := .70*(ramp(t,7.40,7.84)-ramp(t,8.65,9.13)+ramp(t,10.36,10.82))
	var yaw := lerpf(START,END,smoothstep(1.81,3.28,t))
	var position := Vector3.FORWARD.rotated(Vector3.UP,START)*approach
	position += Vector3.FORWARD.rotated(Vector3.UP,END)*(run+follow)
	return Transform3D(Basis(Vector3.UP,yaw),position)

static func frame(t:float, actor:Skeleton3D, motion:RefCounted, dt:float) -> void:
	var pose := path(t)
	var speed := pose.origin.distance_to(path(t-dt).origin)/dt
	actor.transform = pose
	motion.advance(dt,Vector3.FORWARD*speed,0.,false,0)
	motion.sample(1.)

static func lens(t:float, camera:Camera3D, actor:Skeleton3D) -> void:
	var centre := actor.position+Vector3.UP*.88+actor.basis*Vector3.FORWARD*.16
	var yaw := .22-.96*smoothstep(2.4,6.2,t)+.48*smoothstep(7.5,11.8,t)
	var distance := 4.12+.30*smoothstep(3.,4.7,t)-.43*smoothstep(5.2,6.5,t)
	camera.position = centre + Vector3(0,.29,-distance).rotated(Vector3.UP,yaw)
	camera.look_at(centre)
