// SPDX-License-Identifier: 0BSD
// Fitted hand study. Both texture charts and the sign of the nail tag
// come from the survivor. Local axes and distances below are in millimetres.
shader_type spatial;

uniform sampler2D cloth_or_skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D palm : source_color, filter_linear_mipmap_anisotropic;
uniform bool primary;
uniform bool web_finish;
uniform bool knuckle_finish;
uniform mat4 fitted_frame;
varying vec3 rest;
varying vec3 p;
varying vec2 web_mm;
varying vec4 tags;

void vertex() {
    rest = CUSTOM0.xyz;
    web_mm = CUSTOM1.xy;
    p = (fitted_frame * vec4(VERTEX, 1.)).xyz * 1000.;
    // Continue the soft skin across the outer knuckle and onto the back
    // of the hand. Follow the fitted surface between the two landmarks.
    vec3 cap = p-vec3(26.,-5.,47.);
    vec3 axis = vec3(-16.,16.,38.);
    cap -= axis*clamp(dot(cap,axis)/dot(axis,axis),0.,1.);
    cap /= vec3(12.,17.,17.);
    float flank = knuckle_finish ? 1.-smoothstep(.15,1.9,dot(cap,cap)) : 0.;
    tags = vec4(float(CUSTOM0.w < 0.), abs(CUSTOM0.w), float(UV2.y < 0.), flank);
    COLOR = vec4(UV2.x < 0. ? vec3(.85) : COLOR.rgb, 1.) * (floor(abs(UV2)) / 255.).xxxy;
    UV2 = fract(abs(UV2));
}

vec3 random_cell(vec2 cell) {
    vec3 n = fract(cell.xyx * vec3(.1031,.1030,.0973));
    n += dot(n,n.yzx + 33.33);
    return fract((n.xxy+n.yzz)*n.zyx);
}

// Each strand grows along the forearm in its original cylindrical chart.
float strand(vec2 st, vec2 scale, float w) {
    vec2 grid = st/scale;
    vec3 q = random_cell(floor(grid));
    vec2 uv = fract(grid)-.5;
    float u = (uv.y+.35*(q.z-.5))*(1.40+.74*q.y);
    float offset = (q.z-.5)*.49 + (q.y-.5)*u*1.43 + (q.x-.43)*u*u;
    float dx = abs(uv.x-offset)*scale.x;
    float taper = max(0.,1.-4.*u*u);
    return taper*(.5+.5*q.x)*exp2(-dx*dx/(w*w))*(.11/w);
}

float grain(vec2 q) {
    vec2 g = floor(q);
    vec2 s = smoothstep(vec2(0.), vec2(1.),fract(q));
    return mix(mix(random_cell(g).x, random_cell(g+vec2(1.,0.)).x, s.x),
        mix(random_cell(g+vec2(0.,1.)).x,random_cell(g+1.).x,s.x),s.y)-.5;
}

// Volume noise in fitted millimetres. A pore has the same physical
// spacing across the fold regardless of local UV scale and direction.
float volume_grain(vec3 point) {
    vec3 cell = floor(point);
    vec3 f = fract(point);
    f = f*f*(3.-2.*f);
    vec4 corners = dot(cell, vec3(1.,57.,113.)) + vec4(0.,1.,57.,58.);
    vec4 a = fract(corners*.1031);
    vec4 b = fract((corners+113.)*.1031);
    a *= a+33.33;
    b *= b+33.33;
    vec4 values = mix(fract(a*(a+a)),fract(b*(b+b)),f.z);
    vec2 rows = mix(values.xz,values.yw,f.x);
    return mix(rows.x,rows.y,f.y)-.5;
}

float fold(vec2 xy, vec4 spec, float curve) {
    float x = xy.x-spec.x;
    float d = xy.y-spec.y - curve*x*x;
    float t = d*d/(spec.w*spec.w);
    return exp2(-x*x/(spec.z*spec.z))*(.31*exp2(-.18*t)-1.21*exp2(-t));
}

float knuckle(vec2 q) {
    q.y+=.13*sin(q.x*.68+q.y*.23)+.057*sin(q.x*1.53-q.y*.7);
    float r = .120*fold(q,vec4(.8,-2.8,7.9,.45),-.021);
    r += .075*fold(q,vec4(-2.,-4.1,7.4,.33),-.014);
    r += .154*fold(q,vec4(0.,-6.3,9.1,.55),-.024);
    r += .185*fold(q,vec4(1.,-8.6,10.2,.46),-.018);
    r += .113*fold(q,vec4(-4.,-10.4,6.4,.38),-.023);
    r += .118*fold(q,vec4(.8,-15.0,10.8,.57),-.012);
    r += .142*fold(q,vec4(.5,-17.5,10.5,.57),-.019);
    return r;
}

float wrist(vec2 q) {
    q.y+=.28*sin(q.x*.38+q.y*.17)+.105*sin(q.x*1.48+q.y*.77);
    float r = .12*fold(q,vec4(-8.,-10.3,8.,.47),.018);
    r+=.144*fold(q,vec4(-1.,-8.1,12.,.54),.012);
    r+=.14*fold(q,vec4(-5.,-4.7,11.,.43),.014);
    r+=.17*fold(q,vec4(.4,-2.7,11.,.62),.009);
    r+=.132*fold(q,vec4(1.,1.4,15.,.41),.017);
    r+=.16*fold(q,vec4(.3,4.6,16.,.56),.012);
    r+=.17*fold(q,vec4(3.,7.3,14.,.52),.017);
    r+=.085*fold(q,vec4(10.,10.4,8.,.39),.015);
    r+=.137*fold(q,vec4(2.4,12.6,12.,.65),.011);
    r+=.091*fold(q,vec4(.6,14.4,15.,.64),.008);
    return r;
}

// The right thumb bends around its distal joint. Keep the folds on that
// joint, transverse to the nail axis, including its roll toward the palm.
float thumb_lines(vec3 point) {
    float x = point.x+25.35;
    float t = point.y-24.76-.34*(point.z-28.);
    t += .093*sin(.86*x+.35*t)+.046*sin(x*2.7-t*.9);
    vec2 local = vec2(x,t);
    float h = .316*fold(local,vec4(.6,.10,9.6,.41),-.048);
    h += .211*fold(local,vec4(.5,1.96,9.,.38),-.048);
    h += .158*fold(local,vec4(-.1,3.38,7.3,.34),-.048);
    h += .129*fold(local,vec4(.7,-1.85,8.5,.4),-.049);
    h += .098*fold(local,vec4(1.7,-3.31,7.6,.37),-.052);
    return h;
}

float falloff(vec3 delta, vec3 radius) {
    vec3 scaled = delta/radius;
    return exp2(-dot(scaled,scaled));
}

void fragment() {
    float thumb = smoothstep(.2,.8,tags.x);
    vec2 cell = UV2*vec2(288.,512.);
    vec2 rel = cell-vec2(91.,438.);
    float rim = (1.-smoothstep(42.,60.,abs(rel.x)))*(1.-smoothstep(40.,61.,abs(rel.y)))*thumb;
    vec2 corrected = vec2(rel.x*.85, rel.y*.94-1.6-.0058*rel.x*rel.x);
    vec2 sample_uv = UV2+(corrected-rel)*rim/vec2(288.,512.);
    vec3 atlas = texture(palm,sample_uv).rgb;
    vec3 col = mix(texture(cloth_or_skin,UV).rgb,atlas*vec3(.87,.86,.75),COLOR.a)*COLOR.rgb;
    // Continue the survivor's dorsal skin over the fitted thumb web.
    // The original palm coordinates are compressed in the opposed pose.
    // Lay out this second sample in millimetres, following the wrist roll.
    float web = 0.;
    if (knuckle_finish) {
        float rise = p.y+.15*(p.z-52.);
        float dorsal = smoothstep(-2.,12.,rise);
        float wrist_end = 1.-smoothstep(89.,120.,p.z);
        float near_thumb = smoothstep(24.,38.,p.z) * smoothstep(-42.,-30.,p.x);
        // The outer knuckle and vertical side retain the original chart.
        float edge = p.x+.435*(p.z-64.)+.87*(16.-p.y);
        float flank = 1.-smoothstep(11.,21.,edge);
        web = dorsal*wrist_end*flank*mix(near_thumb,smoothstep(-15.,2.,p.z),smoothstep(-16.,4.,p.x));
        // The fitted patch unfolds along surface distances. Wrist and
        // thumb contours share the same chart across the survivor seams.
        vec2 chart = (vec2(538.,839.) + web_mm*2.45)/vec2(1024.,1536.);
        vec3 back = texture(cloth_or_skin, chart, 1.65).rgb;
        // Reduce the inherited contrast of the pores and creases where
        // the secondary chart meets the wrist. Keep the low-frequency tint.
        back = mix(vec3(.513,.211,.105),back,.34);
        // Match the more reflective thumb heel to the grain at the wrist.
        float thumb_heel = smoothstep(42.,70.,p.z)*(1.-smoothstep(86.,106.,p.z));
        thumb_heel *= 1.-.10*smoothstep(-30.,-2.,p.x);
        col = mix(col,back*mix(vec3(1.035,1.122,1.186),vec3(.624,.677,.726),thumb_heel),web);
        atlas = mix(atlas,back,web);
    }
    float wall = length(pow(abs(corrected/vec2(32.,29.)),vec2(1.37)));
    float nail = rim*(1.-smoothstep(.93,1.15,wall));
    col *= mix(vec3(1.),primary ? vec3(.754,.637,.67) : vec3(.82,.71,.72),nail)
        -.22*rim*exp2(-99.*(wall-1.)*(wall-1.));
    // Blend past the atlas crease at the opposed thumb, up to the nail rim.
    float joint = 0.;
    float dorsum = 0.;
    float knuckle_edge = 0.;
    if (knuckle_finish) {
        vec3 root = (p-vec3(-29.,23.,29.))/vec3(15.,10.,11.);
        joint = (1.-smoothstep(.62,1.52,dot(root,root)))*smoothstep(20.,26.,p.z)*(1.-nail);
        float z = p.z + .16*p.x;
        dorsum = smoothstep(25.,43.,z)*(1.-smoothstep(92.,116.,z));
        dorsum *= smoothstep(-1.,14.,p.y)*(1.-smoothstep(21.,32.,p.x))*smoothstep(-44.,-33.,p.x);
        // The turning edge is too oblique to carry the old stretched
        // crease texture. Fade to the same dorsal tint at the edge.
        knuckle_edge = falloff(p-vec3(22.,9.,51.),vec3(10.,10.,10.))
                      + falloff(p-vec3(11.,13.,83.),vec3(6.,9.,13.));
        col = mix(col,vec3(.49,.22,.123),.82*knuckle_edge*(1.-web));
        col = mix(col,vec3(.521,.208,.111),joint*.87);
    }
    vec3 base = primary ? vec3(-28.9,17.5,26.3) : vec3(-35.9,13.3,-2.9);
    vec3 along = primary ? vec3(-.16,.386,-.909) : vec3(-.04,.683,-.729);
    vec3 across = primary ? vec3(.781,.617,.124) : vec3(.899,.341,.27);
    vec2 pos = vec2(dot(p-base,across),dot(p-base,along));
    float h = .83*knuckle(pos)*thumb*(1.-nail);
    if (knuckle_finish) {
        h = mix(h,thumb_lines(p),joint);
        h *= 1.-.86*dorsum;
    }
    vec3 offset = p-(primary ? vec3(-16.,12.,106.) : vec3(-46.,-28.,50.));
    vec3 a = primary ? vec3(.91,.34,.23) : vec3(.941,.155,.298);
    vec3 b = primary ? vec3(-.26,-.14,.955) : vec3(-.18,-.60,.78);
    vec2 pad = vec2(dot(offset,a),dot(offset,b));
    h+=wrist(pad)*(1.-smoothstep(17.,29.,abs(dot(offset,cross(a,b)))));
    float arm=smoothstep(primary ? 1. : -11.,primary ? 26. : 9.,-rest.y);
    vec2 st = vec2(27.*atan(rest.z,-rest.x),-rest.y);
    st.x+=(primary ? .038 : -.054)*st.y+.35*sin(st.y*.26+.16*st.x);
    st.y+=1.36*sin(.66*st.x-.105*st.y);
    float w = clamp(.54*fwidth(st.x),.11,.42);
    float hair = strand(st,vec2(2.35,15.25),w);
    hair += strand(st+vec2(1.63,9.1),vec2(2.77,16.4),w);
    hair += strand(st+vec2(7.21,2.4),vec2(2.12,12.6),w);
    hair += strand(st+vec2(12.,17.),vec2(3.22,17.5),w);
    col *= 1.-arm*min(.49,hair*(primary ? .46 : .41));
    float detail = dot(atlas, vec3(.25,.5,.25));
    // Soften the bump normal near the slide.
    vec3 saddle = (p-vec3(16.,21.,37.))/vec3(24.,18.,45.);
    float web_skin = web_finish ? 1.-smoothstep(.42,2.1,dot(saddle,saddle)) : 0.;
    float soft_skin = max(web_skin,.85*tags.w);
    vec2 q = vec2(p.x-p.y*.68, p.z-.32*p.x-.23*p.y);
    vec2 pores = vec2(q.x*.97+q.y*.61, q.y*1.77);
    float texture_detail = grain(pores);
    float skin = min(1.,max(max(dorsum,joint),max(web,knuckle_edge)));
    if (skin > 0.) {
        // A little direction along the tension lines of the thumb pad.
        vec3 axis = vec3(.68*p.x-.35*p.z, p.y, .69*p.x+1.29*p.z);
        float pore = volume_grain(axis);
        float pad_detail = falloff(p-vec3(-22.,16.,79.),vec3(12.,11.,20.));
        texture_detail = mix(texture_detail,(.74+.29*joint+.30*pad_detail)*pore,skin);
        col *= 1.+(.107+.205*pad_detail)*skin*pore;
    }
    h += (detail-.36)*.055*(1.-nail);
    h += .117*texture_detail*(1.-nail)*(1.-.54*arm);
    h=mix(h,.096*texture_detail,.26*soft_skin*(1.-joint));
    vec3 du = dFdx(VERTEX), dv = dFdy(VERTEX);
    vec3 m = cross(dv,NORMAL), n = cross(NORMAL,du);
    float det=dot(du,m);
    vec3 slope=(dFdx(h)*m+dFdy(h)*n)*.001;
    // At a grazing angle several cells can fall inside a single pixel.
    // Attenuate after dFdx/dFdy so we never differentiate a derivative.
    if (knuckle_finish) {
        vec2 footprint = fwidth(pores);
        float weight = 1.-.87*soft_skin*smoothstep(.55,2.2,dot(footprint,footprint));
        slope *= weight*(1.-.67*skin);
        h *= weight;
    }
    float grazing = 1.-smoothstep(.0,.68,dot(VIEW,NORMAL));
    grazing *= 1.-max(.35*soft_skin,.91*web);
    vec3 gradient = sign(det)*slope/max(1e-12,abs(det));
    NORMAL=normalize(NORMAL-gradient*min(.66,.16/max(.0001,length(gradient))));
    float exposed = mix(1.,tags.y,.87-.5*web);
    // Roll the grazing falloff over the whole curved flank.
    if (knuckle_finish) {
        vec3 crown = (p-vec3(29.,16.,-15.))/vec3(14.,6.,20.);
        float roll = 1.-smoothstep(.14,1.7,dot(crown,crown));
        float curve = max(roll,1.-smoothstep(.72,2.4,dot(saddle,saddle)));
        grazing *= 1.-.86*curve;
        exposed *= 1.+.183*curve*(1.-smoothstep(48.,81.,p.z))+.34*roll;
    }
    float exposure = mix(.96,1.0,thumb)*exposed*(1.-.32*grazing);
    // Transition from the frame's narrow contact shadow to the broad web.
    vec3 fold_center=(p-vec3(2.,17.,57.))/vec3(26.,10.,15.);
    exposure*=1.+.48*web*exp2(-dot(fold_center,fold_center));
    vec3 hand = primary ? vec3(1.16,1.30,1.33) : vec3(1.03,1.11,1.06);
    vec3 finger = primary ? vec3(.90,1.064,1.05) : vec3(1.0,1.18,1.12);
    float distal = smoothstep(25.,57.,rest.y)*thumb;
    vec3 tint = mix(hand,finger,distal);
    vec3 forearm = primary ? vec3(1.0,1.109,1.15) : vec3(1.36,1.57,1.63);
    col *= mix(tint,forearm,smoothstep(0.,50.,-rest.y));
    vec3 heel = (p-vec3(-51.,-31.,67.))/vec3(23.,26.,28.);
    if (!primary) col *= 1.+.58*exp2(-dot(heel,heel));
    // Broad shadow where one heel covers the other. The volume is fixed
    // to the hand, so an orbit never slides it over the skin.
    vec3 overlap = (p-vec3(-30.,-17.,72.))/vec3(14.,21.,63.);
    exposure *= 1.-(.28-.06*web)*exp2(-dot(overlap,overlap));
    if (knuckle_finish) {
        // Keep a narrow shadow on the touching edge. Ease the transition
        // into the thumb mound and along the convex index knuckle.
        float outer = smoothstep(-32.,-21.,p.x);
        float rim_light = 1.-smoothstep(15.,30.,p.x);
        float pad_light = falloff(p-vec3(-5.,18.,64.),vec3(13.,10.,24.));
        float crown = smoothstep(-3.,17.,p.x)*(1.-smoothstep(46.,68.,p.z))*smoothstep(8.,18.,p.y);
        float side = smoothstep(-4.,20.,p.x)*(1.-smoothstep(10.,17.,p.y));
        float heel_weight = smoothstep(78.,94.,p.z)*(1.-smoothstep(96.,109.,p.z));
        float contact = falloff(p-vec3(-5.,18.,48.),vec3(10.,6.,5.));
        float balance = .76+.24*outer+.59*pad_light-.275*crown+.25*side;
        balance += .96*contact-.25*heel_weight*rim_light;
        balance += .44*smoothstep(2.,11.,p.x)*smoothstep(66.,89.,p.z);
        balance -= .275*falloff(p-vec3(7.,18.,56.),vec3(8.,7.,11.));
        balance += .16*falloff(p-vec3(-25.,16.,84.),vec3(7.,8.,26.));
        balance -= .38*(1.-smoothstep(-39.,-33.,p.x));
        balance += .165*falloff(p-vec3(13.,18.,37.),vec3(8.,5.,8.));
        balance -= .22*falloff(p-vec3(-18.,19.,61.),vec3(8.,6.,12.));
        float flank = smoothstep(19.,33.,p.x)*(1.-smoothstep(6.,16.,p.y));
        col *= 1.+vec3(.45,.95,1.27)*flank*smoothstep(28.,54.,p.z)*(1.-smoothstep(68.,89.,p.z));
        col *= mix(vec3(1.),vec3(balance)*mix(vec3(1.019,1.,.969),vec3(.96,1.085,1.28),
                   smoothstep(-12.,22.,p.x)),dorsum);
        float joint_roll = smoothstep(-36.5,-24.,p.x);
        col *= 1.-.235*falloff(p-vec3(-27.,18.,43.),vec3(10.,7.,11.))
                 +.41*falloff(p-vec3(-18.,19.,36.),vec3(4.,5.,10.));
        col *= 1.-.08*falloff(p-vec3(-38.,14.,33.),vec3(4.,7.,10.));
        col *= 1.+.077*falloff(p-vec3(-30.,19.,30.),vec3(5.,4.,8.));
        col *= 1.-.16*falloff(p-vec3(-23.,26.,28.),vec3(4.,4.,5.));
        col *= mix(vec3(1.),mix(vec3(.698,.594,.55),vec3(1.52,1.545,1.555),joint_roll),joint);
    }
    ALBEDO=col*exposure*clamp(1.+h*1.02,.61,1.15);
    ROUGHNESS=mix(.66,.5,max(nail,tags.z*.65))+.18*skin;
}
