#include <metal_stdlib>
using namespace metal;

// The arena's living pit (2026-12-24). One painting with a depth map: the
// stands sway, the fires burn, the skull's eyes take the colour of the fight.
// Positions are points of the screen. Mirrors ArenaPitRenderer.swift.

struct PitFrame {
    float2 view;
    float2 origin;      // the painting's corner
    float2 size;        // the painting on screen
    float2 shake;
    float2 pan;
    float zoom;
    float time;
    float fever;        // how loud the stands are, 0...1.3
    float fury;         // the red moon, 0...1
    float light;
    float pad;
    float4 eyes;
    float2 pivot;
    float2 pad2;
};

struct PitSprite {
    float2 position;
    float2 reach;
    float4 source;      // px in the atlas; a negative width mirrors
    float4 color;
    float kind;
    float angle;
    float pad0;
    float pad1;
};

struct PitVertex {
    float4 position [[position]];
    float2 point;
};

constexpr sampler pitLinear(filter::linear, address::clamp_to_edge);

static float pitHash(float2 p) { return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }

static float pitNoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3 - 2 * f);
    return mix(mix(pitHash(i), pitHash(i + float2(1, 0)), f.x),
               mix(pitHash(i + float2(0, 1)), pitHash(i + float2(1, 1)), f.x), f.y);
}

vertex PitVertex pitScreenVertex(uint id [[vertex_id]], constant PitFrame &frame [[buffer(0)]]) {
    float2 corner = float2(id == 1 ? 3 : -1, id == 2 ? 3 : -1);
    PitVertex out;
    out.position = float4(corner, 0, 1);
    out.point = float2(corner.x * 0.5 + 0.5, 0.5 - corner.y * 0.5) * frame.view;
    return out;
}

/// Where this point of the screen lies on the painting: near things move
/// further with the pan than far ones.
static float2 pitPlace(float2 point, constant PitFrame &frame, texture2d<float> mask) {
    float2 q = (point - frame.shake - frame.pivot) / frame.zoom + frame.pivot;
    float2 base = (q - frame.origin) / frame.size;
    float2 uv = base;
    for (int i = 0; i < 3; i++) {
        uv = base - frame.pan * mask.sample(pitLinear, uv, level(0)).r / frame.size;
    }
    return uv;
}

static float3 pitLight(float2 uv, float2 screen, float3 mask, constant PitFrame &frame, texture2d<float> bowl) {
    float t = frame.time;
    float2 fit = float2(1, frame.size.y / frame.size.x);
    uv += mask.b * float2((pitNoise(float2(uv.x * 70, uv.y * 60 + t * 5)) - 0.5) * 0.016,
                          (pitNoise(float2(uv.x * 60 + 9, uv.y * 50 + t * 6)) - 0.5) * 0.026);
    float3 color = bowl.sample(pitLinear, uv).rgb;

    float left = exp(-length((uv - float2(0.102, 0.455)) * fit) * 5.2) * (0.82 + 0.28 * pitNoise(float2(t * 7, 1)));
    float right = exp(-length((uv - float2(0.902, 0.455)) * fit) * 5.2) * (0.82 + 0.28 * pitNoise(float2(t * 7.7, 5)));
    float ambient = mix(0.52, 0.62, frame.fever) + mask.g * (0.34 + 0.22 * frame.fever);
    color *= ambient + (left + right) * float3(1.26, 0.79, 0.40);
    color += mask.b * color * (0.9 + 0.5 * pitNoise(float2(t * 9, uv.x * 9)));

    float moon = length((uv - float2(0.661, 0.1225)) * fit);
    color += float3(0.95, 0.12, 0.07) * exp(-moon * 5) * (0.16 + 0.1 * sin(t * 1.3) + 0.5 * frame.fury);

    float e1 = length((uv - float2(0.443, 0.476)) * fit), e2 = length((uv - float2(0.558, 0.476)) * fit);
    float glare = 0.75 + 0.25 * sin(t * 2.6) + frame.fury * 0.9;
    color += frame.eyes.rgb * glare * ((exp(-e1 * 32) + exp(-e2 * 32)) * 1.05 + (exp(-e1 * 9) + exp(-e2 * 9)) * 0.06);
    color += glare * (exp(-e1 * 85) + exp(-e2 * 85)) * 0.8;

    color = mix(color, color * float3(1.35, 0.55, 0.45), frame.fury * 0.55);
    float fog = pitNoise(float2(uv.x * 4 + t * 0.12, uv.y * 9 - t * 0.05)) * pitNoise(float2(uv.x * 9 - t * 0.1, uv.y * 15));
    color += float3(0.42, 0.2, 0.12) * fog * smoothstep(0.52, 0.72, uv.y) * 0.34;

    float2 v = screen / frame.view;
    color *= 1 - 0.3 * (1 - smoothstep(0.0, 0.27, v.y));
    color *= 1 - 0.45 * smoothstep(0.62, 1.0, v.y);
    color *= 1 - 0.4 * pow(abs(v.x - 0.5) * 2, 3.0);
    return color * frame.light;
}

fragment float4 pitBowlFragment(PitVertex in [[stage_in]], constant PitFrame &frame [[buffer(0)]],
                                texture2d<float> bowl [[texture(0)]], texture2d<float> mask [[texture(1)]]) {
    float2 uv = pitPlace(in.point, frame, mask);
    float3 m = mask.sample(pitLinear, uv).rgb;
    float t = frame.time;
    float2 cell = float2(uv.x * 24, uv.y * 30);
    uv.y += m.g * sin(t * 7 + pitNoise(cell * 0.35) * 9 + uv.x * 30) * (0.0008 + 0.0036 * frame.fever);
    uv.x += m.g * sin(t * 4.3 + pitNoise(cell * 0.3 + 7) * 8) * (0.0005 + 0.0014 * frame.fever);
    return float4(pitLight(uv, in.point, m, frame, bowl), 1);
}

/// The rail, the braziers and the skull again, over the first row.
fragment float4 pitRailFragment(PitVertex in [[stage_in]], constant PitFrame &frame [[buffer(0)]],
                                texture2d<float> bowl [[texture(0)]], texture2d<float> mask [[texture(1)]],
                                texture2d<float> rail [[texture(2)]]) {
    float2 uv = pitPlace(in.point, frame, mask);
    float a = smoothstep(0.3, 0.7, rail.sample(pitLinear, uv).r);
    float3 m = mask.sample(pitLinear, uv).rgb;
    m.g = 0;
    return float4(pitLight(uv, in.point, m, frame, bowl) * a, a);
}

// MARK: Sprites

struct PitSpriteVertex {
    float4 position [[position]];
    float2 local;
    float2 uv;
    float4 color [[flat]];
    float kind [[flat]];
};

vertex PitSpriteVertex pitSpriteVertex(uint id [[vertex_id]], uint index [[instance_id]],
                                       constant PitFrame &frame [[buffer(0)]],
                                       constant PitSprite *sprites [[buffer(1)]]) {
    PitSprite sprite = sprites[index];
    float2 local = float2(id & 1 ? 1 : -1, id & 2 ? 1 : -1);
    float2 arm = local * sprite.reach;
    float c = cos(sprite.angle), s = sin(sprite.angle);
    float2 screen = sprite.position + float2(arm.x * c - arm.y * s, arm.x * s + arm.y * c);
    float2 side = local * 0.5 + 0.5;
    if (sprite.source.z < 0) { side.x = 1 - side.x; }
    PitSpriteVertex out;
    out.position = float4(screen.x / frame.view.x * 2 - 1, 1 - screen.y / frame.view.y * 2, 0, 1);
    out.local = local;
    out.uv = sprite.source.xy + side * abs(sprite.source.zw);
    out.color = sprite.color;
    out.kind = sprite.kind;
    return out;
}

// Premultiplied: alpha 0 adds light, alpha 1 covers.
fragment float4 pitSpriteFragment(PitSpriteVertex in [[stage_in]], texture2d<float> atlas [[texture(0)]]) {
    // Sampled before any branch: mip levels need the neighbours.
    float4 picture = atlas.sample(pitLinear, in.uv / float2(atlas.get_width(), atlas.get_height()));
    float r = length(in.local);
    float3 rgb = in.color.rgb;
    float strength = in.color.a;
    switch (int(in.kind + 0.5)) {
    case 0: {   // glow
        float g = max(0.0, 1 - r);
        return float4(rgb * strength * g * g, 0);
    }
    case 1: {   // drop, fly, ember
        float a = strength * (1 - smoothstep(0.7, 1.0, r));
        return float4(rgb * a, a);
    }
    case 2: {   // dust
        float a = strength * max(0.0, 1 - r);
        return float4(rgb * a, a);
    }
    case 3:     // a picture from the atlas
        return float4(picture.rgb * rgb, picture.a) * strength;
    default:    // a plain sheet
        return float4(rgb * strength, strength);
    }
}
