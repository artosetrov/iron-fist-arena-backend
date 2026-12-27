#include <metal_stdlib>
using namespace metal;

// The map of the whole world under `WorldAtlasView`: one painting on the skin of
// one of the First, and he is not quite dead. Drawn by `AtlasRenderer`. Positions
// are map points: the painting is 560 × 996 of them, its corner at (-55, -130).
//
// map      the painting
// ground   r closed lands, g height, b hide and lands (the shadow on the water)
// water    r open sea without what floats in it, g all water, b his blood
// glow     r fire, g crystals

struct AtlasFrame {
    float2 view;        // screen, pt
    float2 camera;      // map point in the middle of the screen
    float2 tilt;        // the finger leans the lands
    float zoom;         // pt per map point
    float time;
    float pixels;       // px per pt of the drawable
    float grip;         // the hand squeezes and the mouth screams, 0…1
    float quake;
    float flash;        // lightning, 0…1
};

struct AtlasSprite {
    float2 position;    // pt on screen
    float2 reach;       // half its size, pt
    float4 color;       // rgb, strength
    float kind;         // 0 speck, 1 smoke, 2 rain, 3 crow, 4 drop, 5 shard
    float angle;
    float flap;
    float spare;
};

constant float2 atlasSize = float2(560, 996);
constant float2 atlasCorner = float2(55, 130);
constant float2 atlasMouth = float2(225.5, 695);

constexpr sampler atlasPaint(filter::linear, mip_filter::linear, address::clamp_to_edge);

static float atlasHash(float2 p) {
    p = fract(p * float2(0.1031, 0.1030));
    p += dot(p, p.yx + 33.33);
    return fract((p.x + p.y) * p.x * 7.13);
}

static float atlasNoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3 - 2 * f);
    return mix(mix(atlasHash(i), atlasHash(i + float2(1, 0)), f.x),
               mix(atlasHash(i + float2(0, 1)), atlasHash(i + float2(1, 1)), f.x), f.y);
}

static float atlasClouds(float2 p) {
    float sum = 0, weight = 0.5;
    for (int i = 0; i < 4; i++) {
        sum += weight * atlasNoise(p);
        p = p * 2.03 + 17.1;
        weight *= 0.5;
    }
    return sum;
}

static float2 atlasPlace(float2 q) { return (q + atlasCorner) / atlasSize; }

/// An eye in the skin: it looks about, blinks, and opens wide while he screams.
static float2 atlasEye(float2 q, float2 at, float width, float seed, float time, float grip) {
    float2 d = (q - at) / width;
    float far = length(d * float2(1, 1.25));
    if (far > 1.9) { return q; }
    float k = fract(time * 0.13 + seed);
    float lid = smoothstep(0.0, 0.018, k) * (1 - smoothstep(0.03, 0.055, k));
    lid = max(lid, smoothstep(0.07, 0.085, k) * (1 - smoothstep(0.09, 0.11, k)) * 0.8);
    lid *= 1 - grip;
    float turn = time * 0.45 + seed * 7;
    float look = mix(atlasHash(float2(floor(turn), seed * 31)), atlasHash(float2(floor(turn) + 1, seed * 31)),
                     smoothstep(0.86, 1.0, fract(turn))) - 0.5;
    q.x -= look * width * 0.5 * exp(-dot(d, d) * 7);
    q.y -= (q.y - at.y) * grip * 0.22 * (1 - smoothstep(0.3, 1.5, far));
    // The upper lid comes down: the skin over the eye, drawn after it.
    float gap = 0.62 * sqrt(max(0.0, 1 - d.x * d.x));
    float edge = mix(-gap, gap, lid);
    if (lid > 0 && d.y > -gap && d.y < edge) { q.y = at.y - width * (gap + (edge - d.y) * 0.55); }
    return q;
}

struct AtlasScreen { float4 position [[position]]; };

vertex AtlasScreen atlasScreenVertex(uint id [[vertex_id]]) {
    float2 corner = float2((id << 1) & 2, id & 2);
    return { float4(corner * 2 - 1, 0, 1) };
}

fragment float4 atlasFragment(AtlasScreen in [[stage_in]],
                              constant AtlasFrame &f [[buffer(0)]],
                              texture2d<float> map [[texture(0)]],
                              texture2d<float> ground [[texture(1)]],
                              texture2d<float> water [[texture(2)]],
                              texture2d<float> glow [[texture(3)]]) {
    float t = f.time;
    float2 screen = in.position.xy / f.pixels + float2(sin(t * 71), cos(t * 63)) * f.quake * 2.2;
    float2 flat = f.camera + (screen - f.view * 0.5) / f.zoom;
    float2 q = flat;
    // What is high leans further than what is low.
    for (int i = 0; i < 4; i++) {
        float height = ground.sample(atlasPaint, atlasPlace(q)).g;
        q = f.camera + (flat - f.camera) * (1 - height * 0.05 * (f.zoom - 1)) - f.tilt * (height - 0.28) * 10;
    }

    // The fingers pull the hide.
    float hand = (1 - smoothstep(92.0, 190.0, q.y)) * smoothstep(95.0, 140.0, q.x) * (1 - smoothstep(310.0, 350.0, q.x));
    q.y -= f.grip * hand * (6 + 3 * sin(q.x * 0.09));

    q = atlasEye(q, float2(97.0, 773.5), 17.0, 0.05, t, f.grip);
    q = atlasEye(q, float2(148.3, 133.0), 8.5, 0.31, t, f.grip);
    q = atlasEye(q, float2(269.6, 127.7), 7.0, 0.52, t, f.grip);
    q = atlasEye(q, float2(43.5, 595.0), 9.5, 0.74, t, f.grip);
    q = atlasEye(q, float2(399.2, 576.2), 9.5, 0.90, t, f.grip);
    q = atlasEye(q, float2(98.5, 104.4), 7.5, 0.63, t, f.grip);

    // The mouth breathes; under the hand's grip it opens.
    float r = length((q - atlasMouth) * float2(1, 1.35));
    float gape = 0.05 * sin(t * 1.1) + f.grip * (0.3 + 0.05 * sin(t * 38));
    q = atlasMouth + (q - atlasMouth) * (1 - float2(0.35, 1) * gape * (1 - smoothstep(26.0, 72.0, r)));
    float calm = smoothstep(52.0, 74.0, r);

    // The skin breathes and has a pulse.
    float3 lay = ground.sample(atlasPaint, atlasPlace(q)).rgb;
    float skin = lay.b * (1 - water.sample(atlasPaint, atlasPlace(q)).g) * (1 - smoothstep(0.22, 0.36, lay.g));
    float pulse = pow(0.5 + 0.5 * sin(t * 2.1), 6.0) + 0.6 * pow(0.5 + 0.5 * sin(t * 2.1 - 0.9), 8.0);
    q += skin * float2(sin(q.y * 0.06 + t * 0.8), cos(q.x * 0.055 - t * 0.7)) * 1.1 * (1 + pulse * 0.6);

    // The sea: a swell that moves everything on it, and a slow drift of the open water.
    float2 swell = float2(sin(q.y * 0.045 + t * 0.9) + 0.6 * sin(q.x * 0.03 - t * 0.7),
                          0.9 * sin(q.x * 0.05 + t * 1.1) + 0.5 * sin(q.y * 0.07 - t * 0.8)) * 1.9;
    swell *= water.sample(atlasPaint, atlasPlace(q)).g * calm;
    swell *= water.sample(atlasPaint, atlasPlace(q + swell)).g;
    q += swell;
    float3 color = map.sample(atlasPaint, atlasPlace(q)).rgb;
    float3 wet = water.sample(atlasPaint, atlasPlace(q)).rgb;
    lay = ground.sample(atlasPaint, atlasPlace(q)).rgb;
    float2 drift = float2(-11, 5) + float2(atlasNoise(q * 0.02) - 0.5, atlasNoise(q * 0.02 + 7) - 0.5) * 9;
    float p1 = fract(t * 0.11), p2 = fract(t * 0.11 + 0.5);
    float2 a1 = q + drift * (p1 - 0.5), a2 = q + drift * (p2 - 0.5);
    float open = wet.r * water.sample(atlasPaint, atlasPlace(a1)).r * water.sample(atlasPaint, atlasPlace(a2)).r * calm;
    float3 waves = mix(map.sample(atlasPaint, atlasPlace(a1)).rgb, map.sample(atlasPaint, atlasPlace(a2)).rgb, abs(p1 * 2 - 1));
    color = mix(color, waves, open);
    float crest = atlasNoise(float2(q.x * 0.035 + q.y * 0.02 + t * 0.16, q.y * 0.16 - q.x * 0.03 - t * 0.55)) * 0.65
        + atlasNoise(q * 0.11 + float2(t * 0.5, -t * 0.35)) * 0.35;
    color += float3(0.26, 0.42, 0.48) * smoothstep(0.62, 0.78, crest) * wet.r * calm * 0.3;
    color = mix(color, color * float3(0.72, 0.84, 0.95), smoothstep(0.5, 0.8, atlasNoise(q * 0.013 + float2(t * 0.05, t * 0.03))) * wet.g * 0.7);
    color *= 1 - 0.5 * ground.sample(atlasPaint, atlasPlace(q - float2(7, 10))).b * (1 - lay.b) * wet.g;
    // The scream goes out over the water.
    float ring = fract(t * 0.9);
    float off = (r - 60 - ring * 150) / 7;
    color += float3(0.45, 0.75, 0.85) * exp(-off * off) * f.grip * wet.g * (1 - ring) * 0.5;

    color *= 1 + skin * (pulse * 0.16 - 0.05);
    color += float3(0.13, 0, 0.015) * skin * pulse * 0.5;

    // Blood runs, fire flickers, crystals breathe.
    float2 lit = glow.sample(atlasPaint, atlasPlace(q)).rg;
    float run = 0.5 + 0.5 * sin(q.y * 0.32 - t * 3.4 + atlasNoise(q * 0.12) * 5);
    color += float3(0.04, 0.42, 1) * wet.b * (0.22 + 0.75 * run * run);
    color += float3(1, 0.42, 0.08) * lit.r * (0.1 + 0.5 * atlasNoise(q * 0.3 + float2(t * 1.4, -t * 1.9)));
    color += float3(0.5, 0.16, 0.85) * lit.g * (0.12 + 0.35 * (0.5 + 0.5 * sin(t * 1.5)));

    // No road there yet: dimmer, under a mist.
    float gray = dot(color, float3(0.3, 0.56, 0.14));
    float mist = smoothstep(0.36, 0.8, atlasClouds(q * 0.021 + float2(t * 0.035, -t * 0.012) + atlasClouds(q * 0.017) * 1.4));
    float3 shut = mix(float3(gray), color, 0.74) * 0.68 + float3(0.2, 0.25, 0.22) * mist * 0.26;
    color = mix(color * 1.07, shut, lay.r * 0.96);

    color *= 1 - 0.32 * smoothstep(0.38, 0.62, length((screen / f.view - 0.5) * float2(0.58, 1.0)));
    color = color * (1 + f.flash * 0.45) + float3(0.03, 0.05, 0.07) * f.flash * wet.g;
    return float4(color, 1);
}

// MARK: Snow, embers, smoke, crows, rain, flies, drops

struct AtlasSpriteOut {
    float4 position [[position]];
    float2 place;
    float4 color;
    float kind [[flat]];
    float flap [[flat]];
};

vertex AtlasSpriteOut atlasSpriteVertex(uint id [[vertex_id]], uint item [[instance_id]],
                                        constant AtlasFrame &f [[buffer(0)]],
                                        constant AtlasSprite *sprites [[buffer(1)]]) {
    AtlasSprite s = sprites[item];
    float2 corner = float2(id & 1, id >> 1) * 2 - 1;
    float2 arm = corner * s.reach;
    float c = cos(s.angle), n = sin(s.angle);
    float2 at = (s.position + float2(arm.x * c - arm.y * n, arm.x * n + arm.y * c)) / f.view;
    AtlasSpriteOut out;
    out.position = float4(at.x * 2 - 1, 1 - at.y * 2, 0, 1);
    out.place = corner;
    out.color = s.color;
    out.kind = s.kind;
    out.flap = s.flap;
    return out;
}

fragment float4 atlasSpriteFragment(AtlasSpriteOut in [[stage_in]]) {
    float2 p = in.place;
    float r = length(p);
    float shape = 0;
    if (in.kind < 0.5) {
        shape = 1 - smoothstep(0.6, 1.0, r);
    } else if (in.kind < 1.5) {
        shape = 1 - smoothstep(0.0, 1.0, r);
    } else if (in.kind < 2.5) {
        shape = 1 - smoothstep(0.4, 1.0, abs(p.x));
    } else if (in.kind < 3.5) {
        // Two wings from the body out, up or down with the beat.
        float wing = in.flap * pow(abs(p.x), 0.8) - 0.18 * sin(abs(p.x) * 3.14);
        shape = (1 - smoothstep(0.1, 0.24, abs(p.y + wing))) * (1 - smoothstep(0.8, 1.0, abs(p.x)));
    } else if (in.kind < 4.5) {
        // Pointed above, round below.
        float width = 0.62 * sqrt(saturate((p.y + 1) / 1.5)) * sqrt(saturate((1 - p.y) / 0.5));
        shape = 1 - smoothstep(width * 0.7, width + 0.05, abs(p.x));
    } else {
        shape = 1 - smoothstep(0.7, 0.9, max(abs(p.x + p.y * 0.3), abs(p.y - p.x * 0.5)));
    }
    float alpha = shape * in.color.a;
    return float4(in.color.rgb * alpha, alpha);
}
