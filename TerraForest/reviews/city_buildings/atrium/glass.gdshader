// SPDX-License-Identifier: 0BSD
shader_type spatial;
uniform float metal;
uniform float sheen;
uniform float opacity;
varying vec3 tint;
void vertex() {
    tint = INSTANCE_CUSTOM.rgb;
}
void fragment() {
    float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
    ALBEDO = tint;
    SPECULAR = .86;
    ROUGHNESS = sheen;
    METALLIC = metal;
    ALPHA = opacity + (1.0 - opacity) * rim;
}
