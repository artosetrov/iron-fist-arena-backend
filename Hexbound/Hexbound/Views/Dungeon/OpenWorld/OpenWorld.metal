#include <metal_stdlib>
using namespace metal;

// The open world under `OpenWorldView`: one painting, brought to life. Drawn by
// `WorldRenderer`. Positions are world units: 1500 × 2000 over the painting.
//
// ground   map (colour) · mask (r water, g lava, b hex) · relief (r height, g waterfalls)
// folk     whoever walks there and what lies about (`WorldFolk`): frames of `world-folk`
// sprites  fires, snow, spores, embers, smoke, crows: one quad each
//
// The sky is the city's own (`WeatherClock`): its light, rain, ash and fog lie
// on the land too. A clear night leaves the painting as it was painted.
//
// shadow   `open-world-shadow`, a stencil of He Who Remembers (`Omen`): white where his shadow lies.
//          Once in a great while a storm's lightning lights everything but it.

struct WorldFrame {
    float2 camera;      // world point in the middle of the screen
    float2 view;        // screen, pt
    float zoom;         // pt per world unit
    float time;
    float pixels;       // px per pt of the drawable
    float veilCount;
    float4 tint;        // rgb of the light on the ground, flash of the lightning
    float4 fog;         // rgb, thickness (0 on a clear night)
    float4 air;         // rain, ash, hex, clouds (1 = a clear night's)
    float4 wind;        // the clouds' own clock, heat of the lava (1 = a clear night's)
    float4 omen;        // his shadow: middle (world units), width of the stencil, how much shows
};

struct WorldSprite {
    float2 position;    // world units
    float radius;       // world units
    float minRadius;    // pt
    float4 color;       // rgb, strength
    float kind;         // 0 glow, 1 mote, 2 smoke, 3 crow and its shadow, 4 streak, 5 ring, 6 flake
    float flap;
    float angle;
    float squash;       // height as a share of the width
};

constant float2 worldSize = float2(1500, 2000);

constexpr sampler paint(filter::linear, mip_filter::linear, address::clamp_to_edge);
constexpr sampler smoothClamp(filter::linear, address::clamp_to_edge);
constexpr sampler grainWrap(filter::linear, address::repeat);

// Value noise out of a small tiling texture: far cheaper than hashing.
static float noise(texture2d<float> grain, float2 p) {
    float2 i = floor(p), f = p - i;
    f = f * f * (3 - 2 * f);
    return grain.sample(grainWrap, (i + f + 0.5) / 256.0).r;
}

static float clouds(texture2d<float> grain, float2 p) {
    float sum = 0, weight = 0.5;
    for (int i = 0; i < 4; i++) {
        sum += weight * noise(grain, p);
        p = p * 2.03 + 17.1;
        weight *= 0.5;
    }
    return sum;
}

// Slow curls of mist and fog.
static float swirls(texture2d<float> grain, float2 q, float t) {
    return clouds(grain, q * 0.0085 + float2(t * 0.05, -t * 0.018)
                  + clouds(grain, q * 0.006 - float2(t * 0.03, 0)) * 1.6);
}

struct GroundVertex { float4 position [[position]]; };

vertex GroundVertex worldGroundVertex(uint id [[vertex_id]]) {
    float2 corner = float2(id == 1 ? 3 : -1, id == 2 ? 3 : -1);
    return { float4(corner, 0, 1) };
}

fragment float4 worldGroundFragment(GroundVertex in [[stage_in]],
                                    constant WorldFrame &frame [[buffer(0)]],
                                    constant float4 *veils [[buffer(1)]],
                                    texture2d<float> map [[texture(0)]],
                                    texture2d<float> mask [[texture(1)]],
                                    texture2d<float> relief [[texture(2)]],
                                    texture2d<float> grain [[texture(3)]],
                                    texture2d<float> hisShadow [[texture(4)]]) {
    float t = frame.time;
    float2 screen = in.position.xy / frame.pixels;
    float2 p = frame.camera + (screen - frame.view * 0.5) / frame.zoom;

    // Peaks lean away from the middle of the screen, so panning shows their height.
    float2 q = p;
    for (int i = 0; i < 3; i++) {
        float lift = relief.sample(smoothClamp, q / worldSize).r;
        q = frame.camera + (p - frame.camera) * (1 - lift * 0.05);
    }
    float3 stuff = mask.sample(smoothClamp, q / worldSize).rgb;
    float2 land = relief.sample(smoothClamp, q / worldSize).rg;
    float water = stuff.r, lava = stuff.g, hex = stuff.b;
    float fall = land.g * step(0.15, water);

    // Water and lava push the painting around.
    float2 ripple = float2(noise(grain, q * 0.045 + float2(t * 0.5, t * 0.22)),
                           noise(grain, q * 0.045 + float2(-t * 0.35, t * 0.45) + 9)) - 0.5;
    float2 shift = ripple * 7 * water * (1 - fall);
    shift.y += (noise(grain, float2(q.x * 0.12, q.y * 0.035 - t * 2.6)) - 0.5) * 13 * fall;
    shift += (float2(noise(grain, q * 0.05 - float2(0, t * 0.5)),
                     noise(grain, q * 0.05 + float2(4, -t * 0.6))) - 0.5) * 5 * lava;
    float3 ground = map.sample(paint, (q + shift) / worldSize).rgb;

    float glint = smoothstep(0.66, 0.86, noise(grain, float2(q.x * 0.045 + t * 0.35, q.y * 0.13 - t * 0.25)) * 0.6
                             + noise(grain, q * 0.09 + float2(-t * 0.6, t * 0.3)) * 0.45);
    ground += float3(0.42, 0.62, 0.66) * glint * water * (1 - fall) * 0.42;
    float streak = smoothstep(0.55, 0.9, noise(grain, float2(q.x * 0.3, q.y * 0.03 - t * 3.4)));
    ground += float3(0.7, 0.86, 0.86) * streak * fall * 0.42;

    // The sky's light on the land. Rain leaves it dark with a shine, ash leaves it grey.
    float rain = frame.air.x, ash = frame.air.y, curse = frame.air.z, cover = frame.air.w;
    float flash = frame.tint.a, drift = frame.wind.x;
    float grey = dot(ground, float3(0.3, 0.55, 0.15));
    float3 color = ground * frame.tint.rgb;
    if (rain > 0.01) {
        // Wide and soft, and none on the snow: it is bright enough.
        float shine = smoothstep(0.55, 0.95, noise(grain, q * float2(0.03, 0.075) + float2(0, t * 0.2)) * 0.65
                                 + noise(grain, q * float2(0.011, 0.019) + float2(7, -t * 0.05)) * 0.5);
        color = mix(color, color * 0.8 + float3(0.12, 0.16, 0.22) * shine * min(grey, 0.4) * 1.5, rain);
    }
    if (ash > 0.01) {
        float dust = smoothstep(0.45, 0.75, noise(grain, q * 0.04) + 0.4 * noise(grain, q * 0.17));
        color = mix(color, float3(grey) * 0.62 + float3(0.17, 0.17, 0.18), ash * (0.26 + 0.3 * dust));
    }

    // What glows by itself takes no light from the sky.
    float heat = noise(grain, q * 0.035 + float2(t * 0.1, -t * 0.38));
    color += float3(1, 0.36, 0.06) * lava * (0.1 + 0.75 * heat * heat) * frame.wind.y;
    color += float3(0.35, 0.24, 0.05) * lava * smoothstep(0.62, 0.8, noise(grain, q * 0.08 - float2(0, t * 0.8)));
    color += float3(0.42, 0.12, 0.75) * hex * (0.5 + 0.5 * sin(t * 1.5 + noise(grain, q * 0.012) * 7)) * 0.75
             * (1 + 0.6 * curse);
    // The omen: he stands between the lightning and the land, and its light falls
    // everywhere but where his shadow lies. The stencil is 9 wide and 16 tall.
    float shade = 0;
    if (frame.omen.w > 0.001) {
        float2 at = (q - frame.omen.xy) / float2(frame.omen.z, frame.omen.z * 16.0 / 9.0) + 0.5;
        float2 inside = min(at, 1 - at);
        shade = hisShadow.sample(smoothClamp, at).r * frame.omen.w * smoothstep(0.0, 0.02, min(inside.x, inside.y));
    }
    float lit = flash * (1 - shade);
    // Lightning: the dark places light up, the snow is not burnt out.
    color += ground * float3(1.5, 1.8, 2.3) * lit * (1 - 0.75 * min(grey, 1.0)) + float3(0.05, 0.06, 0.09) * lit;
    color *= 1 - 0.6 * shade;

    // Clouds pass over: a shadow on the ground, a veil higher up. The wind drives them.
    color *= 1 - min(0.6, 0.36 * cover)
                 * smoothstep(0.5, 0.72, clouds(grain, p * 0.0026 + float2(drift * 0.013, drift * 0.006)));

    // Fog lies in the low lands; the heights stand out of it.
    float swirl = -1;
    if (frame.fog.a > 0.01) {
        swirl = swirls(grain, q, t);
        float low = 1 - 0.7 * smoothstep(0.25, 0.8, land.r);
        // In shreds, and never so thick that the roads are lost.
        float thick = frame.fog.a * smoothstep(0.44, 0.8, swirl + 0.06 * frame.fog.a) * low;
        color = mix(color, frame.fog.rgb * (0.65 + 0.7 * swirl) + float3(0, 0.06, 0) * curse,
                    clamp(thick * 0.7, 0.0, 0.66));
    }

    // Mist over the lands that are still closed. High places stand out of it.
    float veil = 0;
    for (int i = 0; i < int(frame.veilCount); i++) {
        float4 v = veils[i];
        float2 away = (q - v.xy) / float2(v.z, v.z * 0.8);
        float d = length(away);
        if (d > 1.5 || v.w <= 0) { continue; }
        d += (noise(grain, q * 0.011 + float(i) * 3) - 0.5) * 0.5;
        veil = max(veil, (1 - smoothstep(0.45, 1.15, d)) * v.w);
    }
    if (veil > 0) {
        if (swirl < 0) { swirl = swirls(grain, q, t); }
        float thick = veil * smoothstep(0.34, 0.86, swirl + 0.16) * (1 - 0.62 * smoothstep(0.25, 0.8, land.r));
        float pale = dot(color, float3(0.3, 0.55, 0.15));
        color = mix(color, mix(float3(pale), color, 0.78) * 0.86, veil * 0.7);
        color = mix(color, float3(0.36, 0.40, 0.45) * frame.tint.rgb * (0.62 + 0.6 * swirl), thick * 0.5);
    }

    float2 high = frame.camera + (p - frame.camera) * 0.8;
    float cloud = smoothstep(0.56, 0.86, clouds(grain, high * float2(0.0036, 0.0058) + float2(drift * 0.018, drift * 0.007) + 31));
    color = mix(color, float3(0.34, 0.38, 0.43) * frame.tint.rgb + float3(0.2, 0.22, 0.27) * lit,
                min(0.7, cloud * mix(0.46, 0.2, smoothstep(0.5, 1.0, frame.zoom)) * cover));

    // A soft shade at the very edge. The camera never goes past it.
    float2 rim = min(p, worldSize - p);
    float dark = 1 - smoothstep(0.0, 46.0, min(rim.x, rim.y) + (clouds(grain, p * 0.012 + float2(t * 0.05, 0)) - 0.5) * 24);
    color = mix(color, float3(0.045, 0.06, 0.075), dark * 0.6);
    return float4(color, 1);
}

struct SpriteVertex {
    float4 position [[position]];
    float2 local;
    float4 color [[flat]];
    float kind [[flat]];
    float flap [[flat]];
};

vertex SpriteVertex worldSpriteVertex(uint id [[vertex_id]], uint index [[instance_id]],
                                      constant WorldFrame &frame [[buffer(0)]],
                                      constant WorldSprite *sprites [[buffer(1)]]) {
    WorldSprite sprite = sprites[index];
    float2 local = float2(id & 1 ? 1 : -1, id & 2 ? 1 : -1);
    float radius = max(sprite.radius * frame.zoom, sprite.minRadius);
    float2 arm = local * float2(radius, radius * sprite.squash);
    float c = cos(sprite.angle), s = sin(sprite.angle);
    float2 screen = (sprite.position - frame.camera) * frame.zoom + frame.view * 0.5
                    + float2(arm.x * c - arm.y * s, arm.x * s + arm.y * c);
    SpriteVertex out;
    out.position = float4(screen.x / frame.view.x * 2 - 1, 1 - screen.y / frame.view.y * 2, 0, 1);
    out.local = local;
    out.color = sprite.color;
    out.kind = sprite.kind;
    out.flap = sprite.flap;
    return out;
}

// Premultiplied: alpha 0 adds light, alpha 1 covers.
fragment float4 worldSpriteFragment(SpriteVertex in [[stage_in]]) {
    float r = length(in.local);
    float3 rgb = in.color.rgb;
    float strength = in.color.a;
    if (in.kind < 0.5) { return float4(rgb * strength * max(0.0, 1 - r), 0); }
    if (in.kind < 1.5) { return float4(rgb * strength * (1 - smoothstep(0.7, 1.0, r)), 0); }
    if (in.kind < 2.5) {
        float a = strength * max(0.0, 1 - r);
        return float4(rgb * a, a);
    }
    if (in.kind < 3.5) {
        // A crow from above, flying right: a body and two swept wings.
        float span = 0.25 + 0.7 * abs(in.flap);
        float wing = abs(in.local.y) / span;
        float middle = 0.12 - 0.55 * wing;
        float chord = 0.3 * (1 - wing);
        float body = length(in.local / float2(0.75, 0.13));
        float a = max(step(wing, 1.0) * (1 - smoothstep(chord * 0.8, chord, abs(in.local.x - middle))),
                      1 - smoothstep(0.85, 1.0, body)) * strength;
        return float4(rgb * a, a);
    }
    if (in.kind < 4.5) {
        // A streak of rain, a limb of lightning: bright in the middle of its length.
        float a = strength * (1 - abs(in.local.x)) * (1 - smoothstep(0.4, 1.0, abs(in.local.y)));
        return float4(rgb * a, a);
    }
    if (in.kind < 5.5) {
        // A ring where a drop fell.
        float a = strength * (1 - smoothstep(0.0, 0.3, abs(r - 0.7)));
        return float4(rgb * a, a);
    }
    // A flake of ash.
    float a = strength * (1 - smoothstep(0.7, 1.0, max(abs(in.local.x), abs(in.local.y))));
    return float4(rgb * a, a);
}

// MARK: - Whoever walks there

// Mirrors `FolkSprite` in WorldFolk.swift.
struct FolkSprite {
    float2 position;    // the middle, world units
    float2 half_;       // half its width and height, world units
    float4 source;      // on the page, px: x, y, width, height; a width below 0 turns it round
    float4 color;       // rgb, strength
    float kind;         // 0 picture, 1 soft blot, 2 dot, 3 glow, 4 ring on the water
    float angle;
    float2 spare;
};

struct FolkVertex {
    float4 position [[position]];
    float2 local;
    float2 uv;
    float4 color [[flat]];
    float4 light [[flat]];
    float kind [[flat]];
};

vertex FolkVertex worldFolkVertex(uint id [[vertex_id]], uint index [[instance_id]],
                                  constant WorldFrame &frame [[buffer(0)]],
                                  constant FolkSprite *sprites [[buffer(1)]],
                                  constant float2 &page [[buffer(2)]]) {
    FolkSprite sprite = sprites[index];
    float2 local = float2(id & 1 ? 1 : -1, id & 2 ? 1 : -1);
    float2 arm = local * sprite.half_ * frame.zoom;
    float c = cos(sprite.angle), s = sin(sprite.angle);
    float2 screen = (sprite.position - frame.camera) * frame.zoom + frame.view * 0.5
                    + float2(arm.x * c - arm.y * s, arm.x * s + arm.y * c);
    float2 side = local * 0.5 + 0.5;
    if (sprite.source.z < 0) { side.x = 1 - side.x; }
    FolkVertex out;
    out.position = float4(screen.x / frame.view.x * 2 - 1, 1 - screen.y / frame.view.y * 2, 0, 1);
    out.local = local;
    out.uv = (sprite.source.xy + side * abs(sprite.source.zw)) / page;
    out.color = sprite.color;
    // The light the land lies in, and the lightning: 1 on a clear night.
    out.light = float4(frame.tint.rgb * (1 + 1.2 * frame.tint.a), 0);
    out.kind = sprite.kind;
    return out;
}

// Premultiplied: alpha 0 adds light, alpha 1 covers.
fragment float4 worldFolkFragment(FolkVertex in [[stage_in]], texture2d<float> page [[texture(0)]]) {
    // Sampled before any branch: the small copies need the neighbours. A shade sharper than
    // the plain choice, or thin limbs melt at the everyday zoom.
    float4 picture = page.sample(paint, in.uv, bias(-0.4));
    float r = length(in.local);
    float strength = in.color.a;
    if (in.kind < 0.5) { return float4(picture.rgb * in.light.rgb, picture.a) * strength; }
    if (in.kind < 1.5) {
        float a = strength * max(0.0, 1 - r);
        return float4(in.color.rgb * a, a);
    }
    if (in.kind < 2.5) {
        float a = strength * (1 - smoothstep(0.7, 1.0, r));
        return float4(in.color.rgb * in.light.rgb * a, a);
    }
    if (in.kind < 3.5) {
        float glow = max(0.0, 1 - r);
        return float4(in.color.rgb * strength * glow * glow, 0);
    }
    float a = strength * (1 - smoothstep(0.0, 0.09, abs(r - 0.9)));
    return float4(in.color.rgb * a, a);
}
