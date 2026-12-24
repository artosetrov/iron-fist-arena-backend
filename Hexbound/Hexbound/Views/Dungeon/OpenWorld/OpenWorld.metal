#include <metal_stdlib>
using namespace metal;

// The open world under `OpenWorldView`: one painting, brought to life. Drawn by
// `WorldRenderer`. Positions are world units: 1500 × 2000 over the painting.
//
// ground   map (colour) · mask (r water, g lava, b hex) · relief (r height, g waterfalls)
// sprites  fires, snow, spores, embers, smoke, crows: one quad each

struct WorldFrame {
    float2 camera;      // world point in the middle of the screen
    float2 view;        // screen, pt
    float zoom;         // pt per world unit
    float time;
    float pixels;       // px per pt of the drawable
    float veilCount;
};

struct WorldSprite {
    float2 position;    // world units
    float radius;       // world units
    float minRadius;    // pt
    float4 color;       // rgb, strength
    float kind;         // 0 glow, 1 mote, 2 smoke, 3 crow, 4 crow's shadow
    float flap;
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
                                    texture2d<float> grain [[texture(3)]]) {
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
    float3 color = map.sample(paint, (q + shift) / worldSize).rgb;

    float glint = smoothstep(0.66, 0.86, noise(grain, float2(q.x * 0.045 + t * 0.35, q.y * 0.13 - t * 0.25)) * 0.6
                             + noise(grain, q * 0.09 + float2(-t * 0.6, t * 0.3)) * 0.45);
    color += float3(0.42, 0.62, 0.66) * glint * water * (1 - fall) * 0.42;
    float streak = smoothstep(0.55, 0.9, noise(grain, float2(q.x * 0.3, q.y * 0.03 - t * 3.4)));
    color += float3(0.7, 0.86, 0.86) * streak * fall * 0.42;

    float heat = noise(grain, q * 0.035 + float2(t * 0.1, -t * 0.38));
    color += float3(1, 0.36, 0.06) * lava * (0.1 + 0.75 * heat * heat);
    color += float3(0.35, 0.24, 0.05) * lava * smoothstep(0.62, 0.8, noise(grain, q * 0.08 - float2(0, t * 0.8)));
    color += float3(0.42, 0.12, 0.75) * hex * (0.5 + 0.5 * sin(t * 1.5 + noise(grain, q * 0.012) * 7)) * 0.75;

    // Clouds pass over: a shadow on the ground, a veil higher up.
    color *= 1 - 0.36 * smoothstep(0.5, 0.72, clouds(grain, p * 0.0026 + float2(t * 0.013, t * 0.006)));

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
        float swirl = clouds(grain, q * 0.0085 + float2(t * 0.05, -t * 0.018)
                             + clouds(grain, q * 0.006 - float2(t * 0.03, 0)) * 1.6);
        float thick = veil * smoothstep(0.34, 0.86, swirl + 0.16) * (1 - 0.62 * smoothstep(0.25, 0.8, land.r));
        float grey = dot(color, float3(0.3, 0.55, 0.15));
        color = mix(color, mix(float3(grey), color, 0.78) * 0.86, veil * 0.7);
        color = mix(color, float3(0.36, 0.40, 0.45) * (0.62 + 0.6 * swirl), thick * 0.5);
    }

    float2 high = frame.camera + (p - frame.camera) * 0.8;
    float cloud = smoothstep(0.56, 0.86, clouds(grain, high * float2(0.0036, 0.0058) + float2(t * 0.018, t * 0.007) + 31));
    color = mix(color, float3(0.34, 0.38, 0.43), cloud * mix(0.46, 0.2, smoothstep(0.5, 1.0, frame.zoom)));

    // The edges of the known world drown in the dark. The top is the city wall.
    float edge = min(p.x, worldSize.x - p.x);
    if (p.y > worldSize.y * 0.5) { edge = min(edge, worldSize.y - p.y); }
    else { edge = min(edge, p.y + 300); }
    float dark = 1 - smoothstep(0.0, 110.0, edge + (clouds(grain, p * 0.012 + float2(t * 0.05, 0)) - 0.5) * 110);
    color = mix(color, float3(0.045, 0.06, 0.075), dark * 0.92);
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
    float2 screen = (sprite.position - frame.camera) * frame.zoom + frame.view * 0.5 + local * radius;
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
