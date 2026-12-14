// SPDX-License-Identifier: 0BSD
shader_type canvas_item;
varying vec2 point;
varying float opacity;
uniform bool survey = false;
uniform vec2 center_uv;
uniform vec2 center_px;
uniform float uv_per_pixel;

float grain(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * vec3(0.1031, 0.1137, 0.0973));
	v += dot(v, v.yzx + 31.7);
	return fract((v.x + v.y) * v.z);
}

void vertex() {
	point = VERTEX;
	opacity = COLOR.a;
}

void fragment() {
	if (survey) {
		vec2 uv = center_uv + (point - center_px) * uv_per_pixel;
		vec3 ground = texture(TEXTURE, uv).rgb;
		// The atlas bakes slope into brightness. Give gentle slopes more
		// contrast in the small disc while retaining woodland and rock hues.
		float light = dot(ground, vec3(0.28, 0.58, 0.14));
		vec3 pigment = mix(ground, vec3(light) * vec3(1.05, 0.99, 0.84), 0.57);
		COLOR = vec4(pigment * clamp(0.86 + (light - 0.30) * 3.8, 0.52, 1.15), opacity);
		if (any(lessThan(uv,vec2(0.0))) || any(greaterThan(uv,vec2(1.0)))) {
			COLOR = vec4(0.095, 0.09, 0.075, opacity);
		}
	}
	vec2 p = floor(point);
	if (survey) {
		p = floor((point - center_px) + center_uv / uv_per_pixel);
	}
	float fleck = grain(p);
	float patina = grain(floor(p * 0.24));
	float abrasion = grain(floor(vec2(p.x * 0.11, p.y + p.x * 0.12)));
	float wear = step(0.986, fleck) + step(0.982, abrasion) * step(0.53, patina);
	COLOR.rgb *= 0.85 + 0.27 * fleck + 0.09 * patina;
	COLOR.rgb = mix(COLOR.rgb, vec3(0.046, 0.036, 0.024), clamp(wear, 0.0, 1.0) * 0.65);
	COLOR.rgb += step(0.993, patina) * 0.065 * fleck;
}
