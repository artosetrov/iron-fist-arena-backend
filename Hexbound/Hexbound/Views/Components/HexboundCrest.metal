#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// The living title crest (`HexboundCrest`, 2026-12-19).
///
/// Ribbon (`CrestRibbon`): `ribbonWave` lifts and drops the leather along a
/// travelling wave that swings hardest at the tails; `ribbonShade` lights the
/// slopes turning toward the key light and darkens the ones turning away.
/// Both read the same `ribbonLift`, so light and motion agree.
///
/// Soul in the slate (`CrestSoul`): `crestStone` turns a hero portrait into
/// carved slate, its brightest spots (eyes, runes, gems) left burning violet;
/// `crestRelief` cuts it into the stone with a light from the upper left;
/// `crestBulge` swells it toward the viewer as it strains to break out.

// MARK: - Ribbon

static float ribbonLift(float x, float width, float time, float amp) {
    float u = x / max(width, 1.0);
    // Pinned near the middle (the wordmark rests on it), free at the tails.
    float reach = 0.25 + 0.75 * pow(abs(u - 0.5) * 2.0, 1.6);
    float k = 2.0 * M_PI_F / (0.55 * max(width, 1.0));
    return amp * reach * (0.75 * sin(x * k - time * 2.4)
                        + 0.35 * sin(x * k * 0.53 + time * 1.3 + 1.7));
}

[[ stitchable ]] float2 ribbonWave(float2 position, float2 size, float time, float amp) {
    // Content moves down by the lift, so sample from above.
    return float2(position.x, position.y - ribbonLift(position.x, size.x, time, amp));
}

[[ stitchable ]] half4 ribbonShade(float2 position, half4 color, float2 size, float time, float amp, float strength) {
    float slope = ribbonLift(position.x + 1.0, size.x, time, amp)
                - ribbonLift(position.x - 1.0, size.x, time, amp);
    float shade = clamp(1.0 + strength * 1.1 * slope, 0.75, 1.25);
    // Colours are premultiplied: never brighter than the alpha allows.
    return half4(min(color.rgb * half(shade), half3(color.a)), color.a);
}

// MARK: - Soul in the slate

[[ stitchable ]] half4 crestStone(float2 position, half4 color, half4 dark, half4 mid, half4 light, half4 ember, float burn) {
    if (color.a < 0.004h) { return color; }
    half3 rgb = color.rgb / color.a;
    half l = dot(rgb, half3(0.299h, 0.587h, 0.114h));
    // Stretch the portrait's tones over the whole slate ramp.
    l = saturate((l - 0.06h) / 0.78h);
    half3 stone = l < 0.5h
        ? mix(dark.rgb, mid.rgb, l * 2.0h)
        : mix(mid.rgb, light.rgb, (l - 0.5h) * 2.0h);
    // The brightest spots keep burning through the stone.
    half hot = smoothstep(0.80h, 0.97h, l) * half(burn);
    stone = mix(stone, ember.rgb, hot);
    return half4(stone * color.a, color.a);
}

[[ stitchable ]] half4 crestRelief(float2 position, SwiftUI::Layer layer, float depth, float strength) {
    half4 c = layer.sample(position);
    if (c.a < 0.004h) { return c; }
    float2 d = float2(depth, depth);
    half4 up = layer.sample(position - d);
    half4 down = layer.sample(position + d);
    half lu = dot(up.rgb, half3(0.333h)) + up.a * 0.35h;
    half ld = dot(down.rgb, half3(0.333h)) + down.a * 0.35h;
    // Faces turned to the upper-left light catch it, the others fall into shade.
    half e = (lu - ld) * half(strength);
    half3 rgb = clamp(c.rgb + e * c.a, half3(0.0h), half3(c.a));
    return half4(rgb, c.a);
}

[[ stitchable ]] float2 crestBulge(float2 position, float2 center, float radius, float amount) {
    float2 d = position - center;
    float r = length(d) / max(radius, 1.0);
    if (r >= 1.0) { return position; }
    // Sampling nearer the centre magnifies: the face swells out of the stone.
    float f = 1.0 - amount * (1.0 - r * r) * (1.0 - r * r);
    return center + d * f;
}
