// SPDX-License-Identifier: 0BSD
shader_type spatial;
uniform float metal;
uniform float sheen;
uniform float opacity;
uniform bool street = false;
uniform sampler2D outside: source_color, filter_linear, repeat_disable;
varying vec3 tint;
void vertex() { tint = INSTANCE_CUSTOM.rgb; }
void fragment() {
    float f = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
    ALBEDO = tint;
    SPECULAR = .54;
    METALLIC = metal;
    ROUGHNESS = sheen;
    ALPHA = opacity + (.82-opacity)*f;
    if (street) {
        vec3 mirror = texture(outside,vec2(1.-SCREEN_UV.x,SCREEN_UV.y)).rgb;
        ALPHA = .34 + .25 * f;
        ALBEDO = tint*.06;
        EMISSION = mirror * vec3(.181,.208,.211);
    }
}
