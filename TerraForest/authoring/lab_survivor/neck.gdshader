// SPDX-License-Identifier: 0BSD
shader_type spatial;

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform float roughness;
varying vec3 rest_position;
varying float lid_skin;
// Position of the collar pivot relative to the eyes and torso up in YZ.
// The lab's bend is sagittal. Yaw is shared by the whole figure.
instance uniform vec4 collar_pose = vec4(-.23, 0., 1., 0.);
// Closure and vertical pursuit are local to this head, never the material.
instance uniform vec2 lid_pose = vec2(0.);

void vertex() {
    rest_position = VERTEX;
    lid_skin = 0.;
    if (UV2.x > 1.5) {
        float follow = UV2.x - 3.;
        lid_skin = smoothstep(.02,.24,follow) * lid_pose.x;
        float rise = UV2.y * lid_pose.x +
            abs(follow) * (follow > 0. ? 1. : .40) * lid_pose.y * (1.-lid_pose.x);
        // Sweep around the globe, preserving each loop's radial clearance.
        float x = abs(VERTEX.x)*1000. - 31.5;
        float y = VERTEX.y*1000. + 1.;
        float r2 = 196. - x*x;
        float dy = sqrt(max(r2-y*y,0.)) - sqrt(max(r2-(y+rise)*(y+rise),0.));
        VERTEX.yz += vec2(rise,dy)*.001;
        float angle = rise*.07143;
        NORMAL.yz = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle))) * NORMAL.yz;
        // The fold flattens as the upper lid covers the cornea.
        vec3 closed = normalize(vec3(sign(VERTEX.x)*x, y+rise, -13.));
        NORMAL = normalize(mix(NORMAL,closed,.78*lid_skin));
        UV2 = vec2(0.);
    }
    float weight = UV2.x;
    mat2 tilt = mat2(collar_pose.zw, vec2(-collar_pose.w, collar_pose.z));
    vec2 attached = collar_pose.xy + tilt * (VERTEX.yz + vec2(.23, 0.));
    VERTEX.yz = mix(VERTEX.yz, attached, weight);
    NORMAL.yz = mix(NORMAL.yz, tilt * NORMAL.yz, weight);
    NORMAL = normalize(NORMAL);
}

void fragment() {
    // Sample the neutral skin strip below the hair. Both UV charts meet
    // using the same rest-space coordinates, even while the neck flexes.
    vec2 sample_at = vec2(.5 + rest_position.x*1.06 + rest_position.z*.74,
                         clamp(.415 - rest_position.y*.45, .38, .487));
    vec3 neutral = texture(atlas, sample_at).rgb * vec3(.39, .46, .69);
    float jaw = smoothstep(-.116,-.04,rest_position.y);
    float brow = smoothstep(.01,.06,rest_position.y);
    neutral *= .94 + .06*jaw + .22*brow;
    vec3 surface = texture(skin, UV, -.45).rgb;
    if (lid_skin > .0) {
        // Keep the lash band at the margin instead of stretching it across
        // the exposed lid. Blend in uninterrupted skin from below the eye.
        vec3 fold = texture(skin, vec2(UV.x, .46 + rest_position.y*3.)).rgb;
        surface = mix(surface,fold*vec3(.78,.68,.68),.90*lid_skin);
    }
    ALBEDO = mix(surface * COLOR.rgb, neutral, UV2.y);
    // Opaque face vertices encode a softer lip sheen.
    ROUGHNESS = roughness * COLOR.a;
}
