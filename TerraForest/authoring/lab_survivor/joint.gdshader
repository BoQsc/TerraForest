// SPDX-License-Identifier: 0BSD
shader_type spatial;

uniform sampler2D cloth_or_skin : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 bend_region;
uniform float roughness;
uniform bool sleeve = false;
uniform bool workwear = false;
instance uniform vec4 joint_turn = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec4 joint_end = vec4(0.0, 0.0, 0.0, 1.0);

vec3 turn(vec4 q, vec3 point) {
    return point + 2.0 * cross(q.xyz, cross(q.xyz, point) + q.w * point);
}

void bend(inout vec3 position, inout vec3 normal) {
    // Blend rotations around the joint in local space. This keeps the
    // section round through flexion, without a second overlapping mesh.
    float t = smoothstep(bend_region.x, bend_region.y, position.y);
    vec4 rotation = normalize(mix(joint_turn, joint_end, t));
    vec3 adjustment = vec3(0.);
    if (sleeve) {
        // The shoulder girdle settles as the humerus comes down. Shift the
        // cloth inward and down in the torso frame, keeping the cuff fixed.
        vec3 up = turn(joint_turn, vec3(0., 0., 1.));
        vec3 arm = turn(joint_end, vec3(0., 1., 0.));
        float drop = max(0., -dot(up, arm));
        float shoulder = smoothstep(-.097, .008, position.y);
        float inward = .020 * (1. - smoothstep(.10, .285, position.y));
        float down = .024 * (1. - smoothstep(.016, .118, position.y));
        adjustment = turn(joint_turn, vec3(0., -inward, -down)) * drop * shoulder;
    }
    position = turn(rotation, position) + adjustment;
    normal = turn(rotation, normal);
}

void vertex() {
    if (!workwear) bend(VERTEX, NORMAL);
}

void fragment() {
    vec3 surface = texture(cloth_or_skin, UV).rgb;
    ALBEDO = surface * COLOR.rgb;
    // Opaque workwear encodes the zip teeth and pull in vertex alpha.
    // Canvas, plaid and skin retain the variation in their source maps.
    float luminance = dot(surface,vec3(.2126,.7152,.0722));
    float metal = workwear ? 1.-smoothstep(.42,.85,COLOR.a) : 0.;
    METALLIC = metal*.77;
    ROUGHNESS = mix(clamp(roughness + .04 - .21*luminance,.50,.96),.365,metal);
}
