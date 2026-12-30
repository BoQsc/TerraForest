// SPDX-License-Identifier: 0BSD
// Frozen inspection surface. The two palette bytes and nail bit are
// decoded at the original GLB vertices before edge interpolation.
shader_type spatial;

uniform sampler2D cloth_or_skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D palm : source_color, filter_linear_mipmap_anisotropic;
varying float plate;
varying vec3 skin_mm;

void vertex() {
    plate = CUSTOM0.x;
    // A tangent frame on the thenar pad in wrist space. These coordinates
    // are attached to the physical surface, including when viewed edge-on.
    vec3 p = VERTEX * 1000.0 - vec3(6.461, 5.945, -56.070);
    skin_mm = vec3(dot(p, vec3(-.80287,.51846,-.29426)),
                   dot(p, vec3(-.42908,-.15990,.88900)),
                   dot(p, vec3(.41386,.84002,.35084)));
}

// Each pressure fold has a narrow trough and softer lips either side.
// Its depth and widths are millimetres. Stop before the ends of the pad.
float flexion(vec2 p, vec2 at, vec2 spread, vec2 bend) {
    vec2 d = p - at;
    d.y -= d.x * (bend.x + bend.y * d.x);
    vec2 a = d / spread;
    float t = a.y*a.y;
    return exp2(-a.x*a.x) * (.31 * exp2(-.18*t) - 1.18 * exp2(-t));
}

float relief(vec2 p) {
    p.y += .095 * sin(p.x*1.14 + p.y*.31) + .045 * sin(p.x*2.35 + p.y*.39) + .14 * sin(p.x*.62 - p.y*.46);
    float h = .165 * flexion(p,vec2(3.35,-33.5),vec2(4.9,.46),vec2(.34,.016));
    h += .154 * flexion(p,vec2(2.4,-31.2),vec2(5.1,.46),vec2(.21,.024));
    h += .085 * flexion(p,vec2(1.,-30.3),vec2(4.8,.33),vec2(.08,.013));
    h += .12 * flexion(p,vec2(-1.,-14.4),vec2(6.1,.56),vec2(-.08,.015));
    h += .235 * flexion(p,vec2(.1,-11.1),vec2(7.1,.48),vec2(-.11,.023));
    h += .144 * flexion(p,vec2(-.2,-8.8),vec2(8.7,.39),vec2(-.13,.019));
    h += .173 * flexion(p,vec2(.6,-5.5),vec2(11.3,.47),vec2(-.18,.011));
    h += .09 * flexion(p,vec2(1.7,-2.9),vec2(10.5,.4),vec2(-.15,.016));
    h += .125 * flexion(p,vec2(.8,1.2),vec2(10.4,.51),vec2(-.23,.009));
    h += .096 * flexion(p,vec2(-1.,6.6),vec2(10.3,.41),vec2(-.18,.015));
    h += .065 * flexion(p,vec2(-4.2,8.35),vec2(5.8,.32),vec2(-.49,.019));
    h += .093 * flexion(p,vec2(3.5,12.5),vec2(7.5,.57),vec2(-.13,.021));
    h += .088 * flexion(p,vec2(-3.2,15.2),vec2(7.6,.39),vec2(-.28,.024));
    h += .105 * flexion(p,vec2(3.2,19.4),vec2(9.4,.51),vec2(-.23,.016));
    h += .135 * flexion(p,vec2(-2.2,24.5),vec2(13.7,.53),vec2(.70,-.01));
    h += .089 * flexion(p,vec2(-5.4,22.9),vec2(8.4,.42),vec2(.72,-.011));
    h += .078 * flexion(p,vec2(5.,33.8),vec2(9.,.58),vec2(.53,-.01));
    h += .092 * flexion(p.yx,vec2(41.,7.2),vec2(7.7,.53),vec2(.15,-.012));
    // The heel rolls onto the long wrist tendons. Preserve the skin's
    // short folds above the deeper oblique crease.
    h += .063 * flexion(p,vec2(12.,31.3),vec2(5.3,.76),vec2(-.25,.017));
    h += .13 * flexion(p.yx,vec2(44.,13.),vec2(9.,.57),vec2(-.43,.017));
    h += .087 * flexion(p.yx,vec2(45.,15.4),vec2(8.,.45),vec2(-.55,.014));
    float path = p.x + (p.y-44.) * .84 - 1.7 * sin(p.y*.193);
    float tendon = exp2(-.0027*(p.y-55.)*(p.y-55.));
    h += tendon * (1.52*exp2(-.052*path*path) + .61*exp2(-.23*(path+5.25)*(path+5.25)));
    float cord = p.x + (p.y-39.)*.74 + 2.45*sin(p.y*.126);
    h -= .39 * tendon * exp2(-.15*(cord-6.)*(cord-6.));
    return h;
}

void fragment() {
    // Ease the square highlight at the GLB thumbnail cuticle into an arc.
    // Sample the original atlas on each side of the rim, preserving the
    // nail plate and its individual gloss. Never wrap to an adjacent tile.
    vec2 cell = UV2*vec2(288.,512.);
    float nail = (1.-smoothstep(-41.,-36.,skin_mm.y)) * (1.-smoothstep(8.,15.,skin_mm.z));
    float arc = cell.y-411.-.0082*(cell.x-90.)*(cell.x-90.);
    float rim = nail*(1.-smoothstep(5.,17.,abs(arc-3.))) * (1.-smoothstep(21.,35.,abs(cell.x-90.)));
    vec3 enamel = texture(palm,UV2).rgb;
    vec3 bed = texture(palm,vec2(UV2.x,clamp(cell.y+13.,397.,447.)/512.)).rgb;
    enamel = mix(enamel,bed,rim*.79);
    float edge = exp2(-.20*(arc-5.)*(arc-5.));
    enamel *= 1. + rim*(.082*edge-.112*exp2(-.21*(arc-1.)*(arc-1.)));
    vec3 albedo = mix(texture(cloth_or_skin, UV).rgb,
                      enamel * vec3(.87,.86,.75), COLOR.a) * COLOR.rgb;
    float region = (1. - smoothstep(7.,21.,skin_mm.z)) * smoothstep(-45.,-39.,skin_mm.y)
                 * (1.-smoothstep(65.,89.,skin_mm.y)) * (1.-plate);
    vec2 p = skin_mm.xy;
    float h = relief(p) * region * 1.08;
    // Tangent-independent metric height gradient, continuous across UV seams.
    vec3 du = dFdx(VERTEX), dv = dFdy(VERTEX);
    vec3 a = cross(dv,NORMAL), b = cross(NORMAL,du);
    float det = dot(du,a);
    vec3 slope = (dFdx(h)*a + dFdy(h)*b) * .001;
    NORMAL = normalize(NORMAL - sign(det) * slope / max(abs(det),1.e-12));
    ALBEDO = albedo * mix(vec3(1.), vec3(1.115,1.29,1.32),region) * (1. + max(min(h,0.),-.24) * .59);
    ROUGHNESS = mix(.57,.51,plate);
}
