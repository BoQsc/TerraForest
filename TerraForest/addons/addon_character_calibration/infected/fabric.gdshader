// SPDX-License-Identifier: 0BSD
shader_type spatial;
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic;
uniform bool sleeve = false;

void fragment() {
	vec3 base = texture(cloth, UV).rgb * COLOR.rgb;
	// Follow the flat pattern, so the torn shoulder travels with the skin.
	vec2 p = sleeve ? (UV - vec2(2.15, 3.78))*56. : UV*1254. - vec2(887.,775.);
	float grain = sin(p.x*1.73 + sin(p.y*.45)) * sin(p.y*1.01 + p.x*.32);
	float rag = 3.7*sin(p.y*.52+p.x*.18) + 2.9*sin(p.x*.62) + 3.*grain;
	if (sleeve) {
		float rim = length(vec2(p.x + p.y*.31, p.y*.72)) - 43. + rag;
		rim = min(rim, length(vec2(p.x+38. + .43*p.y,(p.y-36.)*.24)) - 5. + rag*.4);
		vec3 bruise = mix(vec3(.25,.171,.143), vec3(.104,.041,.039), smoothstep(-3.,29.,p.x+rag));
		base = mix(bruise*(.76+.15*grain), base, smoothstep(-1.,1.,rim));
		base *= .54 + .46*smoothstep(.0,5.,abs(rim+3.));
		base += vec3(.16,.126,.091)*(1.-smoothstep(.2,2.6,abs(rim-1.)));
	} else {
		// Dried drops along the collar and zipper on the front panel.
		float flow = abs(p.x - 4.*sin(.073*p.y) - .13*p.y);
		float edge = min(flow*.72 + p.y*.18 - 19., length(p - vec2(28.,67.)) - 7.);
		edge = min(edge, length(p - vec2(-26.,41.)) - 5.);
		float stain = (1.-smoothstep(-2.,3.,edge+rag))*smoothstep(-49.,-23.,p.y);
		float speck = sin(dot(floor(p*.45),vec2(49.19,7.8)))*179.13;
		stain *= .75+.25*grain+.15*sin(.27*p.y);
		stain = max(stain,step(.946,fract(speck))*smoothstep(-2.,8.,edge)*(1.-smoothstep(8.,30.,edge)));
		base = mix(base, vec3(.033,.006,.004)*(.91+.25*grain), stain);
	}
	ALBEDO = base;
	ROUGHNESS = .87;
}
