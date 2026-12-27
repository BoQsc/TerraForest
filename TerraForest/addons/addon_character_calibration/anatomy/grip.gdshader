// SPDX-License-Identifier: 0BSD
shader_type spatial;

uniform sampler2D cloth_or_skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D palm : source_color, filter_linear_mipmap_anisotropic;
uniform bool free_fingers = false;
instance uniform vec4 joint_turn = vec4(0.,0.,0.,1.);
instance uniform vec4 joint_end = vec4(0.,0.,0.,1.);
instance uniform float first_person_depth_scale = 1.0;

varying float plate;

vec3 turn(vec4 q, vec3 point) {
    return point + 2. * cross(q.xyz, cross(q.xyz, point) + q.w * point);
}

void vertex() {
    Z_CLIP_SCALE = first_person_depth_scale;
    // The open rig stores finger weights in alpha. The closed mesh uses
    // alpha for baked pressure instead, so only open digits trail the wrist.
    if (free_fingers && COLOR.a < 1. && VERTEX.y > .08) {
        float trail = abs(turn(joint_turn, vec3(0., 1., 0.)).x);
        float bend = clamp((.235 - trail) * .26, -.05, .05) * (1. - COLOR.a);
        vec4 curl = normalize(vec4(bend, 0., 0., 1.));
        vec3 knuckle = vec3(0., .092, 0.);
        VERTEX = knuckle + turn(curl, VERTEX - knuckle);
        NORMAL = turn(curl, NORMAL);
    } else if (VERTEX.y < .024) {
        const vec3 up = vec3(0., 1., 0.);
        vec4 q;
        if (VERTEX.y < -.14) {
            q = normalize(mix(joint_end, joint_turn, smoothstep(-.290, -.222, VERTEX.y)));
            // Keep the inner crease in order along the bend bisector.
            float t = VERTEX.y + .26;
            vec3 axis = sign(t) * turn(normalize(joint_end + joint_turn), up);
            VERTEX = turn(q, VERTEX + up * .26);
            VERTEX += axis * max(.08 * abs(t) - dot(VERTEX, axis), 0.) - turn(joint_turn, up * .26);
        } else {
            q = normalize(mix(joint_turn, vec4(0.,0.,0.,1.), smoothstep(-.047, .024, VERTEX.y)));
            VERTEX = turn(q, VERTEX);
        }
        NORMAL = turn(q, NORMAL);
    }
    // Signed UV2 marks the thumb seam (U) and nails (V).
    plate = float(UV2.y < 0.);
    COLOR = vec4(UV2.x < 0. ? vec3(.85) : COLOR.rgb, 1.) * (floor(abs(UV2)) / 255.).xxxy;
    UV2 = fract(abs(UV2));
}

void fragment() {
    ALBEDO = mix(texture(cloth_or_skin, UV).rgb,
                 texture(palm, UV2).rgb * vec3(.87,.86,.75), COLOR.a) * COLOR.rgb;
    ROUGHNESS = mix(.61,.465,plate);
}
