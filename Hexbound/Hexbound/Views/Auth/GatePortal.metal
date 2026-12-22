#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// ENTER on the Gate Deck (`CharacterSelectionView`): the rift that opens in
/// the arch and swallows the hero.
///
/// `gateSwirl` twists the gate painting around the rift and pulls it inward.
/// `gatePortal` draws the rift itself: a dark eye, class-coloured arms that
/// spiral into it, a hot rim and a glow. `radius` grows past the screen for
/// the dive, so the inside of the rift becomes the whole screen.

static float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float vnoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21(i), b = hash21(i + float2(1, 0));
    float c = hash21(i + float2(0, 1)), d = hash21(i + float2(1, 1));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

[[ stitchable ]] float2 gateSwirl(float2 position, float2 center, float radius, float strength, float2 shake) {
    float2 d = position - center;
    float dist = length(d);
    float reach = max(radius * 2.4, 60.0);
    float fall = exp(-dist / reach);
    float angle = strength * fall * 2.6;
    float s = sin(angle), c = cos(angle);
    float2 r = float2(d.x * c - d.y * s, d.x * s + d.y * c);
    // Sampling further out squeezes the picture toward the rift.
    float pull = 1.0 + strength * 0.55 * fall;
    return center + r * pull + shake;
}

[[ stitchable ]] half4 gatePortal(float2 position, half4 color, float2 center, float radius, float time, half4 tint) {
    float R = max(radius, 0.5);
    float2 d = position - center;
    float dist = length(d) / R;
    float ang = atan2(d.y, d.x);
    float3 t = float3(tint.rgb);

    // Spiral arms, tighter toward the eye.
    float swirl = ang + 2.4 / (dist + 0.18) - time * 2.2;
    float arms = 0.5 + 0.5 * sin(swirl * 5.0);
    float n = vnoise(float2(swirl * 1.6, dist * 5.0 - time * 3.0));
    float streaks = smoothstep(0.35, 1.0, arms * (0.55 + 0.75 * n));

    // Inside: void at the centre, colour toward the rim.
    float depth = smoothstep(0.0, 1.0, dist);
    float3 voidCol = float3(0.015, 0.01, 0.03) + t * 0.05;
    float3 inside = mix(voidCol, t * 1.35, streaks * depth * 0.95);
    inside += float3(1.0, 0.95, 0.85) * pow(streaks * depth, 3.0) * 0.55;
    // A faint star in the eye.
    inside += t * exp(-dist * 9.0) * 0.6;

    // Rim and glow.
    float rimWobble = 0.035 * sin(ang * 7.0 + time * 4.0) + 0.03 * (vnoise(float2(ang * 3.0, time * 2.0)) - 0.5);
    float edge = dist - 1.0 - rimWobble;
    float rim = exp(-abs(edge) * 26.0);
    float3 rimCol = mix(t, float3(1.0, 0.97, 0.9), 0.55);

    float insideMask = 1.0 - smoothstep(-0.02, 0.02, edge);
    float glow = edge > 0.0 ? exp(-edge * 3.2) * 0.85 : 0.0;

    float3 rgb = inside * insideMask + rimCol * rim * 1.4 + t * glow * (1.0 - insideMask);
    float a = clamp(insideMask + rim + glow, 0.0, 1.0);
    rgb = min(rgb, float3(a));
    return half4(half3(rgb), half(a));
}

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
