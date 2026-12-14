// SPDX-License-Identifier: 0BSD
shader_type canvas_item;

// Keep the inventory art readable on dark leather at small sizes. A narrow
// rim follows the alpha of the original texture, including atlas regions.
varying float opacity;

void vertex() {
	opacity = COLOR.a;
}

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	vec2 step_uv = fwidth(UV) * 0.65;
	float rim = max(max(texture(TEXTURE, UV + vec2(step_uv.x, 0)).a,
						texture(TEXTURE, UV - vec2(step_uv.x, 0)).a),
					max(texture(TEXTURE, UV + vec2(0, step_uv.y)).a,
						texture(TEXTURE, UV - vec2(0, step_uv.y)).a));
	vec3 pigment = vec3(0.22, 0.19, 0.15) + 0.83 * sqrt(source.rgb);
	COLOR = vec4(mix(vec3(0.91, 0.84, 0.68), pigment, source.a),
				 opacity * max(source.a, rim * 0.74));
}
