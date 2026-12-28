#include <metal_stdlib>
using namespace metal;

// A painted place under `PaintedStageView`: the painting in the light of its own lamps, then
// the pieces that move over it. Drawn by `PaintedPlaceRenderer`.
//
// painting   0   the place, painted in even light
// pieces     1   cut-outs (colour times alpha | alpha) or patches of the painting
// grain      2   noise, 256 × 256
//
// Points are units of the painting, y down.

struct PlaceFrame {
    float4 camera;      // the unit in the middle of the screen; the screen, pt
    float4 scale;       // pt per unit; px per pt; seconds; 0
    float4 size;        // of the painting, units; of the pieces' picture, px
    float4 dark;        // rgb
    float4 counts;      // lights, halos after them, flames
};

struct PlaceLight {
    float4 spot;        // x, y, reach, strength
    float4 color;       // rgb, fall
};

struct PlaceSprite {
    float4 place;       // centre, half sizes
    float4 source;      // px: x, y, width, height
    float4 look;        // rgb, strength
    float4 turn;        // angle, kind, a flame's phase
};

constexpr sampler placePaint(filter::linear, mip_filter::linear, address::clamp_to_edge);
constexpr sampler placeSmooth(filter::linear, address::clamp_to_edge);
constexpr sampler placeWrap(filter::linear, address::repeat);

static float placeNoise(texture2d<float> grain, float2 p) {
    float2 i = floor(p), f = p - i;
    f = f * f * (3 - 2 * f);
    return grain.sample(placeWrap, (i + f + 0.5) / 256.0).r;
}

/// The paint at `p` in the place's light: a cool dark with the lamps screened into it, and the
/// air around each flame over all. `color` is already multiplied by `cover`.
static float3 placeLit(float3 color, float cover, float2 p, constant PlaceFrame &frame, constant PlaceLight *lights) {
    int lamps = int(frame.counts.x), all = lamps + int(frame.counts.y);
    float3 shade = 1 - frame.dark.rgb, air = float3(1);
    for (int i = 0; i < all; i++) {
        float4 spot = lights[i].spot, tint = lights[i].color;
        float near = 1 - length(p - spot.xy) / spot.z;
        if (near <= 0) { continue; }
        float3 left = 1 - tint.rgb * saturate(spot.w * pow(near, tint.a));
        if (i < lamps) { shade *= left; } else { air *= left; }
    }
    color *= 1 - shade;
    return cover - (cover - color) * air;
}

struct PlaceScreen { float4 position [[position]]; };

vertex PlaceScreen placeScreenVertex(uint id [[vertex_id]]) {
    float2 corner = float2(id == 1 ? 3 : -1, id == 2 ? 3 : -1);
    return { float4(corner, 0, 1) };
}

fragment float4 placeGroundFragment(PlaceScreen in [[stage_in]],
                                    constant PlaceFrame &frame [[buffer(0)]],
                                    constant PlaceLight *lights [[buffer(1)]],
                                    constant float4 *flames [[buffer(2)]],
                                    texture2d<float> painting [[texture(0)]],
                                    texture2d<float> grain [[texture(2)]]) {
    float2 p = frame.camera.xy + (in.position.xy / frame.scale.y - frame.camera.zw * 0.5) / frame.scale.x;
    float t = frame.scale.z;
    // Painted flames lick: hardly at the wick, most at the tip.
    float2 q = p;
    float burn = 0;
    for (int i = 0; i < int(frame.counts.z); i++) {
        float4 flame = flames[i];
        float2 d = (p - flame.xy) / flame.zw;
        float near = 1 - dot(d, d);
        if (near <= 0) { continue; }
        float2 wave = float2(placeNoise(grain, float2(d.x * 1.6 + i * 7, d.y * 1.4 + t * 2.6)),
                             placeNoise(grain, float2(d.x * 1.9 - i * 5, d.y * 1.1 + t * 3.4 + 40))) - 0.5;
        q += wave * flame.zw * float2(0.42, 0.3) * near * saturate(0.62 - 0.38 * d.y);
        burn = max(burn, near);
    }
    float3 paint = painting.sample(placePaint, q / frame.size.xy).rgb;
    paint *= 1 + burn * 0.5 * (placeNoise(grain, float2(t * 5, 3)) - 0.4);
    return float4(placeLit(saturate(paint), 1, p, frame, lights), 1);
}

// MARK: What moves

struct PlaceSpriteVertex {
    float4 position [[position]];
    float2 local;
    float2 unit;
    float2 at;
    float2 reach [[flat]];
    float4 look [[flat]];
    float kind [[flat]];
    float phase [[flat]];
};

vertex PlaceSpriteVertex placeSpriteVertex(uint id [[vertex_id]], uint index [[instance_id]],
                                           constant PlaceFrame &frame [[buffer(0)]],
                                           constant PlaceSprite *sprites [[buffer(1)]]) {
    PlaceSprite sprite = sprites[index];
    float2 local = float2(id & 1 ? 1 : -1, id & 2 ? 1 : -1);
    float2 arm = local * sprite.place.zw;
    float c = cos(sprite.turn.x), s = sin(sprite.turn.x);
    float2 unit = sprite.place.xy + float2(arm.x * c - arm.y * s, arm.x * s + arm.y * c);
    float2 screen = (unit - frame.camera.xy) * frame.scale.x / (frame.camera.zw * 0.5);
    PlaceSpriteVertex out;
    out.position = float4(screen.x, -screen.y, 0, 1);
    out.local = local;
    out.unit = unit;
    out.at = (sprite.source.xy + (local * 0.5 + 0.5) * sprite.source.zw) / frame.size.zw;
    out.reach = sprite.place.zw;
    out.look = sprite.look;
    out.kind = sprite.turn.y;
    out.phase = sprite.turn.z;
    return out;
}

// Premultiplied: alpha 0 adds light, alpha 1 covers.
fragment float4 placeSpriteFragment(PlaceSpriteVertex in [[stage_in]],
                                    constant PlaceFrame &frame [[buffer(0)]],
                                    constant PlaceLight *lights [[buffer(1)]],
                                    texture2d<float> pieces [[texture(1)]]) {
    float3 color = pieces.sample(placeSmooth, in.at).rgb;
    float cover = pieces.sample(placeSmooth, in.at + float2(0.5, 0)).r;
    if (in.kind > 2.5) {    // a candle's flame: a leaf of light, its tip swaying
        float up = (1 - in.local.y) * 0.5, t = frame.scale.z;
        float bend = 0.45 * up * up * (sin(t * 5.3 + in.phase) + 0.5 * sin(t * 11.7 + in.phase * 2));
        float wide = 1.5 * sqrt(saturate(up)) * pow(saturate(1 - up), 0.8);
        float leaf = 1 - smoothstep(0.5, 1.0, abs(in.local.x - bend) / max(wide, 0.001));
        float3 fire = mix(float3(1, 0.93, 0.66), in.look.rgb, saturate(up * 1.3 - 0.25));
        return float4(fire * leaf, leaf);
    }
    if (in.kind > 1.5) {    // an ember
        float glow = saturate(1 - length(in.local));
        return float4(in.look.rgb * (in.look.a * glow), 0);
    }
    if (in.kind > 0.5) {
        float2 rim = (1 - abs(in.local)) * in.reach;
        cover = smoothstep(0.0, 12.0, min(rim.x, rim.y));
        color *= cover;
    }
    return float4(placeLit(color, cover, in.unit, frame, lights), cover) * in.look.a;
}
