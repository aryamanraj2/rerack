#include <metal_stdlib>
using namespace metal;

// The iron in the sand: a cast plate, or the head of a dumbbell, marched once into a grey texture.

struct IronUniforms {
    float4 view;    // pixel width, pixel height, yaw, pitch
    float4 shape;   // bore radius or 0, half thickness, rim width
};

struct IronFullscreen { float4 position [[position]]; };

vertex IronFullscreen ironVertex(uint id [[vertex_id]]) {
    float2 p = float2((id << 1) & 2, id & 2);
    return { float4(p * 2.0 - 1.0, 0.0, 1.0) };
}

static float ironHash(float3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.zyx + 31.32);
    return fract((p.x + p.y) * p.z);
}

static float ironNoise(float3 p) {
    float3 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float4 a = float4(ironHash(i), ironHash(i + float3(1, 0, 0)), ironHash(i + float3(0, 1, 0)), ironHash(i + float3(1, 1, 0)));
    float4 b = float4(ironHash(i + float3(0, 0, 1)), ironHash(i + float3(1, 0, 1)), ironHash(i + float3(0, 1, 1)), ironHash(i + float3(1, 1, 1)));
    float4 m = mix(a, b, f.z);
    return mix(mix(m.x, m.y, f.x), mix(m.z, m.w, f.x), f.y);
}

static float roundBox(float2 p, float2 c, float2 half_, float r) {
    float2 q = abs(p - c) - half_ + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

static float blend(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

static float iron(float3 p, constant IronUniforms &u, texture2d<float> cast) {
    constexpr sampler s(filter::linear, address::clamp_to_zero);
    float rho = length(p.xy), T = u.shape.y, rim = u.shape.z;
    float2 q = float2(rho, p.z);
    float d = roundBox(q, float2(0.5, 0.0), float2(0.5, T * 0.52), 0.01);
    d = blend(d, roundBox(q, float2(1.0 - rim * 0.5, 0.0), float2(rim * 0.5, T), 0.035), 0.05);
    if (u.shape.x > 0.0) {
        d = blend(d, roundBox(q, float2(0.0, 0.0), float2(u.shape.x + 0.13, T * 0.96), 0.03), 0.05);
        d = max(d, u.shape.x - rho);
    }
    if (p.z > 0.0 && d < 0.08) {
        float letters = cast.sample(s, float2(p.x, -p.y) * 0.5 + 0.5).r;
        d -= smoothstep(0.15, 0.85, letters) * T * 0.30;
    }
    return d * 0.8;
}

static float3x3 pose(float yaw, float pitch) {
    float cy = cos(yaw), sy = sin(yaw), cp = cos(pitch), sp = sin(pitch);
    return float3x3(float3(cy, 0, -sy), float3(0, 1, 0), float3(sy, 0, cy)) * float3x3(float3(1, 0, 0), float3(0, cp, sp), float3(0, -sp, cp));
}

/// r: light on the iron. g: coverage.
fragment float4 ironFragment(IronFullscreen in [[stage_in]], constant IronUniforms &u [[buffer(0)]], texture2d<float> cast [[texture(0)]]) {
    float2 uv = (in.position.xy - 0.5 * u.view.xy) / (0.5 * u.view.y);
    uv.y = -uv.y;
    float3x3 turn = transpose(pose(u.view.z, u.view.w));
    float3 ro = turn * float3(0.0, 0.0, 6.0);
    float3 rd = turn * normalize(float3(uv * 1.12, -6.0));
    float t = 4.4;
    bool hit = false;
    for (int i = 0; i < 110 && t < 7.6; i++) {
        float d = iron(ro + rd * t, u, cast);
        if (d < 0.0006) { hit = true; break; }
        t += d;
    }
    if (!hit) return float4(0.0);
    float3 p = ro + rd * t;
    float2 e = float2(0.0022, 0.0);
    float3 n = normalize(float3(iron(p + e.xyy, u, cast) - iron(p - e.xyy, u, cast),
                                iron(p + e.yxy, u, cast) - iron(p - e.yxy, u, cast),
                                iron(p + e.yyx, u, cast) - iron(p - e.yyx, u, cast)));
    float3 g = float3(ironNoise(p * 95.0), ironNoise(p * 95.0 + 17.0), ironNoise(p * 95.0 + 41.0)) - 0.5;
    float3 g2 = float3(ironNoise(p * 26.0), ironNoise(p * 26.0 + 9.0), ironNoise(p * 26.0 + 23.0)) - 0.5;
    n = normalize(n + g * 0.42 + g2 * 0.22);

    float3 l = turn * normalize(float3(-0.62, 0.74, 0.42));
    float3 v = -rd;
    float shadow = 1.0;
    float st = 0.02;
    for (int i = 0; i < 40 && st < 1.4; i++) {
        float d = iron(p + n * 0.006 + l * st, u, cast);
        shadow = min(shadow, saturate(d * 16.0 / st));
        if (shadow < 0.01) break;
        st += clamp(d, 0.008, 0.08);
    }
    float occlusion = saturate(0.35 + iron(p + n * 0.07, u, cast) * 11.0);
    float3 h = normalize(l + v);
    float diffuse = saturate(dot(n, l)) * shadow;
    float spec = pow(saturate(dot(n, h)), 22.0) * shadow;
    float3 back = turn * normalize(float3(0.95, 0.15, -0.25));
    float rimLight = pow(1.0 - saturate(dot(n, v)), 3.0) * saturate(dot(n, back) + 0.2);
    // Black iron: the light only shows where it grazes. The flat face stays dark whichever way it is turned.
    float graze = pow(1.0 - saturate(dot(n, v)), 1.5);
    float value = diffuse * (0.10 + 0.55 * graze) + spec * 0.95 + rimLight * 0.55 + 0.035 * occlusion;
    // The letters are ground flat, and years of hands have worn them bright.
    constexpr sampler s(filter::linear, address::clamp_to_zero);
    float worn = smoothstep(0.75, 0.95, cast.sample(s, float2(p.x, -p.y) * 0.5 + 0.5).r) * step(0.0, p.z) * smoothstep(0.7, 0.95, n.z);
    value = mix(value, 0.30 + 0.22 * ironNoise(p * 60.0), worn);
    return float4(value * mix(0.4, 1.0, occlusion), 1.0, 0.0, 1.0);
}
