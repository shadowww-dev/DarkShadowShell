#version 440
// Build: qsb --glsl "100 es,120,150" --qsbversion 64 -o glass.frag.qsb glass.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform Glass {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 body;
    vec3 firstDrop;
    vec3 secondDrop;
    vec3 thirdDrop;
    float bodyRadius;
    float blendWidth;
    vec4 tint;
    vec4 accent;
    float antialias;
};

float roundedBox(vec2 point) {
    vec2 delta = abs(point - body.xy) - body.zw + bodyRadius;
    return length(max(delta, 0.0)) + min(max(delta.x, delta.y), 0.0) - bodyRadius;
}

float circleDistance(vec2 point, vec3 circle) {
    return length(point - circle.xy) - circle.z;
}

float smoothUnion(float left, float right) {
    float blend = max(blendWidth - abs(left - right), 0.0) / blendWidth;
    return min(left, right) - blendWidth * blend * blend / 4.0;
}

void main() {
    vec2 point = qt_TexCoord0 * vec2(720.0, 360.0);
    float shape = smoothUnion(roundedBox(point), circleDistance(point, firstDrop));
    shape = smoothUnion(shape, circleDistance(point, secondDrop));
    shape = smoothUnion(shape, circleDistance(point, thirdDrop));

    float coverage = 1.0 - smoothstep(-antialias, antialias, shape);
    float rim = smoothstep(-2.2, 0.0, shape);
    float bevel = exp(min(shape, 0.0) / 10.0);
    float upperLight = 1.0 - smoothstep(25.0, 282.0, point.y);
    float highlight = clamp(rim * mix(0.13, 0.63, upperLight) + bevel * (0.03 + 0.14 * upperLight), 0.0, 0.85);
    vec3 base = mix(tint.rgb, accent.rgb, 0.035 + 0.055 * upperLight);
    vec3 color = mix(base, mix(accent.rgb, vec3(1.0), 0.24), highlight);
    float alpha = coverage * mix(0.76, 0.98, rim) * qt_Opacity;
    fragColor = vec4(color * alpha, alpha);
}
