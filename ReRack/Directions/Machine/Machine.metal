#include <metal_stdlib>
using namespace metal;

// The whole faceplate is one scene under one lamp, so every highlight and shadow agrees.
// All lengths are points. Every surface returns a single linear grey.

struct MachineUniforms {
    float4 screen;   // width, height, pixel scale, dark
    float4 disc;     // centre x, centre y, radius, angle
    float4 bar;      // top, height, roll in points, detents per turn
    float4 light;    // tilt x, tilt y, cap travel 0...1
    float4 keyA;     // centre x, centre y, radius, travel 0...1
    float4 keyB;
    float4 sleeve;    // where the sleeve starts, or 0 for a plain handle; how many plates are on it; middle of the ring
    float4 plates[8]; // centre x, half thickness, half height
};

struct Fullscreen { float4 position [[position]]; };

vertex Fullscreen fullscreenVertex(uint id [[vertex_id]]) {
    float2 p = float2((id << 1) & 2, id & 2);
    return { float4(p * 2.0 - 1.0, 0.0, 1.0) };
}

// MARK: noise

static float hash21(float2 p) {
    float3 q = fract(float3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

static float valueNoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    return mix(mix(hash21(i), hash21(i + float2(1, 0)), f.x),
               mix(hash21(i + float2(0, 1)), hash21(i + float2(1, 1)), f.x), f.y);
}

// MARK: light

/// What the room looks like from the plate: one long softbox up and to the left, a dim strip on the right, dark elsewhere.
static float room(float3 d, float rough, float2 tilt, float dark) {
    float2 q = d.xy / max(d.z + 0.35, 0.05) + tilt;
    float s = 0.05 + rough * 0.9;
    float2 k = float2(q.x * 0.80 + q.y * 0.60, -q.x * 0.60 + q.y * 0.80);
    float key = smoothstep(-1.30 - s, -0.62 + s, -abs(k.x + 0.10) - 0.35) * smoothstep(0.24 - s, 0.34 + s, -k.y) * smoothstep(1.25 + s, 0.95 - s, -k.y);
    float strip = smoothstep(0.55 - s, 0.62 + s, q.x) * smoothstep(0.95 + s, 0.86 - s, q.x) * smoothstep(0.9 + s, 0.2 - s, abs(q.y - 0.1));
    float floorBounce = 0.05 * smoothstep(-0.2, 1.2, q.y);
    float spread = 1.0 + rough * 1.6;
    return (key * mix(5.4, 6.4, dark) + strip * mix(0.9, 0.35, dark)) / spread + mix(0.16, 0.012, dark) + floorBounce;
}

static float3 lampDirection(float2 tilt) { return normalize(float3(-0.52 - tilt.x * 0.5, -0.70 - tilt.y * 0.5, 0.62)); }

static float fresnel(float cosine, float f0) { return f0 + (1.0 - f0) * pow(1.0 - saturate(cosine), 5.0); }

// MARK: the plate

/// Height of the casting along its radius, in points, for a plate of radius 1 scaled by R.
/// One long dish from the collar out to a narrow lip.
static float discProfile(float r, float R) {
    float dish = 0.050 * smoothstep(0.30, 0.93, r) * smoothstep(0.30, 0.93, r);
    float lip = smoothstep(0.894, 0.912, r) * 0.060;
    float edge = smoothstep(0.978, 1.0, r);
    float collar = (1.0 - smoothstep(0.318, 0.340, r)) * 0.050;
    return R * (dish + lip + collar - edge * edge * 0.09);
}

/// Sand cast skin: small round grains over a slow swell.
static float grains(float2 q) {
    float2 cell = floor(q), f = fract(q);
    float best = 1.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        float2 c = float2(x, y);
        float2 o = float2(hash21(cell + c), hash21(cell + c + 57.3));
        float2 d = c + o - f;
        best = min(best, dot(d, d) * (0.7 + 0.9 * hash21(cell + c + 113.7)));
    }
    return 1.0 - sqrt(best);
}

static float castHeight(float2 q) {
    return grains(q * 0.62) * 0.75 + grains(q * 0.27 + 31.0) * 0.55 + valueNoise(q * 0.045) * 2.2;
}

struct Surface { float3 n; float rough; float albedo; float gloss; float occlusion; bool turned; };

static float shade(Surface s, float3 v, float3 l, float shadow, float2 radial, float2 tilt, float dark) {
    float diffuse = s.albedo * (saturate(dot(s.n, l)) * shadow * 2.6 + 0.30) * s.occlusion;
    float spec = 0.0;
    if (s.turned) {
        // A lathe leaves rings. Each ring is a tiny groove, so the highlight smears along the radius.
        float sum = 0.0, weight = 0.0;
        for (int i = -5; i <= 5; i++) {
            float a = float(i) * 0.085;
            float w = exp(-a * a * 14.0);
            float3 n = normalize(s.n + float3(radial * a, 0.0));
            sum += room(reflect(-v, n), s.rough, tilt, dark) * w;
            weight += w;
        }
        spec = sum / weight * s.gloss;
    } else {
        spec = room(reflect(-v, s.n), s.rough, tilt, dark) * fresnel(dot(s.n, v), 0.045) * s.gloss;
    }
    return diffuse + spec * mix(0.20, 1.0, shadow) * s.occlusion;
}

/// Soft shadow the lip and the collar throw across the dish.
static float discShadow(float2 local, float R, float3 l) {
    float h = discProfile(length(local) / R, R);
    float shade = 1.0;
    float2 dir = l.xy / l.z;
    for (int i = 1; i <= 16; i++) {
        float t = float(i) * R * 0.008;
        float over = discProfile(length(local + dir * t) / R, R) - (h + t);
        shade = min(shade, 1.0 - saturate(over / (0.5 + t * 0.25)));
    }
    return shade;
}

/// Raised lettering cast into the dish. The texture covers the plate's square and holds a softened mask.
static float2 letterSlope(texture2d<float> cast, float2 body, float R) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 uv = body / (2.0 * R) + 0.5;
    float e = 0.6 / (2.0 * R);
    return float2(cast.sample(s, uv + float2(e, 0)).r - cast.sample(s, uv - float2(e, 0)).r,
                  cast.sample(s, uv + float2(0, e)).r - cast.sample(s, uv - float2(0, e)).r) / 1.2;
}

static float disc(float2 p, constant MachineUniforms &u, texture2d<float> cast, float3 v, float3 l) {
    float R = u.disc.z;
    float2 local = p - u.disc.xy;
    float d = length(local), r = d / R;
    float c = cos(-u.disc.w), n = sin(-u.disc.w);
    float2 body = float2(c * local.x - n * local.y, n * local.x + c * local.y);
    float2 radial = local / max(d, 1e-4);
    float2 tilt = u.light.xy;
    float dark = u.screen.w;
    float px = 1.0 / u.screen.z;

    float e = 0.5 / R;
    float slope = (discProfile(r + e, R) - discProfile(r - e, R)) / (2.0 * e * R);
    float lip = smoothstep(0.912, 0.915, r);
    float shadow = discShadow(local, R, l);

    float h0 = castHeight(body), hx = castHeight(body + float2(0.5, 0)), hy = castHeight(body + float2(0, 0.5));
    constexpr sampler linear(filter::linear, address::clamp_to_edge);
    float raised = cast.sample(linear, body / (2.0 * R) + 0.5).r;
    float2 g = float2(hx - h0, hy - h0) * 2.0 * mix(1.0, 0.45, smoothstep(0.7, 1.0, raised));
    g += letterSlope(cast, body, R) * 46.0;
    // The tops of the letters are ground flat and worn bright.
    float worn = smoothstep(0.80, 0.96, raised);
    g *= 1.0 - worn * 0.75;
    g = float2(c * g.x + n * g.y, -n * g.x + c * g.y);

    Surface iron;
    iron.n = normalize(float3(-radial * slope - g * 0.135, 1.0));
    iron.rough = 0.24; iron.albedo = mix(0.0055, 0.0030, dark); iron.gloss = 1.7; iron.turned = false;
    iron.rough = mix(iron.rough, 0.46, worn); iron.gloss += worn * 2.6; iron.albedo += worn * 0.05;
    iron.occlusion = mix(0.35, 1.0, smoothstep(0.340, 0.40, r)) * mix(1.0, 0.45, smoothstep(0.84, 0.894, r)) ;
    float value = shade(iron, v, l, shadow, radial, tilt, dark);

    if (lip > 0.0) {
        Surface rim;
        float ring = hash21(float2(floor(d * 3.0), 3.0)) - 0.5;
        rim.n = normalize(float3(-radial * slope + radial * ring * 0.035, 1.0));
        rim.rough = 0.16; rim.albedo = 0.008; rim.gloss = mix(0.115, 0.095, dark); rim.occlusion = 1.0; rim.turned = true;
        value = mix(value, shade(rim, v, l, 1.0, radial, tilt, dark), lip);
        // One notch per detent, milled through the lip.
        float turn = atan2(body.x, -body.y) / (2.0 * M_PI_F) * u.bar.w;
        float side = (fract(turn + 0.5) - 0.5) / u.bar.w * 2.0 * M_PI_F * d;
        float notch = (1.0 - smoothstep(0.8 - px, 0.8 + px, abs(side))) * smoothstep(0.945, 0.948, r) * (1.0 - smoothstep(0.985, 0.99, r));
        float lit = smoothstep(0.2, 0.8, side * sign(dot(float2(-radial.y, radial.x), l.xy)) * -1.0);
        value = mix(value, 0.002 + lit * 0.05, notch);
    }

    // The one white line, let into the iron from the collar to the lip.
    float line = (1.0 - smoothstep(1.25 - px * 0.7, 1.25 + px * 0.7, abs(body.x))) * step(body.y, 0.0)
        * smoothstep(0.352, 0.355, r) * (1.0 - smoothstep(0.886, 0.889, r));
    value = mix(value, 0.62 * mix(0.55, 1.0, shadow) + 0.10, line);

    // In the bore: the end of the bar. This is what you press.
    const float capR = 0.262, bore = 0.274;
    float inBore = smoothstep(bore + px / R, bore - px / R, r);
    if (inBore > 0.0) {
        float travel = u.light.z;
        float chamfer = smoothstep(capR - 0.022, capR - 0.008, r);
        Surface cap;
        // Bead blasted, dished for a thumb, with one bright cut around it.
        float2 bead = float2(valueNoise(local * 3.1), valueNoise(local * 3.1 + 40.0)) - 0.5;
        cap.n = normalize(float3(radial * (chamfer * 0.95 - 0.30 * (1.0 - chamfer) * r / capR) + bead * 0.10 * (1.0 - chamfer), 1.0));
        cap.rough = mix(0.62, 0.10, chamfer); cap.albedo = mix(0.20, 0.05, dark); cap.gloss = mix(0.42, 0.34, dark); cap.turned = false;
        // As it sinks, the bore shades the side nearest the lamp.
        float wall = dot(local, normalize(l.xy)) / (capR * R);
        cap.occlusion = 1.0 - travel * (0.62 * smoothstep(0.15, 1.0, wall) + 0.22);
        // The word on it is cut in and filled black.
        float2 word = local / (2.0 * capR * R) + 0.5;
        float ink = cast.sample(linear, word).g;
        float lip2 = cast.sample(linear, word - normalize(l.xy) * 0.004).g;
        float steel = (cap.albedo * (0.35 + saturate(dot(cap.n, l))) + room(reflect(-v, cap.n), cap.rough, tilt, dark) * cap.gloss) * cap.occlusion;
        steel = mix(steel + saturate(lip2 - ink) * 0.35, 0.004, ink);
        value = mix(value, mix(0.0015, steel, smoothstep(capR + px / R, capR - px / R, r)), inBore);
    }
    return value;
}

// MARK: the bar

/// The room as a polished rod shows it, squeezed into thin lines along its length. `y` runs from -1 at the top to 1 below.
static float rod(float y, float2 tilt, float dark) {
    float at = y - tilt.y * 0.6;
    float window = exp(-pow((at + 0.46) / 0.15, 2.0)) + 0.42 * smoothstep(0.10, -0.75, at);
    float horizon = 1.0 - 0.80 * exp(-pow((at - 0.16) / 0.24, 2.0));
    float floorLight = exp(-pow((at - 0.74) / 0.17, 2.0)) * mix(0.34, 0.16, dark);
    return (window + 0.10 + floorLight) * horizon;
}

static float barSample(float2 p, constant MachineUniforms &u, float3 l) {
    float R = u.bar.y * 0.5;
    float y = (p.y - (u.bar.x + R)) / R;
    if (abs(y) >= 1.0) return 0.0;
    float z = sqrt(1.0 - y * y);
    float arc = asin(y) * R - u.bar.z;
    float2 tilt = u.light.xy;
    float dark = u.screen.w;

    // Two families of cuts leave a field of four sided points.
    const float pitch = 6.4;
    float2 k = float2(p.x * 0.5 + arc * 0.866, p.x * 0.5 - arc * 0.866) / pitch;
    float2 cell = fract(k) - 0.5;
    float2 away = abs(cell) * 2.0;
    float groove = smoothstep(0.78, 0.98, max(away.x, away.y));
    float tip = 1.0 - smoothstep(0.05, 0.30, max(away.x, away.y));
    // Each point has four flats. Only the nearer pair of cuts shapes the flat we are on.
    // Where two flats meet the edge is worn round, as on a bar that has been held.
    float2 face = mix(float2(0.0, sign(cell.y)), float2(sign(cell.x), 0.0), smoothstep(-0.16, 0.16, away.x - away.y));
    face *= (1.0 - tip) * 0.50;
    float dx = (face.x + face.y) * 0.5, da = (face.x - face.y) * 0.866;
    float3 n = normalize(float3(dx, y + da * z, z - da * y));

    float3 v = float3(0.0, 0.0, 1.0);
    float glint = pow(saturate(dot(n, normalize(l + v))), 26.0);
    float value = glint * 0.95 + rod(clamp(n.y, -1.0, 1.0), tilt, dark) * 0.20 + rod(y, tilt, dark) * 0.10 + 0.012;
    value *= mix(1.0, 0.14, groove);
    return value * mix(0.10, 1.0, smoothstep(0.0, 0.55, z));
}

static float bar(float2 p, constant MachineUniforms &u, float3 l) {
    // Points this small shimmer unless they are averaged.
    float sum = 0.0, step = 1.0 / (3.0 * u.screen.z);
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) sum += min(barSample(p + float2(x, y) * step, u, l), 3.0);
    return sum / 9.0;
}

/// The ring that names the bar, and on a barbell its smooth end, its collar and the plates, all seen from the side.
static float loaded(float2 p, constant MachineUniforms &u, thread float &front, float under) {
    float axis = u.bar.x + u.bar.y * 0.5;
    float2 tilt = u.light.xy;
    float dark = u.screen.w;
    float px = 1.0 / u.screen.z;
    float value = under;
    // Each part is a short cylinder lying on the same axis.
    for (int i = -3; i < int(u.sleeve.y); i++) {
        if (u.sleeve.x <= 0.0 && i != -3) break;
        float3 part = i == -3 ? float3(u.sleeve.z, 32.0, u.bar.y * 0.5 + 3.5) : i == -2 ? float3(u.screen.x + 40.0, u.screen.x + 40.0 - u.sleeve.x, 13.0)
                    : i == -1 ? float3(u.sleeve.x + 7.0, 7.0, 34.0) : u.plates[i].xyz;
        float2 q = p - float2(part.x, axis);
        float2 corner = abs(q) - part.yz + 2.5;
        float d = length(max(corner, 0.0)) + min(max(corner.x, corner.y), 0.0) - 2.5;
        value *= mix(1.0, mix(0.25, 1.0, smoothstep(-2.0, 11.0, d + (q.y > 0.0 ? 0.0 : 9.0))), front < 0.5 ? 1.0 : 0.6);
        float on = smoothstep(px * 0.5, -px * 0.5, d);
        if (on <= 0.0) continue;
        float y = clamp(q.y / part.z, -0.995, 0.995);
        bool iron = i >= 0 || i == -3;
        // Plates have a turned chamfer on both edges that catches the light, and stays black between them.
        float edge = smoothstep(part.y - 3.2, part.y - 2.4, abs(q.x));
        float bevel = iron ? edge * sign(q.x) * 0.55 : smoothstep(part.y - 3.0, part.y, abs(q.x)) * sign(q.x) * 0.7;
        float3 n = normalize(float3(bevel, y, sqrt(1.0 - y * y)));
        float turned = (hash21(float2(floor(p.x * 3.0), 5.0)) - 0.5) * 0.10;
        // Turned on a lathe, so every line round it holds the light at a slightly different height.
        float shine = rod(clamp(y + turned * (iron ? 1.6 : 0.5), -1.0, 1.0), tilt, dark) * (1.0 + turned * (iron ? 2.2 : 0.8));
        shine *= 1.0 - 0.45 * bevel;
        float body = shine * (iron ? mix(0.085, 0.46, edge) : 0.62) + (iron ? 0.004 : 0.02);
        value = mix(value, body * mix(0.30, 1.0, smoothstep(0.0, 0.55, n.z)), on);
        front = max(front, on);
    }
    return value;
}

// MARK: scene

static float faceplate(float2 p, float3 l, float2 tilt, float dark, float3 v) {
    float2 q = p * 2.2;
    float g = valueNoise(q) - 0.5, gx = valueNoise(q + float2(0.8, 0)) - 0.5, gy = valueNoise(q + float2(0, 0.8)) - 0.5;
    float3 n = normalize(float3(-(gx - g) * 0.10, -(gy - g) * 0.10, 1.0));
    float albedo = mix(0.66, 0.0030, dark);
    float diffuse = albedo * (0.42 + 0.92 * saturate(dot(n, l)));
    float sheen = room(reflect(-v, n), 0.65, tilt, dark) * mix(0.03, 0.010, dark);
    return diffuse + sheen;
}

static float key(float2 p, float4 k, float3 l, float3 v, float2 tilt, float dark, float ground, float px) {
    float d = length(p - k.xy);
    float R = k.z;
    float2 radial = (p - k.xy) / max(d, 1e-4);
    float lift = (1.0 - k.w) * 5.0 + 0.6;
    float2 cast = p - k.xy + l.xy / l.z * lift * 0.9;
    float value = ground * mix(0.28, 1.0, smoothstep(R - lift * 0.35, R + lift * 0.9, length(cast)));
    value *= mix(0.12, 1.0, smoothstep(R + 0.4, R + 1.6, d));
    float edge = smoothstep(R - 5.0, R - 0.5, d);
    float3 n = normalize(float3(radial * edge * 0.95 - radial * 0.06 * d / R, 1.0));
    float albedo = mix(0.66, 0.012, dark);
    float top = albedo * (0.40 + 0.95 * saturate(dot(n, l))) + room(reflect(-v, n), 0.38, tilt, dark) * mix(0.045, 0.05, dark);
    top *= 1.0 - k.w * 0.16;
    return mix(top, value, smoothstep(R - px * 0.5, R + px * 0.5, d));
}

static float3 eyeFrom(float2 p, constant MachineUniforms &u) {
    return normalize(float3(u.screen.x * 0.5, u.screen.y * 0.62, 1050.0) - float3(p, 0.0));
}

/// Everything that does not turn. Drawn once and kept until the lamp, the bar or a key moves.
/// r: linear light. g: 1 where something lies in front of the plate.
fragment float4 machineStill(Fullscreen in [[stage_in]], constant MachineUniforms &u [[buffer(0)]]) {
    float2 p = in.position.xy / u.screen.z;
    float px = 1.0 / u.screen.z;
    float dark = u.screen.w;
    float2 tilt = u.light.xy;
    float3 l = lampDirection(tilt), v = eyeFrom(p, u);

    float bottom = u.bar.x + u.bar.y;
    float value = 0.0, front = 1.0;
    if (p.y > bottom - 1.0) {
        value = faceplate(p, l, tilt, dark, v);
        if (u.keyA.z > 0.0) value = key(p, u.keyA, l, v, tilt, dark, value, px);
        if (u.keyB.z > 0.0) value = key(p, u.keyB, l, v, tilt, dark, value, px);
        value *= mix(0.10, 1.0, smoothstep(-2.0, 34.0, p.y - bottom));
        front = 0.0;
    }
    float inBar = smoothstep(u.bar.x - px * 0.5, u.bar.x + px * 0.5, p.y) * smoothstep(bottom + px * 0.5, bottom - px * 0.5, p.y);
    if (u.sleeve.x > 0.0) inBar *= step(p.x, u.sleeve.x);
    if (inBar > 0.0) {
        value = mix(value, bar(p, u, l), inBar);
        front = max(front, inBar);
    } else if (u.sleeve.x > 0.0 && p.y > u.bar.x && p.y <= bottom) {
        // Behind the thin sleeve the glass ends and the face begins.
        front = 0.0;
        value = faceplate(p, l, tilt, dark, v) * 0.10;
    }
    value = loaded(p, u, front, value);
    return float4(value, front, 0.0, 1.0);
}

fragment float4 machineFragment(Fullscreen in [[stage_in]], constant MachineUniforms &u [[buffer(0)]],
                                texture2d<float> cast [[texture(0)]], texture2d<float> still [[texture(1)]]) {
    float2 p = in.position.xy / u.screen.z;
    float px = 1.0 / u.screen.z;
    float2 kept = still.read(uint2(in.position.xy)).rg;
    float value = kept.r;

    // The plate stands proud of the face, so it throws a shadow on it.
    float R = u.disc.z;
    float2 local = p - u.disc.xy;
    float d = length(local);
    if (kept.g < 1.0 && d < R + 48.0) {
        float3 l = lampDirection(u.light.xy);
        float drape = smoothstep(R - 13.0, R + 26.0, length(local + l.xy / l.z * 13.0));
        float lit = value * mix(0.16, 1.0, drape) * mix(0.35, 1.0, smoothstep(R - 1.0, R + 5.0, d));
        float on = smoothstep(R + px * 0.6, R - px * 0.6, d);
        if (on > 0.0) {
            float under = mix(0.10, 1.0, smoothstep(-2.0, 34.0, p.y - u.bar.x - u.bar.y));
            lit = mix(lit, disc(p, u, cast, eyeFrom(p, u), l) * under, on);
        }
        value = mix(lit, value, kept.g);
    }

    // Film curve, sRGB, and half a step of noise so greys never band.
    value = value * (1.0 + value / 9.0) / (1.0 + value);
    value *= 1.35;
    float grey = value <= 0.0031308 ? value * 12.92 : 1.055 * pow(value, 1.0 / 2.4) - 0.055;
    if (value > 0.0) grey += (hash21(in.position.xy) - 0.5) / 255.0;
    return float4(float3(saturate(grey)), 1.0);
}
