#version 440
// Biological 5-phase mitosis & cellular membrane SDF surface for multi-agent
// Dynamic Island pills (components/MitosisSurface.qml).
//
// Evaluates up to three stadium capsules (p0, p1, p2) combined via cubic
// polynomial smooth-minimum (smin), producing:
//   1. Intact single cell (zero outward bulge via k_flush overlap coupling)
//   2. Internal cleavage furrow (dark central fissure + twin luminous walls)
//   3. Figure-8 / peanut concave waist constriction
//   4. Hourglass necking under surface tension
//   5. Clean abscission snap (g_snap = k / 3) into crisp independent pills
//
// Coordinates are logical pixels (y-down, matching Qt Quick items).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;       // item size, logical px
    vec4 p0;         // cell 0: cx, cy, hw, hh
    vec4 p1;         // cell 1: cx, cy, hw, hh
    vec4 p2;         // cell 2: cx, cy, hw, hh
    vec4 blendK;     // k01, k12, p1Active (0/1), p2Active (0/1)
    vec4 seam01;     // x_cut, intensity (0..1), hh, 0
    vec4 seam12;     // x_cut, intensity (0..1), hh, 0
    vec4 params;     // membraneOn (0..1), lightMode (0..1), timeSec, hoveredIdx (-1..2)
    vec4 tint;       // base theme surface colour (straight alpha)
    vec4 accent;     // hovered agent accent tint (straight alpha)
};

float sdPill(vec2 p, vec4 pill) {
    vec2 q = p - pill.xy;
    float seg = max(0.0, pill.z - pill.w);
    q.x = max(abs(q.x) - seg, 0.0);
    return length(q) - pill.w;
}

float smin(float a, float b, float k) {
    if (k <= 0.001) return min(a, b);
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * h * k * (1.0 / 6.0);
}

float mapScene(vec2 p) {
    float d0 = sdPill(p, p0);
    if (blendK.w > 0.5) {
        float d1 = sdPill(p, p1);
        float d2 = sdPill(p, p2);
        return min(d0, smin(d1, d2, blendK.y));
    }
    if (blendK.z > 0.5) {
        float d1 = sdPill(p, p1);
        return smin(d0, d1, blendK.x);
    }
    return d0;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float d = mapScene(p);

    float membraneOn = params.x;
    float lightMode  = params.y;
    float tSec       = params.z;
    float hoveredIdx = params.w;

    float aa = 0.75;
    float bodyMask = smoothstep(aa, -aa, d);

    // Soft elevation shadow 4px below the liquid contour.
    float dSh = mapScene(p - vec2(0.0, 4.0));
    float shAlpha = smoothstep(10.0, -3.0, dSh) * mix(0.32, 0.14, lightMode);

    // Delicate outer refractive membrane aura just outside the contour.
    float auraAlpha = (d > 0.0) ? exp(-d * 0.36) * 0.18 * membraneOn * (1.0 - lightMode * 0.55) : 0.0;

    if (bodyMask <= 0.001 && shAlpha <= 0.001 && auraAlpha <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    // Analytical outward normal (y-down: top edge has n.y < 0).
    vec2 e = vec2(0.65, 0.0);
    vec2 grad = vec2(
        mapScene(p + e.xy) - mapScene(p - e.xy),
        mapScene(p + e.yx) - mapScene(p - e.yx)
    );
    vec2 n = grad / max(length(grad), 0.0001);
    float topLight = clamp(-n.y * 0.5 + 0.5, 0.0, 1.0);

    // Base surface: obsidian glass in dark mode, clean frosted tint in light mode.
    float vt = smoothstep(p0.y + p0.w, p0.y - p0.w, p.y);
    vec3 darkBase = mix(vec3(0.032, 0.036, 0.052), vec3(0.062, 0.070, 0.098), vt);
    vec3 baseCol  = mix(darkBase, tint.rgb, lightMode * 0.88);

    // Layer 1: Translucent lipid-bilayer subsurface glow near the membrane edge.
    float innerGlow = exp(min(d, 0.0) * 0.155);
    vec3 bioDark  = mix(vec3(0.035, 0.085, 0.135), vec3(0.15, 0.46, 0.68), innerGlow * 0.62);
    vec3 bioLight = mix(tint.rgb, vec3(0.55, 0.84, 0.96), innerGlow * 0.34);
    vec3 bioTint  = mix(bioDark, bioLight, lightMode);
    vec3 fill     = mix(baseCol, bioTint, membraneOn * mix(0.78, 0.55, lightMode));

    // Layer 2: Continuous double-layer specular membrane rim (bends across peanut & hourglass waist).
    float outerRim = smoothstep(2.4, 0.30, abs(d + 0.65)) * bodyMask;
    float innerMem = smoothstep(2.1, 0.35, abs(d + 3.2)) * bodyMask * 0.36 * membraneOn;
    float rimSpec  = mix(0.16, 0.36, topLight);
    float memSpec  = mix(0.42, 0.78, topLight);
    vec3 rimCol    = mix(
        mix(vec3(0.88, 0.93, 1.0), vec3(0.16, 0.20, 0.28), lightMode * 0.65),
        mix(vec3(0.50, 0.88, 1.0), vec3(0.12, 0.62, 0.86), lightMode * 0.70),
        membraneOn
    );

    // Subtle per-cell hover highlight on the hovered segment's rim.
    float hoverFactor = 0.0;
    if (hoveredIdx >= -0.5) {
        float dh = hoveredIdx < 0.5 ? sdPill(p, p0)
                 : (hoveredIdx < 1.5 ? sdPill(p, p1) : sdPill(p, p2));
        hoverFactor = smoothstep(4.0, -2.0, dh);
        rimCol = mix(rimCol, accent.rgb, hoverFactor * 0.45);
    }

    fill += rimCol * outerRim * (mix(rimSpec, memSpec, membraneOn) + hoverFactor * 0.16);
    fill += mix(vec3(0.35, 0.78, 0.96), vec3(0.15, 0.58, 0.82), lightMode) * innerMem;

    // Glossy upper bevel sheen along the top edge.
    float topBevel = smoothstep(-5.0, -0.5, d) * smoothstep(0.15, 0.95, -n.y) * bodyMask;
    fill += vec3(0.72, 0.90, 1.0) * topBevel * mix(0.10, 0.22, membraneOn) * (1.0 - lightMode * 0.5);

    // Layer 3: Internal biological cleavage furrow (dark central fissure + twin luminous walls).
    float inside = smoothstep(-0.8, -3.8, d);
    if (seam01.y > 0.005) {
        float dx = abs(p.x - seam01.x);
        float fissure = exp(-pow(dx / 1.35, 2.0));
        float twinRim = exp(-pow((dx - 2.5) / 2.0, 2.0));
        float pulse   = 0.90 + 0.10 * sin(tSec * 3.5);
        vec3 seamCol  = mix(vec3(0.45, 0.82, 1.0), vec3(0.52, 0.95, 0.98), membraneOn);
        fill = mix(fill, vec3(0.008, 0.014, 0.024), fissure * seam01.y * inside * mix(0.58, 0.84, membraneOn));
        fill += seamCol * twinRim * seam01.y * inside * pulse * mix(0.28, 0.64, membraneOn);
    }
    if (seam12.y > 0.005) {
        float dx = abs(p.x - seam12.x);
        float fissure = exp(-pow(dx / 1.35, 2.0));
        float twinRim = exp(-pow((dx - 2.5) / 2.0, 2.0));
        float pulse   = 0.90 + 0.10 * sin(tSec * 3.5 + 1.2);
        vec3 seamCol  = mix(vec3(0.98, 0.78, 0.35), vec3(1.0, 0.82, 0.40), membraneOn);
        fill = mix(fill, vec3(0.008, 0.014, 0.024), fissure * seam12.y * inside * mix(0.58, 0.84, membraneOn));
        fill += seamCol * twinRim * seam12.y * inside * pulse * mix(0.28, 0.64, membraneOn);
    }

    // Layer 4: Premultiplied composite of body + outer membrane aura + elevation shadow.
    float bodyAlpha = bodyMask * clamp(tint.a + membraneOn * 0.28 + outerRim * 0.25, 0.72, 1.0);
    vec3  auraCol   = mix(vec3(0.35, 0.80, 1.0), vec3(0.18, 0.65, 0.88), lightMode);

    float bgAlpha  = shAlpha + auraAlpha * (1.0 - shAlpha);
    vec3  bgCol    = auraCol * auraAlpha;
    float outAlpha = bodyAlpha + bgAlpha * (1.0 - bodyAlpha);
    vec3  outCol   = fill * bodyAlpha + bgCol * (1.0 - bodyAlpha);

    fragColor = vec4(outCol, outAlpha) * qt_Opacity;
}
