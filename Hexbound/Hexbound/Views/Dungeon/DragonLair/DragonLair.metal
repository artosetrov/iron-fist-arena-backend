#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// The dragon's lair (`DragonLairStage`): one painting that wakes up. The art
/// holds the same scene twice, asleep on the left half and awake on the right.
/// Zone by zone the shader goes from one to the other, and what the dragon's
/// magic lights is simply the difference between the two.

static float lairBlob(float2 u, float2 c, float2 r) {
    float2 d = (u - c) / r;
    return exp(-dot(d, d) * 1.6);
}

static float lairHash(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float lairNoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    f = f * f * (float2(3.0) - 2.0 * f);
    return mix(mix(lairHash(i), lairHash(i + float2(1.0, 0.0)), f.x),
               mix(lairHash(i + float2(0.0, 1.0)), lairHash(i + float2(1.0, 1.0)), f.x), f.y);
}

static float lairFbm(float2 p) {
    float v = 0.0;
    float amp = 0.5;
    for (int i = 0; i < 3; i++) {
        v += amp * lairNoise(p);
        p = p * 2.03 + 7.1;
        amp *= 0.5;
    }
    return v / 0.9;
}

/// `smoothstep` with the edges the wrong way round is undefined in Metal.
static float lairFall(float from, float to, float x) {
    return 1.0 - smoothstep(to, from, x);
}

static float lairCage(float2 u, float x, float w, float y) {
    return lairFall(w, w * 0.35, fabs(u.x - x)) * lairFall(y, y - 0.03, u.y);
}

static float lairEye(float2 q, float2 c, float2 r) {
    return lairFall(1.0, 0.5, length((q - c) / r));
}

/// `frame`: scale and vertical shift of the 402 × 874 drawing on this phone,
/// then the phone's width. `eyes`: the big pair, the small pair above them.
/// `wake`: how far the runes have lit, the jaws, the light of the room, the
/// lightning. `blow`: the roar, a hit he takes.
[[ stitchable ]] half4 dragonLair(float2 position, half4 color, float3 frame, float t,
                                  float2 eyes, float4 wake, float2 blow, float2 gaze, float2 shake,
                                  texture2d<half> art) {
    constexpr sampler smp(coord::normalized, address::clamp_to_edge, filter::linear);
    const float asp = 1.78;
    float front = wake.x, jaw = wake.y, lum = wake.z, flash = wake.w;
    float roar = blow.x, hit = blow.y;

    // The drawing's own points, then the painting's 0…1.
    float2 px = float2((position.x - frame.z * 0.5) / frame.x + 201.0, (position.y - frame.y) / frame.x);
    float2 u = float2((px.x + 57.0) / 516.0, (px.y + 58.0) / 918.0) - shake;
    if (u.y >= 1.0) { return half4(0.0h, 0.0h, 0.0h, 1.0h); }

    // Breathing, the head, the jaw, the wings, the cages: soft pulls on the painting.
    float b = sin(t * 1.25);
    float hb = sin(t * 1.25 - 0.8);
    float body = lairBlob(u, float2(0.56, 0.38), float2(0.34, 0.22));
    float head = lairBlob(u, float2(0.50, 0.49), float2(0.26, 0.17));
    float chin = lairBlob(u, float2(0.495, 0.60), float2(0.12, 0.06));
    float wingL = lairBlob(u, float2(0.08, 0.30), float2(0.20));
    float wingR = lairBlob(u, float2(0.95, 0.28), float2(0.20));
    float2 o = (u - float2(0.56, 0.46)) * float2(0.022, 0.03) * b * body;
    o += (u - float2(0.50, 0.47)) * head * (roar * 0.17 + 0.008 * hb);
    o += head * float2(gaze.x * 0.014, gaze.y * 0.008 + 0.0045 * hb + roar * 0.006);
    o += head * hit * float2(0.006 * sin(t * 60.0), -0.016);
    o.y += chin * (roar * 0.022 + 0.003 * hb);
    o.y -= (wingL + wingR) * (0.007 * b + roar * 0.016);
    o.x += (wingR - wingL) * (0.006 * b + roar * 0.012);
    o.x += lairCage(u, 0.306, 0.075, 0.33) * u.y * 0.026 * sin(t * 0.9);
    o.x += lairCage(u, 0.763, 0.05, 0.31) * u.y * 0.018 * sin(t * 0.8 + 2.0);
    o.x += gaze.x * (0.016 * smoothstep(0.62, 1.0, u.y) - 0.01 * lairFall(0.45, 0.1, u.y) * (1.0 - body));
    float2 q = clamp(u - o, 0.002, 0.998);

    float3 s = float3(art.sample(smp, float2(q.x * 0.5, q.y)).rgb);
    float3 a = float3(art.sample(smp, float2(q.x * 0.5 + 0.5, q.y)).rgb);
    float3 d = a - s;

    const float2 e1 = float2(0.437, 0.4695), e2 = float2(0.557, 0.4695);
    const float2 e3 = float2(0.443, 0.4355), e4 = float2(0.551, 0.4355);
    const float2 mouth = float2(0.502, 0.562);
    float2 round1 = float2(1.0, asp);
    float ds = length((q - float2(0.5, 0.471)) * round1);
    float big = min(1.0, lairEye(q, e1, float2(0.052, 0.02)) + lairEye(q, e2, float2(0.052, 0.02)));
    float small = min(1.0, lairEye(q, e3, float2(0.034, 0.014)) + lairEye(q, e4, float2(0.034, 0.014)));
    float maw = lairFall(1.0, 0.72, length((q - float2(0.495, 0.585)) / float2(0.15, 0.075)));
    float run = lairFall(front, front - 0.16, ds);

    // Which of the two paintings shows here.
    float k = mix(run, jaw, smoothstep(0.55, 0.62, q.y));
    k = mix(k, jaw, maw);
    k = mix(k, eyes.x, big);
    k = mix(k, eyes.y, small);
    float3 c = mix(s, a, k);

    // His light: whatever is violet only while he is awake.
    float violet = max(0.0, min(d.r, d.b) - d.g * 0.7);
    float wave = pow(0.5 + 0.5 * sin(ds * 13.0 - t * 2.3), 3.0);
    float stare = max(big * eyes.x, small * eyes.y);
    c *= lum * (1.0 + flash * float3(1.5, 1.6, 2.1) * (0.35 + lairFall(0.7, 0.05, u.y)));
    float gate = max(run * step(q.y, 0.62), max(stare, maw * jaw));
    c += violet * k * gate * float3(0.75, 0.32, 1.0) * (wave * 0.9 + roar * 1.1);
    c += a * k * max(stare, run * smoothstep(0.12, 0.5, violet)) * (1.0 - lum) * 0.95;
    float rim = (ds - front + 0.05) / 0.05;
    c += violet * exp(-rim * rim) * lairFall(1.35, 0.9, front) * step(0.01, front) * float3(1.2, 0.8, 1.6);

    float flicker = 0.85 + 0.15 * sin(t * 7.0) + 0.1 * sin(t * 11.3);
    float glowBig = exp(-length((q - e1) * round1) * 26.0) + exp(-length((q - e2) * round1) * 26.0);
    float glowSmall = exp(-length((q - e3) * round1) * 44.0) + exp(-length((q - e4) * round1) * 44.0);
    c += float3(0.55, 0.16, 0.95) * glowBig * eyes.x * (0.55 + roar * 0.8) * flicker;
    c += float3(0.5, 0.16, 0.9) * glowSmall * eyes.y * 0.45 * flicker;
    c += float3(0.55, 0.8, 1.0) * hit * exp(-length((q - 0.5) * round1) * 7.0) * 0.55;
    c += float3(0.42, 0.1, 0.75) * exp(-length((q - mouth) * round1) * 9.0) * jaw * (0.3 + roar * 0.9) * flicker;

    // Hex mist over the mound.
    if (u.y > 0.45) {
        float f = lairFbm(float2(px.x * 0.011 + t * 0.06, px.y * 0.014 - t * 0.05) + lairNoise(px * 0.016 - t * 0.04));
        c += float3(0.27, 0.13, 0.4) * smoothstep(0.45, 0.95, f) * smoothstep(0.45, 0.9, u.y)
            * (0.25 + 0.35 * jaw) * (0.4 + 0.6 * lum);
    }
    // The breath.
    if (roar > 0.01) {
        float2 r = (u - mouth) * round1;
        float ang = atan2(r.x, r.y);
        float far = length(r);
        float cone = lairFall(0.85, 0.1, fabs(ang)) * smoothstep(0.02, 0.08, far) * lairFall(0.75, 0.1, far);
        c += float3(0.6, 0.22, 1.0) * cone * roar * 0.85
            * smoothstep(0.35, 0.8, lairFbm(float2(ang * 4.0, far * 9.0 - t * 7.0)));
    }

    float2 v = float2(px.x / 402.0, px.y / 874.0);
    float edge = length((v - float2(0.5, 0.47)) * float2(0.95, 0.85));
    c *= (lairFall(0.95, 0.3, edge) * 0.8 + 0.2) * (1.0 + 0.45 * lum * lairFall(0.42, 0.05, u.y));
    c *= lairFall(1.0, 0.965, u.y);
    return half4(half3(saturate(c)), 1.0h);
}
