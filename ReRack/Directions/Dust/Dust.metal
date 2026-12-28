#include <metal_stdlib>
using namespace metal;

// Paper, one number, one iron and every kilo lifted today. Two tones only: paper and ink.
// Where a grain is depends on nothing but the time, so a frame can be drawn in any order, or not at all.

struct DustUniforms {
    float4 screen;  // width, height, pixel scale, dark
    float4 clock;   // now, moment of the last impact, x of the impact, strength
    float4 number;  // where the big number stands: x, y, width, height
    float4 next;    // how far the next number is printed 0...1, y above which it shows, side of a landed grain, columns
    float4 mode;    // 1 while a thumb changes the number
};

struct Grain {
    float2 home;    // middle of its crumb in the number
    float2 slot;    // where it lies in the heap. A negative x marks a crumb that joins the grain beside it
    float leave;
    float land;
    float size;     // side of the crumb
    float seed;
};

struct Ink { float4 position [[position]]; float2 local; float2 uv; float side; float tone; float whole; };

static float dustHash(float n) { return fract(sin(n * 91.3458) * 47453.5453); }
static float dustHash(float2 p) {
    float3 q = fract(float3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
static float carry(float t) { t = saturate(t); return t * t * t * (t * (t * 6.0 - 15.0) + 10.0); }

static float4 place(float2 p, constant DustUniforms &u) {
    return float4(p.x / u.screen.x * 2.0 - 1.0, 1.0 - p.y / u.screen.y * 2.0, 0.0, 1.0);
}
static float ink(constant DustUniforms &u) { return mix(0.040, 0.945, u.screen.w); }

/// How well the stamp took the ink here: 1 is solid, 0 is a bare spot of paper.
static float stamped(float2 p) {
    float2 cell = p / 26.0, whole = floor(cell), part = smoothstep(0.0, 1.0, fract(cell));
    float dry = mix(mix(dustHash(whole + 3.0), dustHash(whole + float2(4, 3)), part.x),
                    mix(dustHash(whole + float2(3, 4)), dustHash(whole + 4.0), part.x), part.y);
    float fine = dustHash(floor(p * 1.5) + 11.0);
    return 1.0 - step(1.0 - 0.26 * smoothstep(0.55, 1.0, dry) - 0.006, fine);
}

constant float2 corners[4] = { float2(-0.5, -0.5), float2(0.5, -0.5), float2(-0.5, 0.5), float2(0.5, 0.5) };

// MARK: grains

/// Drawn twice: first what is still in the number or in the air, then, over the iron, what has landed.
vertex Ink grainVertex(uint v [[vertex_id]], uint i [[instance_id]], const device Grain *grains [[buffer(0)]],
                       constant DustUniforms &u [[buffer(1)]], const device float *surface [[buffer(2)]], constant uint &landed [[buffer(3)]]) {
    Grain g = grains[i];
    float now = u.clock.x;
    bool joins = g.slot.x < 0.0, down = now >= g.land;
    Ink out;
    if (down != (landed == 1) || (down && joins) || (u.mode.x > 0.5 && now < g.leave)) { out.position = float4(2.0, 2.0, 2.0, 1.0); return out; }

    float2 slot = float2(abs(g.slot.x), g.slot.y);
    float grain = u.next.z * (0.88 + 0.24 * dustHash(g.seed + 3.0));
    float2 p = slot;
    float side = grain, turn = 0.0;
    out.whole = 0.0;

    if (!down) {
        if (now < g.leave) {
            // About to go: it works loose first.
            float loose = saturate(1.0 - (g.leave - now) / 0.5);
            p = g.home + (float2(dustHash(g.seed), dustHash(g.seed + 1.0)) - 0.5) * loose * 1.6;
            side = g.size * (1.0 - loose * 0.14);
            turn = (dustHash(g.seed + 2.0) - 0.5) * loose * 0.25;
            out.whole = 1.0;
        } else {
            float t = (now - g.leave) / max(g.land - g.leave, 0.001);
            // Gravity down, carried across, crumbling to a grain on the way.
            p.y = mix(g.home.y, slot.y, t * t * (1.35 - 0.35 * t));
            p.x = mix(g.home.x, slot.x, carry(t)) + sin(t * 3.14159) * (dustHash(g.seed) - 0.5) * 14.0;
            side = mix(g.size * 0.86, joins ? 0.0 : grain, saturate(t * 2.4));
            turn = (dustHash(g.seed + 2.0) - 0.5) * (0.25 + t * 9.0);
            out.whole = 1.0 - saturate(t * 6.0);
        }
    } else if (now - u.clock.y < 0.9 && u.clock.w > 0.0) {
        // The iron has landed. The top of the heap hops, first near it, then further out.
        int column = clamp(int(slot.x / u.screen.x * u.next.w), 0, int(u.next.w) - 1);
        float depth = saturate(1.0 - (slot.y - surface[column]) / 26.0);
        float far = abs(slot.x - u.clock.z);
        float t = now - u.clock.y - far / 900.0;
        float r = dustHash(g.seed + 5.0);
        float speed = u.clock.w * depth * depth * (0.25 + r * r) * exp(-far / 150.0) * 300.0;
        if (t > 0.0) {
            p.y -= max(speed * t - 560.0 * t * t, 0.0);
            p.x += (dustHash(g.seed + 6.0) - 0.5) * speed * 0.10 * min(t, speed / 560.0);
        }
    }
    float2 corner = corners[v];
    float c = cos(turn), s = sin(turn);
    out.position = place(p + float2(c * corner.x - s * corner.y, s * corner.x + c * corner.y) * side, u);
    out.local = corner * side;
    out.side = side;
    out.uv = (g.home + corner * g.size - u.number.xy) / u.number.zw;
    out.tone = dustHash(g.seed + 4.0);
    return out;
}

fragment float4 grainFragment(Ink in [[stage_in]], constant DustUniforms &u [[buffer(1)]], texture2d<float> number [[texture(0)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_zero);
    float px = 1.0 / u.screen.z;
    float round = smoothstep(in.side * 0.5 + px * 0.4, in.side * 0.5 - px * 0.4, length(in.local));
    float glyph = number.sample(s, in.uv).r * stamped(in.uv * u.number.zw);
    float cover = mix(max(round, step(4.0, in.side) * glyph), glyph, step(0.999, in.whole));
    // Grains differ a little, or a heap of them would be one flat shape.
    float shade = in.side < 4.0 ? in.tone * mix(0.30, -0.42, u.screen.w) : 0.0;
    return float4(float3(ink(u) + shade), cover);
}

// MARK: a word that turns to dust and back

struct Speck { float4 homes; float2 sizes; float seed; float order; };
struct WordUniforms { float4 from; float4 to; float4 state; }; // two frames, then progress

struct SpeckInk { float4 position [[position]]; float2 uv; float which; };

vertex SpeckInk speckVertex(uint v [[vertex_id]], uint i [[instance_id]], const device Speck *specks [[buffer(0)]],
                            constant DustUniforms &u [[buffer(1)]], constant WordUniforms &w [[buffer(2)]]) {
    Speck k = specks[i];
    float r = dustHash(k.seed), r2 = dustHash(k.seed + 1.0);
    // Everybody shares one budget of delay: a quarter for the place in the line, a tenth for luck.
    float t = saturate((w.state.x - k.order * 0.24 - r * 0.10) / 0.60);
    float2 a = k.homes.xy + w.from.xy, b = k.homes.zw + w.to.xy;
    float sway = sin(t * 3.14159);
    float2 p = float2(mix(a.x, b.x, carry(t)), mix(a.y, b.y, carry(t * 1.12 - 0.06)));
    p.x += sway * sway * ((r - 0.5) * 46.0 + 26.0);
    p.y += sway * (r2 - 0.5) * 22.0;
    float side = mix(k.sizes.x, k.sizes.y, t);
    side = mix(side, max(side, 1.7), saturate(sway * 1.8));
    SpeckInk out;
    out.position = place(p + corners[v] * side, u);
    out.which = t <= 0.0 ? 0.0 : (t >= 1.0 ? 1.0 : 2.0);
    float2 home = t < 0.5 ? k.homes.xy : k.homes.zw;
    out.uv = (home + corners[v] * side) / (t < 0.5 ? w.from.zw : w.to.zw);
    return out;
}

fragment float4 speckFragment(SpeckInk in [[stage_in]], constant DustUniforms &u [[buffer(1)]],
                              texture2d<float> from [[texture(0)]], texture2d<float> to [[texture(1)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_zero);
    float cover = in.which == 0.0 ? from.sample(s, in.uv).r : (in.which == 1.0 ? to.sample(s, in.uv).r : 1.0);
    return float4(float3(ink(u)), cover);
}

// MARK: print

struct Sheet { float4 position [[position]]; float2 local; float2 uv; };
struct SheetUniforms { float4 frame; }; // x, y, width, height

vertex Sheet sheetVertex(uint v [[vertex_id]], constant DustUniforms &u [[buffer(1)]], constant SheetUniforms &q [[buffer(2)]]) {
    Sheet out;
    float2 corner = corners[v] + 0.5;
    out.uv = corner;
    out.local = corner * q.frame.zw;
    out.position = place(q.frame.xy + out.local, u);
    return out;
}

/// Dots on a 45 degree screen, the way a cheap copier makes grey.
static float screenDots(float2 p, float pitch) {
    float2 k = float2(p.x + p.y, p.y - p.x) * 0.70711 / pitch;
    return (cos(6.28318 * k.x) + cos(6.28318 * k.y)) * 0.25 + 0.5;
}

/// The next number, first as a pale screen of dots that swell until they close.
fragment float4 nextFragment(Sheet in [[stage_in]], constant DustUniforms &u [[buffer(1)]], constant SheetUniforms &q [[buffer(2)]],
                             texture2d<float> number [[texture(0)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_zero);
    float glyph = number.sample(s, in.uv).r * stamped(in.local);
    if (u.next.x >= 1.0) return float4(float3(ink(u)), glyph);
    float edge = u.next.y + (dustHash(floor(in.local / 3.0)) - 0.5) * 9.0;
    if (in.local.y + q.frame.y > edge) discard_fragment();
    float dots = screenDots(in.local, 4.2);
    float level = 1.0 - u.next.x;
    float cover = smoothstep(level - 0.07, level + 0.07, dots) * glyph;
    return float4(float3(ink(u)), cover);
}

fragment float4 ironPrint(Sheet in [[stage_in]], constant DustUniforms &u [[buffer(1)]],
                          texture2d<float> iron [[texture(0)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_zero);
    float2 seen = iron.sample(s, in.uv).rg;
    if (seen.g < 0.5) discard_fragment();
    float light = pow(saturate(seen.r * 1.35), 0.60);
    // A copier loses the greys: screen, noise from a worn drum, and a hard cut.
    float2 grid = floor(in.local * u.screen.z);
    float noise = dustHash(grid) * 0.6 + dustHash(floor(grid / 3.0) + 7.0) * 0.4;
    float level = clamp(screenDots(in.local, 1.9) * 0.70 + noise * 0.30, 0.03, 0.97);
    float white = smoothstep(level - 0.05, level + 0.05, light);
    float paper = mix(0.925, 0.945, u.screen.w), black = mix(0.040, 0.0, u.screen.w);
    return float4(float3(mix(black, paper, white)), 1.0);
}

// MARK: type

static float dustNoise(float2 p) {
    float2 whole = floor(p), part = smoothstep(0.0, 1.0, fract(p));
    return mix(mix(dustHash(whole), dustHash(whole + float2(1, 0)), part.x),
               mix(dustHash(whole + float2(0, 1)), dustHash(whole + 1.0), part.x), part.y);
}

/// A worn ribbon on rough paper. Works on whatever SwiftUI drew, one pixel at a time.
/// The ribbon has dry stretches as long as a word. Between them the ink is nearly whole.
[[ stitchable ]] half4 ribbon(float2 p, half4 color, float strike) {
    float dry = smoothstep(0.42, 0.86, dustNoise(p / float2(46.0, 30.0) + strike));
    float speck = dustHash(floor(p * 2.0) + 19.0);
    return color * half(1.0 - 0.75 * step(0.985 - 0.26 * dry * (0.35 + 0.65 * dustNoise(p / 7.0 + strike)), speck));
}
