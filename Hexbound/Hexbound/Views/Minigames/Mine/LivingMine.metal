#include <metal_stdlib>
using namespace metal;

// The living mine (MineRenderer.swift): one painting, one light, the pictures
// standing in it. Coordinates are mine units: 1000 across, y down.

struct MineFrame {
    float2 corner;      // the screen's upper left corner in the mine
    float2 span;        // what the screen shows of it
    float2 torch;
    float torchLevel;
    float time;
    float wheel;        // the headframe's wheel, radians
    float lampCount;
    float2 pad;
};

struct MineLamp {
    float4 place;       // x, y, radius, strength
    float4 color;
};

struct MineQuad {
    float2 center;
    float2 size;
    float4 source;      // atlas px; a negative width mirrors
    float4 color;
    float angle;
    float kind;         // 0 picture, 1 glow, 2 star, 3 flame, 4 solid
    float ownLight;
    float pad;
};

constant float2 mineSize = float2(1000, 1791.7);
constant float2 mineAtlasSize = float2(1024, 1684);
constant float2 mineHub = float2(487.3, 115);
constexpr sampler minePaint(filter::linear, mip_filter::linear, address::clamp_to_edge);

static float mineHash(float2 p) { return fract(sin(dot(p, float2(41.3, 289.1))) * 43758.5); }

static float mineNoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3 - 2 * f);
    return mix(mix(mineHash(i), mineHash(i + float2(1, 0)), f.x),
               mix(mineHash(i + float2(0, 1)), mineHash(i + 1), f.x), f.y);
}

/// The dirty daylight above, the dark below, the lamps, the torch under the finger.
static float3 mineLight(float2 w, float2 slope, constant MineFrame &frame, constant MineLamp *lamps) {
    float depth = clamp((w.y - 330) / 900, 0.0, 1.0);
    float3 light = mix(float3(0.88, 0.82, 0.78), float3(0.60, 0.54, 0.52), smoothstep(-0.06, 0.10, (w.y - 392) / 900));
    light *= 1 - 0.16 * depth;
    for (int i = 0; i < int(frame.lampCount); i++) {
        float2 d = lamps[i].place.xy - w;
        float away = length(d);
        float r = away / lamps[i].place.z;
        if (r > 2) continue;
        light += lamps[i].color.rgb * exp(-r * r * 2.2) * lamps[i].place.w * (1 + dot(slope, d) / (away + 18) * 1.4);
    }
    float2 d = frame.torch - w;
    float away = length(d);
    float r = away / 150;
    light += float3(1.25, 0.82, 0.46) * exp(-r * r * 1.9) * frame.torchLevel * (1 + dot(slope, d) / (away + 14) * 2.2);
    return light;
}

// MARK: The painting

struct MineWorldVertex {
    float4 position [[position]];
    float2 world;
};

vertex MineWorldVertex mineWorldVertex(uint id [[vertex_id]], constant MineFrame &frame [[buffer(0)]]) {
    float2 corner = float2((id << 1) & 2, id & 2);
    MineWorldVertex out;
    out.position = float4(corner * float2(2, -2) + float2(-1, 1), 0, 1);
    out.world = frame.corner + corner * frame.span;
    return out;
}

fragment float4 mineWorldFragment(MineWorldVertex in [[stage_in]],
                                  constant MineFrame &frame [[buffer(0)]],
                                  constant MineLamp *lamps [[buffer(1)]],
                                  texture2d<float> painting [[texture(0)]],
                                  texture2d<float> maps [[texture(1)]]) {
    float2 w = in.world;
    float t = frame.time;
    float2 p = w / mineSize;
    float3 mask = maps.sample(minePaint, p).rgb;

    // The upper part of the wheel turns: only a slice of spokes is read, again and again.
    float2 c = w - mineHub;
    float rim = length(c);
    if (rim < 61 && rim > 16 && w.y < 113.5) {
        float start = 0.237, arc = 2.667;
        float a = atan2(-c.y, c.x) - start + frame.wheel;
        a = start + a - arc * floor(a / arc);
        p = (mineHub + rim * float2(cos(a), -sin(a))) / mineSize;
    }
    if (mask.g > 0.2) {
        p += float2(sin(w.y * 0.21 + t * 1.3 + sin(w.x * 0.05 + t)), cos(w.x * 0.09 - t * 0.9)) * 0.0011 * mask.g;
    }
    float3 paint = painting.sample(minePaint, p).rgb;
    float2 e = 1.3 / mineSize;
    float3 third = float3(1.0 / 3.0);
    float here = dot(paint, third);
    float2 slope = float2(here - dot(painting.sample(minePaint, p + float2(e.x, 0)).rgb, third),
                          here - dot(painting.sample(minePaint, p + float2(0, e.y)).rgb, third)) * 2.6;
    slope = clamp(slope, -0.9, 0.9);

    float3 color = paint * mineLight(w, -slope, frame, lamps);

    // What burns has its own light; the melt breathes.
    bool isMelt = w.x > 575 && w.y > 850 && w.y < 1215;
    float fire = isMelt ? 0.75 + 0.55 * mineNoise(float2(w.x * 0.09, w.y * 0.05 - t * 1.1))
                        : 0.92 + 0.16 * mineNoise(float2(t * 6, w.x));
    color = mix(color, paint * 1.18 * fire + float3(0.10, 0.03, 0) * fire, mask.r);

    float glint = mineNoise(w * 0.05 + float2(t * 0.25, -t * 0.2)) * mineNoise(w * 0.09 - float2(t * 0.3, t * 0.1));
    color += mask.g * float3(0.05, 0.20, 0.34) * (0.35 + glint * 1.7);

    // The blue in the rock beats like a heart, from the lake up.
    float vein = mask.b * step(paint.r + 0.04, paint.g) * step(paint.g + 0.02, paint.b);
    float phase = t * 2.1 + w.y * 0.011;
    float beat = pow(0.5 + 0.5 * sin(phase), 8.0) + 0.5 * pow(0.5 + 0.5 * sin(phase - 0.9), 12.0);
    color += (mask.b - vein) * paint * (0.16 + 0.5 * pow(mineNoise(w * 0.018 + t * 0.22), 3.0));
    color = mix(color, paint * 0.8, vein * 0.6) + vein * float3(0.10, 0.42, 0.75) * beat * 0.8;

    float fog = smoothstep(1330.0, 1560.0, w.y) * (1 - smoothstep(1560.0, 1800.0, w.y));
    color += float3(0.03, 0.07, 0.11) * fog * mineNoise(w * float2(0.006, 0.02) + float2(t * 0.05, 0));
    color = color / (1 + max(float3(0), color - 0.82) * 0.7);
    // Under an open panel the camera may look below the painting.
    color *= 1 - smoothstep(mineSize.y - 30, mineSize.y, w.y);
    return float4(color, 1);
}

// MARK: What stands and flies in it

struct MineQuadVertex {
    float4 position [[position]];
    float2 local;       // 0…1
    float2 uv;
    float2 world;
    float4 color;
    float kind [[flat]];
    float ownLight [[flat]];
};

vertex MineQuadVertex mineQuadVertex(uint id [[vertex_id]], uint instance [[instance_id]],
                                     constant MineFrame &frame [[buffer(0)]],
                                     const device MineQuad *quads [[buffer(1)]]) {
    MineQuad quad = quads[instance];
    float2 corner = float2(id & 1, id >> 1);
    float2 arm = (corner - 0.5) * quad.size;
    float s = sin(quad.angle), c = cos(quad.angle);
    float2 world = quad.center + float2(arm.x * c - arm.y * s, arm.x * s + arm.y * c);
    float2 place = (world - frame.corner) / frame.span;
    MineQuadVertex out;
    out.position = float4(place.x * 2 - 1, 1 - place.y * 2, 0, 1);
    out.local = corner;
    out.uv = (quad.source.xy + quad.source.zw * corner) / mineAtlasSize;
    out.world = world;
    out.color = quad.color;
    out.kind = quad.kind;
    out.ownLight = quad.ownLight;
    return out;
}

// Premultiplied; light adds and covers nothing.
fragment float4 mineQuadFragment(MineQuadVertex in [[stage_in]],
                                 constant MineFrame &frame [[buffer(0)]],
                                 constant MineLamp *lamps [[buffer(1)]],
                                 texture2d<float> atlas [[texture(0)]],
                                 texture2d<float> covers [[texture(1)]]) {
    float2 p = in.local * 2 - 1;
    if (in.kind < 0.5) {
        float cover = covers.sample(minePaint, in.uv).r;
        if (cover < 0.02) discard_fragment();
        float3 paint = min(atlas.sample(minePaint, in.uv).rgb, float3(cover));
        float3 light = mix(mineLight(in.world, float2(0), frame, lamps) * 1.12 + 0.22, float3(1), in.ownLight);
        return float4(min(paint * light, float3(cover)) * in.color.rgb, cover) * in.color.a;
    }
    if (in.kind > 3.5) return float4(in.color.rgb, 1) * in.color.a;
    float a;
    if (in.kind < 1.5) {
        a = exp(-dot(p, p) * 4) * (1 - smoothstep(0.8, 1.0, length(p)));
    } else if (in.kind < 2.5) {
        a = max(0.0, 1 - abs(p.x) * 9 * (0.3 + abs(p.y))) * max(0.0, 1 - abs(p.y))
          + max(0.0, 1 - abs(p.y) * 9 * (0.3 + abs(p.x))) * max(0.0, 1 - abs(p.x));
    } else {
        float y = in.local.y, t = frame.time;
        float sway = sin(y * 9 + t * 11) * 0.13 * (1 - y) + sin(y * 17 - t * 17) * 0.05 * (1 - y);
        float edge = abs(p.x + sway) / (0.10 + 0.62 * pow(max(y, 0.001), 0.8) * (1 - smoothstep(0.72, 1.0, y) * 0.7));
        a = (1 - smoothstep(0.25, 1.0, edge)) * smoothstep(0.0, 0.22, y);
    }
    return float4(in.color.rgb * a * in.color.a, 0);
}
