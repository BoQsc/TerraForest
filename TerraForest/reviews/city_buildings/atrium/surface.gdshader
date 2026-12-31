// SPDX-License-Identifier: 0BSD
shader_type spatial;
uniform sampler2D finish : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float boost = 1.0;
uniform bool polished = false;
uniform sampler2D bounce : source_color, filter_linear, repeat_disable;
uniform float metal;
uniform float sheen;
uniform float edge;
uniform float power;
varying vec3 tint;
varying vec3 p;
varying vec3 axis;

void vertex() {
    tint = INSTANCE_CUSTOM.rgb;
    axis = abs(normalize(mat3(MODEL_MATRIX) * NORMAL));
    if (edge > 0.0) {
        // Slide the inner ring of the subdivided cube up to the bevel.
        vec3 dims = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
        float r = min(edge, 0.42 * min(dims.x, min(dims.y, dims.z)));
        vec3 corner = sign(VERTEX) * step(vec3(.4), abs(VERTEX));
        vec3 n = normalize(corner);
        VERTEX = sign(VERTEX) * .5 + (n - sign(VERTEX)) * r / dims;
        NORMAL = normalize(n * dims);
    }
    p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
    vec2 st = axis.y > .7 ? p.xz : vec2(axis.x > .7 ? p.z : p.x, -p.y);
    vec3 surface = texture(finish, st).rgb;
    // Give the fine scan detail a readable scale after mip filtering.
    vec3 breakup = texture(finish, st * .3125).rgb;
    ALBEDO = tint * surface * clamp(1.0 + 1.95 * (surface - breakup), vec3(.63), vec3(1.32));
    ALBEDO *= boost;
    METALLIC = metal;
    ROUGHNESS = clamp(sheen + 1.7 * (surface.r - breakup.r), .12, .95);
    EMISSION = tint * power;
    if (polished) {
        vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
        vec2 spread = vec2(.003, .009) * (1.0 + 2.0 * ROUGHNESS);
        vec3 reflection = vec3(0.0);
        for (int i = 0; i < 16; ++i) {
            float t = float(i) * 2.39996;
            vec2 tap = sqrt(float(i) / 16.0) * vec2(sin(t), cos(t));
            reflection += texture(bounce, uv + spread * tap).rgb;
        }
        float weight = .15 + .35 * pow(1.0 - abs(dot(VIEW, NORMAL)), 3.0);
        ALBEDO *= (1.0 - weight);
        EMISSION = reflection * weight / 16.0;
        SPECULAR = .1;
    }
}
