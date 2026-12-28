// SPDX-License-Identifier: 0BSD
shader_type spatial;

varying vec3 globe;
instance uniform vec4 eye_pose = vec4(0.,0.,0.,1.);

void vertex() {
	globe = VERTEX * 1000.;
	NORMAL = normalize(VERTEX);
}

void fragment() {
	vec2 p = globe.xy;
	float r = length(p - vec2(.45 * eye_pose.w, 1.));
	float edge = smoothstep(4.5, 6.4, r);
	float shadow = 1. - .68 * smoothstep(5., 12., length(p * vec2(.93, 1.75)));
	vec3 milk = mix(vec3(.17, .18, .17), vec3(.25, .26, .24), smoothstep(1., 3., r));
	ALBEDO = mix(milk, vec3(.17, .105, .096), edge) * shadow;
	ROUGHNESS = .32;
	SPECULAR = .45;
}
