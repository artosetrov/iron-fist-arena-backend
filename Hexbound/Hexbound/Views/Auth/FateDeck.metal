#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// The Deck of Fate (`FateDeckScene`): the dragon's breath, the cards that burn
/// and the mist over the city. One noise under all three.

static float fateHash(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float fateNoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    f = f * f * (float2(3.0, 3.0) - f * 2.0);
    float a = fateHash(i);
    float b = fateHash(i + float2(1.0, 0.0));
    float c = fateHash(i + float2(0.0, 1.0));
    float d = fateHash(i + float2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

static float fateFbm(float2 p) {
    float v = 0.0;
    float amp = 0.5;
    for (int i = 0; i < 4; i++) {
        v += amp * fateNoise(p);
        p = float2(p.x * 1.6 + p.y * 1.2, p.y * 1.6 - p.x * 1.2) + 7.3;
        amp *= 0.5;
    }
    return v / 0.9375;
}

/// Ember red to white hot.
static float3 fateFire(float heat) {
    float3 c = mix(float3(0.42, 0.05, 0.02), float3(0.86, 0.19, 0.03), smoothstep(0.0, 0.16, heat));
    c = mix(c, float3(1.00, 0.47, 0.07), smoothstep(0.12, 0.36, heat));
    c = mix(c, float3(1.00, 0.79, 0.27), smoothstep(0.34, 0.62, heat));
    return mix(c, float3(1.00, 0.96, 0.78), 0.9 * smoothstep(0.66, 1.0, heat));
}

/// The breath, drawn on an opaque rectangle the size of the screen. `mouth` and
/// `target` are points in it, `splash` the half axes of the fire around the
/// card, `power` 0…1 how far the jet has got.
[[ stitchable ]] half4 fateBreath(float2 position, half4 color, float2 mouth, float2 target, float2 splash, float power, float time) {
    if (power <= 0.0) { return half4(0.0h); }
    float2 axis = target - mouth;
    float len = max(length(axis), 1.0);
    float2 dir = axis * (1.0 / len);
    float2 d = position - mouth;
    float v = dot(d, dir) / len;                       // 0 at the mouth, 1 at the card
    float u = (d.x * dir.y - d.y * dir.x) / len;       // across the jet

    // The jet: narrow at the teeth, opening on the way, licking at its edges.
    float2 flow = float2(u * 5.0, v * 2.6 - time * 4.2);
    float2 bend = float2(fateFbm(flow + 3.1), fateFbm(flow * 1.3 + 9.7));
    float uu = u + (bend.x - 0.5) * 0.26 * smoothstep(0.0, 0.7, v);
    float width = 0.05 + 0.27 * pow(clamp(v, 0.0, 1.3), 0.8);
    float lick = fateFbm(float2(uu * 9.0, v * 3.2 - time * 5.6) + bend * 1.2);
    float jet = 1.0 - fabs(uu) / width - (1.0 - lick) * (0.25 + 0.65 * v);
    float head = power * 1.45;                          // how far the flame has got
    jet -= smoothstep(head - 0.35, head, v) * 1.6;
    jet -= smoothstep(1.0, 1.28, v) * 1.5;
    jet *= smoothstep(-0.03, 0.05, v);

    // Where it lands it breaks around the card and climbs.
    float2 r = position - target;
    float2 e = float2(r.x / splash.x, r.y / splash.y);
    float rad = length(e);
    // Fire climbs, so the noise climbs; it leans away from the jet on both sides.
    float2 crown = float2(e.x * 2.7 - e.x * fabs(e.x) * 0.7, e.y * 1.5 + time * 2.5);
    float2 curl = float2(fateFbm(crown * 1.3 + 4.2), fateFbm(crown * 1.6 + 8.8));
    float tongues = fateFbm(crown * 1.5 + (curl - 0.5) * 1.9);
    float climb = 1.0 + 0.5 * clamp(-e.y, 0.0, 1.0) * (1.0 - clamp(fabs(e.x) * 0.5, 0.0, 1.0));
    float burst = 1.25 * climb - rad - (1.0 - tongues) * (0.55 + 0.75 * rad);
    burst *= smoothstep(0.55, 1.0, power);

    float body = max(jet, burst);
    float a0 = smoothstep(0.0, 0.24, body);
    float folds = fateFbm(float2(u * 7.0, v * 4.0 - time * 3.4) + bend);
    float heat = clamp(max(jet * 1.15, burst * 0.75) + (folds - 0.55) * 0.9 + 0.12, 0.0, 1.0);
    float3 rgb = fateFire(heat) * a0;
    float a = a0 * mix(0.45, 0.96, smoothstep(0.12, 0.55, heat));
    float fade = smoothstep(0.0, 0.15, power);
    rgb = rgb * fade;
    a *= fade;
    return half4(half3(saturate(rgb)), half(saturate(a)));
}

/// A card in the fire. `burn` 0…1 eats it (from the middle outwards when
/// `middle` is 1), `heat` 0…1 makes it glow first. Colours arrive premultiplied.
[[ stitchable ]] half4 fateBurn(float2 position, half4 source, float2 size, float burn, float heat, float time, float middle) {
    if (source.a <= 0.0h) { return source; }
    float4 color = float4(source);
    float2 uv = float2(position.x / size.x, position.y / size.y);
    float n = fateFbm(uv * 5.0 + float2(0.0, time * 0.15));
    float away = length(float2(uv.x - 0.5, (uv.y - 0.5) * 0.7));
    // From the middle outwards, or wherever the noise is weakest.
    float front = middle > 0.5 ? burn * 1.55 - (away * 0.9 + n * 0.62) : burn * 1.5 - n - 0.18;
    float lit = step(0.001, burn);
    float gone = smoothstep(0.0, 0.03, front) * lit;
    float charred = smoothstep(-0.24, -0.03, front) * lit;
    float rim = (1.0 - smoothstep(0.0, 0.075, fabs(front + 0.005))) * lit;

    float alpha = color.a;
    float3 c = float3(color.r, color.g, color.b);
    // Iron in the fire: it reddens, then glows.
    c = mix(c, float3(c.x * 1.7, c.y * 0.8, c.z * 0.4) + float3(0.34, 0.09, 0.0) * alpha, heat);
    c = c * (1.0 - 0.88 * charred) * (1.0 - gone);
    float3 ember = fateFire(0.22 + 0.5 * (1.0 - fabs(front) * 12.0)) * rim * alpha;
    c = c + ember;
    float a = max(alpha * (1.0 - gone), rim * alpha);
    return half4(half3(saturate(c)), half(saturate(a)));
}

/// A band of mist, drawn on an opaque rectangle. `centre` is the height (in the
/// band's points) the dragon blows it away from, `gust` 0…1 how hard, `fire`
/// 0…1 how much of his breath it catches, `foot` 1 when the band has to melt
/// away at the bottom too.
[[ stitchable ]] half4 fateMist(float2 position, half4 color, float2 size, float centre, float gust, float fire, float density, float foot, float time) {
    float2 p = float2(position.x / size.x, position.y / size.x);
    // The dragon's landing and his wings blow the mist off the middle.
    float2 from = p - float2(0.5, centre / size.x);
    float dist = length(from);
    float2 push = from * (gust * 0.42 / (dist + 0.22));
    float2 q = p - push;
    float2 drift = float2(time * 0.045, time * -0.016);
    float2 curl = float2(fateFbm(q * 3.2 + drift * 2.0), fateFbm(q * 3.2 + float2(5.2, 1.3) - drift * 1.4));
    float n = fateFbm(q * float2(3.0, 6.0) + (curl - 0.5) * 1.7 + drift * 3.0);
    // Billows: thick folds with a lit upper edge.
    float m = fateFbm(q * float2(3.0, 6.0) + (curl - 0.5) * 1.7 + drift * 3.0 + float2(-0.05, 0.10));
    float billow = smoothstep(0.24, 0.66, n);
    float edge = clamp((n - m) * 5.0, 0.0, 1.0);
    // Thin at the top of the band, thick below, gone at its foot if asked.
    float yy = position.y / size.y;
    float band = smoothstep(0.0, 0.42, yy) * (1.0 - foot * smoothstep(0.62, 1.0, yy));
    float a = billow * band * density * (1.0 - 0.75 * gust * smoothstep(0.75, 0.0, dist));
    float3 cool = mix(float3(0.22, 0.18, 0.33), float3(0.66, 0.58, 0.86), 0.25 + 0.75 * edge);
    float3 hot = mix(float3(0.36, 0.12, 0.05), float3(1.00, 0.55, 0.20), 0.2 + 0.8 * edge);
    float3 rgb = mix(cool, hot, fire * clamp(1.15 - dist * 1.3, 0.0, 1.0)) * a;
    return half4(half3(saturate(rgb)), half(saturate(a)));
}
