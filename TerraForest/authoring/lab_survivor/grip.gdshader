// SPDX-License-Identifier: 0BSD
shader_type spatial;

uniform sampler2D cloth_or_skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D palm : source_color, filter_linear_mipmap_anisotropic;
instance uniform vec4 joint_turn = vec4(0.,0.,0.,1.);
instance uniform vec4 joint_end = vec4(0.,0.,0.,1.);

varying float plate;

vec3 turn(vec4 q, vec3 point) {
    return point + 2. * cross(q.xyz, cross(q.xyz, point) + q.w * point);
}

void vertex() {
    // Match the arm in joint.gdshader. This fixed grip has no trailing digits.
    vec4 q = joint_turn;
    if (VERTEX.y < -.222) {
        vec3 hinge = vec3(0., -.26, 0.);
        q = normalize(mix(joint_end, joint_turn, smoothstep(-.290, -.222, VERTEX.y)));
        VERTEX = turn(joint_turn, hinge) + turn(q, VERTEX - hinge);
    } else {
        q = normalize(mix(joint_turn, vec4(0.,0.,0.,1.), smoothstep(-.047, .024, VERTEX.y)));
        VERTEX = turn(q, VERTEX);
    }
    NORMAL = turn(q, NORMAL);
    // Each seam copy shares the same light, skin coverage and coordinates.
    plate = float(UV2.y < 0.);
    vec2 channels = abs(UV2);
    COLOR.rgb *= floor(channels.x) / 255.;
    COLOR.a = floor(channels.y) / 255.;
    UV2 = fract(channels);
}

void fragment() {
    vec3 back = texture(cloth_or_skin, UV).rgb;
    vec3 inner = texture(palm, UV2).rgb * vec3(.87,.86,.75);
    ALBEDO = mix(back, inner, COLOR.a) * COLOR.rgb;
    ROUGHNESS = mix(.61,.465,plate);
}
