#version 440
// Touch light for a Liquid Glass surface (components/GlassSheen.qml): a soft
// light centred on the pointer, clipped to the rounded rectangle, a little
// stronger along the edge where glass bends light the most. Hovering it is
// a small glint that follows the pointer; pressing, it blooms out from the
// touch point across the whole surface.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;      // item size, logical px
    float radius;   // corner radius, px
    vec2 center;    // light centre, px
    float spread;   // light radius, px
    vec4 color;     // straight alpha; alpha is the peak strength
    float rim;      // extra light along the edge (0..1)
};

float box(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 h = size * 0.5;
    float r = min(radius, min(h.x, h.y));
    float d = box(p - h, h, r);                 // < 0 inside
    float aa = max(fwidth(d), 0.0001);
    float inside = 1.0 - smoothstep(-aa, aa, d);
    if (inside <= 0.0) { fragColor = vec4(0.0); return; }

    float t = length(p - center) / max(spread, 1.0);
    float light = exp(-t * t * 2.2);
    // The edge catches more of it.
    float edge = 1.0 - smoothstep(0.0, 3.0, -d);
    light += edge * rim * exp(-t * t * 1.2);

    float a = clamp(color.a * light, 0.0, 1.0) * inside;
    fragColor = vec4(color.rgb * a, a) * qt_Opacity;
}
