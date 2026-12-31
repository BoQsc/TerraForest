// SPDX-License-Identifier: 0BSD
shader_type spatial;
uniform sampler2D map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform int kind;
varying vec4 mult;
varying vec3 local;
void vertex() {
    local = VERTEX;
    mult = INSTANCE_CUSTOM;
}

void fragment() {
    vec2 st = UV;
    if (kind==0) {
        float board = floor(mult.a+.5);
        if (mod(board,2.)>0.) st.x = 1.-st.x;
        if (board>=2.) st.y = 1.-st.y;
        if (board==4.) st = vec2(.146,.049) + .79*st;
    }
    if (kind==6) {
        float page = floor(mult.a+.5);
        st = (st+vec2(mod(page,4.),floor(page/4.))) / vec2(4.,2.);
    }
    if (kind==7) { st.y = (floor(mult.a+.5)+st.y)/5.; }
    vec3 base = texture(map,st).rgb;
    float g = dot(base,vec3(.27,.58,.15));
    float abrasion = texture(detail_map,UV*1.67).r-.425;
    float relief = .00027;
    vec3 dye = COLOR.rgb;
    float gloss = .55;
    float metal = 0.;
    float ao = COLOR.a;
    if (kind==0) {
        // Varnished oak. Keep the grain continuous around the cutout.
        base = mix(base,vec3(g),.51)*vec3(.86,.91,.94)*mult.rgb;
        float touches = 1.-smoothstep(.045,.254,length((local.xy-vec2(-.373,1.048))*vec2(.78,1.)));
        gloss = .394 - .102*touches + .36*(g-.136);
        base *= 1.-.139*touches;
        relief = .00064;
    } else if (kind==1 || kind==9) {
        base = mix(base,vec3(g),.7);
        float foot = 1.-smoothstep(.00,.32,local.y);
        base *= 1.+1.78*(g-.597)+abrasion*(.48+foot*1.67);
        gloss = .375 + .85*abrasion;
        metal = .147;
    } else if (kind==2) {
        // Cloth hue varies per file, with exposed fibres near the rounded folds.
        float edge = smoothstep(.026,.034,abs(local.x));
        base = mult.rgb * clamp(g*35.5+.25,.32,2.4);
        base += edge*.024;
        gloss = .674 + g;
        relief = .00105;
    } else if (kind==3) {
        base = mix(base,vec3(g),.29)*.78;
        gloss = .45+.38*abrasion;
    } else if (kind==4) {
        base = mix(base, vec3(.71,.637,.547),.36);
        gloss = .85;
        relief = .0001;
    } else if (kind==5) {
        base = vec3(g * 1.41);
        metal = .76;
        gloss = .266+clamp((g-.41)*.84+abrasion*.52,-.082,.222);
        relief = .00015;
    } else if (kind==10) {
        base *= 1.19;
        gloss = .69;
    } else if (kind==11) {
        EMISSION = dye*2.7;
    } else {
        relief = 0.;
        gloss = .62;
        base *= mix(.92,1.08,step(.3,g));
    }
    vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
    vec3 a = cross(dy,NORMAL), b = cross(NORMAL,dx);
    float det = dot(dx,a);
    float h = (g+.27*abrasion)*relief;
    vec3 slope = (dFdx(h)*a + dFdy(h)*b) * sign(det);
    NORMAL = normalize(NORMAL - clamp(slope/max(abs(det),.000000001),vec3(-.25),vec3(.25)));
    ALBEDO = base*dye*(.13+.87*ao);
    AO = ao;
    AO_LIGHT_AFFECT = .48;
    ROUGHNESS = clamp(gloss,.145,.92);
    METALLIC = metal;
}
