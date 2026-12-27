// SPDX-License-Identifier: 0BSD
shader_type spatial;

uniform sampler2D cloth_or_skin : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 bend_region;
uniform float roughness;
uniform bool sleeve = false;
uniform bool workwear = false;
instance uniform vec4 joint_turn = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec4 joint_end = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform float first_person_depth_scale = 1.0;
instance uniform float sleeve_root = 0.0;

vec3 turn(vec4 q, vec3 point) {
    return point + 2.0 * cross(q.xyz, cross(q.xyz, point) + q.w * point);
}

void bend(inout vec3 position, inout vec3 normal, float weight) {
    // Let the fingers yield a few degrees as the wrist trails the elbow.
    // The local forearm direction mirrors between hands. The thumb, palm
    // and gripping hand have no flex weight. No per-finger bones needed.
    if (!sleeve && weight < 1.0 && position.y > .08) {
        float trail = abs(turn(joint_turn, vec3(0., 1., 0.)).x);
        float half_angle = clamp((.235 - trail)*.26, -.05, .05)*(1. - weight);
        vec4 curl = normalize(vec4(half_angle, 0., 0., 1.));
        vec3 knuckle = vec3(0., .092, 0.);
        position = knuckle + turn(curl, position - knuckle);
        normal = turn(curl, normal);
        return;
    }
    // The lower arm is a single mesh in wrist space. Swing the upper
    // skin loops around the elbow, 26 cm back from the wrist. The fold
    // stays centred on the elbow when the hand turns to grip a tool.
    if (!sleeve && position.y < -.222) {
        vec3 hinge = vec3(0., -.26, 0.);
        float weight = smoothstep(-.290, -.222, position.y);
        vec4 elbow = normalize(mix(joint_end, joint_turn, weight));
        position = turn(joint_turn, hinge) + turn(elbow, position - hinge);
        normal = turn(elbow, normal);
        return;
    }
    // Blend rotations around the joint in local space. This keeps the
    // section round through flexion, without a second overlapping mesh.
    float t = smoothstep(bend_region.x, bend_region.y, position.y);
    vec4 rotation = normalize(mix(joint_turn, sleeve ? joint_end : vec4(0.,0.,0.,1.), t));
    vec3 adjustment = vec3(0.);
    if (sleeve) {
        // The shoulder girdle settles as the humerus comes down. Shift the
        // cloth inward and down in the torso frame, keeping the cuff fixed.
        vec3 up = turn(joint_turn, vec3(0., 0., 1.));
        vec3 arm = turn(joint_end, vec3(0., 1., 0.));
        float drop = max(0., -dot(up, arm));
        float shoulder = smoothstep(-.097, .008, position.y);
        float inward = .015 * (1. - smoothstep(.055, .185, position.y));
        float down = .023 * (1. - smoothstep(.012, .093, position.y));
        // Ease the compression on the inner seam only when lowered.
        // Applying this after rotation keeps the checks in the right order.
        float ease = (.10 * weight - .016) * drop;
        // Roll the gusset away from the torso as it settles. Without the
        // lateral motion the innermost rows can still turn inside out.
        float roll = .015 * smoothstep(.008,.070,-position.z) * smoothstep(-.043,.065,position.y)
                * (1.-smoothstep(.065,.140,position.y)) * drop;
        adjustment = turn(joint_turn, vec3(0., roll - inward * shoulder, ease - down * shoulder)) * drop;
    }
    position = turn(rotation, position) + adjustment;
    // The view arm places its elbow first. Ease the hidden sleeve back
    // to the vest in arm space, with zero displacement at the cuff.
    if (sleeve) position.y += sleeve_root * (1.0 - smoothstep(.0, .255, position.y));
    normal = turn(rotation, normal);
}

void vertex() {
    Z_CLIP_SCALE = first_person_depth_scale;
    if (!workwear) bend(VERTEX, NORMAL, COLOR.a);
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
