#version 440
// How a new wallpaper comes in (WallFx.qml, and the little previews in Settings > Wallpaper). Only the new picture is
// drawn; where it is not there yet the output is clear (or a soft shadow), so the old wallpaper shows from below.
// Build: qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o wallfx.frag.qsb wallfx.frag   (then copy the .qsb to rice-settings)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;            // 0 .. 1
    float style;
    float asp;          // width / height
    float seed;
    vec2 at;            // where it starts (0 .. 1 from the top left)
    vec2 sc;            // the picture cropped to fill the screen
    vec4 glow;
    float rnd;          // round corners (previews), as a part of the height
};
layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21) + seed); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.29 + noise(p * 4.3 + 9.2) * 0.16; }
float io3(float x) { x = clamp(x, 0.0, 1.0); return x < 0.5 ? 4.0 * x * x * x : 1.0 - pow(-2.0 * x + 2.0, 3.0) * 0.5; }
float outq(float x) { x = clamp(x, 0.0, 1.0); return 1.0 - pow(1.0 - x, 3.0); }
vec4 pic(vec2 uv) { return texture(source, 0.5 + (clamp(uv, 0.0, 1.0) - 0.5) * sc); }

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = vec2(uv.x * asp, uv.y), c = vec2(at.x * asp, at.y);
    float far = length(max(c, vec2(asp, 1.0) - c));         // the corner that is farthest from the start
    float m = 0.0, shade = 0.0, light = 0.0;                // how much is new; a shadow on the old one; a glow
    vec2 q = uv;
    int s = int(style + 0.5);
    float px = 0.0022;

    if (s == 0) {                                           // blades: slanted slats that turn over one after another
        vec2 d = normalize(vec2(1.0, 0.42));
        float a = dot(p, d) / dot(vec2(asp, 1.0), d) * 7.0;
        float id = floor(a), f = fract(a);
        float k = io3(t * 1.75 - id / 7.0 * 0.75);
        m = smoothstep(-0.012, 0.012, k * 1.03 - f);
        q = uv - d * (1.0 - k) * 0.10 / vec2(asp, 1.0);
        light = exp(-abs(f - k) * 34.0) * 0.55 * step(0.001, k) * (1.0 - k);
        shade = smoothstep(0.30, 0.0, f - k) * 0.35 * step(0.001, k) * (1.0 - k);
    } else if (s == 1) {                                    // curtain: two halves with folds are drawn aside
        float k = io3(t) * 1.16, x = abs(uv.x - 0.5) * 2.0;
        float hem = 0.028 * sin(uv.y * 7.0 + t * 7.0 + (uv.x > 0.5 ? 1.4 : 0.0)) * (1.0 - t) * smoothstep(0.0, 0.1, k);
        float e = k + hem;
        m = smoothstep(-0.008, 0.008, e - x);
        float w = clamp((x - e) / max(0.05, 1.0 - e), 0.0, 1.0);             // the cloth that is left gets tighter
        shade = (0.5 + 0.5 * cos(w * 40.0)) * 0.42 * smoothstep(0.0, 0.25, k) + exp(-(x - e) * 22.0) * 0.4 * smoothstep(0.0, 0.05, k);
        q = 0.5 + (uv - 0.5) * (1.0 - 0.07 * (1.0 - outq(t)));
        light = exp(-abs(x - e) * 90.0) * 0.25 * (1.0 - t);
    } else if (s == 2) {                                    // clock: a hand goes round and paints
        vec2 d = p - c;
        float a = fract(atan(d.x, -d.y) / 6.2831853 + 1.0), k = io3(t) * 1.02;
        float r = length(d), soft = 0.0012 / max(r, 0.02);
        m = smoothstep(-soft, soft, k - a);
        float behind = fract(k - a + 1.0) * 6.2831853 * r;                    // how far the hand is from here
        float ahead = fract(a - k + 1.0) * 6.2831853 * r;
        float live = smoothstep(0.0, 0.03, t) * smoothstep(1.0, 0.94, t);
        light = (exp(-min(behind, ahead) * 160.0) * 0.9 + exp(-behind * 9.0) * 0.22 * m) * live;
        light += smoothstep(0.016, 0.010, r) * live;
        shade = exp(-ahead * 14.0) * 0.45 * live;
        q = uv - (d / vec2(asp, 1.0)) * 0.05 * (1.0 - outq(t));
    } else if (s == 3) {                                    // drops: they fall on it, spread and run into each other
        float f = 0.0; vec2 g = vec2(0.0);
        for (int i = 0; i < 15; i++) {
            float fi = float(i);
            vec2 cell = vec2(mod(fi, 5.0), floor(fi / 5.0));
            vec2 o = (cell + 0.2 + 0.6 * vec2(hash(vec2(fi, 1.3)), hash(vec2(fi, 7.7)))) / vec2(5.0, 3.0) * vec2(asp, 1.0);
            float k = clamp((t - hash(vec2(fi, 4.1)) * 0.42) / 0.58, 0.0, 1.0);
            float r = (k * k * 0.26 + k * 0.05) * step(0.0001, k);
            vec2 d = p - o; float l2 = dot(d, d) + 1e-5, v = r * r / l2;
            f += v; g += d / sqrt(l2) * v;
        }
        m = smoothstep(0.94, 1.06, f);
        float rim = clamp(1.0 - (f - 1.0) * 1.3, 0.0, 1.0) * m;
        vec2 n = g / max(f, 0.001);
        q = uv - n * rim * rim * 0.075 / vec2(asp, 1.0);
        light = pow(rim, 5.0) * clamp(0.25 + dot(n, vec2(-0.6, -0.8)) * 0.8, 0.0, 1.0) * 0.8;
        shade = smoothstep(0.55, 1.0, f) * (1.0 - m) * 0.35;
        float all = smoothstep(0.88, 1.0, t); m = max(m, all); light *= 1.0 - all; q = mix(q, uv, all); shade *= 1.0 - all;
    } else if (s == 4) {                                    // water: it rises, and settles
        float k = io3(t), calm = 1.0 - smoothstep(0.55, 1.0, t);
        float w = (sin(p.x * 5.0 + t * 13.0) * 0.55 + sin(p.x * 9.3 - t * 17.0 + 1.0) * 0.3 + sin(p.x * 17.0 + t * 23.0) * 0.15) * 0.030;
        float l = 1.06 - k * 1.14 + w * (0.35 + calm);
        float deep = uv.y - l;
        m = smoothstep(-px, px, deep);
        float bend = exp(-max(deep, 0.0) * 5.0) * calm + 0.25 * calm;
        q = uv + vec2(sin(uv.y * 38.0 + t * 30.0) * 0.011, sin(uv.x * 22.0 + t * 26.0) * 0.013) * bend;
        light = exp(-max(deep, 0.0) * 95.0) * 0.6 * m * (0.3 + calm) + pow(noise(p * vec2(9.0, 24.0) + vec2(t * 5.0, -t * 9.0)), 6.0) * exp(-max(deep, 0.0) * 6.0) * 0.5 * m * calm;
        shade = exp(-max(-deep, 0.0) * 30.0) * 0.22;
    } else if (s == 5) {                                    // atom: three orbits open out of the pointer, then the core
        float k = io3(t), f = 9.0, ring = 9.0; vec2 d = p - c;
        float a = 0.02 + k * far * 1.5, spin = t * 0.9;
        float e = 0.0;
        for (int i = 0; i < 3; i++) {
            float an = float(i) * 1.0471976 + spin;
            vec2 r = mat2(cos(an), -sin(an), sin(an), cos(an)) * d;
            float v = (length(r / vec2(1.0, 0.36)) - a) * 0.36;
            f = min(f, v); ring = min(ring, abs(v));
            float w = t * 9.0 + float(i) * 2.1;                              // its electron
            e += exp(-length(r - vec2(cos(w), 0.36 * sin(w)) * a) * 42.0);
        }
        float core = length(d) - (0.012 + pow(k, 2.6) * far * 1.25);
        f = min(f, core); ring = min(ring, abs(core));
        m = smoothstep(px, -px, f);
        float live = smoothstep(0.0, 0.04, t) * smoothstep(1.0, 0.8, t);
        light = (exp(-ring * 60.0) * 0.55 + e) * live;
        shade = exp(-max(f, 0.0) * 16.0) * 0.4 * live;
        q = uv - (d / vec2(asp, 1.0)) * 0.10 * (1.0 - outq(t));
    } else if (s == 6) {                                    // ink: it soaks in from the pointer
        float n = fbm(p * 3.2) * 0.36 + fbm(p * 12.0) * 0.09 + length(p - c) / far * 0.85;
        float k = 0.10 + mix(t, io3(t), 0.55) * 1.30 - n;
        m = smoothstep(0.0, 0.05, k);
        float wet = smoothstep(0.16, 0.0, abs(k - 0.03)) * (1.0 - t);
        shade = smoothstep(-0.10, 0.02, k) * 0.55 * (1.0 - m);
        q = uv + (vec2(noise(p * 6.0), noise(p * 6.0 + 5.0)) - 0.5) * 0.035 * wet;
        light = smoothstep(0.03, 0.0, abs(k - 0.045)) * 0.16 * (1.0 - t);
    } else if (s == 10) {                                   // from here on: what awww draws itself (only for the previews)
        m = smoothstep(px, -px, length(p - c) - io3(t) * far);
    } else if (s == 11) {
        float a = dot(p, normalize(vec2(1.0, 0.45))) / dot(vec2(asp, 1.0), normalize(vec2(1.0, 0.45)));
        m = smoothstep(-px, px, outq(t) * 1.2 - 0.1 + 0.05 * sin((p.y - p.x * 0.4) * 14.0) - a);
    } else if (s == 12) {
        float a = dot(p, normalize(vec2(1.0, 0.45))) / dot(vec2(asp, 1.0), normalize(vec2(1.0, 0.45)));
        m = smoothstep(-px, px, outq(t) * 1.02 - a);
    } else if (s == 13) {
        m = smoothstep(-px, px, length(p - c) - (1.0 - io3(t)) * far);
    } else if (s == 15) {
        m = smoothstep(-px, px, outq(t) * 1.01 - uv.x); 
    } else if (s == 16) {
        m = step(hash(floor(p * 34.0)), t * 1.01);
    } else {
        m = t * t * (3.0 - 2.0 * t);
    }

    if (t <= 0.0) { m = 0.0; shade = 0.0; light = 0.0; }
    if (t >= 1.0) { m = 1.0; shade = 0.0; light = 0.0; q = uv; }
    m = clamp(m, 0.0, 1.0); shade = clamp(shade, 0.0, 1.0) * (1.0 - m); light = clamp(light, 0.0, 1.0);
    vec3 col = pic(q).rgb * m;
    vec4 o = vec4(col, m + shade);
    vec3 gl = mix(vec3(1.0), glow.rgb, 0.45);
    o.rgb = o.rgb + gl * light * (1.0 - o.rgb * 0.5); o.a = clamp(max(o.a, light), 0.0, 1.0); o.rgb = min(o.rgb, vec3(o.a));
    if (rnd > 0.0) {
        vec2 h = vec2(asp, 1.0) * 0.5, b = abs(p - h) - (h - vec2(rnd));
        o *= 1.0 - smoothstep(-0.008, 0.008, length(max(b, 0.0)) + min(max(b.x, b.y), 0.0) - rnd);
    }
    fragColor = o * qt_Opacity;
}
