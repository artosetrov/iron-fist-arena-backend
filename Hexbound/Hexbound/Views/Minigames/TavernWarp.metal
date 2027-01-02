#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// The living hall of the tavern (`TavernHallLife.swift`): one painting, and parts of it that
/// turn, shift and stretch, each fading out softly to its own edge. Twelve floats a zone, in
/// scene units (the hall drawn 1600 x 1200):
///
///     centre x y · radii x y · pivot x y · turn · whole share · shift x y · stretch x y
///
/// `whole share`: how much of the zone moves as one before it starts to fade. Negative: the zone
/// stands behind the balcony's rail, and the rail is left straight.
/// `origin` is the scene point in the view's corner, `scale` points to a scene unit.
[[ stitchable ]] float2 tavernWarp(float2 position, float2 origin, float scale, device const float *z, int count) {
    float2 p = position / scale + origin;
    float2 o = float2(0.0);
    for (int i = 0; i + 11 < count; i += 12) {
        float d = length((p - float2(z[i], z[i + 1])) / float2(z[i + 2], z[i + 3]));
        if (d >= 1.0) { continue; }
        float share = z[i + 7];
        float w = 1.0 - smoothstep(abs(share), 1.0, d);
        if (share < 0.0) {
            w *= smoothstep(1.0, 11.0, 258.0 + 0.198 * (p.x - 405.0) - p.y);
        }
        float2 pivot = float2(z[i + 4], z[i + 5]);
        float a = -z[i + 6] * w;
        float c = cos(a), s = sin(a);
        float2 v = p - pivot;
        v = float2(c * v.x - s * v.y, s * v.x + c * v.y) / (1.0 + float2(z[i + 10], z[i + 11]) * w);
        o += v + pivot - float2(z[i + 8], z[i + 9]) * w - p;
    }
    return position + o * scale;
}

static float tavernHash(float2 p) {
    return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
}

static float tavernNoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float top = mix(tavernHash(i), tavernHash(i + float2(1.0, 0.0)), f.x);
    float low = mix(tavernHash(i + float2(0.0, 1.0)), tavernHash(i + float2(1.0, 1.0)), f.x);
    return mix(top, low, f.y);
}

/// The painted fire of the hearth licks upward: the higher, the freer.
[[ stitchable ]] float2 tavernFire(float2 position, float2 origin, float scale, float time) {
    float2 p = position / scale + origin;
    float d = length((p - float2(1360.0, 692.0)) / float2(66.0, 84.0));
    if (d >= 1.0) { return position; }
    float w = (1.0 - smoothstep(0.3, 1.0, d)) * saturate((775.0 - p.y) / 130.0);
    float2 lick = float2(tavernNoise(float2(p.x * 0.05, p.y * 0.045 + time * 3.4)),
                         tavernNoise(float2(p.x * 0.06 + 9.0, p.y * 0.05 + time * 4.2))) - 0.5;
    return position + w * lick * float2(34.0, 30.0) * scale;
}
