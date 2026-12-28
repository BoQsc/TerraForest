// SPDX-License-Identifier: 0BSD
// Original particle shapes and motion CC0-1.0.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float age;
uniform float strength;
uniform float variation;
// Stroke and return in world space at contact. Neither follows the view.
uniform vec3 stroke;
uniform vec3 outward;
varying float tone;
varying float fade;

void vertex() {
	float id = float(INSTANCE_ID);
	vec4 seed = fract(INSTANCE_CUSTOM + variation * vec4(.19, .37, .43, .73));
	vec3 side = normalize(cross(outward, vec3(0., 1., 0.)) + vec3(.0001, 0., 0.));
	vec3 up = cross(side, outward);
	// A few thick tongues close to the wound, then a faster fan of
	// separating beads. Throw most of them across the cutting edge.
	bool core = id < 11.;
	float size = core ? mix(.008, .016, seed.w) : mix(.0019, .006, seed.w * seed.w);
	float scatter = mix(-1., 1., seed.x);
	float angle = (seed.y - .46) * 2.45;
	vec3 fan = side * cos(angle) * (scatter < -.38 ? -1. : 1.) + up * sin(angle);
	vec3 v = stroke * (.23 + .60 * seed.z) + outward * (.3 + seed.y * .38);
	v += fan * (core ? .54 + seed.z * .95 : .8 + seed.z * 2.6);
	v *= strength;
	float t = age + .009 + seed.w * .011;
	float flight = t / (1. + t * (core ? 3.9 : 2.1));
	vec3 offset = v * flight - vec3(0., 4.9 * t * t, 0.);
	vec3 velocity = v / pow(1. + t * (core ? 3.9 : 2.1), 2.) - vec3(0., 9.8 * t, 0.);
	vec3 centre = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + offset, 1.)).xyz;
	vec2 travel = (mat3(VIEW_MATRIX) * velocity).xy;
	vec2 along = normalize(travel + vec2(.0001));
	float life = (core ? .135 : .32) * (.64 + seed.z * .36);
	fade = 1. - smoothstep(life * .46, life, age);
	float width = size * strength * (.42 + .58 * fade);
	float span = width + min(.045, length(travel) * (core ? .024 : .010)) * fade
		* (.56 + .44 * smoothstep(0., .028, age));
	centre.xy += along * (VERTEX.y * span) + vec2(along.y, -along.x) * (VERTEX.x * width);
	tone = seed.x;
	POSITION = PROJECTION_MATRIX * vec4(centre, 1.);
}

void fragment() {
	vec2 p = UV * 2. - 1.;
	p.x *= 1. + .65 * p.y;
	float r = dot(p,p);
	float gleam = 1. - smoothstep(.0, .13, dot(p + vec2(.26,.39), p + vec2(.26,.39)));
	ALBEDO = mix(vec3(.029,.0008,.001),vec3(.245,.003,.004), tone * .63 + .37 * (1.-r))
		+ vec3(.148,.025,.019) * gleam;
	ALPHA = fade * (1. - smoothstep(.56, 1., r));
}
