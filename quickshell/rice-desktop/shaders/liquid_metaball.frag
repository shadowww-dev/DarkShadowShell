
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 uSize;
    vec2 uOrigin;
    vec2 uExtent;
    vec4 uMainBox;
    float uMainRadius;
    vec4 uOrb1;
    vec4 uOrb2;
    vec4 uOrb3;
    vec4 uOrb4;
    vec4 uTintColor;
    vec4 uAccentColor;
    float uOpenProgress;
    float uHasBg;
    float uLowPower;
};

layout(binding = 1) uniform sampler2D uBgTex;

float sdRoundBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float sdCircle(vec2 p, float r) {
    return length(p) - r;
}

float smin(float a, float b, float k) {
    if (k <= 0.001) return min(a, b);
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

float mapScene(vec2 p) {
    float dMain = sdRoundBox(p - uMainBox.xy, uMainBox.zw, uMainRadius);
    float d = dMain;
    if (uOrb1.z > 0.5) d = smin(d, sdCircle(p - uOrb1.xy, uOrb1.z), uOrb1.w);
    if (uOrb2.z > 0.5) d = smin(d, sdCircle(p - uOrb2.xy, uOrb2.z), uOrb2.w);
    if (uOrb3.z > 0.5) d = smin(d, sdCircle(p - uOrb3.xy, uOrb3.z), uOrb3.w);
    if (uOrb4.z > 0.5) d = smin(d, sdCircle(p - uOrb4.xy, uOrb4.z), uOrb4.w);
    return d;
}

vec2 calcNormal(vec2 p) {
    const float e = 1.5;
    vec2 g = vec2(
        mapScene(p + vec2(e, 0.0)) - mapScene(p - vec2(e, 0.0)),
        mapScene(p + vec2(0.0, e)) - mapScene(p - vec2(0.0, e))
    );
    float len = length(g);
    return len > 0.0001 ? g / len : vec2(0.0, -1.0);
}


vec3 sampleLens(vec2 uv, vec2 displacement) {
    vec2 lens = uv + displacement;
    vec2 dispersion = displacement * 0.065;
    vec2 lower = vec2(0.001);
    vec2 upper = vec2(0.999);

    vec3 glass = texture(uBgTex, clamp(lens, lower, upper)).rgb;
    if (uLowPower <= 0.5) {
        glass.r = texture(uBgTex, clamp(lens + dispersion, lower, upper)).r;
        glass.b = texture(uBgTex, clamp(lens - dispersion, lower, upper)).b;
    }
    return glass;
}

void main() {
    if (uOpenProgress <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 size = max(uSize, vec2(1.0));
    vec2 p = uOrigin + qt_TexCoord0 * uExtent;
    float distance = mapScene(p);

    float mask = 1.0 - smoothstep(-0.75, 0.75, distance);
    if (mask <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 normal = calcNormal(p);

    // Точная математика фаски и преломления из твоего lens.glsl
    float bevel = 1.0 - smoothstep(0.0, 30.0, -distance);
    vec2 displacement = -normal * (22.0 * bevel * bevel) / size;

    float rim = 1.0 - smoothstep(0.5, 2.4, -distance);
    float light = max(dot(normal, vec2(-0.45, -0.89)), 0.0);

    vec3 tintCol = mix(vec3(0.66, 0.71, 0.94), uAccentColor.rgb, 0.25);
    vec3 rimCol = vec3(0.91, 0.94, 1.0);

    if (uHasBg > 0.5) {
        vec3 glass = sampleLens(p / size, displacement);
        float bgLuma = dot(glass, vec3(0.333));
        if (bgLuma >= 0.005) {
            glass = mix(glass, tintCol, 0.06 + 0.14 * bevel * light);
            glass = mix(glass, rimCol, rim * (0.28 + 0.48 * light));
            float finalAlpha = mask * qt_Opacity;
            fragColor = vec4(glass * finalAlpha, finalAlpha);
            return;
        }
    }

    // Если фон ещё не захвачен — используем альфу >= 0.36, чтобы сработал нативный blur_ignore_alpha = 0.34 в Umbriel!
    vec3 fallbackGlass = mix(tintCol * 0.25, tintCol, 0.15 + 0.25 * bevel * light);
    fallbackGlass = mix(fallbackGlass, rimCol, rim * (0.35 + 0.5 * light));
    float fallbackAlpha = clamp(0.36 + rim * 0.45 + bevel * light * 0.2, 0.0, 0.92) * mask * qt_Opacity;
    fragColor = vec4(fallbackGlass * fallbackAlpha, fallbackAlpha);
}
