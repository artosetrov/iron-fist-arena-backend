#include <metal_stdlib>
using namespace metal;

// The Runaway Cart's tunnel (CartRideRenderer.swift). World units are about a
// metre: the cart stands at z = 0, the tunnel runs into -z. The whole world
// slides past it by `scroll` and is bent away from the camera, so a turn is
// two numbers, not geometry.

struct CartFrame {
    float4x4 viewProjection;
    float4 tint;        // rgb of the shadows
    float4 fog;
    float2 bend;
    float scroll;
    float lamp;
    float vein;         // 0…1, the Golden Vein's light
    float pad0, pad1, pad2;
};

struct CartBoard {
    float4 origin;      // xyz, w: nothing above this share of the height
    float4 axisX;       // xyz, w: own light 0…1
    float4 axisY;       // xyz, w: alpha
    float4 color;
    float4 source;      // atlas px
};

struct CartSpark {
    float2 center;      // screen pt
    float2 reach;       // half size, pt
    float4 color;       // rgb, strength
    float4 source;      // atlas px
    float angle;
    float kind;         // 0 dot, 1 picture, 2 solid
    float2 view;        // the screen, pt
};

constant float cartAtlasSide = 2048;
constant int cartSegments = 30;
constexpr sampler cartPaint(filter::linear, mip_filter::linear, address::clamp_to_edge);
constexpr sampler cartRock(filter::linear, mip_filter::linear, address::mirrored_repeat, max_anisotropy(4));

static float3 cartBend(float3 w, float2 bend) {
    float d = max(0.0, -w.z);
    return float3(w.xy + bend * d * d, w.z);
}

/// The cart's lamp, the lanterns every 12 units, the vein, then the dark.
static float3 cartLit(float3 paint, float cover, float z, constant CartFrame &frame) {
    float d = max(0.0, -z);
    float offset = z - frame.scroll + 6.0;
    float a = offset - 12.0 * floor(offset / 12.0) - 6.0;
    float3 light = float3(0.2, 0.17, 0.3) * frame.tint.rgb;
    light += float3(0.74, 0.6, 0.5) * exp(-d * 0.15) * frame.lamp;
    light += float3(1.3, 0.74, 0.34) * exp(-a * a * 0.3) * frame.lamp;
    light += float3(1.0, 0.72, 0.2) * frame.vein * (0.55 + 0.35 * sin(offset * 0.7));
    return mix(frame.fog.rgb * cover, paint * light, exp(-d * 0.034));
}

// MARK: Rock and rails

struct CartWallVertex {
    float4 position [[position]];
    float2 uv;
    float3 world;
};

/// A ring every unit; the rings are locked to the rock, so the relief does not
/// shimmer as it slides.
vertex CartWallVertex cartWallVertex(uint id [[vertex_id]], constant CartFrame &frame [[buffer(0)]]) {
    int row = int(id) / (cartSegments + 1);
    int column = int(id) % (cartSegments + 1);
    float along = float(column) / float(cartSegments);
    float angle = mix(-0.12, 3.262, along);
    float z = 4.0 - float(row) + (frame.scroll - floor(frame.scroll));
    float q = z - frame.scroll;
    float relief = 0.34 * sin(q * 0.9 + angle * 4.0);
    relief += 0.22 * sin(q * 2.1 - angle * 9.0);
    relief += 0.16 * sin(q * 3.7 + angle * 14.0);
    relief += 0.2 * sin(angle * 7.0 + sin(q * 0.35) * 3.0);
    relief *= 0.85;
    float3 world = float3(cos(angle) * (3.35 + relief), 0.05 + sin(angle) * (4.95 + relief), z);
    CartWallVertex out;
    out.world = world;
    out.uv = float2(along * 3.0, q * 0.27);
    out.position = frame.viewProjection * float4(cartBend(world, frame.bend), 1);
    return out;
}

fragment float4 cartWallFragment(CartWallVertex in [[stage_in]],
                                 constant CartFrame &frame [[buffer(0)]],
                                 texture2d<float> rock [[texture(0)]]) {
    float3 paint = rock.sample(cartRock, in.uv).rgb;
    float3 normal = normalize(cross(dfdx(in.world), dfdy(in.world)));
    float3 toLight = normalize(float3(-in.world.x, 1.6 - in.world.y, 2.0));
    float facing = 0.45 + 0.8 * abs(dot(normal, toLight));
    return float4(cartLit(paint * facing * 1.25, 1, in.world.z, frame), 1);
}

vertex CartWallVertex cartTrackVertex(uint id [[vertex_id]], constant CartFrame &frame [[buffer(0)]]) {
    float side = (id & 1) ? 1.0 : -1.0;
    float z = 4.0 - float(id / 2);
    float3 world = float3(side * 3.8, 0, z);
    CartWallVertex out;
    out.world = world;
    out.uv = float2(world.x / 3.5 + 0.5, (z - frame.scroll) / 3.5);
    out.position = frame.viewProjection * float4(cartBend(world, frame.bend), 1);
    return out;
}

fragment float4 cartTrackFragment(CartWallVertex in [[stage_in]],
                                  constant CartFrame &frame [[buffer(0)]],
                                  texture2d<float> track [[texture(0)]]) {
    return float4(cartLit(track.sample(cartRock, in.uv).rgb * 1.15, 1, in.world.z, frame), 1);
}

// MARK: Pictures standing in the tunnel

struct CartBoardVertex {
    float4 position [[position]];
    float2 uv;          // atlas 0…1
    float4 color;
    float height;       // 0 at the foot, 1 at the top
    float z;
    float cut [[flat]];
    float hot [[flat]];
    float alpha [[flat]];
};

vertex CartBoardVertex cartBoardVertex(uint id [[vertex_id]], uint instance [[instance_id]],
                                       constant CartFrame &frame [[buffer(0)]],
                                       const device CartBoard *boards [[buffer(1)]]) {
    CartBoard board = boards[instance];
    float2 corner = float2(id & 1, id >> 1);
    float3 world = board.origin.xyz + board.axisX.xyz * (corner.x - 0.5) + board.axisY.xyz * (corner.y - 0.5);
    CartBoardVertex out;
    out.position = frame.viewProjection * float4(cartBend(world, frame.bend), 1);
    out.uv = (board.source.xy + board.source.zw * float2(corner.x, 1 - corner.y)) / cartAtlasSide;
    out.color = board.color;
    out.height = corner.y;
    out.z = world.z;
    out.cut = board.origin.w;
    out.hot = board.axisX.w;
    out.alpha = board.axisY.w;
    return out;
}

// Premultiplied.
fragment float4 cartBoardFragment(CartBoardVertex in [[stage_in]],
                                  constant CartFrame &frame [[buffer(0)]],
                                  texture2d<float> atlas [[texture(0)]],
                                  texture2d<float> mask [[texture(1)]]) {
    float cover = mask.sample(cartPaint, in.uv).r;
    float3 paint = min(atlas.sample(cartPaint, in.uv).rgb, float3(cover)) * in.color.rgb;
    if (cover < 0.02 || in.height > in.cut) discard_fragment();
    float3 lit = cartLit(paint, cover, in.z, frame);
    float own = in.hot * exp(-max(0.0, -in.z) * 0.018);
    return float4(mix(lit, paint * 1.12, own), cover) * in.alpha;
}

// MARK: Sparks, on the screen

struct CartSparkVertex {
    float4 position [[position]];
    float2 local;
    float2 uv;
    float4 color;
    float kind [[flat]];
};

vertex CartSparkVertex cartSparkVertex(uint id [[vertex_id]], uint instance [[instance_id]],
                                       const device CartSpark *sparks [[buffer(1)]]) {
    CartSpark spark = sparks[instance];
    float2 corner = float2(id & 1, id >> 1);
    float2 local = corner * 2 - 1;
    float2 arm = local * spark.reach;
    float s = sin(spark.angle), c = cos(spark.angle);
    float2 at = spark.center + float2(arm.x * c - arm.y * s, arm.x * s + arm.y * c);
    CartSparkVertex out;
    out.position = float4(at.x / spark.view.x * 2 - 1, 1 - at.y / spark.view.y * 2, 0, 1);
    out.local = local;
    out.uv = (spark.source.xy + spark.source.zw * corner) / cartAtlasSide;
    out.color = spark.color;
    out.kind = spark.kind;
    return out;
}

fragment float4 cartSparkFragment(CartSparkVertex in [[stage_in]],
                                  texture2d<float> atlas [[texture(0)]],
                                  texture2d<float> mask [[texture(1)]]) {
    float cover = mask.sample(cartPaint, in.uv).r;
    float3 paint = min(atlas.sample(cartPaint, in.uv).rgb, float3(cover));
    if (in.kind > 1.5) return float4(in.color.rgb, 1) * in.color.a;
    if (in.kind > 0.5) return float4(paint, cover) * in.color.a;
    float round = 1 - smoothstep(0.55, 1.0, length(in.local));
    return float4(in.color.rgb, 1) * in.color.a * round;
}
