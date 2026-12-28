# SPDX-License-Identifier: 0BSD
# Original reaction timing and camera paths CC0-1.0.
extends RefCounted

const Route = preload("encounter.gd")
const LENGTH := 12.
const PACE := 2.04
const BREAK := 1.65

static func first(fast:bool) -> float:
	return 4.12 if fast else 2.26

static func second(fast:bool) -> float:
	return 6.05 if fast else 5.2

static func fatal(fast:bool) -> float:
	return 8.95 if fast else 8.67

# Distance is the independent stride clock. Both studies include a check
# of momentum, a long stumble, a resumed approach and a final skid.
static func distance(t:float,fast:bool) -> float:
	var a := t-first(fast)
	var b := t-second(fast)
	var c := t-fatal(fast)
	var speed := PACE if fast else .70
	var d := .70*t
	if fast: d += (PACE-.70)*Route.ramp(t,BREAK,2.38)
	d -= speed*.55*(Route.ramp(a,0.,.16)-Route.ramp(a,.27,.68))
	d -= speed*.87*(Route.ramp(b,0.,.26)-Route.ramp(b,.64,1.36))
	d -= speed*Route.ramp(c,.04,.68 if fast else .16)
	return d

static func lens(t:float,fast:bool,camera:Camera3D,actor:Skeleton3D) -> void:
	var a := t-fatal(fast)
	var drop := smoothstep(.10,1.22,a)
	var yaw := -.39-.92*smoothstep(0.,3.7,t)+.94*smoothstep(3.8,7.4,t)
	if not fast: yaw = .97-.82*smoothstep(0.,5.,t)
	yaw = lerpf(yaw,-1.23 if fast else 1.22,smoothstep(7.46,10.48,t))
	var focus := Vector3(0.,.875-.56*drop,-.19+(.55 if not fast else -.09)*drop)
	var span := 3.99+.22*smoothstep(1.62,2.71,t)-.51*drop
	camera.position = actor.position+focus+Vector3(0.,.22+1.12*drop,-span).rotated(Vector3.UP,yaw)
	camera.look_at(actor.position+focus)
