#version 440
// A flag waving in a light breeze (components/WavingFlag.qml). The cloth is
// fixed at its left edge (the pole side) and a travelling sine wave runs
// along it; the folds are shaded lighter and darker with the wave's slope.
// The item is taller than the flag by `pad` (a fraction of the height) on
// each side, so the wave has room to move.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;        // phase, radians
    float amp;      // wave height, fraction of the item's height
    float pad;      // margin above and below the flag, fraction of the height
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 uv = qt_TexCoord0;
    float hold = smoothstep(0.0, 0.35, uv.x);          // still at the pole
    float k = 6.2831853 * 1.1;
    float w = sin(uv.x * k - t) * amp * hold;
    float y = (uv.y - pad - w) / (1.0 - 2.0 * pad);
    // Soft one-pixel edges top and bottom (the cut would be jagged).
    float py = max(fwidth(y), 0.0001);
    float edge = smoothstep(0.0, py, y) * smoothstep(0.0, py, 1.0 - y);
    if (edge <= 0.0) { fragColor = vec4(0.0); return; }
    vec4 c = texture(source, vec2(uv.x, clamp(y, 0.0, 1.0)));
    float slope = cos(uv.x * k - t) * hold;
    c.rgb *= 1.0 + 0.16 * slope;
    fragColor = c * edge * qt_Opacity;
}
