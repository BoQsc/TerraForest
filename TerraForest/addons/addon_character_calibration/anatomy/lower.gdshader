// SPDX-License-Identifier: 0BSD
shader_type spatial;

uniform sampler2D fabric : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool boot = false;
uniform float roughness;
instance uniform vec3 left_thigh = vec3(0.,-1.,0.);
instance uniform vec3 right_thigh = vec3(0.,-1.,0.);
instance uniform vec4 left_calf = vec4(0.,-1.,0.,0.);
instance uniform vec4 right_calf = vec4(0.,-1.,0.,0.);
instance uniform vec2 foot_angles = vec2(0.);

mat2 pitch(float angle) {
    float c = cos(angle);
    float s = sin(angle);
    return mat2(vec2(c,s),vec2(-s,c));
}

// Keep the side seams lateral through flexion, matching mannequin.frame.
mat3 frame(vec3 down) {
    vec3 up = -normalize(down);
    vec3 back = normalize(cross(vec3(1.,0.,0.),up));
    return mat3(cross(up,back),up,back);
}

void vertex() {
    if (boot) {
        float roll = foot_angles.x;
        mat2 rock = pitch(roll * (1.-smoothstep(-.012,.094,VERTEX.y)));
        mat2 swing = pitch(foot_angles.y);
        // The lowest heel lug is 76.1 mm behind the ankle. At toe-off
        // contact moves from the ball to the next lug on the curved toe.
        vec2 contact = vec2(-.09,roll>0. ? .0761 : -.14418);
        VERTEX.yz = contact + rock*(VERTEX.yz-contact);
        VERTEX.y += max(0.,-.02076*rock[0].y-.00195*rock[0].x);
        VERTEX.yz = swing*VERTEX.yz;
        NORMAL.yz = swing*rock*NORMAL.yz;
    } else {
        vec3 p = VERTEX;
        vec3 thigh = p.x<0. ? left_thigh : right_thigh;
        vec4 shin = p.x<0. ? left_calf : right_calf;
        vec3 calf = shin.xyz;
        vec3 hip = vec3(sign(p.x)*.098,0.,0.);
        vec3 down = vec3(0.,-1.,0.);
        float d = -p.y;
        if (d<.35) {
            // Hold the waist and the shared saddle. Increase leg influence
            // from the fly and centre back outwards and below the fork.
            float w = smoothstep(.012,.158,d)*smoothstep(0.,.083,abs(p.x));
            float squat = smoothstep(.38,.93,min(-left_thigh.z,-right_thigh.z));
            // Release the inseam with the outer panel in deep flexion.
            // Otherwise a strip of the inner thigh still hangs vertically.
            w = max(w,smoothstep(.158,mix(.235,.171,squat),d));
            mat3 upper = frame(mix(down,thigh,w));
            VERTEX = hip + upper*(p-hip);
            NORMAL = upper*NORMAL;
            // Fold at the hip, not halfway along the thigh. The first
            // complete leg ring is 171 mm below the belt in the rest pose.
            // Keep the seat shared up to the fork, then follow each femur.
            vec3 average = (left_thigh+right_thigh)*.5;
            if (squat>0. && d<.213) {
                float separate = smoothstep(.004,.09,abs(p.x));
                vec3 leg = mix(vec3(0.,average.yz),thigh,separate);
                float arc = clamp(d/.158,0.,1.);
                mat2 turn = pitch(atan(-leg.z,-leg.y)*arc);
                vec3 panel = p;
                if (d>0.) {
                    panel.x += d*leg.x;
                    panel.yz = turn*vec2(0.,p.z)
                        + d*vec2(mix(-.43,leg.y,smoothstep(0.,.155,d)),leg.z);
                }
                // Lift the back of the waistband under the tilted vest.
                float belt = smoothstep(-.05,.10,p.z)*(1.-smoothstep(-.047,.042,d));
                panel.yz += vec2(.081,-.062)*belt;
                vec3 rest = transpose(upper)*NORMAL;
                float ease = squat*(1.-smoothstep(.145,.213,d));
                VERTEX = mix(VERTEX,panel,ease);
                NORMAL = normalize(mix(NORMAL,vec3(rest.x,turn*rest.yz),ease));
            }
        } else {
            vec3 knee = hip + .45*thigh;
            // Spread the bend over the fabric. A linear blend of the two
            // directions turns almost entirely in the centre at deep flex.
            vec3 bisector = normalize(thigh+calf);
            float t = clamp((d-.45)/.100,-1.,1.);
            vec3 tangent = mix(bisector,t<0. ? thigh : calf,abs(t)*(1.5-.5*t*t));
            mat3 joint = frame(tangent);
            vec3 bent = knee + joint*(p-hip-.45*down);
            vec3 n = joint*NORMAL;
            if (d<.56) {
                vec3 delta = .5*(calf-thigh);
                float bend = length(delta);
                float extent = 1.-smoothstep(.057,.100,abs(d-.45));
                vec3 offset = vec3(p.x-hip.x,0.,p.z);
                vec3 radial = normalize(offset);
                // In a deep crouch the thigh passes horizontal. Transport
                // the outer seam around the actual knee axis so it does
                // not turn inwards with the projected lateral vector.
                vec3 axis = cross(delta,bisector)/max(bend,.001);
                vec3 up = -normalize(tangent);
                mat3 hinge = mat3(axis,up,cross(axis,up));
                float align = smoothstep(.44,.91,bend)*extent;
                joint = joint*(1.-align) + hinge*align;
                // Draw the cloth over a rounded kneecap and ease the
                // compression inside the bend. Preserve the shin and
                // thigh transforms at either end of the joint.
                float s = d-.45;
                float inside = smoothstep(-.006,.032,p.z);
                float outside = smoothstep(.015,.074,-p.z);
                float arc = max(0.,1.-abs(s)*25.);
                vec3 centre = s*.5*(thigh+calf) + delta*(abs(s)+.020*arc*arc);
                vec3 shell = joint*offset;
                vec3 projected = centre+shell;
                float inset = dot(projected,bisector);
                float compressed = s*.22*length(thigh+calf);
                float crease = s - .29*offset.x*sign(p.x) - .40*p.z;
                float zone = extent*(1.-outside*.94);
                // Two oblique compression folds travel toward the joint.
                // Keep the side seam on the same surface as the cloth.
                float phase = crease*98. + 1.4*bend + .32*sign(p.x);
                float bias = sin(phase+.54*sin(phase*.5));
                float amplitude = (.0012+.006*bend)*zone;
                // The authored side already has a few millimetres of
                // gathers. Keep the sharper troughs in the normals so
                // the profile does not turn into a sawtooth at flexion.
                float relief = mix(.48,.92,smoothstep(.01,.055,abs(p.z)));
                float loosen = relief*amplitude*bias + extent*.003*(1.-bend);
                float tension = .006*outside*extent*bend;
                projected += bisector*sign(s)*max(0.,abs(compressed)-sign(s)*inset)*inside*extent;
                projected += (joint*radial)*(loosen+tension);
                bent = knee + projected;
                vec3 slope = joint*vec3(-.29*sign(p.x),-1.,-.40);
                float gradient = 98.*amplitude*cos(phase+.54*sin(phase*.5))*(1.+.27*cos(phase*.5));
                n = normalize(joint*NORMAL-gradient*slope);
                COLOR.rgb *= 1.-zone*(.06+.20*bend)*max(0.,-bias);
            }
            // Bring the cuff back around the boot, even on high steps.
            float tuck = smoothstep(.568,.817,d);
            vec3 ankle = knee + .45*calf;
            // Track the shin centreline while straightening the cuff.
            // Blending the entire bent leg toward vertical bows the calf.
            mat2 swing = pitch(shin.w);
            vec3 radial = vec3(p.x-hip.x,swing*vec2(.095,p.z));
            vec3 rim = ankle + (d-.805)*calf + radial;
            VERTEX = mix(bent,rim,tuck);
            NORMAL = normalize(mix(n,vec3(NORMAL.x,swing*NORMAL.yz),tuck));
        }
    }
}

void fragment() {
    ALBEDO = texture(fabric,UV).rgb * COLOR.rgb;
    ROUGHNESS = roughness;
}
