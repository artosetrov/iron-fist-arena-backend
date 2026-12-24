#include <metal_stdlib>
using namespace metal;

// The living city under `HubView`. Drawn by `CityRenderer`, back to front:
//
// sky      gradient, stars, the moon's light
// sprites  the moon, clouds, the dead god on the horizon
// ground   map (colour) · mask (r water, g fire, b toxic) · relief (r height, g opaque, b waterfalls)
// sprites  the people, fires, embers, rain, ash, crows
//
// City points are units of the painting, 2000 × 857. Sprites are in screen pt.

struct CityFrame {
    float2 camera;      // city point in the middle of the screen
    float2 view;        // screen, pt
    float zoom;         // pt per city unit
    float time;
    float pixels;       // px per pt of the drawable
    float veilCount;
    float4 skyTop;      // rgb, flash of the lightning
    float4 skyLow;      // rgb, stars 0…1
    float4 tint;        // rgb of the light on the ground, wind
    float4 fog;         // rgb, thickness
    float4 glow;        // rgb around the moon, strength
    float4 air;         // rain, ash, hex
    float4 moon;        // screen pt x, y; pt per canvas pt; stars' drift
};

struct CitySprite {
    float2 position;    // screen pt
    float2 reach;       // half width, half height, pt
    float4 source;      // atlas px: x, y, width (below zero = mirrored), height
    float4 color;       // rgb, strength
    float kind;
    float angle;
    float flap;
    float pad;
};

constant float2 citySize = float2(2000, 857);
constant float2 atlasSize = float2(2048, 1408);

constexpr sampler cityPaint(filter::linear, mip_filter::linear, address::clamp_to_edge);
constexpr sampler citySmooth(filter::linear, address::clamp_to_edge);
constexpr sampler cityWrap(filter::linear, address::repeat);

static float cityNoise(texture2d<float> grain, float2 p) {
    float2 i = floor(p), f = p - i;
    f = f * f * (3 - 2 * f);
    return grain.sample(cityWrap, (i + f + 0.5) / 256.0).r;
}

static float cityClouds(texture2d<float> grain, float2 p) {
    float sum = 0, weight = 0.5;
    for (int i = 0; i < 4; i++) {
        sum += weight * cityNoise(grain, p);
        p = p * 2.03 + 17.1;
        weight *= 0.5;
    }
    return sum;
}

/// 1 at `center`, soft to nothing around `reach`.
static float citySpot(float2 q, float2 center, float2 reach) {
    float2 d = (q - center) / reach;
    return exp(-dot(d, d));
}

struct CityScreen { float4 position [[position]]; };

vertex CityScreen cityScreenVertex(uint id [[vertex_id]]) {
    float2 corner = float2(id == 1 ? 3 : -1, id == 2 ? 3 : -1);
    return { float4(corner, 0, 1) };
}

// MARK: Sky

fragment float4 citySkyFragment(CityScreen in [[stage_in]],
                                constant CityFrame &frame [[buffer(0)]],
                                texture2d<float> grain [[texture(3)]]) {
    float2 s = in.position.xy / frame.pixels / frame.moon.z;
    float3 color = mix(frame.skyTop.rgb, frame.skyLow.rgb, saturate(s.y / 250));

    float2 drifted = float2(s.x + frame.moon.w, s.y);
    float2 cell = floor(drifted / 24);
    float seed = grain.sample(citySmooth, (cell + 0.5) / 256.0).r;
    float other = grain.sample(citySmooth, (cell.yx + float2(61.5, 13.5)) / 256.0).r;
    float2 star = (cell + float2(0.2 + 0.6 * seed, 0.2 + 0.6 * other)) * 24;
    float spark = 1 - smoothstep(0.3, 0.5 + 0.6 * other, length(drifted - star));
    color += spark * frame.skyLow.a * 0.5 * (0.6 + 0.4 * sin(frame.time * 2 + seed * 60)) * step(0.45, seed)
             * (1 - smoothstep(170.0, 240.0, s.y));

    float away = length(s - frame.moon.xy / frame.moon.z) / 190;
    color += frame.glow.rgb * frame.glow.a * max(0.0, 1 - away) * (0.5 + 0.06 * sin(frame.time));
    color += float3(0.10, 0.12, 0.17) * frame.skyTop.a;
    return float4(color, 1);
}

// MARK: Ground

fragment float4 cityGroundFragment(CityScreen in [[stage_in]],
                                   constant CityFrame &frame [[buffer(0)]],
                                   constant float4 *veils [[buffer(1)]],
                                   texture2d<float> map [[texture(0)]],
                                   texture2d<float> mask [[texture(1)]],
                                   texture2d<float> relief [[texture(2)]],
                                   texture2d<float> grain [[texture(3)]]) {
    float t = frame.time;
    float rain = frame.air.x, ash = frame.air.y, hex = frame.air.z;
    float wind = frame.tint.a, flash = frame.skyTop.a;
    float2 screen = in.position.xy / frame.pixels;
    float2 p = frame.camera + (screen - frame.view * 0.5) / frame.zoom;

    // High places slide a little faster than the ground: the relief shows.
    float2 q = p;
    for (int i = 0; i < 3; i++) {
        float lift = relief.sample(citySmooth, q / citySize).r;
        q.x = p.x - (p.x - frame.camera.x) * lift * 0.055;
    }
    // The bare trees bend, the god's hand breathes.
    float gust = (0.6 + wind) * (sin(t * 1.7 + q.x * 0.01) + 0.5 * sin(t * 4.1 + q.x * 0.03));
    float trees = citySpot(q, float2(150, 28), float2(70, 40)) + citySpot(q, float2(440, 48), float2(60, 46))
                + citySpot(q, float2(1908, 45), float2(60, 44)) + citySpot(q, float2(1040, 205), float2(60, 34));
    q.x += gust * 2.4 * trees;
    q += citySpot(q, float2(1484, 206), float2(30, 34)) * float2(sin(t * 0.7) * 4, cos(t * 0.7) * 2);

    float3 land = relief.sample(citySmooth, q / citySize).rgb;
    float3 stuff = mask.sample(citySmooth, q / citySize).rgb;
    float water = stuff.r, fire = stuff.g, toxic = stuff.b;
    float fall = land.b * step(0.12, water);

    float2 shift = (float2(cityNoise(grain, q * 0.09 + float2(t * 0.6, t * 0.25)),
                           cityNoise(grain, q * 0.09 + float2(-t * 0.4, t * 0.5) + 9)) - 0.5) * 5 * water * (1 - fall);
    shift.y += (cityNoise(grain, float2(q.x * 0.35, q.y * 0.07 - t * 3.6)) - 0.5) * 9 * fall;
    shift += (float2(cityNoise(grain, float2(q.x * 0.16, q.y * 0.12 + t * 4)),
                     cityNoise(grain, float2(q.x * 0.2 + 5, q.y * 0.1 + t * 5))) - 0.5) * 7 * fire;
    shift.y += (cityNoise(grain, float2(q.x * 0.2, q.y * 0.06 - t * 0.7)) - 0.5) * 6 * toxic;
    float2 uv = (q + shift) / citySize;
    float solid = relief.sample(citySmooth, uv).g;
    if (solid < 0.004) { return float4(0); }

    float3 paint = map.sample(cityPaint, uv).rgb;
    float glint = smoothstep(0.62, 0.84, cityNoise(grain, float2(q.x * 0.09 + t * 0.4, q.y * 0.24 - t * 0.3)) * 0.6
                             + cityNoise(grain, q * 0.17 + float2(-t * 0.6, t * 0.3)) * 0.45);
    paint += float3(0.4, 0.6, 0.6) * glint * water * (1 - fall) * 0.4;
    paint += float3(0.7, 0.86, 0.86) * fall * 0.5
             * smoothstep(0.5, 0.9, cityNoise(grain, float2(q.x * 0.7, q.y * 0.07 - t * 4.6)));
    paint += float3(0.35, 1, 0.12) * toxic
             * (0.1 + 0.4 * smoothstep(0.45, 0.85, cityNoise(grain, float2(q.x * 0.12, q.y * 0.05 - t * 0.6))) + hex * 0.25);
    float grey = dot(paint, float3(0.3, 0.55, 0.15));

    float3 color = paint * frame.tint.rgb;
    color *= 1 - 0.3 * smoothstep(0.5, 0.74, cityClouds(grain, p * float2(0.004, 0.007) + float2(t * 0.02, t * 0.004)));
    // Rain leaves a shine on the ground, ash leaves everything grey.
    float shine = smoothstep(0.62, 0.9, cityNoise(grain, q * float2(0.11, 0.3) + float2(0, t * 0.2))) * step(q.y, 560);
    color = mix(color, color * 0.72 + float3(0.12, 0.16, 0.22) * shine * grey * 2.2, rain);
    float dust = smoothstep(0.45, 0.75, cityNoise(grain, q * 0.05) + 0.4 * cityNoise(grain, q * 0.21));
    color = mix(color, float3(grey) * 0.62 + float3(0.17, 0.17, 0.18), ash * (0.26 + 0.3 * dust));
    color = mix(color, paint * (1.05 + 0.35 * cityNoise(grain, float2(t * 7, q.x * 0.02))), saturate(fire * 1.3));
    color += paint * float3(1.5, 1.8, 2.3) * flash * (1 - 0.5 * smoothstep(500.0, 850.0, q.y)) + float3(0.05, 0.06, 0.09) * flash;

    // Fog lies between the hills and runs along the wall.
    float low = smoothstep(120.0, 330.0, q.y) * (1 - 0.75 * land.r) + 0.5 * exp(-pow((q.y - 560) / 34, 2.0));
    float swirl = cityClouds(grain, q * float2(0.0085, 0.017) + float2(t * 0.05, -t * 0.01)
                             + cityClouds(grain, q * 0.008 - float2(t * 0.03, 0)) * 1.5);
    float thick = frame.fog.a * smoothstep(0.36, 0.82, swirl + 0.1 * frame.fog.a) * low;
    color = mix(color, frame.fog.rgb * (0.65 + 0.7 * swirl) + float3(0, 0.06, 0) * hex, clamp(thick * 0.78, 0.0, 0.86));

    // The places that are still closed stand in their own mist.
    float veil = 0;
    for (int i = 0; i < int(frame.veilCount); i++) {
        float4 v = veils[i];
        float d = length((q - v.xy) / float2(v.z, v.z * 0.86));
        if (d > 1.5 || v.w <= 0) { continue; }
        d += (cityNoise(grain, q * 0.022 + float(i) * 3) - 0.5) * 0.4;
        veil = max(veil, (1 - smoothstep(0.5, 1.12, d)) * v.w);
    }
    if (veil > 0) {
        float pale = dot(color, float3(0.3, 0.55, 0.15));
        color = mix(color, mix(float3(pale), color, 0.35) * 0.66, veil * 0.85);
        color = mix(color, (frame.fog.rgb * 0.5 + float3(0.14, 0.16, 0.19)) * (0.6 + 0.7 * swirl),
                    veil * smoothstep(0.32, 0.8, swirl + 0.12) * 0.55);
    }

    color = mix(color, frame.fog.rgb * 0.42, smoothstep(700.0, 860.0, q.y) * 0.4 * smoothstep(0.3, 0.7, swirl));
    color *= mix(0.45, 1.0, smoothstep(0.0, 40.0, min(p.x, citySize.x - p.x)));
    return float4(color * solid, solid);
}

// MARK: Sprites

struct CitySpriteVertex {
    float4 position [[position]];
    float2 local;
    float2 uv;
    float4 color [[flat]];
    float kind [[flat]];
    float flap [[flat]];
};

vertex CitySpriteVertex citySpriteVertex(uint id [[vertex_id]], uint index [[instance_id]],
                                         constant CityFrame &frame [[buffer(0)]],
                                         constant CitySprite *sprites [[buffer(1)]]) {
    CitySprite sprite = sprites[index];
    float2 local = float2(id & 1 ? 1 : -1, id & 2 ? 1 : -1);
    float2 arm = local * sprite.reach;
    float c = cos(sprite.angle), s = sin(sprite.angle);
    float2 screen = sprite.position + float2(arm.x * c - arm.y * s, arm.x * s + arm.y * c);
    float2 side = local * 0.5 + 0.5;
    if (sprite.source.z < 0) { side.x = 1 - side.x; }
    CitySpriteVertex out;
    out.position = float4(screen.x / frame.view.x * 2 - 1, 1 - screen.y / frame.view.y * 2, 0, 1);
    out.local = local;
    out.uv = sprite.source.xy + side * abs(sprite.source.zw);
    out.color = sprite.color;
    out.kind = sprite.kind;
    out.flap = sprite.flap;
    return out;
}

// Premultiplied: alpha 0 adds light, alpha 1 covers.
fragment float4 citySpriteFragment(CitySpriteVertex in [[stage_in]],
                                   constant CityFrame &frame [[buffer(0)]],
                                   texture2d<float> atlas [[texture(0)]],
                                   texture2d<float> horizon [[texture(1)]]) {
    // Sampled before any branch: mip levels need the neighbours.
    float2 at = in.uv / atlasSize;
    float3 picture = atlas.sample(cityPaint, at).rgb;
    float cover = atlas.sample(cityPaint, at + float2(0.5, 0)).r;
    float r = length(in.local);
    float3 rgb = in.color.rgb;
    float strength = in.color.a;
    switch (int(in.kind + 0.5)) {
    case 0:     // glow
        return float4(rgb * strength * max(0.0, 1 - r), 0);
    case 1:     // dot
        return float4(rgb * strength * (1 - smoothstep(0.6, 1.0, r)), 0);
    case 2: {   // smoke, shadow
        float a = strength * max(0.0, 1 - r);
        return float4(rgb * a, a);
    }
    case 3: {   // a crow far off: two bent wings
        float x = abs(in.local.x);
        float bend = -0.35 * sin(x * 3.1416) - in.flap * 0.7 * x;
        float a = (1 - smoothstep(0.1, 0.22, abs(in.local.y - bend) + 0.12 * x)) * step(x, 0.98) * strength;
        return float4(rgb * a, a);
    }
    case 4:     // a picture from the atlas
        return float4(picture * rgb, cover) * strength;
    case 5: {   // the horizon: its own picture, colour over alpha
        float2 uv = in.uv;
        float3 far = horizon.sample(citySmooth, float2(uv.x, clamp(uv.y, 0.002, 0.998) * 0.5)).rgb;
        float a = horizon.sample(citySmooth, float2(uv.x, clamp(uv.y, 0.002, 0.998) * 0.5 + 0.5)).r;
        far = mix(far, rgb * a, strength);
        far = mix(far, frame.skyLow.rgb * a, 0.85 * smoothstep(0.43, 0.78, uv.y));
        return float4(far, a);
    }
    case 6: {   // streak of rain, bolt of lightning
        float a = strength * (1 - abs(in.local.x));
        return float4(rgb * a, a);
    }
    case 7: {   // ring on the water
        float a = strength * (1 - smoothstep(0.0, 0.3, abs(r - 0.7)));
        return float4(rgb * a, a);
    }
    default: {  // flake of ash
        float a = strength * (1 - smoothstep(0.7, 1.0, max(abs(in.local.x), abs(in.local.y))));
        return float4(rgb * a, a);
    }
    }
}
