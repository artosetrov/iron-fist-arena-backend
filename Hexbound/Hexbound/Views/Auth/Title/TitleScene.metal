#include <metal_stdlib>
using namespace metal;

// The title screen: He Who Remembers over the dragon's door, the whole world
// behind him (Art, 2026-12-27; canvas "Hexbound: новый вход"). A stack of painted
// layers, the bodies bent on a grid. Positions are points of a stage 393 wide.
// Mirrors TitleRenderer.swift.

struct TitleFrame {
    float4 titan;       // lean, how near he bends, breath, head turn
    float4 beast;       // his jaw, his arm, the dragon's jaw, the dragon's breath
    float2 view;        // points
    float2 origin;      // the stage's corner on screen
    float2 pivot;       // the camera's still point, on the stage
    float scale;        // points of screen in a point of the stage
    float zoom;
    float time;
    float lids;         // 0 open, 1 shut
    float flash;        // lightning
    float pad;
};

struct TitleDraw {
    float4 rect;        // place and size on the stage; a body: place and scale
    float4 source;      // corners in the texture
    float4 color;
    float4 shade;
    float2 shift;       // parallax and shake
    float2 centre;      // a thing that rides on a body: where on it
    float2 reach;       //   and its own size; zero for the body itself
    float phase;
    float sway;
    float ripple;
    int body;           // 0 the titan, 1 the dragon, 2 anything else
    int paint;
    int pad;
};

struct TitleVertex {
    float4 position [[position]];
    float2 uv;
    float2 local;       // on the body, or 0...1 across the layer
    float2 stage;
};

constexpr sampler titleLinear(filter::linear, address::clamp_to_edge);
constexpr sampler titleRepeat(filter::linear, address::repeat);

/// `smoothstep` that may run backwards: with the edges swapped Metal's own is undefined.
static float ramp(float a, float b, float x) {
    float t = saturate((x - a) / (b - a));
    return t * t * (3 - 2 * t);
}

static float2 turn(float2 p, float2 centre, float angle) {
    p -= centre;
    float s = sin(angle), c = cos(angle);
    return float2(p.x * c - p.y * s, p.x * s + p.y * c) + centre;
}

// MARK: Bodies

/// He breathes, leans, bends down at the player, chews, moves the stump and the fingers.
static float2 titanPose(float2 p, constant TitleFrame &frame) {
    float lean = frame.titan.x, near = frame.titan.y, breath = frame.titan.z, head = frame.titan.w;
    float jaw = frame.beast.x, arm = frame.beast.y, t = frame.time;
    float2 o = p;

    float chin = ramp(462, 505, o.y) * (1 - ramp(560, 625, o.y)) * (1 - ramp(62, 112, abs(o.x - 440)));
    p.y += jaw * 20 * chin;
    float skull = 1 - ramp(0.72, 1.3, length((o - float2(440, 320)) / float2(168, 290)));
    p = mix(p, turn(p, float2(440, 600), head), skull);

    float2 chest = (o - float2(440, 680)) / float2(300, 250);
    p += (o - float2(440, 760)) * exp(-dot(chest, chest)) * breath * 0.028;
    p.y -= breath * 7 * ramp(820, 430, o.y);

    float stump = ramp(540, 820, o.y) * ramp(285, 215, o.x);
    p = mix(p, turn(p, float2(180, 540), arm * 0.075), stump);
    float elbow = ramp(560, 760, o.y) * ramp(690, 790, o.x);
    p.x += sin(t * 0.9 + 1) * 5 * elbow;
    float fingers = ramp(880, 1060, o.y) * ramp(455, 520, o.x);
    p += float2(sin(t * 1.1 + o.x * 0.012) * 5, -13 * max(0.0f, sin(t * 2.6 - o.x * 0.021))) * fingers;
    float cloak = ramp(640, 860, o.y) * (1 - ramp(40, 75, abs(o.x - 250)))
        + ramp(640, 790, o.y) * (1 - ramp(30, 60, abs(o.x - 715)));
    p.x += sin(t * 1.7 + o.y * 0.03) * 7 * cloak;

    float height = clamp((1040 - o.y) / 900, 0.0f, 1.15f), high = height * height;
    p = turn(p, float2(440, 1160), lean * 0.075 * height);
    p.x += lean * 22 * high;
    p = float2(440, 1040) + (p - float2(440, 1040)) * (1 + near * 0.13 * height);
    p.y += near * 96 * high;
    return p;
}

static float2 dragonPose(float2 p, constant TitleFrame &frame) {
    float jaw = frame.beast.z, t = frame.time;
    float2 o = p;
    float mouth = 1 - ramp(0.7, 1.15, length((o - float2(290, 680)) / float2(170, 170)));
    mouth *= ramp(500, 590, o.y + (o.x - 250) * 0.35);
    p = mix(p, turn(p, float2(430, 500), -jaw * 0.20), mouth);
    float neck = ramp(860, 260, o.y) * ramp(800, 470, o.x);
    p = turn(p, float2(690, 820), (sin(t * 0.62) * 0.045 + frame.beast.w * 0.05) * neck);
    p.y += sin(t * 0.9 + o.x * 0.006) * 9 * neck;
    float wing = ramp(660, 760, o.x) * ramp(640, 420, o.y) + ramp(150, 60, o.x) * ramp(260, 150, o.y);
    return mix(p, turn(p, float2(760, 620), sin(t * 1.05) * 0.085), wing);
}

vertex TitleVertex titleVertex(uint id [[vertex_id]],
                               constant float2 *corners [[buffer(0)]],
                               constant TitleFrame &frame [[buffer(1)]],
                               constant TitleDraw &draw [[buffer(2)]]) {
    float2 a = corners[id];
    TitleVertex out;
    out.uv = mix(draw.source.xy, draw.source.zw, a);
    bool rides = draw.reach.x > 0;
    float2 l;
    if (draw.body == 0) {
        float2 p = rides ? draw.centre : mix(float2(20.548, 41.096), float2(900, 1160.96), a);
        out.local = rides ? p + (a - 0.5) * draw.reach : p;
        float2 q = titanPose(p, frame);
        if (rides) q += (a - 0.5) * draw.reach;
        l = draw.rect.xy + q * draw.rect.z;
    } else if (draw.body == 1) {
        float2 p = rides ? draw.centre : a * float2(900, 889);
        float2 q = dragonPose(p, frame);
        if (rides) q += (a - 0.5) * draw.reach;
        out.local = a;
        l = float2(draw.rect.x + (900 - q.x) * draw.rect.z, draw.rect.y + q.y * draw.rect.z);
    } else {
        out.local = a;
        float2 q = a;
        float up = 1 - a.y, t = frame.time;
        q.x += sin(t * 1.3 + draw.phase + a.y * 2.2) * draw.sway * pow(up, 1.3f);
        q.y -= (sin(t * 1.7 + draw.phase * 1.7) * 0.5 + 0.5) * draw.sway * 0.75 * up;
        q.x += sin(t * 2.3 + draw.phase + a.y * 8 + a.x * 3) * draw.ripple * (0.35 + abs(a.x - 0.5));
        q.y += cos(t * 2.0 + draw.phase + a.x * 9) * draw.ripple * 0.8;
        // A negative width looks the other way.
        l = draw.rect.xy + (draw.rect.z < 0 ? float2(1 - q.x, q.y) * float2(-draw.rect.z, draw.rect.w) : q * draw.rect.zw);
    }
    l += draw.shift;
    out.stage = l;
    float2 point = frame.origin + ((l - frame.pivot) * frame.zoom + frame.pivot) * frame.scale;
    out.position = float4(point.x / frame.view.x * 2 - 1, 1 - point.y / frame.view.y * 2, 0, 1);
    return out;
}

// MARK: Paint

/// Where the lid's edge stands across an eye, -1...1 from its middle.
static float lidEdge(float x, float shut) {
    return mix(-1.25, 1.12, shut) + 0.22 * (1 - x * x) * (1 - shut);
}

/// Every eye has its lid painted shut in one sheet, and a map of which eye a point belongs to.
static float4 lids(float2 p, constant TitleFrame &frame, texture2d<float> shut, texture2d<float> map, thread float &hidden) {
    hidden = 0;
    float2 q = (p * 1.946667 - float2(640, 440)) / float2(460, 360);
    if (frame.lids < 0.01 || any(q < 0) || any(q > 1)) return float4(0);
    float4 c = shut.sample(titleLinear, q);
    float2 e = (map.sample(titleLinear, q).rg * 255 - 128) / 85;
    float edge = lidEdge(e.x, frame.lids);
    float over = ramp(0.05, -0.05, e.y - edge);
    hidden = c.a * over;
    float line = ramp(0.16, 0.02, abs(e.y - edge));
    c.rgb *= 1 - 0.75 * line * (frame.lids < 0.98 ? 1 : 0);
    return c * over;
}

fragment float4 titleFragment(TitleVertex in [[stage_in]],
                              constant TitleFrame &frame [[buffer(1)]],
                              constant TitleDraw &draw [[buffer(2)]],
                              texture2d<float> art [[texture(0)]],
                              texture2d<float> shut [[texture(1)]],
                              texture2d<float> map [[texture(2)]]) {
    float2 v = in.uv, p = in.local, stage = in.stage;
    float t = frame.time, flash = frame.flash;
    float4 color = draw.color, shade = draw.shade, c;
    switch (draw.paint) {
    case 0: { // a cut-out
        c = art.sample(titleLinear, v);
        c.rgb *= color.rgb;
        c *= color.a;
        c.rgb += c.rgb * flash * float3(0.9, 1, 1.35);
        return c;
    }
    case 1: { // the titan: his lids, and the dark behind the crest
        c = art.sample(titleLinear, v);
        float hidden;
        float4 lid = lids(p, frame, shut, map, hidden);
        c = lid + c * (1 - hidden);
        float below = ramp(560, 760, p.y), side = ramp(130, 330, abs(p.x - 440));
        c.rgb *= mix(float3(1.02), float3(0.40, 0.43, 0.54), max(below, side * 0.62));
        c.rgb += c.rgb * flash * float3(0.8, 0.9, 1.3);
        return c;
    }
    case 2: { // an iris, under its lid
        float hidden;
        lids(p, frame, shut, map, hidden);
        return art.sample(titleLinear, v) * (1 - hidden);
    }
    case 3: { // the hide with the world on it: its sea moves, its lava glows
        float4 b = art.sample(titleLinear, v);
        float water = ramp(0.015, 0.09, b.b - b.r) * ramp(0.5, 0.3, b.r);
        float2 d = float2(sin(v.y * 95 + t * 1.5) + sin(v.y * 41 - t * 0.9),
                          cos(v.x * 60 + t * 1.2) + sin((v.x + v.y) * 38 + t * 1.7)) * water * 0.0021;
        c = art.sample(titleLinear, v + d);
        float lava = ramp(0.3, 0.5, c.r - c.b) * step(0.5, c.r);
        float grey = dot(c.rgb, float3(0.3, 0.59, 0.11));
        c.rgb = mix(float3(grey), c.rgb, 0.72) * color.rgb;
        c.rgb += float3(0.95, 0.34, 0.05) * lava
            * (0.5 + 0.35 * sin(t * 2.3 + v.y * 30) + 0.15 * sin(t * 9 + v.x * 70));
        c.rgb += c.rgb * flash * float3(2.1, 2.4, 3.2);
        c.rgb *= ramp(610, 430, stage.y);
        return float4(c.rgb, 1);
    }
    case 4: { // mist
        float2 q = float2(stage.x / 420, stage.y / 300);
        float f = art.sample(titleRepeat, q * shade.x + float2(t * shade.y, shade.z)).r * 0.62
            + art.sample(titleRepeat, q * shade.x * 1.9 + float2(-t * shade.y * 1.6, t * 0.006 + shade.z * 2)).r * 0.5;
        f = ramp(0.20, 0.86, f) * ramp(0, 0.32, p.y) * ramp(1, 0.55, p.y) * color.a;
        return float4(color.rgb * (1 + flash * 2) * f, f);
    }
    case 5: { // a light: added, covers nothing
        float f = pow(max(0.0f, 1 - length(p * 2 - 1)), 1.7f);
        return float4(color.rgb * f * color.a, 0);
    }
    case 6: { // a drop
        float2 q = p * 2 - 1;
        float tail = q.y < 0 ? 0.5 * -q.y * 2 : 0;
        float r = length(float2(q.x * (1 + tail), q.y));
        float a = ramp(1, 0.72, r), inside = ramp(0.72, 0.5, r);
        return float4(mix(float3(0.02, 0.02, 0.05), color.rgb * (1.1 - 0.5 * p.x), inside), 1) * a * color.a;
    }
    case 7: { // a dark from one height to another
        float f = mix(shade.z, shade.w, ramp(shade.x, shade.y, p.y));
        return float4(color.rgb * f, f);
    }
    case 8: { // a round dark
        float f = ramp(1, 0.15, length(p * 2 - 1)) * color.a;
        return float4(color.rgb * f, f);
    }
    case 9: { // a crow: a silhouette with a little of its paint left
        c = art.sample(titleLinear, v);
        c.rgb = (c.rgb * 0.16 + c.a * color.rgb) * color.a * (1 + flash * 2);
        c.a *= color.a;
        return c;
    }
    default: { // lightning over the whole sky
        float2 q = (p - float2(0.72, 0.02)) / float2(0.95, 0.46);
        float f = ramp(1, 0, length(q)) * color.a;
        return float4(color.rgb * f, 0);
    }
    }
}
