#version 440
// V9.1.2: a picture with round corners, cropped to its place: one small calculation instead of a mask and an effect with two
// more pictures in the memory for each (RoundImage.qml)
// Build: qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o round.frag.qsb round.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float r;            // the corner, in pixels
    vec2 size;
    vec2 sc;            // the part of the picture that is seen
};
layout(binding = 1) uniform sampler2D source;
void main() {
    vec2 h = size * 0.5, q = abs(qt_TexCoord0 * size - h) - (h - vec2(r));
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    fragColor = texture(source, 0.5 + (qt_TexCoord0 - 0.5) * sc) * (1.0 - smoothstep(-0.6, 0.6, d)) * qt_Opacity;
}
