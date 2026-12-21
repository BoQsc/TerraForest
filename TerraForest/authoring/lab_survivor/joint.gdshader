// SPDX-License-Identifier: 0BSD
shader_type spatial;

uniform sampler2D cloth_or_skin : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 bend_region;
uniform float roughness;
uniform bool sleeve = false;
instance uniform vec4 joint_turn = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec4 joint_end = vec4(0.0, 0.0, 0.0, 1.0);

vec3 turn(vec4 q, vec3 point) {
    return point + 2.0 * cross(q.xyz, cross(q.xyz, point) + q.w * point);
}

void vertex() {
    // Blend rotations around the joint in local space. This keeps the
    // section round through flexion, without a second overlapping mesh.
    float t = smoothstep(bend_region.x, bend_region.y, VERTEX.y);
    vec4 rotation = normalize(mix(joint_turn, joint_end, t));
    vec3 adjustment = vec3(0.);
    if (sleeve) {
        // The shoulder girdle settles as the humerus comes down. Shift the
        // cloth inward and down in the torso frame, keeping the cuff fixed.
        vec3 up = turn(joint_turn, vec3(0., 0., 1.));
        vec3 arm = turn(joint_end, vec3(0., 1., 0.));
        float drop = max(0., -dot(up, arm));
        float shoulder = smoothstep(-.097, .008, VERTEX.y);
        float inward = .023 * (1. - smoothstep(.10, .285, VERTEX.y));
        float down = .024 * (1. - smoothstep(.016, .118, VERTEX.y));
        adjustment = turn(joint_turn, vec3(0., -inward, -down)) * drop * shoulder;
    }
    VERTEX = turn(rotation, VERTEX) + adjustment;
    NORMAL = turn(rotation, NORMAL);
}

void fragment() {
    ALBEDO = texture(cloth_or_skin, UV).rgb * COLOR.rgb;
    ROUGHNESS = roughness;
}
