#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The rift's two shaders (`gateSwirl`, `gatePortal`) lived here until 2026-12-26:
// ENTER now opens the city gate with painted layers (`GateScene`), no shader.

// MARK: - Brazier fire (GateArrivalBackdrop)

/// Living fire for the two braziers on the arrival dais. Art, 2026-12-22, on
/// the painted six-frame loop: "неестественный и плоский". Noise carried
/// upwards, faster at the tip, eats a teardrop into tongues that tear off; a
/// redder flame behind gives it depth. Same look as the hub's tower fires.
static float fireHash(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float fireNoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float a = fireHash(i);
    float b = fireHash(i + float2(1.0, 0.0));
    float c = fireHash(i + float2(0.0, 1.0));
    float d = fireHash(i + float2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

static float fireFbm(float2 p) {
    float v = 0.0;
    float amp = 0.5;
    for (int i = 0; i < 4; i++) {
        v += amp * fireNoise(p);
        p = float2(p.x * 1.6 + p.y * 1.2, p.y * 1.6 - p.x * 1.2) + 7.3;
        amp *= 0.5;
    }
    return v / 0.9375;
}

/// How deep inside the flame a point is: below 0 outside, about 1 in the core.
/// `q.x` runs −1…1 across, `q.y` 0 at the coals to 1 at the top.
static float fireBody(float2 q, float t, float seed) {
    float y = max(q.y, 0.0);
    // The whole flame leans and recovers, more at the tip.
    float x = q.x + (fireNoise(float2(t * 0.9, seed)) - 0.5) * 0.55 * y * y;
    // Hot gas speeds up as it rises, so the noise stretches into tongues.
    float2 flow = float2(x * 2.3 + seed, y * 1.75 - t * 1.55);
    float2 bend = float2(fireFbm(flow + float2(0.0, 3.1)), fireFbm(flow * 1.2 + float2(5.2, 1.3) - float2(0.0, t * 0.35)));
    x += (bend.x - 0.5) * (0.22 + 1.25 * y);
    float lick = fireFbm(float2(x * 3.4 + seed * 2.0, y * 1.9 - t * 2.3) + (bend - 0.5) * 1.4);
    // Teardrop: full above the bowl, gone at the top.
    float width = 0.60 * pow(max(1.0 - y, 0.0), 0.85) * (0.74 + 0.72 * smoothstep(0.0, 0.26, y) * (1.0 - y)) + 0.02;
    float inside = 1.0 - fabs(x) / width;
    // The noise eats the edge, and holes open up towards the tip.
    return inside - (1.0 - lick) * (0.35 + 1.55 * y) + 0.30 * (1.0 - y);
}

/// Drawn on an opaque rectangle; the coals sit on its bottom edge.
[[ stitchable ]] half4 brazierFire(float2 position, half4 color, float2 size, float time, float seed) {
    float2 q = float2(position.x / size.x * 2.0 - 1.0, 1.0 - position.y / size.y * 1.06);

    float front = fireBody(q, time, seed);
    // A second flame behind, slower, wider and redder: the depth.
    float back = fireBody(float2(q.x * 0.84, q.y * 0.90), time * 0.78 + 11.0, seed + 4.7);
    // Fine bright threads running up the body.
    float threads = fireFbm(float2(q.x * 7.0 + seed, q.y * 3.0 - time * 3.1));
    threads = pow(1.0 - fabs(threads * 2.0 - 1.0), 3.0);

    float foot = smoothstep(-0.03, 0.07, q.y - 0.16 * q.x * q.x);
    float bodyA = smoothstep(0.0, 0.26, front) * foot;
    float backA = smoothstep(0.0, 0.42, back) * foot;
    // Cooler folds drift through the body, so the core is never a flat blot.
    float folds = fireFbm(float2(q.x * 3.1 - seed, q.y * 2.2 - time * 1.9) + fireFbm(q * 3.0 - float2(0.0, time)));
    float heat = clamp(front * 0.66 + 0.24 * threads * bodyA + (folds - 0.55) * 0.95 - 0.30 * q.y + 0.10, 0.0, 1.0);
    // Wisps thin out before they reach the top.
    float thin = 1.0 - smoothstep(0.72, 1.0, q.y);
    bodyA *= thin;
    backA *= thin;

    float3 ember = float3(0.42, 0.05, 0.02);
    float3 red = float3(0.86, 0.19, 0.03);
    float3 orange = float3(1.00, 0.47, 0.07);
    float3 yellow = float3(1.00, 0.79, 0.27);
    float3 white = float3(1.00, 0.96, 0.78);
    float3 c = mix(ember, red, smoothstep(0.0, 0.16, heat));
    c = mix(c, orange, smoothstep(0.12, 0.36, heat));
    c = mix(c, yellow, smoothstep(0.34, 0.62, heat));
    c = mix(c, white, 0.9 * smoothstep(0.66, 1.0, heat));
    float3 behind = mix(ember, red, smoothstep(0.0, 0.7, back));

    // Premultiplied; light covers less than it adds, so the scene shows
    // through the thin edges and the core burns solid.
    float3 rgb = behind * backA * 0.75;
    float a = backA * 0.38;
    rgb = mix(rgb, c, bodyA);
    a = mix(a, mix(0.55, 1.0, smoothstep(0.1, 0.5, heat)), bodyA);

    return half4(half3(saturate(rgb)), half(saturate(a)));
}
