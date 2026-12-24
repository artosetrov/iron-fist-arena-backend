#include <metal_stdlib>
using namespace metal;

// The guardian's lair: the Descent's painting lit by code, the guardian, her
// maggots, the dice and the blood, all drawn in one pass by `LairEngine`.
// Colours are premultiplied and in the paintings' own (gamma) space, like the
// night grade in DescentNightGrade.metal. Positions arrive in points.

struct LairFrame {
    float4 res;      // width, height, time, pixels per point
    float4 torch;    // x, y, radius, strength
    float4 lampAt[3];   // x, y, radius, strength
    float4 lampColor[3];
    float4 fx;       // flash, red, -, -
};

struct LairRoom {
    float4 cam;      // centre u, centre v, width of the view in the painting, zoom
    float4 focus;    // u, v of the vanishing point; lean u, lean v
    float4 mist;     // rgb, amount
    float4 grade;    // painting width ÷ height, exposure, slate, breathing of the walls
    float4 look;     // fade at the foot of the painting, -, -, -
};

struct LairPaint {
    float4 tint;
    float4 a;        // alpha, silhouette, breath, ambient
};

struct LairVertex {
    float4 position; // x, y, perspective w, -
    float4 uv;       // u, v, -, -
    float4 color;
};

struct LairVarying {
    float4 position [[position]];
    float2 uv;
    float4 color;
};

vertex LairVarying lairVertex(uint id [[vertex_id]],
                              const device LairVertex *v [[buffer(0)]],
                              constant LairFrame &f [[buffer(1)]]) {
    LairVarying out;
    float w = v[id].position.z;
    float2 ndc = float2(v[id].position.x / f.res.x * 2.0 - 1.0, 1.0 - v[id].position.y / f.res.y * 2.0);
    out.position = float4(ndc * w, 0.0, w);
    out.uv = v[id].uv.xy;
    out.color = v[id].color;
    return out;
}

static float lairHash(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float lairNoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(lairHash(i), lairHash(i + float2(1, 0)), f.x),
               mix(lairHash(i + float2(0, 1)), lairHash(i + float2(1, 1)), f.x), f.y);
}

static float lairFog(float2 p) {
    return lairNoise(p) * 0.6 + lairNoise(p * 2.1 + 3.0) * 0.4;
}

/// How much of the torch reaches a point; its edge is ragged and climbs.
static float lairTorch(float2 p, constant LairFrame &f) {
    float d = length((p - f.torch.xy) * float2(1.0, 0.92)) / max(f.torch.z, 1.0);
    d += (lairNoise(p * 0.016 + float2(f.res.z * 0.7, -f.res.z * 1.6)) - 0.5) * 0.2;
    float k = saturate(1.0 - d);
    return k * k * (3.0 - 2.0 * k) * f.torch.w;
}

/// Vignette, the red of a wound, the flash of a blow.
static float3 lairFinish(float3 c, float2 p, constant LairFrame &f) {
    float2 q = p / f.res.xy - 0.5;
    float2 e = q * float2(1.25, 0.95);
    c *= saturate(1.0 - dot(e, e) * 1.25);
    float3 wound = float3(0.42, 0.015, 0.02) * (0.35 + dot(c, float3(0.6)));
    c = mix(c, wound, f.fx.y * saturate(0.25 + length(q) * 1.5));
    return c + f.fx.x * float3(0.8, 0.5, 0.38);
}

constexpr sampler lairSampler(address::clamp_to_edge, filter::linear, mip_filter::linear);

fragment float4 lairRoomFragment(LairVarying in [[stage_in]],
                                 constant LairFrame &f [[buffer(1)]],
                                 constant LairRoom &r [[buffer(2)]],
                                 texture2d<float> painting [[texture(0)]]) {
    float t = f.res.z;
    float2 p = in.position.xy / f.res.w;
    float2 q = (p - 0.5 * f.res.xy) / f.res.x * r.cam.z;
    q.y *= r.grade.x;
    float2 u = r.cam.xy + q;
    // Near walls move faster than the far end of the hall.
    float depth = smoothstep(0.08, 0.8, length((u - r.focus.xy) * float2(1.0, 1.1)));
    u = r.focus.xy + (u - r.focus.xy) / pow(r.cam.w, 1.0 + 0.6 * depth) + r.focus.zw * (depth - 0.15);
    u += r.grade.w * 0.0042 * float2(sin(u.y * 17.0 + t * 1.9) + sin(u.y * 39.0 - t * 1.3) * 0.5,
                                     sin(u.x * 15.0 + t * 1.6)) * (0.7 + 0.3 * sin(t * 3.1));
    float3 c = painting.sample(lairSampler, clamp(u, 0.001, 0.999)).rgb;

    float luma = dot(c, float3(0.2126, 0.7152, 0.0722));
    float3 night = (luma + (c - luma) * 0.72) * mix(float3(0.62), float3(0.33, 0.37, 0.5), r.grade.z) * r.grade.y;
    float k = lairTorch(p, f);
    float3 o = mix(night, c * float3(1.06, 0.8, 0.54) * (1.0 - 0.18 * r.grade.z), saturate(k)) + c * float3(0.5, 0.24, 0.08) * k * k * 0.35;
    for (int i = 0; i < 3; i++) {
        float g = saturate(1.0 - length(p - f.lampAt[i].xy) / max(f.lampAt[i].z, 1.0));
        g = g * g * (3.0 - 2.0 * g) * f.lampAt[i].w;
        o += c * f.lampColor[i].rgb * g * 1.5 + f.lampColor[i].rgb * g * g * 0.1;
    }
    float fog = lairFog(float2(p.x * 0.008 + t * 0.07, p.y * 0.013 - t * 0.05) + lairFog(p * 0.01 - t * 0.04));
    fog = smoothstep(0.42, 0.85, fog) * r.mist.a * smoothstep(0.15, 0.95, p.y / f.res.y);
    o = mix(o, r.mist.rgb * (0.35 + k * 1.6), fog * 0.55);
    o *= 1.0 - smoothstep(0.88, 1.0, u.y) * r.look.x;
    return float4(lairFinish(o, p, f), 1.0);
}

/// A standing figure: it breathes, takes the light, can swell and burn red.
fragment float4 lairFigureFragment(LairVarying in [[stage_in]],
                                   constant LairFrame &f [[buffer(1)]],
                                   constant LairPaint &s [[buffer(2)]],
                                   texture2d<float> art [[texture(0)]]) {
    float2 p = in.position.xy / f.res.w;
    float2 u = in.uv;
    float b = sin(f.res.z * 2.1);
    u.x += (u.x - 0.5) * s.a.z * b * 0.05 * smoothstep(0.15, 0.6, u.y);
    u.y += s.a.z * b * 0.012 * (1.0 - u.y);
    if (any(u < 0.0) || any(u > 1.0)) discard_fragment();
    float4 c = art.sample(lairSampler, u);
    if (c.a < 0.01) discard_fragment();
    float3 k = c.rgb / c.a;
    float t = lairTorch(p, f);
    float3 o = k * (s.a.w * float3(0.55, 0.6, 0.78) + float3(1.05, 0.82, 0.58) * t * 1.05);
    for (int i = 0; i < 3; i++) {
        float g = saturate(1.0 - length(p - f.lampAt[i].xy) / max(f.lampAt[i].z, 1.0));
        o += k * f.lampColor[i].rgb * g * g * f.lampAt[i].w * 1.1;
    }
    o = mix(o, float3(0.0), s.a.y) + s.tint.rgb * k;
    float a = c.a * s.a.x;
    return float4(lairFinish(o, p, f) * a, a);
}

/// Dice, maggots, blood, sparks, shadows: textured triangles with a colour each.
fragment float4 lairPieceFragment(LairVarying in [[stage_in]],
                                  constant LairFrame &f [[buffer(1)]],
                                  constant LairPaint &s [[buffer(2)]],
                                  texture2d<float> art [[texture(0)]]) {
    float4 c = art.sample(lairSampler, in.uv);
    float a = c.a * s.a.x * in.color.a;
    if (a < 0.004) discard_fragment();
    float2 p = in.position.xy / f.res.w;
    float3 k = c.rgb / max(c.a, 0.001);
    float t = lairTorch(p, f);
    float3 o = k * (s.a.w * float3(0.82, 0.8, 0.86) + float3(1.05, 0.84, 0.6) * t * 0.75) * in.color.rgb;
    for (int i = 0; i < 3; i++) {
        float g = saturate(1.0 - length(p - f.lampAt[i].xy) / max(f.lampAt[i].z, 1.0));
        o += k * f.lampColor[i].rgb * g * g * f.lampAt[i].w * 0.5 * in.color.rgb;
    }
    o = mix(o, float3(0.03, 0.015, 0.015), s.a.y) + s.tint.rgb * k;
    return float4(lairFinish(o, p, f) * a, a);
}

/// The torch's flame, in ink and three flat colours like the rest of the art.
fragment float4 lairFlameFragment(LairVarying in [[stage_in]],
                                  constant LairFrame &f [[buffer(1)]]) {
    float t = f.res.z;
    float2 u = in.uv * 2.0 - 1.0;          // -1…1, y down
    float up = (1.0 - u.y) * 0.5;          // 0 at the foot, 1 at the tip
    float sway = (lairNoise(float2(up * 2.6 - t * 3.4, 3.0)) - 0.5) * 0.9 * up + in.color.x * up * up;
    float width = 0.62 * sqrt(saturate(up * 5.0)) * pow(1.0 - up, 0.8) + 0.02;
    float d = abs(u.x - sway) / max(width, 0.001);
    d += up * up * 0.35 + (lairNoise(float2(u.x * 3.0, up * 4.0 - t * 5.0)) - 0.5) * 0.3 * up;
    if (d > 1.0 || up > 0.98) discard_fragment();
    float3 c = float3(0.07, 0.045, 0.04);
    if (d < 0.86) c = float3(0.91, 0.39, 0.11);
    if (d < 0.58 - up * 0.12) c = float3(1.0, 0.68, 0.18);
    if (d < 0.30 - up * 0.22) c = float3(1.0, 0.95, 0.7);
    return float4(c, 1.0) * in.color.a;
}
