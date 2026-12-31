// SPDX-License-Identifier: 0BSD
shader_type spatial;
uniform sampler2D finish : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bounce : source_color, filter_linear, repeat_disable;
uniform float metal;
uniform float sheen;
uniform float edge;
uniform float power;
uniform float boost = 1.;
uniform bool polished = false;
uniform int kind = 0;
uniform float frequency = 1.;
varying vec3 colour;
varying vec3 p;
varying vec3 wn;
varying vec3 axis;
varying float border;
varying float height;

void vertex() {
    colour = INSTANCE_CUSTOM.rgb;
    vec3 dims = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
    mat3 rotation = mat3(MODEL_MATRIX[0].xyz/dims.x, MODEL_MATRIX[1].xyz/dims.y, MODEL_MATRIX[2].xyz/dims.z);
    axis = abs(rotation * NORMAL);
    border = 0.;
    vec3 n = normalize(NORMAL/dims);
    height = VERTEX.y * dims.y + dims.y*.5;
    if (edge > 0.) {
        float r = min(edge, .45 * min(dims.x, min(dims.y, dims.z)));
        vec3 corner = sign(VERTEX) * step(vec3(.4), abs(VERTEX));
        n = normalize(corner);
        VERTEX = sign(VERTEX) * .5 + (n - sign(VERTEX)) * r / dims;
        border = smoothstep(1., 1.4, length(corner));
    }
    wn = rotation * n;
    p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

float rect_distance(vec2 q, vec2 c, vec2 size) {
    return length(max(abs(q-c)-size, vec2(0.)));
}

// Local contact falloff for the static study. Direct shadows still come from Godot.
float ground_contact(vec2 q) {
    float d = rect_distance(q,vec2(-1.602,-5.394),vec2(1.997,.317));
    d = min(d,rect_distance(q,vec2(1.85,-10.97),vec2(.81,2.47)));
    d = min(d,rect_distance(q,vec2(.16,-11.2),vec2(.8,3.54)));
    d = min(d,rect_distance(q,vec2(2.48,-4.05),vec2(.216)));
    d = min(d,rect_distance(abs(q),vec2(2.46,.72),vec2(.247)));
    d = min(d,abs(abs(q.x)-(q.y > -4. ? 3. : 4.5)));
    d = min(d,abs(q.y+7.34)+max(q.x+.64,0.));
    vec2 seat = abs(vec2(q.x-2.36,clamp(round((q.y+4.715)/.617),-2.,0.)*.617-q.y-4.715));
    float foot = length(seat-vec2(.191,.23));
    float shade = .64 * exp(-d * 4.7) + .22 * exp(-d*38.);
    shade += .57*exp(-foot*19.) + .42*exp(-5.*rect_distance(q,vec2(2.36,-5.33),vec2(.25,.78)));
    return clamp(1.-shade,.095,1.);
}

float desk_contact(vec2 q) {
    float d = rect_distance(q, vec2(2.584,-.367),vec2(.185,.146));
    d = min(d,rect_distance(q,vec2(2.244,-.137),vec2(.042)));
    d = min(d,rect_distance(q,vec2(.306,-.168),vec2(.108)));
    d = min(d,rect_distance(q,vec2(.648,-.191),vec2(.113,.041)));
    d = min(d,rect_distance(q,vec2(3.233,-.45),vec2(.138,.113)));
    d = min(d,rect_distance(q,vec2(3.783,-.277),vec2(.113,.086)));
    d = min(d,rect_distance(vec2(abs(q.x-1.687),q.y),vec2(.295,-.368),vec2(.11,.076)));
    d = min(d,length(q-vec2(.935,-.282))-.042);
    d = min(d,length(q-vec2(3.568,-.268))-.049);
    return .19+.81*smoothstep(-.02,.079,d);
}

void fragment() {
    vec3 n = normalize(wn);
    NORMAL = normalize(mat3(VIEW_MATRIX)*n) * (FRONT_FACING ? 1. : -1.);
    vec2 st = axis.y > .7 ? p.xz : vec2(axis.x > .7 ? p.z : p.x, -p.y);
    vec2 uv = st * frequency;
    vec4 raw = texture(finish, kind == 10 ? UV : uv);
    vec3 grain = texture(wear, st*.74).rgb;
    float scuff = dot(grain,vec3(.333))-.304;
    vec3 base = raw.rgb * boost;
    float gloss = sheen + clamp(scuff*1.12,-.115,.115);
    float ao = 1.;
    EMISSION = colour * power;
    if (power == 0.) {
        if (kind == 1) {
            // Reserve damp staining for the foot of the facade.
            float wet = 1.-smoothstep(.01,.21+scuff*.86+raw.r*.15,p.y);
            base = mix(vec3(.644,.619,.571),raw.rgb,.527);
            base *= (1.+scuff*.97)*mix(vec3(1.),vec3(.58,.52,.396),wet);
            ao *= .78 + .22*smoothstep(0.,.39,abs(p.y-2.67));
        } else if (kind == 2) {
            float scratch = smoothstep(.042,.132,raw.r);
            base = mix(base,vec3(dot(base,vec3(.333))),.39)*(1.+1.03*scuff);
            base = mix(base,vec3(.39,.363,.307),clamp(.19*scratch+.154*border,.0,.35));
            ao = .64+.36*smoothstep(.106,.182+scuff*.53,p.y);
        } else if (kind == 3) {
            base *= 1.+scuff*.91;
            base += .071*border;
            gloss += .076;
            base *= .58+.42*abs(n.y);
        } else if (kind == 4) {
            base *= 1.+scuff*.91;
            ao = mix(.87,1.,smoothstep(.0,.08,height));
        } else if (kind == 5) {
            if (n.y > .82) { ao = desk_contact(p.xz-vec2(-3.602,-5.021)); }
            base *= 1.+scuff*.75;
        } else if (kind == 6) {
            base *= 1.+scuff*.91;
            if (n.y < .25 && p.y < .51 && p.z > .69) {
                vec3 mottling = texture(wear, st*vec2(1.41,.462)).rgb;
                float streak = texture(finish,st*vec2(4.,.39)).r;
                float local = .43*(streak-.25)+1.4*(mottling.r-.31);
                float stain = 1.-smoothstep(.0,.32+local,p.y);
                base *= mix(vec3(1.),vec3(.51,.48,.35),stain)*(1.+local);
            }
            ao = .58+.42*smoothstep(0.,.33,abs(p.z-.72));
            ao *= .47+.53*smoothstep(.113,.44,length(vec2(abs(p.x)-2.5,p.z-2.5)));
        } else if (kind == 9) {
            base *= .93+scuff*1.17;
            base += .034*border;
        }
    }
    if (polished) {
        vec2 screen = vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
        vec2 spread = vec2(.003,.011) * (1. + 2. * gloss);
        vec3 reflection = vec3(0.);
        for (int i=0; i<12; ++i) {
            float t = float(i) * 2.39996;
            vec2 tap = sqrt(float(i)/12.) * vec2(sin(t),cos(t));
            reflection += texture(bounce,screen + spread*tap + .024*scuff).rgb;
        }
        float weight = .17 + .31*pow(1.-abs(dot(VIEW,NORMAL)),3.);
        base *= (1.-weight) * clamp(1.+scuff*.94+(raw.r-.32)*1.6,.6,1.35);
        EMISSION = reflection * weight / 12.;
        ao = ground_contact(p.xz);
    }
    if (power == 0.) {
        // Derivatives give fine relief from the material scans in view space.
        vec3 dx = dFdx(VERTEX);
        vec3 dy = dFdy(VERTEX);
        vec3 rx = cross(dy,NORMAL);
        vec3 ry = cross(NORMAL,dx);
        float det = dot(dx,rx);
        float h = (raw.r + scuff*.39) * (kind==1 || kind==6 ? .003 : .00048);
        vec3 slope = (dFdx(h)*rx+dFdy(h)*ry)*sign(det);
        NORMAL = normalize(NORMAL-clamp(slope/max(abs(det),.00000001),vec3(-.2),vec3(.2)));
    }
    ALBEDO = base * colour * ao;
    EMISSION *= ao;
    METALLIC = metal;
    ROUGHNESS = clamp(gloss,.135,.97);
    SPECULAR = polished ? .105 : .47;
}
