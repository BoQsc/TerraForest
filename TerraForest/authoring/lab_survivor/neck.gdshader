// SPDX-License-Identifier: 0BSD
shader_type spatial;

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform float roughness;
varying vec3 rest_position;
varying float lid_skin;
// Position of the collar pivot relative to the eyes and torso up in YZ.
// The torso bends in the sagittal plane, separately from the head turn.
instance uniform vec4 collar_pose = vec4(-.23, 0., 1., 0.);
instance uniform vec4 neck_inverse = vec4(0., 0., 0., 1.);
instance uniform vec3 neck_shift = vec3(0.);
// Closure and vertical pursuit are local to this head, never the material.
instance uniform vec2 lid_pose = vec2(0.);

void vertex() {
    rest_position = VERTEX;
    lid_skin = 0.;
    if (UV2.x > 1.5) {
        float follow = UV2.x - 3.;
        float unfold = smoothstep(.005,.15,follow) * lid_pose.x;
        float inner = 1.-smoothstep(.019,.024,abs(VERTEX.x));
        lid_skin = COLOR.a * max(unfold,inner);
        // Soften the highlight where the skin rolls into the tear duct.
        // Leave the central lash edges sharp.
        COLOR.a = 1. + .24*inner;
        float rise = UV2.y * lid_pose.x +
            abs(follow) * (follow > 0. ? 1. : .40) * lid_pose.y * (1.-lid_pose.x);
        // Sweep around the globe, preserving each loop's radial clearance.
        float x = abs(VERTEX.x)*1000. - 31.5;
        float y = VERTEX.y*1000. + 1.;
        float r2 = 196. - x*x;
        float dy = sqrt(max(r2-y*y,0.)) - sqrt(max(r2-(y+rise)*(y+rise),0.));
        VERTEX.yz += vec2(rise,dy)*.001;
        rest_position = VERTEX;
        float angle = rise*.07143;
        NORMAL.yz = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle))) * NORMAL.yz;
        // The fold flattens as the upper lid covers the cornea.
        vec3 closed = normalize(vec3(sign(VERTEX.x)*x, y+rise, -13.));
        NORMAL = normalize(mix(NORMAL,closed,.82*unfold));
        vec3 corner = vec3(sign(VERTEX.x)*.56, NORMAL.y*.62, -.78);
        NORMAL = mix(NORMAL,corner,.52*inner);
        UV2 = vec2(0.);
    }
    float weight = UV2.x;
    if (weight > 0.) {
        mat2 tilt = mat2(collar_pose.zw, vec2(-collar_pose.w, collar_pose.z));
        vec2 attached = collar_pose.xy + tilt * (VERTEX.yz + vec2(.23, 0.));
        VERTEX.yz = mix(VERTEX.yz, attached, weight);
        NORMAL.yz = mix(NORMAL.yz, tilt * NORMAL.yz, weight);
        // Undo the rigid skull motion progressively down the throat.
        // Interpolate rotations to retain the neck radius while turning.
        vec4 q = normalize(mix(vec4(0.,0.,0.,1.),neck_inverse,weight));
        VERTEX -= neck_shift * weight;
        VERTEX += 2. * cross(q.xyz,cross(q.xyz,VERTEX) + q.w * VERTEX);
        NORMAL += 2. * cross(q.xyz,cross(q.xyz,NORMAL) + q.w * NORMAL);
    }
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
    if (rest_position.y > .067) {
        // Blend the side chart into a top projection. Its swept strands
        // keep their width instead of meeting in a star at the pole.
        vec2 top = rest_position.xz;
        top.x += .30*top.y + 2.4*top.y*top.y;
        vec2 crop = vec2(.52,.144) + top*vec2(3.2,1.26);
        surface = mix(surface,texture(atlas,crop).rgb,smoothstep(.067,.093,rest_position.y));
    }
    if (lid_skin > .0) {
        // The lid exposes new skin as it rolls down. Project the same
        // texels per millimetre onto that surface throughout the blink.
        // Leave the narrow lash margin attached to the original UVs.
        vec2 fold_uv = vec2(.507,.469) - rest_position.xy*vec2(6.3,6.38);
        vec3 fold = texture(skin, fold_uv).rgb;
        surface = mix(surface,fold*vec3(.84,.72,.74),lid_skin);
    }
    ALBEDO = mix(surface * COLOR.rgb, neutral, UV2.y);
    // Opaque face vertices encode a softer lip sheen.
    float hair = (1.-UV2.y) * (1.-smoothstep(.015,.095, dot(surface,vec3(.21,.72,.07))));
    ROUGHNESS = clamp(roughness * COLOR.a + .115*hair, .38, .94);
}
