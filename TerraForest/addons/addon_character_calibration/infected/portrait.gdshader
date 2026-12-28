// SPDX-License-Identifier: 0BSD
// The original survivor portrait and neck atlas stay in their bind charts.
shader_type spatial;
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
varying vec3 mm;

void vertex() {
	mm = CUSTOM0.xyz * 1000.;
	if (UV2.x > 1.5) { UV2 = vec2(0.); }
}

float oval(vec2 p, vec2 radius) {
	vec2 q = p / radius;
	return exp(-dot(q,q));
}

void fragment() {
	vec2 strip = vec2(.5 + mm.x*.00106 + mm.z*.00074, clamp(.415-mm.y*.00045,.38,.487));
	vec3 neutral = texture(atlas,strip).rgb * vec3(.39,.46,.69);
	vec3 skin_rgb = texture(skin,UV,-.45).rgb;
	vec3 base = mix(skin_rgb*COLOR.rgb,neutral,UV2.y);
	float lightness = dot(base,vec3(.27,.58,.15));
	vec3 face = mix(vec3(lightness)*vec3(.90,.90,.94),base,.29);
	vec2 p = mm.xy;
	float grain = sin(p.x*1.11 + cos(p.y*.65)) * sin(p.y*.87 + sin(p.x*.42));
	float blotch = sin(p.x*.23+p.y*.14)*sin(.28*p.y+grain*.45);
	float front = 1.-smoothstep(-64.,-30.,mm.z);
	float hollow = oval(vec2(abs(p.x)-31., p.y+4.),vec2(23.,17.))*front;
	float cheek = oval(vec2(abs(p.x)-53., p.y+44.),vec2(15.,25.))*front;
	face *= 1. + .058*grain + .11*blotch - .4*cheek;
	face *= mix(vec3(1.),vec3(.42,.18,.23),hollow);
	// A slack lip and uneven upper teeth shaded on the existing mouth.
	vec2 lip = vec2(p.x, p.y+72.+.063*p.x+.65*sin(p.x*.30));
	float edge = length(lip/vec2(22.,11.8));
	float mask = (1.-smoothstep(.97,1.08,edge))*front;
	face = mix(face, vec3(.092,.044,.043), .72*front*(1.-smoothstep(1.,1.45,edge)));
	float tooth = abs(fract((lip.x+.4+.5*sin(p.x*.43))/6.7)-.5);
	float row = smoothstep(2.,3.8,lip.y+grain-2.*tooth) * (1.-smoothstep(.30,.57,tooth));
	row *= 1.-smoothstep(.69,.94,edge);
	vec3 inside = mix(vec3(.014,.004,.005),vec3(.19,.142,.094),row);
	face = mix(face,inside,mask);
	// A broken trail follows the slant of the jaw toward the throat.
	float d = -p.y-73.;
	float x = p.x + 19. - .12*d + 1.4*sin(d*.38);
	float stain = min(abs(x)-3.4+.033*d,length(vec2(x*.55,d-6.))-5.);
	stain = min(stain,length(vec2(x+6.,d-26.))-1.8);
	float blood = (1.-smoothstep(-1.,1.,stain+grain*1.6+blotch*1.3))*smoothstep(-5.,3.,d);
	blood *= (1.-smoothstep(60.,88.,d))*front;
	ALBEDO = mix(face,vec3(.076,.009,.006)*(.74+.26*grain),.9*blood);
	ROUGHNESS = .73-.27*blood;
}
