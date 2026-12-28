// SPDX-License-Identifier: 0BSD
// Original blade stain CC0-1.0. Coordinates in the lab pickup's local metres.
shader_type spatial;
render_mode shadows_disabled, depth_draw_never;
instance uniform float first_person_depth_scale = 1.;
uniform float coats;
varying vec3 blade;

void vertex() {
	blade = VERTEX;
	VERTEX += NORMAL * .00032;
	Z_CLIP_SCALE = first_person_depth_scale;
}

void fragment() {
	// The leading bevel runs from heel to toe at x = .06359.
	vec2 p = vec2(.06359 - blade.x, blade.y - .081904) * 1000.;
	if (p.x > 45. || p.y < -5. || p.y > 95.) { discard; }
	float y = p.y + .22 * p.x + sign(blade.z) * 3.;
	float ragged = sin(y*.37) * 2.5 + sin(y*1.35) + sin(y*4.17) * .68;
	float lip = 9. + coats*3.1 + ragged + 7. * sin(y * .081 - .55);
	lip += 15. * pow(.5+.5*sin(y*.47), 8.);
	float stain = 1. - smoothstep(lip-1.6,lip+.9,p.x);
	// Scattered beads beyond the continuous wet edge.
	vec2 cell = vec2(p.x*.15, y*.21);
	float speck = fract(sin(dot(floor(cell),vec2(36.17,15.3))) * 3141.);
	vec2 bead = fract(cell)-vec2(.24 + .48*speck,.70-.46*speck);
	float radius = (.09 + .24*speck) * (1. - smoothstep(19.,44.,p.x));
	stain = max(stain, step(.67-.05*coats,speck) * (1.-smoothstep(radius*.64,radius+.008,length(bead))));
	if (stain < .25) { discard; }
	float wet = smoothstep(-1.,4.,p.x);
	ALBEDO = mix(vec3(.39,.008,.003),vec3(.175,.001,.002),wet) * (.79 + .18*sin(2.6*y) + .17*speck);
	EMISSION = vec3(.027,.0004,.0002) * stain;
	ROUGHNESS = .26;
	SPECULAR = .54;
	ALPHA = .97*stain;
}
