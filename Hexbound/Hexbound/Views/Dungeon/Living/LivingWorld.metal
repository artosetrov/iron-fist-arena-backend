#include <metal_stdlib>
using namespace metal;

// The living dungeons under `LivingDungeonView`, drawn by `LivingRenderer` from the numbers the world
// scripts write down (Resources/LivingWorlds/host.js). The structs below ARE that format: 268 floats for a
// relief, 164 for a boss, 44 for the last pass, 16 for a sprite. Change the script and the shader together.
//
// relief   a painting with a height map: it leans with the camera, burns, flows, sways and takes light
// boss     a painted figure bent by a few joints; can burn, rise out of the floor, come in pieces
// sprites  everything small
// post     the whole picture through one glass: heat, waves, frost, eyelids, flash, vignette

constexpr sampler livingPaint(filter::linear, mip_filter::linear, address::clamp_to_edge);
constexpr sampler livingSheet(filter::linear, address::clamp_to_edge);
constexpr sampler livingGrain(filter::linear, address::repeat);

constant float livingFocal = 900;      // F in host.js
constant float livingSlices = 64;      // LivingRenderer.slices: every relief has its own thin slice of depth

struct LivingRelief {
    float4 box;          // frame of the painting in the world: x, y, width, height
    float4 rest;         // a room keeps its drawing at this distance: x, y, height, on
    float4 camera;       // x, y, height; reach of the relief
    float4 view;         // screen in pt; tilt
    float4 state;        // height of its middle, time, sway, wake
    float4 fire;         // emit, boil, mist, haze
    float4 kind;         // -, order of waking, glow of the liquid, -
    float4 ambient;      // rgb; number of lights
    float4 torch;        // x, y, height, radius
    float4 torchColor;   // rgb; steps of its shadow
    float4 flow;         // direction, speed, strength
    float4 flowScale;    // across, along, glint; number of joints
    float4 flowColor;    // rgb; number of parts
    float4 fog;
    float4 under;
    float4 ring;         // centre of a ring of lights; soft edge of a painting
    float4 revealLine;
    float4 reveal;       // how far, width of the edge, ragged, on
    float4 revealColor;
    float4 touch;        // what the finger lights up
    float4 hole;
    float4 lidA;
    float4 lidB;
    float4 lights[10];
    float4 lightColors[10];
    float4 joints[8];
    float4 moves[8];
    float4 seeds[8];     // two points in each
};

struct LivingBoss {
    float4 box;          // on the screen, pt
    float4 view;         // screen in pt, time, silhouette
    float4 state;        // -, burnt, hit, height of his feet in the room
    float4 more;         // ghost, flame, floor he rises from, number of parts
    float4 light;        // rgb; number of joints
    float4 rim;
    float4 eye;
    float4 fireColor;
    float4 burnColor;
    float4 floorColor;
    float4 darkColor;
    float4 cover;        // from the screen to the painting of the room
    float4 rimSide;
    float4 joints[10];
    float4 moves[10];
    float4 seeds[8];
};

struct LivingPart {
    float4 shift;        // x, y, turn, size
    float4 place;        // its own middle; index, -1 for the whole thing; how much of it is there
};

struct LivingGlass {
    float4 waves[3];     // x, y, radius, strength
    float4 flash;
    float4 rays;         // x, y, strength, how many
    float4 rayColor;     // rgb; time
    float4 lift;         // rgb; darkness
    float4 gain;         // rgb; vignette
    float4 tone;         // saturation, blood, eyelid, frost
    float4 air;          // heat, turn; screen in pt
    float4 slash;        // direction, offset, strength
};

struct LivingSprite {
    float4 frame;        // middle and size, pt
    float4 cut;          // corners in the sheet
    float4 color;
    float4 turn;         // angle; the colour at its far end
};

// smoothstep that may run backwards
static float ramp(float a, float b, float x) {
    float t = saturate((x - a) / (b - a));
    return t * t * (3 - 2 * t);
}
static float2 ramp(float2 a, float2 b, float2 x) {
    float2 t = saturate((x - a) / (b - a));
    return t * t * (3 - 2 * t);
}

static float4 grainAt(texture2d<float> grain, float2 p) {
    float2 i = floor(p), f = p - i;
    f = f * f * (3 - 2 * f);
    return grain.sample(livingGrain, (i + f + 0.5) / 256.0, level(0));
}
static float noise(texture2d<float> grain, float2 p) { return grainAt(grain, p).r; }
static float2 noise2(texture2d<float> grain, float2 p) { return grainAt(grain, p).gb; }
static float clouds(texture2d<float> grain, float2 p) {
    return noise(grain, p) * 0.5 + noise(grain, p * 2.03 + 7.1) * 0.27
        + noise(grain, p * 4.1 + 3.7) * 0.15 + noise(grain, p * 8.3 + 1.3) * 0.08;
}

static float2 seed(constant float4 *seeds, int i) { return i % 2 == 0 ? seeds[i / 2].xy : seeds[i / 2].zw; }
static float2 turned(float2 p, float angle) {
    float c = cos(angle), s = sin(angle);
    return float2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// MARK: - Relief

struct LivingReliefPoint {
    float4 position [[position]];
    float2 uv;
    float3 world;
};

// grid: cells across, cells down, number of this relief in the frame
vertex LivingReliefPoint livingReliefVertex(uint id [[vertex_id]],
                                            constant LivingRelief &u [[buffer(0)]],
                                            constant LivingPart &part [[buffer(1)]],
                                            constant float4 &grid [[buffer(2)]],
                                            texture2d<float> data [[texture(1)]]) {
    uint across = uint(grid.x) + 1;
    float2 a = float2(id % across, id / across) / grid.xy;
    float h0 = u.state.x;
    float h = h0 + (data.sample(livingSheet, a, level(0)).b - 0.5) * u.camera.w;
    float2 p = u.box.xy + a * u.box.zw;
    // The giant below moves: joints with their reach; shift, turn and lift.
    for (int i = 0; i < int(u.flowScale.w); i++) {
        float2 e = (a - u.joints[i].xy) * float2(1, u.box.w / u.box.z);
        float q = exp(-dot(e, e) / (u.joints[i].z * u.joints[i].z));
        p += u.box.z * q * (u.moves[i].xy + float2(-e.y, e.x) * u.moves[i].z);
        h += q * u.moves[i].w;
    }
    float size = part.shift.w > 0 ? part.shift.w : 1;
    float2 w = part.place.xy + turned(p - part.place.xy, part.shift.z) * size + part.shift.xy;
    float k = livingFocal / (u.camera.z - h);
    float2 q = (w - u.camera.xy) * k;
    if (u.rest.w > 0.5) {
        q = (w - u.rest.xy) * (livingFocal / u.rest.z) * ((u.rest.z - h) / (u.camera.z - h)) - (u.camera.xy - u.rest.xy) * k;
    }
    q += u.view.zw * h * k;
    LivingReliefPoint out;
    float depth = clamp(0.5 - (h - h0) * 0.0007, 0.02, 0.98);
    out.position = float4(q / u.view.xy * float2(2, -2), (livingSlices - 1 - grid.z + depth) / livingSlices, 1);
    out.uv = a;
    out.world = float3(p, h);
    return out;
}

fragment float4 livingReliefFragment(LivingReliefPoint in [[stage_in]],
                                     constant LivingRelief &u [[buffer(0)]],
                                     constant LivingPart &part [[buffer(1)]],
                                     texture2d<float> picture [[texture(0)]],
                                     texture2d<float> data [[texture(1)]],
                                     texture2d<float> mask [[texture(2)]],
                                     texture2d<float> grain [[texture(3)]]) {
    float2 uv = in.uv, P = in.world.xy;
    float t = u.state.y;
    int piece = int(part.place.z);
    if (piece >= 0) {
        float best = 1e9;
        int k = -1;
        for (int i = 0; i < int(u.flowColor.w); i++) {
            float q = length(P - seed(u.seeds, i)) + (noise(grain, P * 0.16) - 0.5) * 9;
            if (q < best) { best = q; k = i; }
        }
        if (k != piece) { discard_fragment(); return float4(0); }
    }
    float3 m = mask.sample(livingSheet, uv, level(0)).rgb;

    // A way that grows from one shore to the other.
    float grown = 0;
    if (u.reveal.w > 0.5) {
        float s = dot(P - u.revealLine.xy, u.revealLine.zw)
            + (noise(grain, P * 0.045) * 0.6 + noise(grain, P * 0.13 + 4) * 0.4 - 0.5) * u.reveal.z;
        if (s > u.reveal.x) { discard_fragment(); return float4(0); }
        grown = ramp(u.reveal.x - u.reveal.y, u.reveal.x, s);
    }
    // Hanging things swing.
    float phase = P.x * 0.045 + P.y * 0.018;
    float2 d = float2(sin(t * 1.15 + phase) + 0.45 * sin(t * 2.7 + phase * 1.9), 0.25 * sin(t * 1.6 + phase * 1.3)) * m.b * u.state.z;
    // Flames lick.
    d += (noise2(grain, float2(P.x * 0.3, P.y * 0.2 + t * 4.6)) - 0.5) * float2(4.5, 8) * m.r * u.fire.x * u.fire.y;
    // Water, sand and souls run.
    float2 along = u.flow.xy, across = float2(-along.y, along.x);
    float2 fq = float2(dot(P, across) * u.flowScale.x, dot(P, along) * u.flowScale.y - t * u.flow.z);
    float2 fn = noise2(grain, fq) - 0.5;
    d += (along * fn.x + across * fn.y * 0.55) * u.flow.w * m.g;
    float2 at = uv + d / u.box.zw;

    // Two eyelids of stone: the upper half slides up, the lower half down, and what lies below looks out.
    float lidAlpha = 1, lidGlow = 0;
    if (u.lidA.w > 0.5) {
        float q = (uv.x - u.lidA.y) / u.lidA.z, b = 1 - q * q;
        if (b <= 0) { discard_fragment(); return float4(0); }
        float ragged = (noise(grain, float2(uv.x * 46, 2)) - 0.5) * 0.016 * b;
        float ys = u.lidB.x + u.lidB.y * b, yt = u.lidB.x - u.lidB.z * b, yb = u.lidB.x + u.lidB.w * b;
        float yu = mix(ys, yt, u.lidA.x) + ragged * u.lidA.x, yl = mix(ys, yb, u.lidA.x) + ragged * u.lidA.x;
        if (uv.y < yt || uv.y > yb) { discard_fragment(); return float4(0); }
        bool isUpper = uv.y < 0.5 * (yu + yl);
        float e = isUpper ? yu - uv.y : uv.y - yl;
        lidAlpha = ramp(-0.001, 0.006, e + (u.lidA.x < 0.004 ? 0.01 : 0));
        if (lidAlpha <= 0) { discard_fragment(); return float4(0); }
        at.y += isUpper ? ys - yu : ys - yl;
        lidGlow = exp(-e * 48) * min(1.0, u.lidA.x * 7) * 0.7;
        lidAlpha *= ramp(0.0, 0.02, min(uv.y - yt, yb - uv.y));
    }
    float4 c = picture.sample(livingPaint, at) * lidAlpha;
    // A painting that is smaller than the screen for a moment ends in the dark, not with a cut.
    if (u.ring.z > 0) {
        float2 e = ramp(float2(0), float2(1), min(uv, 1 - uv) / u.ring.zw);
        c *= e.x * e.y;
    }
    if (c.a < 0.012) { discard_fragment(); return float4(0); }
    if (u.hole.w > 0) {
        float q = length(P - u.hole.xy) + (noise(grain, P * 0.05) - 0.5) * 46 + (noise(grain, P * 0.17) - 0.5) * 18;
        c *= 1 - ramp(u.hole.z, u.hole.z * 0.5, q) * u.hole.w;
    }
    // The other way round: only what lies inside a ragged circle is there, with a hot rim.
    if (u.hole.w < 0) {
        float q = length((P - u.hole.xy) * float2(1.12, 0.8)) + (noise(grain, P * 0.012) - 0.5) * 170
            + (noise(grain, P * 0.03) - 0.5) * 70 + (abs(noise(grain, P * 0.055) - 0.5) - 0.25) * 46;
        c *= ramp(u.hole.z, u.hole.z - 9, q);
        if (c.a < 0.012) { discard_fragment(); return float4(0); }
        lidGlow = ramp(u.hole.z - 30, u.hole.z - 4, q) * 0.8;
    }

    float3 slope = data.sample(livingSheet, at, level(0)).rgb;
    float2 nn = slope.rg * 2 - 1;
    nn += (noise2(grain, fq * 1.7 + 3) - 0.5) * m.g * 0.5;
    float3 normal = normalize(float3(nn * 1.2, sqrt(max(0.06, 1 - dot(nn, nn)))));
    float3 light = u.ambient.rgb * (0.8 + 0.35 * -normal.y + 0.12 * normal.z);
    for (int i = 0; i < int(u.ambient.w); i++) {
        float3 e = u.lights[i].xyz - in.world;
        float q = length(e), a = max(0.0, 1 - q / u.lights[i].w);
        light += u.lightColors[i].rgb * (a * a) * (max(dot(normal, e) / q, 0.0) * 0.95 + 0.22);
    }
    float near = 0;
    if (u.torch.w > 0) {
        float3 e = u.torch.xyz - in.world;
        float q = length(e), a = max(0.0, 1 - q / u.torch.w);
        a *= a;
        near = a;
        if (a > 0.004) {
            // Its shadow: a walk towards the flame over the height map.
            float shade = 1, jitter = grain.sample(livingGrain, in.position.xy / 256.0, level(0)).a;
            int steps = int(u.torchColor.w);
            for (int i = 0; i < steps; i++) {
                float k = 0.03 + (float(i) + jitter) / float(steps) * 0.9;
                float3 s = in.world + e * k;
                float ground = u.state.x + (data.sample(livingSheet, (s.xy - u.box.xy) / u.box.zw, level(0)).b - 0.5) * u.camera.w;
                shade = min(shade, 1 - ramp(2.0, 12.0, ground - s.z) * (1 - k * 0.5));
            }
            light += u.torchColor.rgb * a * (max(dot(normal, e) / q, 0.0) * 1.05 + 0.14) * shade;
            light = max(light, u.ambient.rgb * 0.06);
        }
    }
    float3 color = c.rgb * light;
    // Cliffs catch the light from below.
    color += c.rgb * u.under.rgb * ramp(0.45, 1.0, uv.y) * max(0.0, nn.y * 0.9 + 0.3);
    // Running light on liquids.
    float glint = ramp(0.5, 0.95, noise(grain, fq * float2(1.1, 0.9) + float2(0, t * 0.2)) * 0.6 + noise(grain, fq * 2.3 + 5) * 0.45);
    color += u.flowColor.rgb * glint * m.g * u.flowScale.z * (0.35 + dot(light, float3(0.33))) * c.a;
    color = mix(color, c.rgb * u.kind.z * (0.75 + 0.35 * noise(grain, fq * 0.7)),
                m.g * step(0.01, u.kind.z) * (0.35 + 0.65 * u.state.w));
    // Painted fire: each flame wakes at its own moment.
    int order = int(u.kind.y);
    float moment = order == 1 ? 1 - slope.b * 1.6
        : order == 2 ? fract(atan2(P.y - u.ring.y, P.x - u.ring.x) / 6.2832 + 0.75)
        : clamp((noise(grain, P * 0.017 + 3) - 0.5) * 1.5 + 0.5, 0.0, 1.0);
    float on = ramp(moment, moment + 0.1, u.state.w * 1.12);
    on = max(on, clamp(near * u.touch.w * 1.6, 0.0, 1.0));
    float flicker = 0.84 + 0.34 * noise(grain, float2(t * 6.5 + moment * 40, moment * 9));
    float3 flame = c.rgb * (0.95 + 0.5 * flicker) * mix(float3(1), c.rgb / max(0.05, max(c.r, max(c.g, c.b))), 0.75);
    flame *= 1 + near * u.touch.w * 0.7;
    color = mix(color, mix(c.rgb * light * 0.32, flame, on), clamp(m.r * 1.15 * u.fire.x, 0.0, 1.0));
    color += u.touch.rgb * c.rgb * near * 2;
    color += float3(1.5, 0.5, 0.1) * lidGlow * c.a * (0.4 + dot(c.rgb, float3(0.8)));
    color = mix(color, u.revealColor.rgb * (0.55 + 0.7 * dot(c.rgb, float3(0.4, 0.4, 0.2))) * c.a, grown);
    // Mist crawls over the floor and swallows the cliffs.
    float f = clouds(grain, P * 0.011 + float2(t * 0.045, -t * 0.012));
    float low = u.fire.z * ramp(0.42, 0.8, f) * (1 - m.r);
    color = mix(color, u.fog.rgb * c.a * (0.5 + dot(light, float3(0.3))), low * 0.62);
    float haze = u.fire.w * ramp(0.76, 1.02, uv.y) * (0.35 + 0.9 * f);
    color = mix(color, u.fog.rgb * c.a * 0.55, clamp(haze, 0.0, 0.92));
    // Bright places keep their drawing: a soft shoulder instead of a hard cut at white.
    float top = max(color.r, max(color.g, color.b));
    if (top > 0.76) color *= (0.76 + 0.24 * (1 - exp((0.76 - top) * 3.4))) / top;
    return float4(color, c.a) * part.place.w;
}

// MARK: - Boss

struct LivingBossPoint {
    float4 position [[position]];
    float2 uv;
    float2 screen;
};

vertex LivingBossPoint livingBossVertex(uint id [[vertex_id]],
                                        constant LivingBoss &u [[buffer(0)]],
                                        constant LivingPart &part [[buffer(1)]],
                                        constant float4 &grid [[buffer(2)]]) {
    uint across = uint(grid.x) + 1;
    float2 a = float2(id % across, id / across) / grid.xy, f = 0;
    for (int i = 0; i < int(u.light.w); i++) {
        float2 e = a - u.joints[i].xy;
        float w = exp(-dot(e, e) / (u.joints[i].z * u.joints[i].z));
        f += w * (u.moves[i].xy + float2(-e.y, e.x) * u.moves[i].z);
    }
    float2 p = part.place.xy + turned(a + f - part.place.xy, part.shift.z) + part.shift.xy;
    LivingBossPoint out;
    out.screen = u.box.xy + p * u.box.zw;
    out.position = float4(out.screen / u.view.xy * float2(2, -2) + float2(-1, 1), 0, 1);
    out.uv = a;
    return out;
}

fragment float4 livingBossFragment(LivingBossPoint in [[stage_in]],
                                   constant LivingBoss &u [[buffer(0)]],
                                   constant LivingPart &part [[buffer(1)]],
                                   texture2d<float> picture [[texture(0)]],
                                   texture2d<float> mask [[texture(1)]],
                                   texture2d<float> room [[texture(2)]],
                                   texture2d<float> grain [[texture(3)]]) {
    float2 uv = in.uv, sc = in.screen;
    float t = u.view.z, dark = u.view.w, alpha = part.place.w;
    int piece = int(part.place.z);
    if (piece >= 0) {
        float best = 1e9;
        int k = -1;
        for (int i = 0; i < int(u.more.w); i++) {
            float q = length(uv - seed(u.seeds, i)) + (noise(grain, uv * 26) - 0.5) * 0.04;
            if (q < best) { best = q; k = i; }
        }
        if (k != piece) { discard_fragment(); return float4(0); }
    }
    // The floor he comes out of.
    float edgeGlow = 0;
    if (u.more.z > 0) {
        float e = sc.y - u.more.z + (noise(grain, float2(sc.x * 0.06, t * 1.6)) - 0.5) * 9;
        if (e > 0) { discard_fragment(); return float4(0); }
        edgeGlow = ramp(-34.0, 0.0, e);
    }
    float3 m = mask.sample(livingPaint, uv).rgb;
    float2 d = float2(sin(t * 1.7 + uv.y * 9 + uv.x * 3) + 0.5 * sin(t * 3.1 + uv.y * 17), 0.35 * sin(t * 2.1 + uv.x * 11))
        * 0.0075 * m.b * (0.5 + uv.y);
    d += (noise2(grain, float2(uv.x * 9, uv.y * 7 + t * 0.9)) - 0.5) * float2(0.035, 0.045) * m.g;
    d += (noise2(grain, float2(uv.x * 22, uv.y * 15 + t * 4)) - 0.5) * float2(0.016, 0.03) * m.r * u.more.y;
    float2 at = uv + d;
    float4 c = picture.sample(livingPaint, at);
    float a = c.a * alpha;
    a *= mix(1.0, 0.62 + 0.38 * noise(grain, float2(uv.x * 7, uv.y * 6 + t * 0.8)), m.g * 0.8);
    // Something in the room stands before him.
    if (u.state.w < 1) {
        float2 r = (sc + u.cover.xy) * u.cover.zw;
        a *= 1 - ramp(0.055, 0.1, room.sample(livingSheet, r, level(0)).b - u.state.w);
    }
    if (u.state.y > 0) {
        float q = clouds(grain, uv * 9) * 0.72 + uv.y * 0.34, e = u.state.y * 1.25;
        a *= ramp(e - 0.03, e, q);
        c.rgb = mix(c.rgb * (1 - ramp(e + 0.4, e + 0.1, q) * 0.85), u.burnColor.rgb * c.a, ramp(e + 0.13, e, q));
    }
    if (a < 0.01) { discard_fragment(); return float4(0); }
    float edge = clamp(c.a - picture.sample(livingPaint, at + u.rimSide.xy).a, 0.0, 1.0);
    float3 color = c.rgb * u.light.rgb + u.rim.rgb * edge * c.a;
    // In the dark he keeps his drawing.
    float3 shape = (u.darkColor.rgb * (0.45 + 1.25 * dot(c.rgb / max(c.a, 0.02), float3(0.35, 0.5, 0.15))) + float3(0.012, 0.012, 0.02)) * c.a
        + u.rim.rgb * edge * 0.55 * c.a;
    color = mix(color, shape, dark);
    color += u.floorColor.rgb * edgeGlow * edgeGlow * c.a;
    float flicker = 0.8 + 0.4 * noise(grain, float2(t * 7, uv.x * 30));
    color = mix(color, c.rgb * u.fireColor.rgb * flicker * 1.5, clamp(m.r * u.more.y, 0.0, 1.0) * (1 - dark));
    color += u.eye.rgb * m.r * c.a * flicker;
    color = mix(color, float3(0.75, 1, 0.95) * dot(c.rgb, float3(0.4)) * 1.6, u.more.x);
    color += u.state.z * c.a * float3(1, 0.86, 0.7);
    float top = max(color.r, max(color.g, color.b));
    if (top > 0.8) color *= (0.8 + 0.2 * (1 - exp((0.8 - top) * 3.6))) / top;
    return float4(color * alpha * (a / max(c.a * alpha, 0.001)), a * (1 - 0.6 * u.more.x));
}

// MARK: - Sprites

struct LivingSpritePoint {
    float4 position [[position]];
    float2 uv;
    float4 color;
};

vertex LivingSpritePoint livingSpriteVertex(uint corner [[vertex_id]],
                                            uint index [[instance_id]],
                                            const device LivingSprite *sprites [[buffer(0)]],
                                            constant float2 &view [[buffer(1)]]) {
    LivingSprite s = sprites[index];
    float2 k = float2(corner & 1, corner >> 1);
    float2 p = s.frame.xy + turned((k - 0.5) * s.frame.zw, s.turn.x);
    LivingSpritePoint out;
    out.position = float4(p / view * float2(2, -2) + float2(-1, 1), 0, 1);
    out.uv = mix(s.cut.xy, s.cut.zw, k);
    out.color = float4(mix(s.color.rgb, s.turn.yzw, k.x), s.color.a);
    return out;
}

// add: 1 = light on light, 0 = a picture over a picture
fragment float4 livingSpriteFragment(LivingSpritePoint in [[stage_in]],
                                     constant float &add [[buffer(0)]],
                                     texture2d<float> sheet [[texture(0)]]) {
    float4 c = sheet.sample(livingPaint, in.uv);
    return float4(c.rgb * in.color.rgb * in.color.a, c.a * in.color.a * (1 - add));
}

// MARK: - The last pass

struct LivingGlassPoint {
    float4 position [[position]];
    float2 uv;           // y up, like the script counts it
};

vertex LivingGlassPoint livingGlassVertex(uint id [[vertex_id]]) {
    float2 corner = float2(id == 1 ? 3 : -1, id == 2 ? 3 : -1);
    return { float4(corner, 0, 1), corner * 0.5 + 0.5 };
}

fragment float4 livingGlassFragment(LivingGlassPoint in [[stage_in]],
                                    constant LivingGlass &u [[buffer(0)]],
                                    texture2d<float> scene [[texture(0)]],
                                    texture2d<float> grain [[texture(3)]]) {
    float2 uv = in.uv, at = uv, V = u.air.zw;
    float2 p = float2(uv.x, 1 - uv.y) * V;
    float t = u.rayColor.w, glow = 0;
    if (u.air.y != 0) {
        // The whole picture turns; it grows as much as it must to keep the corners filled.
        float2 side = float2(V.x / V.y, 1), e = (uv - 0.5) * side;
        e = turned(e, u.air.y) / (abs(cos(u.air.y)) + V.y / V.x * abs(sin(u.air.y)));
        at = e / side + 0.5;
    }
    if (u.air.x > 0) {
        at += (float2(noise(grain, float2(uv.x * 13, uv.y * 21 - t * 2.1)), noise(grain, float2(uv.x * 16 + 5, uv.y * 18 - t * 1.8))) - 0.5)
            * u.air.x * 0.011;
    }
    for (int i = 0; i < 3; i++) {
        if (u.waves[i].w <= 0) continue;
        float2 e = p - u.waves[i].xy;
        float q = length(e), b = (q - u.waves[i].z) / 46, k = exp(-b * b) * u.waves[i].w;
        at += float2(1, -1) * e / max(q, 1.0) * k * 26 / V * sin(b * 2.4 + 1);
        glow += k * 0.16;
    }
    // The scene is stored from the top down.
    float2 s = float2(at.x, 1 - at.y);
    float3 c = scene.sample(livingSheet, s, level(0)).rgb;
    float split = u.tone.y * 0.004;
    if (split > 0) {
        c.r = scene.sample(livingSheet, s + float2(split, 0), level(0)).r;
        c.b = scene.sample(livingSheet, s - float2(split, 0), level(0)).b;
    }
    c += glow * float3(0.6, 0.85, 1);
    c = c * 1.36 / (1 + c * 0.3);
    if (u.rays.z > 0) {
        float2 e = p - u.rays.xy;
        float q = length(e) / V.y;
        // The noise is read along a circle: by the angle it would tear where the circle closes.
        float2 a = e / max(length(e), 0.001) * u.rays.w;
        float b = ramp(0.42, 0.8, noise(grain, a * 6 + float2(9, 9 + t * 0.1)) * 0.6 + noise(grain, a * 17 + float2(3, 3 + t * 0.17)) * 0.4);
        c += u.rayColor.rgb * b * u.rays.z * exp(-q * 1.5) * (0.3 + dot(c, float3(0.33)));
    }
    c = c * u.gain.rgb + u.lift.rgb * max(float3(0), 1 - c);
    c = mix(float3(dot(c, float3(0.3, 0.58, 0.12))), c, u.tone.x);
    float vignette = ramp(0.34, 0.92, length((uv - 0.5) * float2(1.12, 1)));
    c *= 1 - vignette * u.gain.w;
    c += float3(0.5, 0.02, 0) * u.tone.y * vignette * 0.8;
    // Frost grows from the rim of the glass: plates of ice, each with needles of its own direction.
    if (u.tone.w > 0) {
        float frost = u.tone.w;
        float2 z = min(p, V - p);
        float e = min(z.x, z.y) / V.x;
        float grown = noise(grain, p * 0.017 + 3) * 0.6 + noise(grain, p * 0.049) * 0.4;
        float reach = frost * (0.05 + 0.66 * grown * grown), needles = 0, plates = 0;
        float2 bend = float2(noise(grain, p * 0.043), noise(grain, p * 0.043 + 31)) - 0.5;
        for (int i = 0; i < 3; i++) {
            float k = float(i), size = 64 / (1 + k * 0.75);
            float2 plate = floor((p + bend * size * 1.5) / size + k * 0.37) + k * 17;
            float turn = noise(grain, plate * 1.73 + 0.5) * 9.4;
            float2 along = float2(cos(turn), sin(turn)), across = float2(-along.y, along.x);
            float q = noise(grain, float2(dot(p, along) * 0.022, dot(p, across) * (0.2 + 0.07 * k)) + plate * 3.1);
            float shade = noise(grain, plate * 2.31 + 7);
            needles = max(needles, ramp(0.62, 0.98, 1 - abs(2 * q - 1)) * (0.3 + 0.7 * shade));
            plates += shade * (0.5 - 0.13 * k);
        }
        // A thin rim is a breath on the glass; only deep frost has an edge.
        float f = ramp(reach, reach - max(reach * 0.38, 0.035), e + 0.07 * min(frost, 1.0) * (plates - 0.55));
        c = mix(c, mix(float3(0.30, 0.47, 0.66), float3(0.9, 0.97, 1), saturate(plates * 0.62 - 0.12 + needles * 0.55)),
                f * clamp(0.3 + 0.42 * plates + 0.4 * needles, 0.0, 0.94) * min(1.0, frost * 7));
    }
    if (u.tone.z < 1) {
        float lid = u.tone.z;
        float2 e = uv - 0.5;
        float w = 0.5 + lid * 0.75, y = abs(e.y);
        float b = lid * lid * 1.25 * max(0.0, 1 - e.x * e.x / (w * w)) + (noise(grain, float2(uv.x * 9, t)) - 0.5) * 0.012;
        c *= ramp(b + 0.02, b - 0.012, y);
    }
    if (u.slash.w > 0) {
        float2 way = normalize(u.slash.xy);
        float q = dot(p - V * 0.5, float2(-way.y, way.x)) - u.slash.z;
        c += float3(0.9, 0.92, 1) * exp(-q * q / (6 + 60 * u.slash.w * u.slash.w)) * u.slash.w * 1.7;
    }
    c += (grain.sample(livingGrain, fract(uv * V / 256 * 1.7 + float2(t * 7.13, t * 3.71)), level(0)).a - 0.5) * 0.035;
    c = mix(c, u.flash.rgb, u.flash.a);
    return float4(c * (1 - u.lift.w), 1);
}
