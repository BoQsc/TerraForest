// SPDX-License-Identifier: 0BSD
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D finish : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int kind;
uniform float boost;
varying vec3 tint;

void vertex() {
    tint = INSTANCE_CUSTOM.rgb;
    if (kind == 7) {
        // Curve each leaf across the midrib and down toward the tip.
        float bend = .5 - UV.y;
        VERTEX.z += .14 - .45*bend*bend - .24*abs(UV.x-.5);
        NORMAL = normalize(vec3(.28*sign(UV.x-.5),bend*.9,1.));
    }
}

void fragment() {
    vec4 blade = texture(finish, UV);
    if (blade.a < .395) { discard; }
    vec3 base = blade.rgb * tint * boost;
    ALBEDO = mix(base,vec3(dot(base,vec3(.333))),.15);
    ROUGHNESS = .63;
    BACKLIGHT = ALBEDO*.46;
    EMISSION = ALBEDO*.21;
}
