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
