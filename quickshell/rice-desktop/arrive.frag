#version 440
// V9.1.2: how you come back to the desktop after the lock screen (Arrive.qml): your wallpaper opens like a flower from the
// middle, a soft ring of your color runs along its edge, and the desktop is behind it.
// Build: qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o arrive.frag.qsb arrive.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;            // 0 .. 1
    float asp;          // width / height
    vec2 sc;            // the picture cropped to fill the screen
    vec4 glow;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 d = vec2((uv.x - 0.5) * asp, uv.y - 0.5);
    float r = length(d), a = atan(d.y, d.x), far = length(vec2(asp, 1.0)) * 0.5;
    float k = t * t * (3.0 - 2.0 * t); k = mix(k, 1.0 - pow(1.0 - t, 2.4), 0.55);
    // nine petals that turn a little while they open, and get calm
    float petal = 1.0 + 0.075 * cos(9.0 * a + t * 2.6) * (1.0 - 0.6 * t);
    float e = k * far * 1.22 * petal;
    float dist = r - e;
    float px = 0.0025;
    float m = smoothstep(-px, px, dist) * step(0.0001, 1.0 - t);
    // glass at the edge: the picture bends there, and it comes a little closer all over
    vec2 dir = r > 0.0001 ? d / r : vec2(0.0);
    float near = exp(-max(dist, 0.0) * 13.0) * smoothstep(0.0, 0.08, t);
    vec2 q = 0.5 + (uv - 0.5) * (1.0 - 0.05 * k) - dir * near * 0.045 / vec2(asp, 1.0);
    vec3 col = texture(source, 0.5 + (clamp(q, 0.0, 1.0) - 0.5) * sc).rgb;
    float live = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.72, 1.0, t));
    float rim = exp(-abs(dist) * 95.0) * 0.95 + exp(-abs(dist + 0.05) * 40.0) * 0.28 + exp(-max(-dist, 0.0) * 9.0) * step(dist, 0.0) * 0.16;
    vec3 gl = mix(vec3(1.0), glow.rgb, 0.7);
    float al = clamp(rim * live, 0.0, 1.0) * (1.0 - m);
    vec3 o = mix(col, gl, clamp(exp(-max(dist, 0.0) * 26.0) * 0.5 * live, 0.0, 1.0)) * m + gl * al;
    fragColor = vec4(o, clamp(m + al, 0.0, 1.0)) * qt_Opacity;
}
