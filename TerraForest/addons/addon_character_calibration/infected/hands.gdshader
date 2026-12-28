// SPDX-License-Identifier: 0BSD
shader_type spatial;
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic;
varying vec4 palm;

void vertex() { palm = CUSTOM0; }

void fragment() {
	vec3 base = texture(skin, UV).rgb;
	vec3 grain = texture(detail, vec2(.24 + .0018*palm.y, .449 + .00057*palm.x)).rgb;
	float t = abs(palm.w);
	float lum = dot(base, vec3(.28,.55,.17));
	float tone = mix(lum, .21 + .45 * (grain.g - .225), smoothstep(-34., 22., palm.y));
	float joint = abs(t - .42) * abs(t - .72);
	tone *= .78 + .22 * smoothstep(.001, .012, joint);
	vec3 flesh = vec3(.95,.83,.80) * tone * COLOR.rgb;
	float stain = smoothstep(.68, .99, t + (grain.r - .3)*.65 + .12*sin(palm.x*.43));
	ALBEDO = mix(flesh, vec3(.071,.018,.014), .88*stain);
	ROUGHNESS = .69 - .2*stain;
}
